//
//  RCONPacket.swift
//  mrcon
//
//

import Foundation

enum RCONPacketType {
    case responseValue
    case authResponse
    case command
    case auth

    var rawValue: Int32 {
        switch self {
        case .responseValue:
            0
        case .authResponse, .command:
            2
        case .auth:
            3
        }
    }
}

struct RCONPacket: Equatable {
    var requestID: Int32
    var type: Int32
    var body: String

    init(requestID: Int32, type: Int32, body: String) {
        self.requestID = requestID
        self.type = type
        self.body = body
    }

    init(requestID: Int32, type: RCONPacketType, body: String) {
        self.init(requestID: requestID, type: type.rawValue, body: body)
    }

    func encoded() -> Data {
        var data = Data()
        let bodyData = Data(body.utf8)
        let packetLength = Int32(4 + 4 + bodyData.count + 2)

        data.appendLittleEndian(packetLength)
        data.appendLittleEndian(requestID)
        data.appendLittleEndian(type)
        data.append(bodyData)
        data.append(0)
        data.append(0)

        return data
    }

    static func parsePackets(from buffer: inout Data) throws -> [RCONPacket] {
        var packets: [RCONPacket] = []

        while buffer.count >= 4 {
            let packetLength = Int(buffer.int32LittleEndian(at: 0))
            guard packetLength >= 10 else {
                throw RCONError.malformedPacket(
                    "Packet length \(packetLength) is too short."
                )
            }
            guard packetLength <= 4_096 else {
                throw RCONError.malformedPacket(
                    "Packet length \(packetLength) exceeds the supported limit."
                )
            }

            let totalLength = packetLength + 4
            guard buffer.count >= totalLength else {
                break
            }

            guard buffer[totalLength - 2] == 0, buffer[totalLength - 1] == 0
            else {
                throw RCONError.malformedPacket(
                    "Packet is missing null terminators."
                )
            }

            let requestID = buffer.int32LittleEndian(at: 4)
            let type = buffer.int32LittleEndian(at: 8)
            let bodyStart = 12
            let bodyEnd = totalLength - 2
            let body = String(
                decoding: buffer[bodyStart..<bodyEnd],
                as: UTF8.self
            )
            packets.append(
                RCONPacket(requestID: requestID, type: type, body: body)
            )
            buffer.removeSubrange(0..<totalLength)
        }

        return packets
    }
}

extension Data {
    mutating func appendLittleEndian(_ value: Int32) {
        var littleEndianValue = UInt32(bitPattern: value).littleEndian
        Swift.withUnsafeBytes(of: &littleEndianValue) { bytes in
            append(contentsOf: bytes)
        }
    }

    func int32LittleEndian(at offset: Int) -> Int32 {
        precondition(offset + 4 <= count)
        let value =
            UInt32(self[offset])
            | UInt32(self[offset + 1]) << 8
            | UInt32(self[offset + 2]) << 16
            | UInt32(self[offset + 3]) << 24
        return Int32(bitPattern: value)
    }
}
