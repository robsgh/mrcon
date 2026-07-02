//
//  ServerEditorView.swift
//  mrcon
//
//

import SwiftData
import SwiftUI

struct ServerEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    private let profile: ServerProfile?
    private let passwordStore = KeychainPasswordStore()

    @State private var name: String
    @State private var host: String
    @State private var gameKind: GameServerKind
    @State private var customPortText: String
    @State private var password: String
    @State private var errorMessage: String?

    init(profile: ServerProfile?) {
        self.profile = profile
        _name = State(initialValue: profile?.name ?? "")
        _host = State(initialValue: profile?.host ?? "")
        _gameKind = State(initialValue: profile?.gameKind ?? .minecraftJava)
        _customPortText = State(
            initialValue: profile?.customPort.map(String.init) ?? ""
        )
        _password = State(initialValue: "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name", text: $name)
                        .textInputAutocapitalization(.words)

                    TextField("Host or IP address", text: $host)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)

                    Picker("Server type", selection: $gameKind) {
                        ForEach(GameServerKind.allCases) { kind in
                            Text(kind.displayName).tag(kind)
                        }
                    }
                    .pickerStyle(.menu)

                    TextField("Custom port", text: $customPortText)
                        .keyboardType(.numberPad)
                } header: {
                    Text("Server")
                } footer: {
                    Text(portFooter)
                }

                Section {
                    PasswordEntryField(
                        title: passwordFieldTitle,
                        text: $password
                    )
                } header: {
                    Text("Password")
                } footer: {
                    Text(passwordFooter)
                }

                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(.red)
                    }
                    .accessibilityLabel("Error: \(errorMessage)")
                }
            }
            .navigationTitle(profile == nil ? "Add Server" : "Edit Server")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        save()
                    }
                }
            }
        }
    }

    private var passwordFieldTitle: String {
        profile == nil ? "RCON password" : "New RCON password"
    }

    private var passwordFooter: String {
        profile == nil
            ? "Optional. If left blank, the console will ask before connecting."
            : "Leave blank to keep the saved password."
    }

    private var portFooter: String {
        if let defaultPort = gameKind.defaultPort {
            return
                "Leave the port blank to use \(gameKind.displayName)'s default port, \(String(defaultPort))."
        }

        return
            "Enter the RCON port configured for \(gameKind.displayName), such as the value passed with --rcon-port."
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedHost = host.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !trimmedName.isEmpty else {
            errorMessage = "Enter a server name."
            return
        }

        guard !trimmedHost.isEmpty else {
            errorMessage = "Enter a host or IP address."
            return
        }

        let customPort: Int?
        let trimmedPort = customPortText.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        if trimmedPort.isEmpty {
            guard gameKind.defaultPort != nil else {
                errorMessage =
                    "Enter the RCON port configured for \(gameKind.displayName)."
                return
            }

            customPort = nil
        } else if let parsedPort = Int(trimmedPort),
            (1...65_535).contains(parsedPort)
        {
            customPort = parsedPort
        } else {
            errorMessage = "Enter a port from 1 to 65535."
            return
        }

        do {
            if let profile {
                profile.name = trimmedName
                profile.host = trimmedHost
                profile.gameKind = gameKind
                profile.customPort = customPort
                profile.updatedAt = Date()

                if !password.isEmpty {
                    try passwordStore.setPassword(password, for: profile.id)
                }
            } else {
                let newProfile = ServerProfile(
                    name: trimmedName,
                    host: trimmedHost,
                    gameKind: gameKind,
                    customPort: customPort
                )

                if !password.isEmpty {
                    try passwordStore.setPassword(password, for: newProfile.id)
                }

                modelContext.insert(newProfile)
            }

            dismiss()
        } catch {
            errorMessage = displayMessage(for: error)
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

#Preview {
    ServerEditorView(profile: nil)
        .modelContainer(for: ServerProfile.self, inMemory: true)
}
