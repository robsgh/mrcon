//
//  RCONPacketTests.swift
//  mrconTests
//
//

import Foundation
import Testing
@testable import mrcon

struct RCONPacketTests {
    @Test func authPacketEncodesExpectedFields() {
        let packet = RCONPacket(requestID: 42, type: .auth, body: "secret")
        let data = packet.encoded()

        #expect(data.count == 20)
        #expect(data.int32LittleEndian(at: 0) == 16)
        #expect(data.int32LittleEndian(at: 4) == 42)
        #expect(data.int32LittleEndian(at: 8) == RCONPacketType.auth.rawValue)
        #expect(String(decoding: data[12..<18], as: UTF8.self) == "secret")
        #expect(data[18] == 0)
        #expect(data[19] == 0)
    }

    @Test func commandPacketAllowsEmptyBody() throws {
        var buffer = RCONPacket(requestID: 7, type: .command, body: "").encoded()

        let packets = try RCONPacket.parsePackets(from: &buffer)

        #expect(packets == [RCONPacket(requestID: 7, type: .command, body: "")])
        #expect(buffer.isEmpty)
    }

    @Test func parserWaitsForIncompletePacket() throws {
        let data = RCONPacket(requestID: 5, type: .command, body: "status").encoded()
        var buffer = Data(data.prefix(6))

        let firstPass = try RCONPacket.parsePackets(from: &buffer)
        #expect(firstPass.isEmpty)
        #expect(buffer.count == 6)

        buffer.append(data.dropFirst(6))
        let secondPass = try RCONPacket.parsePackets(from: &buffer)
        #expect(secondPass == [RCONPacket(requestID: 5, type: .command, body: "status")])
        #expect(buffer.isEmpty)
    }

    @Test func parserReadsMultiplePacketsFromOneBuffer() throws {
        var buffer = Data()
        buffer.append(RCONPacket(requestID: 1, type: .command, body: "list").encoded())
        buffer.append(RCONPacket(requestID: 2, type: .responseValue, body: "ok").encoded())

        let packets = try RCONPacket.parsePackets(from: &buffer)

        #expect(packets == [
            RCONPacket(requestID: 1, type: .command, body: "list"),
            RCONPacket(requestID: 2, type: .responseValue, body: "ok")
        ])
        #expect(buffer.isEmpty)
    }

    @Test func parserKeepsAuthFailureRequestID() throws {
        var buffer = RCONPacket(requestID: -1, type: .command, body: "").encoded()

        let packets = try RCONPacket.parsePackets(from: &buffer)

        #expect(packets.first?.requestID == -1)
    }

    @Test func parserRejectsMalformedShortPacket() {
        var buffer = Data()
        buffer.appendLittleEndian(9)
        buffer.append(Data(repeating: 0, count: 9))

        expectMalformedPacket {
            _ = try RCONPacket.parsePackets(from: &buffer)
        }
    }

    @Test func parserRejectsMissingTerminators() {
        var buffer = RCONPacket(requestID: 1, type: .command, body: "bad").encoded()
        buffer[buffer.count - 1] = 1

        expectMalformedPacket {
            _ = try RCONPacket.parsePackets(from: &buffer)
        }
    }

    @Test func parserRejectsPacketsOverProtocolLimit() {
        var buffer = Data()
        buffer.appendLittleEndian(4_097)
        buffer.append(Data(repeating: 0, count: 4_097))

        expectMalformedPacket {
            _ = try RCONPacket.parsePackets(from: &buffer)
        }
    }

    private func expectMalformedPacket(_ operation: () throws -> Void) {
        do {
            try operation()
            Issue.record("Expected malformed packet error.")
        } catch let error as RCONError {
            guard case .malformedPacket = error else {
                Issue.record("Expected malformed packet error, got \(error).")
                return
            }
        } catch {
            Issue.record("Expected RCONError, got \(error).")
        }
    }
}
