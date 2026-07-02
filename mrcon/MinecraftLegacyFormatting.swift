//
//  MinecraftLegacyFormatting.swift
//  mrcon
//
//

import SwiftUI

enum MinecraftLegacyFormatting {
    static let separator: Character = "§"

    static func segments(from text: String) -> [MinecraftFormattedSegment] {
        var segments: [MinecraftFormattedSegment] = []
        var style = MinecraftFormattingStyle()
        var buffer = ""
        var index = text.startIndex

        func flushBuffer() {
            guard !buffer.isEmpty else {
                return
            }

            segments.append(
                MinecraftFormattedSegment(text: buffer, style: style)
            )
            buffer.removeAll(keepingCapacity: true)
        }

        while index < text.endIndex {
            let character = text[index]
            guard character == separator else {
                buffer.append(character)
                index = text.index(after: index)
                continue
            }

            let codeIndex = text.index(after: index)
            guard codeIndex < text.endIndex else {
                buffer.append(character)
                index = codeIndex
                continue
            }

            let code = String(text[codeIndex]).lowercased()
            if let color = MinecraftLegacyColor(code: code) {
                flushBuffer()
                style = MinecraftFormattingStyle(color: .legacy(color))
                index = text.index(after: codeIndex)
                continue
            }

            switch code {
            case "k":
                flushBuffer()
                style.isObfuscated = true
                index = text.index(after: codeIndex)
            case "l":
                flushBuffer()
                style.isBold = true
                index = text.index(after: codeIndex)
            case "m":
                flushBuffer()
                style.isStrikethrough = true
                index = text.index(after: codeIndex)
            case "n":
                flushBuffer()
                style.isUnderlined = true
                index = text.index(after: codeIndex)
            case "o":
                flushBuffer()
                style.isItalic = true
                index = text.index(after: codeIndex)
            case "r":
                flushBuffer()
                style = MinecraftFormattingStyle()
                index = text.index(after: codeIndex)
            default:
                buffer.append(character)
                buffer.append(text[codeIndex])
                index = text.index(after: codeIndex)
            }
        }

        flushBuffer()
        return segments
    }

    static func plainText(from text: String) -> String {
        segments(from: text)
            .map(\.text)
            .joined()
    }

    static func attributedString(from text: String) -> AttributedString {
        var output = AttributedString()

        for segment in segments(from: text) {
            var attributedSegment = AttributedString(segment.text)
            attributedSegment.foregroundColor =
                segment.style.color?.swiftUIColor
            attributedSegment.font = segment.style.font

            if segment.style.isUnderlined {
                attributedSegment.underlineStyle = .single
            }

            if segment.style.isStrikethrough {
                attributedSegment.strikethroughStyle = .single
            }

            output.append(attributedSegment)
        }

        return output
    }

    static func containsFormatting(in text: String) -> Bool {
        var index = text.startIndex

        while index < text.endIndex {
            guard text[index] == separator else {
                index = text.index(after: index)
                continue
            }

            let codeIndex = text.index(after: index)
            guard codeIndex < text.endIndex else {
                return false
            }

            let code = String(text[codeIndex]).lowercased()
            if MinecraftLegacyColor(code: code) != nil
                || "klmnor".contains(code)
            {
                return true
            }

            index = text.index(after: codeIndex)
        }

        return false
    }
}

struct MinecraftFormattedSegment: Equatable {
    var text: String
    var style: MinecraftFormattingStyle
}

struct MinecraftFormattingStyle: Equatable {
    var color: MinecraftTextColor?
    var isBold = false
    var isItalic = false
    var isUnderlined = false
    var isStrikethrough = false
    var isObfuscated = false

    var font: Font {
        var font = Font.system(.body, design: .monospaced)

        if isBold {
            font = font.weight(.bold)
        }

        if isItalic {
            font = font.italic()
        }

        return font
    }
}

enum MinecraftTextColor: Equatable {
    case legacy(MinecraftLegacyColor)

    var swiftUIColor: Color {
        switch self {
        case .legacy(let color):
            color.swiftUIColor
        }
    }
}

enum MinecraftLegacyColor: String, Equatable {
    case black
    case darkBlue
    case darkGreen
    case darkAqua
    case darkRed
    case darkPurple
    case gold
    case gray
    case darkGray
    case blue
    case green
    case aqua
    case red
    case lightPurple
    case yellow
    case white

    init?(code: String) {
        switch code {
        case "0":
            self = .black
        case "1":
            self = .darkBlue
        case "2":
            self = .darkGreen
        case "3":
            self = .darkAqua
        case "4":
            self = .darkRed
        case "5":
            self = .darkPurple
        case "6":
            self = .gold
        case "7":
            self = .gray
        case "8":
            self = .darkGray
        case "9":
            self = .blue
        case "a":
            self = .green
        case "b":
            self = .aqua
        case "c":
            self = .red
        case "d":
            self = .lightPurple
        case "e":
            self = .yellow
        case "f":
            self = .white
        default:
            return nil
        }
    }

    var swiftUIColor: Color {
        let components: (red: Int, green: Int, blue: Int) =
            switch self {
            case .black:
                (0, 0, 0)
            case .darkBlue:
                (0, 0, 170)
            case .darkGreen:
                (0, 170, 0)
            case .darkAqua:
                (0, 170, 170)
            case .darkRed:
                (170, 0, 0)
            case .darkPurple:
                (170, 0, 170)
            case .gold:
                (255, 170, 0)
            case .gray:
                (170, 170, 170)
            case .darkGray:
                (85, 85, 85)
            case .blue:
                (85, 85, 255)
            case .green:
                (85, 255, 85)
            case .aqua:
                (85, 255, 255)
            case .red:
                (255, 85, 85)
            case .lightPurple:
                (255, 85, 255)
            case .yellow:
                (255, 255, 85)
            case .white:
                (255, 255, 255)
            }

        return Color(
            red: Double(components.red) / 255.0,
            green: Double(components.green) / 255.0,
            blue: Double(components.blue) / 255.0
        )
    }
}
