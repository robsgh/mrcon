//
//  ServerProfile.swift
//  mrcon
//
//

import Foundation
import SwiftData

enum GameServerKind: String, CaseIterable, Codable, Equatable, Hashable,
    Identifiable
{
    case minecraftJava
    case source
    case factorio

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .minecraftJava:
            "Minecraft Java"
        case .source:
            "Source"
        case .factorio:
            "Factorio"
        }
    }

    var defaultPort: Int? {
        switch self {
        case .minecraftJava:
            25575
        case .source:
            27015
        case .factorio:
            nil
        }
    }

    var commandPlaceholder: String {
        switch self {
        case .minecraftJava:
            "list"
        case .source:
            "status"
        case .factorio:
            "/help"
        }
    }
}

struct ServerProfileConnectionIdentity: Hashable {
    var profileID: UUID
    var host: String
    var port: Int?
    var gameKind: GameServerKind
}

@Model
final class ServerProfile: Identifiable {
    @Attribute(.unique) var id: UUID
    var name: String
    var host: String
    var gameKindRawValue: String
    var customPort: Int?
    var createdAt: Date
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        host: String,
        gameKind: GameServerKind,
        customPort: Int? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.host = host
        self.gameKindRawValue = gameKind.rawValue
        self.customPort = customPort
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    var gameKind: GameServerKind {
        get { GameServerKind(rawValue: gameKindRawValue) ?? .minecraftJava }
        set {
            gameKindRawValue = newValue.rawValue
            updatedAt = Date()
        }
    }

    var port: Int? {
        customPort ?? gameKind.defaultPort
    }

    var hostAndPortDisplay: String {
        guard let port else {
            return "\(host):port not set"
        }

        return "\(host):\(port)"
    }

    var connectionIdentity: ServerProfileConnectionIdentity {
        ServerProfileConnectionIdentity(
            profileID: id,
            host: host,
            port: port,
            gameKind: gameKind
        )
    }
}
