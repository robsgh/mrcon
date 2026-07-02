//
//  RCONSessionTests.swift
//  mrconTests
//
//

import Testing
@testable import mrcon

@MainActor
struct RCONSessionTests {
    @Test func remoteDisconnectUpdatesSessionState() {
        let client = RCONClient()
        let session = RCONSession(client: client)
        session.state = .connected

        client.onConnectionClosed?(RCONError.disconnected)

        #expect(session.state == .disconnected)
        #expect(session.transcript.last?.kind == .event)
        #expect(session.transcript.last?.text == "Connection closed.")
    }

    @Test func remoteFailureUpdatesSessionStateAndClearsSendingFlag() {
        let client = RCONClient()
        let session = RCONSession(client: client)
        session.state = .connected
        session.isSendingCommand = true

        client.onConnectionClosed?(RCONError.connectionFailed("Socket closed"))

        #expect(session.state == .failed("Connection failed: Socket closed"))
        #expect(!session.isSendingCommand)
        #expect(session.transcript.last?.kind == .error)
        #expect(session.transcript.last?.text == "Connection failed: Socket closed")
    }
}
