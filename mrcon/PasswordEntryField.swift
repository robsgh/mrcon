//
//  PasswordEntryField.swift
//  mrcon
//
//

import SwiftUI

struct PasswordEntryField: View {
    let title: String
    @Binding var text: String
    var onSubmit: (() -> Void)?

    @State private var isPasswordVisible = false
    @FocusState private var isPasswordFieldFocused: Bool

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if isPasswordVisible {
                    TextField(title, text: $text)
                } else {
                    SecureField(title, text: $text)
                }
            }
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .textContentType(.password)
            .focused($isPasswordFieldFocused)
            .onSubmit {
                onSubmit?()
            }

            Button {
                isPasswordVisible.toggle()
                isPasswordFieldFocused = true
            } label: {
                Label(buttonTitle, systemImage: buttonImageName)
                    .labelStyle(.iconOnly)
            }
            .buttonStyle(.borderless)
            .frame(width: 32, height: 32)
            .accessibilityLabel(buttonTitle)
        }
    }

    private var buttonTitle: String {
        isPasswordVisible ? "Hide password" : "Show password"
    }

    private var buttonImageName: String {
        isPasswordVisible ? "eye.slash" : "eye"
    }
}
