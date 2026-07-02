//
//  RCONError.swift
//  mrcon
//
//

import Foundation

enum RCONError: Error, LocalizedError, Equatable {
    case invalidPort
    case notConnected
    case connectionFailed(String)
    case authenticationFailed
    case timeout
    case disconnected
    case malformedPacket(String)

    var errorDescription: String? {
        switch self {
        case .invalidPort:
            "The configured port is invalid."
        case .notConnected:
            "Not connected to an RCON server."
        case .connectionFailed(let message):
            "Connection failed: \(message)"
        case .authenticationFailed:
            "RCON authentication failed."
        case .timeout:
            "The RCON server did not respond in time."
        case .disconnected:
            "The RCON connection closed."
        case .malformedPacket(let message):
            "Malformed RCON packet: \(message)"
        }
    }
}
