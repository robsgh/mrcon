//
//  ConsoleView.swift
//  mrcon
//
//

import SwiftUI
import UIKit

struct ConsoleView: View {
    let profile: ServerProfile
    let session: RCONSession

    private let passwordStore = KeychainPasswordStore()

    @State private var commandText = ""
    @State private var passwordText = ""
    @State private var hasSavedPassword = false
    @State private var isReplacingPassword = false
    @State private var passwordError: String?
    @State private var connectTask: Task<Void, Never>?
    @FocusState private var isCommandFieldFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            ConsoleHeaderView(
                profile: profile,
                state: session.state,
                hasSavedPassword: hasSavedPassword,
                isReplacingPassword: isReplacingPassword,
                passwordText: $passwordText,
                passwordError: passwordError,
                onConnect: connect,
                onReplacePassword: {
                    isReplacingPassword = true
                    passwordText = ""
                    passwordError = nil
                },
                onCancelReplacePassword: {
                    isReplacingPassword = false
                    passwordText = ""
                    passwordError = nil
                }
            )

            Divider()

            TranscriptView(
                entries: session.transcript,
                gameKind: profile.gameKind
            )

            Divider()

            CommandInputView(
                commandText: $commandText,
                placeholder: profile.gameKind.commandPlaceholder,
                isEnabled: session.state.isConnected
                    && !session.isSendingCommand,
                isFocused: $isCommandFieldFocused,
                onSend: sendCommand
            )
        }
        .navigationTitle(profile.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    session.clearTranscript()
                } label: {
                    Label("Clear Transcript", systemImage: "trash")
                }
                .disabled(session.transcript.isEmpty)

                if session.state.isConnected {
                    Button(role: .destructive) {
                        session.disconnect()
                    } label: {
                        Label("Disconnect", systemImage: "xmark.circle")
                    }
                    .tint(.red)
                }
            }
        }
        .onAppear(perform: refreshPasswordState)
        .onChange(of: profile.id) {
            connectTask?.cancel()
            refreshPasswordState()
            commandText = ""
            passwordText = ""
            isReplacingPassword = false
            passwordError = nil
        }
        .onDisappear {
            connectTask?.cancel()
        }
    }

    private func connect() {
        do {
            let password: String

            if hasSavedPassword, !isReplacingPassword,
                let savedPassword = try passwordStore.password(for: profile.id)
            {
                password = savedPassword
            } else {
                let enteredPassword = passwordText.trimmingCharacters(
                    in: .whitespacesAndNewlines
                )
                guard !enteredPassword.isEmpty else {
                    passwordError = "Enter the RCON password."
                    return
                }

                try passwordStore.setPassword(enteredPassword, for: profile.id)
                password = enteredPassword
                passwordText = ""
                isReplacingPassword = false
                hasSavedPassword = true
            }

            passwordError = nil
            connectTask?.cancel()
            connectTask = Task {
                defer {
                    connectTask = nil
                }

                await session.connect(profile: profile, password: password)
                guard !Task.isCancelled else {
                    return
                }

                if session.state.isConnected {
                    isCommandFieldFocused = true
                }
            }
        } catch {
            passwordError = displayMessage(for: error)
        }
    }

    private func sendCommand() {
        let command = commandText.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        guard !command.isEmpty else {
            return
        }

        commandText = ""
        Task {
            await session.sendCommand(command)
        }
    }

    private func refreshPasswordState() {
        do {
            hasSavedPassword =
                try passwordStore.password(for: profile.id) != nil
            passwordError = nil
        } catch {
            hasSavedPassword = false
            passwordError = displayMessage(for: error)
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

private struct ConsoleHeaderView: View {
    let profile: ServerProfile
    let state: RCONConnectionState
    let hasSavedPassword: Bool
    let isReplacingPassword: Bool
    @Binding var passwordText: String
    let passwordError: String?
    let onConnect: () -> Void
    let onReplacePassword: () -> Void
    let onCancelReplacePassword: () -> Void

    var body: some View {
        Group {
            if isCollapsed {
                collapsedContent
                    .transition(.move(edge: .top).combined(with: .opacity))
            } else {
                expandedContent
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(isCollapsed ? 10 : 16)
        .animation(.snappy(duration: 0.2), value: isCollapsed)
    }

    private var isCollapsed: Bool {
        state.isConnected
    }

    private var collapsedContent: some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                serverAddressLabel

                serverKindLabel
            }
            .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            .clipped()

            CompactStatusLabel(state: state)
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(2)
        }
        .frame(minHeight: 36)
        .accessibilityElement(children: .contain)
    }

    private var serverAddressLabel: some View {
        Text(verbatim: profile.hostAndPortDisplay)
            .font(.subheadline.weight(.semibold))
            .lineLimit(1)
            .truncationMode(.middle)
            .allowsTightening(true)
    }

    private var serverKindLabel: some View {
        Text(profile.gameKind.displayName)
            .font(.caption)
            .foregroundStyle(.secondary)
            .lineLimit(1)
            .truncationMode(.tail)
            .allowsTightening(true)
    }

    private var expandedContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            expandedConnectionSummary

            expandedConnectionControls
        }
    }

    private var expandedConnectionSummary: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: profile.hostAndPortDisplay)
                    .font(.headline)

                Text(profile.gameKind.displayName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 12)

            StatusBadge(state: state)
        }
    }

    private var expandedConnectionControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(
                "RCON sends credentials and commands as plaintext. Use a trusted network, VPN, or tunnel.",
                systemImage: "lock.slash"
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
            .accessibilityElement(children: .combine)

            if shouldShowPasswordField {
                PasswordEntryField(
                    title: "RCON password",
                    text: $passwordText,
                    onSubmit: onConnect
                )
                .textFieldStyle(.roundedBorder)
            } else if hasSavedPassword {
                HStack(spacing: 8) {
                    Label("Password saved", systemImage: "key.fill")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Button("Replace", action: onReplacePassword)
                        .buttonStyle(.borderless)
                }
            }

            if let passwordError {
                Text(passwordError)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .accessibilityLabel("Error: \(passwordError)")
            }

            HStack {
                Button(action: onConnect) {
                    Label(
                        state.canConnect ? "Connect" : state.label,
                        systemImage: "bolt.horizontal"
                    )
                }
                .buttonStyle(.borderedProminent)
                .disabled(!state.canConnect)

                if isReplacingPassword {
                    Button("Cancel", action: onCancelReplacePassword)
                        .buttonStyle(.bordered)
                }
            }
        }
    }

    private var shouldShowPasswordField: Bool {
        !hasSavedPassword || isReplacingPassword
    }

}

