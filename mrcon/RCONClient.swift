//
//  RCONClient.swift
//  mrcon
//
//

import Foundation
import Network

@MainActor
final class RCONClient {
    private struct PacketWaiter {
        var id: UUID
        var matcher: RCONPacketMatcher
        var continuation: CheckedContinuation<RCONPacket, Error>
        var timeoutTask: Task<Void, Never>
    }

    private var connection: NWConnection?
    private var receiveBuffer = Data()
    private var packetStore = RCONPacketStore()
    private var waiters: [PacketWaiter] = []
    private var ignoredRequestIDs: Set<Int32> = []
    private var nextRequestID: Int32 = 1

    var onConnectionClosed: (@MainActor (Error) -> Void)?

    var isConnected: Bool {
        connection != nil
    }

    func connect(host: String, port: Int) async throws {
        guard (1...65_535).contains(port),
            let networkPort = NWEndpoint.Port(rawValue: UInt16(port))
        else {
            throw RCONError.invalidPort
        }

        disconnect()

        let connection = NWConnection(
            host: NWEndpoint.Host(host),
            port: networkPort,
            using: .tcp
        )
        self.connection = connection

        let _: Void = try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in
            var didResume = false

            connection.stateUpdateHandler = { state in
                Task { @MainActor in
                    guard self.connection === connection else {
                        return
                    }

                    guard !didResume else {
                        if case .failed(let error) = state {
                            self.closeConnection(
                                with: RCONError.connectionFailed(
                                    error.localizedDescription
                                ),
                                notify: true
                            )
                        } else if case .cancelled = state {
                            self.closeConnection(
                                with: RCONError.disconnected,
                                notify: true
                            )
                        }
                        return
                    }

                    switch state {
                    case .ready:
                        didResume = true
                        continuation.resume()
                        self.receiveNextPacket()
                    case .failed(let error):
                        didResume = true
                        self.connection = nil
                        continuation.resume(
                            throwing: RCONError.connectionFailed(
                                error.localizedDescription
                            )
                        )
                    case .cancelled:
                        didResume = true
                        self.connection = nil
                        continuation.resume(throwing: RCONError.disconnected)
                    default:
                        break
                    }
                }
            }

            connection.start(queue: .main)
        }
    }

    func authenticate(password: String) async throws {
        let requestID = try await send(type: .auth, body: password)

        while true {
            let packet = try await nextPacket(
                matching: .requestID(requestID, acceptsAuthFailure: true),
                timeoutNanoseconds: 5_000_000_000
            )

            if packet.requestID == -1 {
                throw RCONError.authenticationFailed
            }

            if packet.requestID == requestID,
                packet.type == RCONPacketType.authResponse.rawValue
            {
                return
            }
        }
    }

    func sendCommand(_ command: String) async throws -> String {
        let requestID = try await send(type: .command, body: command)
        let terminatorID = try await send(type: .responseValue, body: "")
        let matcher = RCONPacketMatcher.requestIDs([requestID, terminatorID])
        var responses: [String] = []

        while true {
            do {
                let timeout: UInt64 =
                    responses.isEmpty ? 5_000_000_000 : 500_000_000
                let packet = try await nextPacket(
                    matching: matcher,
                    timeoutNanoseconds: timeout
                )

                if packet.requestID == terminatorID {
                    ignoredRequestIDs.insert(terminatorID)
                    packetStore.removeAll(matching: .requestID(terminatorID))
                    break
                }

                responses.append(packet.body)
            } catch RCONError.timeout {
                if responses.isEmpty {
                    throw RCONError.timeout
                } else {
                    break
                }
            }
        }

        return
            responses
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    func disconnect() {
        closeConnection(with: RCONError.disconnected, notify: false)
    }

    private func send(type: RCONPacketType, body: String) async throws -> Int32
    {
        guard let connection else {
            throw RCONError.notConnected
        }

        let requestID = nextRequestID
        nextRequestID += 1
        let data = RCONPacket(requestID: requestID, type: type, body: body)
            .encoded()

        let _: Void = try await withCheckedThrowingContinuation {
            (continuation: CheckedContinuation<Void, Error>) in
            connection.send(
                content: data,
                completion: .contentProcessed { error in
                    if let error {
                        continuation.resume(
                            throwing: RCONError.connectionFailed(
                                error.localizedDescription
                            )
                        )
                    } else {
                        continuation.resume()
                    }
                }
            )
        }

        return requestID
    }

    private func nextPacket(
        matching matcher: RCONPacketMatcher,
        timeoutNanoseconds: UInt64
    )
        async throws -> RCONPacket
    {
        if let packet = packetStore.next(matching: matcher) {
            return packet
        }

        return try await withCheckedThrowingContinuation { continuation in
            let waiterID = UUID()
            let timeoutTask = Task { [weak self] in
                do {
                    try await Task.sleep(for: .nanoseconds(timeoutNanoseconds))
                } catch {
                    return
                }

                self?.timeoutWaiter(waiterID)
            }

            waiters.append(
                PacketWaiter(
                    id: waiterID,
                    matcher: matcher,
                    continuation: continuation,
                    timeoutTask: timeoutTask
                )
            )
        }
    }

    private func timeoutWaiter(_ id: UUID) {
        guard let index = waiters.firstIndex(where: { $0.id == id }) else {
            return
        }

        let waiter = waiters.remove(at: index)
        waiter.timeoutTask.cancel()
        waiter.continuation.resume(throwing: RCONError.timeout)
    }

    private func receiveNextPacket() {
        guard let connection else {
            return
        }

        connection.receive(minimumIncompleteLength: 1, maximumLength: 65_536) {
            data,
            _,
            isComplete,
            error in
            Task { @MainActor in
                guard self.connection === connection else {
                    return
                }

                if let error {
                    self.closeConnection(
                        with: RCONError.connectionFailed(
                            error.localizedDescription
                        ),
                        notify: true
                    )
                    return
                }

                if let data, !data.isEmpty {
                    self.receiveBuffer.append(data)
                    do {
                        let packets = try RCONPacket.parsePackets(
                            from: &self.receiveBuffer
                        )
                        for packet in packets {
                            self.deliver(packet)
                        }
                    } catch {
                        self.closeConnection(with: error, notify: true)
                        return
                    }
                }

                if isComplete {
                    self.closeConnection(
                        with: RCONError.disconnected,
                        notify: true
                    )
                    return
                }

                self.receiveNextPacket()
            }
        }
    }

    private func deliver(_ packet: RCONPacket) {
        guard !ignoredRequestIDs.contains(packet.requestID) else {
            return
        }

        guard
            let index = waiters.firstIndex(where: { $0.matcher.accepts(packet) }
            )
        else {
            packetStore.append(packet)
            return
        }

        let waiter = waiters.remove(at: index)
        waiter.timeoutTask.cancel()
        waiter.continuation.resume(returning: packet)
    }

    private func closeConnection(with error: Error, notify: Bool) {
        connection?.stateUpdateHandler = nil
        connection?.cancel()
        connection = nil
        receiveBuffer.removeAll()
        packetStore.removeAll()
        ignoredRequestIDs.removeAll()
        failOutstandingWaiters(error)

        if notify {
            onConnectionClosed?(error)
        }
    }

    private func failOutstandingWaiters(_ error: Error) {
        let waiters = self.waiters
        self.waiters.removeAll()
        for waiter in waiters {
            waiter.timeoutTask.cancel()
            waiter.continuation.resume(throwing: error)
        }
    }
}
