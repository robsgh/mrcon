//
//  RCONPacketStoreTests.swift
//  mrconTests
//
//

import Testing
@testable import mrcon

struct RCONPacketStoreTests {
    @Test func nonmatchingPacketsRemainQueued() {
        var store = RCONPacketStore()
        let delayedInvalidCommandResponse = RCONPacket(requestID: 10, type: .responseValue, body: "Unknown command")
        let currentCommandResponse = RCONPacket(requestID: 11, type: .responseValue, body: "Players: 1")

        store.append(delayedInvalidCommandResponse)
        store.append(currentCommandResponse)

        let packet = store.next(matching: .requestID(11))

        #expect(packet == currentCommandResponse)
        #expect(store.packets == [delayedInvalidCommandResponse])
    }

    @Test func authFailureCanMatchAuthWaiter() {
        var store = RCONPacketStore()
        let authFailure = RCONPacket(requestID: -1, type: .command, body: "")

        store.append(authFailure)

        let packet = store.next(matching: .requestID(4, acceptsAuthFailure: true))

        #expect(packet == authFailure)
        #expect(store.isEmpty)
    }

    @Test func authFailureDoesNotMatchNormalCommandWaiter() {
        var store = RCONPacketStore()
        let authFailure = RCONPacket(requestID: -1, type: .command, body: "")

        store.append(authFailure)

        let packet = store.next(matching: .requestID(4))

        #expect(packet == nil)
        #expect(store.packets == [authFailure])
    }

    @Test func matcherCanAcceptCommandOrTerminatorIDs() {
        let commandPacket = RCONPacket(requestID: 20, type: .responseValue, body: "Done")
        let terminatorPacket = RCONPacket(requestID: 21, type: .responseValue, body: "")
        let unrelatedPacket = RCONPacket(requestID: 22, type: .responseValue, body: "Other")
        let matcher = RCONPacketMatcher.requestIDs([20, 21])

        #expect(matcher.accepts(commandPacket))
        #expect(matcher.accepts(terminatorPacket))
        #expect(!matcher.accepts(unrelatedPacket))
    }

    @Test func removeAllMatchingDropsOnlyMatchedPackets() {
        var store = RCONPacketStore()
        let commandPacket = RCONPacket(requestID: 20, type: .responseValue, body: "Done")
        let firstTerminator = RCONPacket(requestID: 21, type: .responseValue, body: "")
        let secondTerminator = RCONPacket(requestID: 21, type: .responseValue, body: "\0\u{1}\0\0")

        store.append(commandPacket)
        store.append(firstTerminator)
        store.append(secondTerminator)
        store.removeAll(matching: .requestID(21))

        #expect(store.packets == [commandPacket])
    }
}