private struct CompactStatusLabel: View {
    let state: RCONConnectionState

    var body: some View {
        Label(state.label, systemImage: "checkmark.circle.fill")
            .font(.caption.weight(.semibold))
            .labelStyle(.titleAndIcon)
            .foregroundStyle(.green)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityElement(children: .combine)
    }
}

private struct StatusBadge: View {
    let state: RCONConnectionState

    var body: some View {
        Label(state.label, systemImage: imageName)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(backgroundStyle, in: Capsule())
            .foregroundStyle(foregroundStyle)
            .accessibilityElement(children: .combine)
    }

    private var imageName: String {
        switch state {
        case .connected:
            "checkmark.circle.fill"
        case .connecting, .authenticating:
            "clock"
        case .failed:
            "exclamationmark.triangle.fill"
        case .disconnected:
            "circle"
        }
    }

    private var backgroundStyle: Color {
        switch state {
        case .connected:
            .green.opacity(0.16)
        case .connecting, .authenticating:
            .orange.opacity(0.16)
        case .failed:
            .red.opacity(0.16)
        case .disconnected:
            .secondary.opacity(0.12)
        }
    }

    private var foregroundStyle: Color {
        switch state {
        case .connected:
            .green
        case .connecting, .authenticating:
            .orange
        case .failed:
            .red
        case .disconnected:
            .secondary
        }
    }
}

private struct TranscriptView: View {
    let entries: [ConsoleEntry]
    let gameKind: GameServerKind

