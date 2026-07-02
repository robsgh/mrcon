//
//  RCONPacketStore.swift
//  mrcon
//
//

struct RCONPacketMatcher: Equatable {
    var requestIDs: Set<Int32>?
    var acceptsAuthFailure: Bool

    static let any = RCONPacketMatcher(
        requestIDs: nil,
        acceptsAuthFailure: false
    )

    static func requestID(_ requestID: Int32, acceptsAuthFailure: Bool = false)
        -> RCONPacketMatcher
    {
        RCONPacketMatcher(
            requestIDs: [requestID],
            acceptsAuthFailure: acceptsAuthFailure
        )
    }

    static func requestIDs(
        _ requestIDs: Set<Int32>,
        acceptsAuthFailure: Bool = false
    )
        -> RCONPacketMatcher
    {
        RCONPacketMatcher(
            requestIDs: requestIDs,
            acceptsAuthFailure: acceptsAuthFailure
        )
    }

    func accepts(_ packet: RCONPacket) -> Bool {
        if acceptsAuthFailure, packet.requestID == -1 {
            return true
        }

        guard let requestIDs else {
            return true
        }

        return requestIDs.contains(packet.requestID)
    }
}

struct RCONPacketStore {
    private(set) var packets: [RCONPacket] = []

    var isEmpty: Bool {
        packets.isEmpty
    }

    mutating func append(_ packet: RCONPacket) {
        packets.append(packet)
    }

    mutating func removeAll() {
        packets.removeAll()
    }

    mutating func removeAll(matching matcher: RCONPacketMatcher) {
        packets.removeAll(where: matcher.accepts)
    }

    mutating func next(matching matcher: RCONPacketMatcher) -> RCONPacket? {
        guard let index = packets.firstIndex(where: matcher.accepts) else {
            return nil
        }

        return packets.remove(at: index)
    }
}
