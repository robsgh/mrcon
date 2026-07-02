//
//  RCONSession.swift
//  mrcon
//
//

import Foundation
import Observation

struct ConsoleEntry: Identifiable, Equatable {
    enum Kind: String, Equatable {
        case event
        case command
        case response
        case error
    }

    let id = UUID()
    var date: Date
    var kind: Kind
    var text: String
}

enum RCONConnectionState: Equatable {
    case disconnected
    case connecting
    case authenticating
    case connected
    case failed(String)

    var label: String {
        switch self {
        case .disconnected:
            "Disconnected"
        case .connecting:
            "Connecting"
        case .authenticating:
            "Authenticating"
        case .connected:
            "Connected"
        case .failed:
            "Failed"
        }
    }

    var isConnected: Bool {
        if case .connected = self {
            return true
        }
        return false
    }

    var canConnect: Bool {
        switch self {
        case .disconnected, .failed:
            true
        case .connecting, .authenticating, .connected:
            false
        }
    }
}

@Observable
@MainActor
final class RCONSession {
    private let client: RCONClient
    private var activeConnectionAttemptID: UUID?

    var state: RCONConnectionState = .disconnected
    var transcript: [ConsoleEntry] = []
    var isSendingCommand = false

    init() {
        self.client = RCONClient()
        configureClientCallbacks()
    }

    init(client: RCONClient) {
        self.client = client
        configureClientCallbacks()
    }

    func connect(profile: ServerProfile, password: String) async {
        guard state.canConnect else {
            return
        }

        let attemptID = UUID()
        activeConnectionAttemptID = attemptID

        await withTaskCancellationHandler {
            await performConnect(
                profile: profile,
                password: password,
                attemptID: attemptID
            )
        } onCancel: {
            Task { @MainActor in
                self.cancelConnectionAttempt(attemptID)
            }
        }
    }

    private func performConnect(
        profile: ServerProfile,
        password: String,
        attemptID: UUID
    ) async {
        guard let port = profile.port else {
            let message =
                "Enter the RCON port configured for \(profile.gameKind.displayName)."
            state = .failed(message)
            append(.error, message)
            activeConnectionAttemptID = nil
            return
        }

        state = .connecting
        append(.event, "Connecting to \(profile.host):\(String(port))...")

        do {
            try await client.connect(host: profile.host, port: port)
            guard isActiveConnectionAttempt(attemptID) else {
                client.disconnect()
                return
            }

            state = .authenticating
            append(.event, "Authenticating...")
            try await client.authenticate(password: password)
            guard isActiveConnectionAttempt(attemptID) else {
                client.disconnect()
                return
            }

            state = .connected
            append(.event, "Connected.")
        } catch {
            guard isActiveConnectionAttempt(attemptID) else {
                return
            }

            client.disconnect()
            let message = displayMessage(for: error)
            state = .failed(message)
            append(.error, message)
            activeConnectionAttemptID = nil
        }
    }

    func sendCommand(_ command: String) async {
        let trimmedCommand = command.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        guard state.isConnected, !trimmedCommand.isEmpty, !isSendingCommand
        else {
            return
        }

        isSendingCommand = true
        append(.command, trimmedCommand)

        do {
            let response = try await client.sendCommand(trimmedCommand)
            append(.response, response.isEmpty ? "(no response)" : response)
        } catch {
            if state.isConnected {
                let message = displayMessage(for: error)
                append(.error, message)
            }
        }

        isSendingCommand = false
    }

    func disconnect() {
        guard state != .disconnected else {
            return
        }

        activeConnectionAttemptID = nil
        client.disconnect()
        state = .disconnected
        isSendingCommand = false
        append(.event, "Disconnected.")
    }

    func clearTranscript() {
        transcript.removeAll()
    }

    private func append(_ kind: ConsoleEntry.Kind, _ text: String) {
        transcript.append(ConsoleEntry(date: Date(), kind: kind, text: text))
    }

    private func configureClientCallbacks() {
        client.onConnectionClosed = { [weak self] error in
            self?.handleConnectionClosed(error)
        }
    }

    private func handleConnectionClosed(_ error: Error) {
        guard state != .disconnected else {
            return
        }

        activeConnectionAttemptID = nil
        isSendingCommand = false

        if case RCONError.disconnected = error {
            state = .disconnected
            append(.event, "Connection closed.")
            return
        }

        let message = displayMessage(for: error)
        state = .failed(message)
        append(.error, message)
    }

    private func isActiveConnectionAttempt(_ attemptID: UUID) -> Bool {
        activeConnectionAttemptID == attemptID && !Task.isCancelled
    }

    private func cancelConnectionAttempt(_ attemptID: UUID) {
        guard activeConnectionAttemptID == attemptID else {
            return
        }

        activeConnectionAttemptID = nil
        client.disconnect()

        if state == .connecting || state == .authenticating {
            state = .disconnected
        }
    }

    private func displayMessage(for error: Error) -> String {
        if let localizedError = error as? LocalizedError,
            let description = localizedError.errorDescription
        {
            return description
        }

        return error.localizedDescription
    }
}
