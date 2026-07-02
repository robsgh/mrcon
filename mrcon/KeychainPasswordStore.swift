//
//  KeychainPasswordStore.swift
//  mrcon
//
//

import Foundation
import Security

struct KeychainPasswordStore {
    private let service = Bundle.main.bundleIdentifier ?? "net.schminfra.mrcon"

    func password(for profileID: UUID) throws -> String? {
        var query = baseQuery(for: profileID)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        if status == errSecItemNotFound {
            return nil
        }

        guard status == errSecSuccess else {
            throw KeychainPasswordStoreError.unhandledStatus(status)
        }

        guard
            let data = result as? Data,
            let password = String(data: data, encoding: .utf8)
        else {
            throw KeychainPasswordStoreError.invalidData
        }

        return password
    }

    func setPassword(_ password: String, for profileID: UUID) throws {
        try deletePassword(for: profileID)

        guard !password.isEmpty else {
            return
        }

        var query = baseQuery(for: profileID)
        query[kSecValueData as String] = Data(password.utf8)
        query[kSecAttrAccessible as String] =
            kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly

        let status = SecItemAdd(query as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw KeychainPasswordStoreError.unhandledStatus(status)
        }
    }

    func deletePassword(for profileID: UUID) throws {
        let status = SecItemDelete(baseQuery(for: profileID) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainPasswordStoreError.unhandledStatus(status)
        }
    }

    private func baseQuery(for profileID: UUID) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: profileID.uuidString,
        ]
    }
}

enum KeychainPasswordStoreError: Error, LocalizedError {
    case invalidData
    case unhandledStatus(OSStatus)

    var errorDescription: String? {
        switch self {
        case .invalidData:
            "The saved password could not be decoded."
        case .unhandledStatus(let status):
            "Keychain returned status \(status)."
        }
    }
}
