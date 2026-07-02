//
//  MinecraftLegacyFormattingTests.swift
//  mrconTests
//
//

import Testing
@testable import mrcon

struct MinecraftLegacyFormattingTests {
    @Test func stripsFormattingCodesFromPlainText() {
        let text = "There are §a5§r players online"

        #expect(MinecraftLegacyFormatting.plainText(from: text) == "There are 5 players online")
    }

    @Test func parsesLegacyColors() {
        let segments = MinecraftLegacyFormatting.segments(from: "§cError: §fNo permission")

        #expect(segments == [
            MinecraftFormattedSegment(
                text: "Error: ",
                style: MinecraftFormattingStyle(color: .legacy(.red))
            ),
            MinecraftFormattedSegment(
                text: "No permission",
                style: MinecraftFormattingStyle(color: .legacy(.white))
            )
        ])
    }

    @Test func styleCodesAreAdditiveUntilReset() {
        let segments = MinecraftLegacyFormatting.segments(from: "§lBold §oItalic§r Normal")

        #expect(segments == [
            MinecraftFormattedSegment(
                text: "Bold ",
                style: MinecraftFormattingStyle(isBold: true)
            ),
            MinecraftFormattedSegment(
                text: "Italic",
                style: MinecraftFormattingStyle(isBold: true, isItalic: true)
            ),
            MinecraftFormattedSegment(
                text: " Normal",
                style: MinecraftFormattingStyle()
            )
        ])
    }

    @Test func colorCodesResetPreviousStyles() {
        let segments = MinecraftLegacyFormatting.segments(from: "§lBold §aGreen")

        #expect(segments == [
            MinecraftFormattedSegment(
                text: "Bold ",
                style: MinecraftFormattingStyle(isBold: true)
            ),
            MinecraftFormattedSegment(
                text: "Green",
                style: MinecraftFormattingStyle(color: .legacy(.green))
            )
        ])
    }

    @Test func doesNotTreatRGBSequencesAsSingleColor() {
        let text = "literal §x§1§2§3§4§5§6 marker"
        let segments = MinecraftLegacyFormatting.segments(from: text)

        #expect(MinecraftLegacyFormatting.plainText(from: text) == "literal §x marker")
        #expect(segments.last == MinecraftFormattedSegment(
            text: " marker",
            style: MinecraftFormattingStyle(color: .legacy(.gold))
        ))
        #expect(MinecraftLegacyFormatting.containsFormatting(in: text) == true)
    }

    @Test func preservesUnknownCodes() {
        let text = "literal §z marker"

        #expect(MinecraftLegacyFormatting.plainText(from: text) == text)
        #expect(MinecraftLegacyFormatting.containsFormatting(in: text) == false)
    }
}