    private static let bottomID = "transcript-bottom"

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    if entries.isEmpty {
                        ContentUnavailableView {
                            Label(
                                "No Transcript",
                                systemImage: "text.alignleft"
                            )
                        } description: {
                            Text(
                                "Connect and send a command to see RCON output."
                            )
                        }
                        .frame(maxWidth: .infinity, minHeight: 240)
                    }

                    ForEach(entries) { entry in
                        TranscriptRow(entry: entry, gameKind: gameKind)
                            .id(entry.id)
                    }

                    Color.clear
                        .frame(height: 1)
                        .id(Self.bottomID)
                }
                .padding()
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .onChange(of: entries.last?.id) {
                guard entries.last != nil else {
                    return
                }

                scrollToBottom(with: proxy, animated: true)
            }
            .onAppear {
                scrollToBottom(with: proxy, animated: false)
            }
        }
    }

    private func scrollToBottom(with proxy: ScrollViewProxy, animated: Bool) {
        let scroll = {
            proxy.scrollTo(Self.bottomID, anchor: .bottom)
        }

        if animated {
            withAnimation(.snappy(duration: 0.2), scroll)
        } else {
            scroll()
        }

        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 120_000_000)
            withAnimation(.snappy(duration: 0.2), scroll)
        }
    }
}

private struct TranscriptRow: View {
    let entry: ConsoleEntry
    let gameKind: GameServerKind

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(entry.date, format: .dateTime.hour().minute().second())
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(metadataColor)

                Text(prefix)
                    .font(.caption.weight(.semibold).monospaced())
                    .foregroundStyle(prefixColor)
            }

            outputText
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .background(rowBackground, in: RoundedRectangle(cornerRadius: 8))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var outputText: some View {
        if usesMinecraftFormatting {
            Text(MinecraftLegacyFormatting.attributedString(from: entry.text))
                .accessibilityLabel(
                    MinecraftLegacyFormatting.plainText(from: entry.text)
                )
        } else {
            Text(verbatim: entry.text)
                .font(.system(.body, design: .monospaced))
        }
    }

    private var usesMinecraftFormatting: Bool {
        entry.kind == .response
            && gameKind == .minecraftJava
            && MinecraftLegacyFormatting.containsFormatting(in: entry.text)
    }

    private var metadataColor: Color {
        usesMinecraftFormatting ? .white.opacity(0.64) : .secondary
    }

    private var rowBackground: Color {
        usesMinecraftFormatting
            ? Color(red: 0.08, green: 0.09, blue: 0.10)
            : Color(uiColor: .secondarySystemGroupedBackground)
    }

    private var prefix: String {
        switch entry.kind {
        case .event:
            "system"
        case .command:
            "command"
        case .response:
            "response"
        case .error:
            "error"
        }
    }

    private var prefixColor: Color {
        if usesMinecraftFormatting {
            return .white.opacity(0.82)
        }

        return switch entry.kind {
        case .event:
            .secondary
        case .command:
            .blue
        case .response:
            .green
        case .error:
            .red
        }
    }
}

private struct CommandInputView: View {
    @Binding var commandText: String
    let placeholder: String
    let isEnabled: Bool
    var isFocused: FocusState<Bool>.Binding
    let onSend: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            TextField(
                "Command",
                text: $commandText,
                prompt: Text(verbatim: "Command, e.g. \(placeholder)")
            )
            .keyboardType(.asciiCapable)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .textContentType(.none)
            .submitLabel(.send)
            .textFieldStyle(.roundedBorder)
            .focused(isFocused)
            .disabled(!isEnabled)
            .onSubmit(of: .text, submitCommand)

            Button(action: submitCommand) {
                Label("Send", systemImage: "paperplane.fill")
            }
            .buttonStyle(.borderedProminent)
            .disabled(
                !isEnabled
                    || commandText.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    ).isEmpty
            )
        }
        .padding()
        .background(Color(uiColor: .systemBackground))
    }

    private func submitCommand() {
        guard isEnabled,
            !commandText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        else {
            return
        }

        onSend()
    }
}

#Preview {
    let profile = ServerProfile(
        name: "Local Minecraft",
        host: "127.0.0.1",
        gameKind: .minecraftJava
    )
    ConsoleView(profile: profile, session: RCONSession())
}
