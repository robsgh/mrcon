//
//  ContentView.swift
//  mrcon
//
//  Created by Rob Schmidt on 7/1/26.
//

import SwiftData
import SwiftUI

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \ServerProfile.name) private var profiles: [ServerProfile]

    @State private var selectedProfileID: UUID?
    @State private var isAddingServer = false
    @State private var profileToEdit: ServerProfile?
    @State private var session = RCONSession()
    @State private var isShowingDeletionError = false
    @State private var deletionErrorMessage = ""

    private let passwordStore = KeychainPasswordStore()

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedProfileID) {
                ForEach(profiles) { profile in
                    ServerProfileRow(profile: profile)
                        .tag(profile.id)
                        .swipeActions(edge: .trailing) {
                            Button(
                                "Delete",
                                systemImage: "trash",
                                role: .destructive
                            ) {
                                delete(profile)
                            }

                            Button("Edit", systemImage: "pencil") {
                                profileToEdit = profile
                            }
                            .tint(.blue)
                        }
                        .contextMenu {
                            Button("Edit", systemImage: "pencil") {
                                profileToEdit = profile
                            }

                            Button(
                                "Delete",
                                systemImage: "trash",
                                role: .destructive
                            ) {
                                delete(profile)
                            }
                        }
                }
                .onDelete(perform: deleteProfiles)

                if profiles.isEmpty {
                    ContentUnavailableView {
                        Label("No Servers", systemImage: "server.rack")
                    } description: {
                        Text("Add an RCON profile.")
                    }
                }
            }
            .navigationTitle("Servers")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    EditButton()
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isAddingServer = true
                    } label: {
                        Label("Add Server", systemImage: "plus")
                    }
                }
            }
        } detail: {
            if let selectedProfile {
                ConsoleView(profile: selectedProfile, session: session)
                    .id(selectedProfile.connectionIdentity)
            } else {
                ContentUnavailableView {
                    Label("Select a Server", systemImage: "terminal")
                } description: {
                    Text("Choose a saved profile or add a new one.")
                }
            }
        }
        .sheet(isPresented: $isAddingServer) {
            ServerEditorView(profile: nil)
        }
        .sheet(item: $profileToEdit) { profile in
            ServerEditorView(profile: profile)
        }
        .alert("Could Not Delete Server", isPresented: $isShowingDeletionError)
        {
        } message: {
            Text(deletionErrorMessage)
        }
        .onChange(of: selectedProfile?.connectionIdentity) {
            session.disconnect()
            session.clearTranscript()
        }
    }

    private var selectedProfile: ServerProfile? {
        guard let selectedProfileID else {
            return nil
        }

        return profiles.first { $0.id == selectedProfileID }
    }

    private func deleteProfiles(offsets: IndexSet) {
        withAnimation {
            for index in offsets {
                delete(profiles[index])
            }
        }
    }

    private func delete(_ profile: ServerProfile) {
        do {
            try passwordStore.deletePassword(for: profile.id)
        } catch {
            deletionErrorMessage =
                "The saved password could not be removed, so the server was not deleted. \(displayMessage(for: error))"
            isShowingDeletionError = true
            return
        }

        if selectedProfileID == profile.id {
            session.disconnect()
            session.clearTranscript()
            selectedProfileID = nil
        }

        modelContext.delete(profile)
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

private struct ServerProfileRow: View {
    let profile: ServerProfile

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(profile.name)
                .font(.headline)

            Text(verbatim: profile.hostAndPortDisplay)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(profile.gameKind.displayName)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    ContentView()
        .modelContainer(for: ServerProfile.self, inMemory: true)
}
