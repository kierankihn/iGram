import AppKit
import Foundation
import InAppSettings
import LoomNative
import SwiftSignalKit

private enum AyuFonts {
    private static let lock = NSLock()
    private static var familyMap: [String: String]?
    private static let disposable = MetaDisposable()

    static func install() {
        apply(main: AyuSettingsStore.current.mainFont, mono: AyuSettingsStore.current.monoFont)
        let signal = AyuSettingsStore.signal
            |> map { ($0.mainFont, $0.monoFont) }
            |> distinctUntilChanged(isEqual: { $0.0 == $1.0 && $0.1 == $1.1 })
            |> deliverOnMainQueue
        disposable.set(signal.start(next: { main, mono in
            apply(main: main, mono: mono)
        }))
    }

    private static func apply(main: String, mono: String) {
        let mainFamily = main.trimmingCharacters(in: .whitespacesAndNewlines)
        let monoFamily = mono.trimmingCharacters(in: .whitespacesAndNewlines)
        if mainFamily.isEmpty && monoFamily.isEmpty {
            ThemeFonts.setFontOverride(nil)
            return
        }
        ThemeFonts.setFontOverride { monospaced, size, weight, italic in
            let target = monospaced ? monoFamily : mainFamily
            guard !target.isEmpty else { return nil }
            return resolveFont(named: target, size: size, weight: weight, italic: italic)
        }
    }

    private static func canonicalFamily(for query: String) -> String? {
        if familyMap == nil {
            var map: [String: String] = [:]
            for family in NSFontManager.shared.availableFontFamilies {
                map[family.lowercased()] = family
            }
            familyMap = map
        }
        return familyMap?[query.lowercased()]
    }

    private static func appKitWeight(for weight: NSFont.Weight) -> Int {
        if weight.rawValue <= NSFont.Weight.ultraLight.rawValue { return 2 }
        if weight.rawValue <= NSFont.Weight.thin.rawValue { return 3 }
        if weight.rawValue <= NSFont.Weight.light.rawValue { return 4 }
        if weight.rawValue < NSFont.Weight.medium.rawValue { return 5 }
        if weight.rawValue < NSFont.Weight.semibold.rawValue { return 6 }
        if weight.rawValue < NSFont.Weight.bold.rawValue { return 8 }
        if weight.rawValue < NSFont.Weight.heavy.rawValue { return 9 }
        if weight.rawValue < NSFont.Weight.black.rawValue { return 10 }
        return 11
    }

    private static func resolveFont(named query: String, size: CGFloat, weight: NSFont.Weight, italic: Bool) -> NSFont? {
        lock.lock()
        defer { lock.unlock() }

        let manager = NSFontManager.shared
        let targetWeight = appKitWeight(for: weight)
        var traits: NSFontTraitMask = []
        if italic {
            traits.insert(.italicFontMask)
        }
        if weight.rawValue >= NSFont.Weight.bold.rawValue {
            traits.insert(.boldFontMask)
        }

        if let family = canonicalFamily(for: query) {
            if let font = manager.font(withFamily: family, traits: traits, weight: targetWeight, size: size),
               font.familyName?.caseInsensitiveCompare(family) == .orderedSame {
                return applyMissingTraits(to: font, family: family, weight: weight, italic: italic, manager: manager)
            }
            if let font = manager.font(withFamily: family, traits: [], weight: 5, size: size),
               font.familyName?.caseInsensitiveCompare(family) == .orderedSame {
                return applyMissingTraits(to: font, family: family, weight: weight, italic: italic, manager: manager)
            }
        }

        if let direct = NSFont(name: query, size: size) {
            return applyMissingTraits(to: direct, family: direct.familyName, weight: weight, italic: italic, manager: manager)
        }

        return nil
    }

    private static func applyMissingTraits(
        to base: NSFont,
        family: String?,
        weight: NSFont.Weight,
        italic: Bool,
        manager: NSFontManager
    ) -> NSFont {
        var result = base
        if weight.rawValue >= NSFont.Weight.semibold.rawValue,
           !result.fontDescriptor.symbolicTraits.contains(.bold) {
            let bolded = manager.convert(result, toHaveTrait: .boldFontMask)
            if family == nil || bolded.familyName?.caseInsensitiveCompare(family!) == .orderedSame {
                result = bolded
            }
        }
        if italic, !result.fontDescriptor.symbolicTraits.contains(.italic) {
            let italicized = manager.convert(result, toHaveTrait: .italicFontMask)
            if family == nil || italicized.familyName?.caseInsensitiveCompare(family!) == .orderedSame {
                result = italicized
            } else {
                let descriptor = result.fontDescriptor.withSymbolicTraits(result.fontDescriptor.symbolicTraits.union(.italic))
                if let font = NSFont(descriptor: descriptor, size: result.pointSize),
                   family == nil || font.familyName?.caseInsensitiveCompare(family!) == .orderedSame {
                    result = font
                }
            }
        }
        return result
    }
}

func installAyuFonts() {
    AyuFonts.install()
}
