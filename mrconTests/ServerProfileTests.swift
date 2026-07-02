//
//  ServerProfileTests.swift
//  mrconTests
//
//

import Testing
@testable import mrcon

struct ServerProfileTests {
    @Test func minecraftUsesDefaultRCONPort() {
        let profile = ServerProfile(name: "Minecraft", host: "example.com", gameKind: .minecraftJava)

        #expect(profile.port == 25_575)
    }

    @Test func sourceUsesDefaultRCONPort() {
        let profile = ServerProfile(name: "Source", host: "example.com", gameKind: .source)

        #expect(profile.port == 27_015)
    }

    @Test func customPortOverridesGameDefault() {
        let profile = ServerProfile(name: "Custom", host: "example.com", gameKind: .minecraftJava, customPort: 12_345)

        #expect(profile.port == 12_345)
    }

    @Test func factorioDoesNotUseImplicitDefaultRCONPort() {
        let profile = ServerProfile(name: "Factorio", host: "example.com", gameKind: .factorio)

        #expect(profile.port == nil)
    }

    @Test func factorioUsesCustomRCONPort() {
        let profile = ServerProfile(name: "Factorio", host: "example.com", gameKind: .factorio, customPort: 34_197)

        #expect(profile.port == 34_197)
    }
}
