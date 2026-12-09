import Foundation
import SwiftSignalKit

public struct AyuMessageShotSettings: Codable, Equatable {
    public var showBackground: Bool = true
    public var showDate: Bool = false
    public var showReactions: Bool = false
    public var showHeaderDecorations: Bool = true
    public var showColorfulReplies: Bool = true
    public var revealSpoilers: Bool = true

    public init(
        showBackground: Bool = true,
        showDate: Bool = false,
        showReactions: Bool = false,
        showHeaderDecorations: Bool = true,
        showColorfulReplies: Bool = true,
        revealSpoilers: Bool = true
    ) {
        self.showBackground = showBackground
        self.showDate = showDate
        self.showReactions = showReactions
        self.showHeaderDecorations = showHeaderDecorations
        self.showColorfulReplies = showColorfulReplies
        self.revealSpoilers = revealSpoilers
    }

    public init(from decoder: Decoder) throws {
        let defaults = AyuMessageShotSettings()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.showBackground = (try? c.decodeIfPresent(Bool.self, forKey: .showBackground)) ?? defaults.showBackground
        self.showDate = (try? c.decodeIfPresent(Bool.self, forKey: .showDate)) ?? defaults.showDate
        self.showReactions = (try? c.decodeIfPresent(Bool.self, forKey: .showReactions)) ?? defaults.showReactions
        self.showHeaderDecorations = (try? c.decodeIfPresent(Bool.self, forKey: .showHeaderDecorations)) ?? defaults.showHeaderDecorations
        self.showColorfulReplies = (try? c.decodeIfPresent(Bool.self, forKey: .showColorfulReplies)) ?? defaults.showColorfulReplies
        self.revealSpoilers = (try? c.decodeIfPresent(Bool.self, forKey: .revealSpoilers)) ?? defaults.revealSpoilers
    }
}

private final class AyuMessageShotSettingsStorage {
    private static let defaultsKey = "igram.ayu.messageshot.settings"
    private let lock = NSLock()
    private var cached: AyuMessageShotSettings
    private let promise: ValuePromise<AyuMessageShotSettings>

    init() {
        let initial = AyuMessageShotSettingsStorage.loadFromDefaults()
        self.cached = initial
        self.promise = ValuePromise<AyuMessageShotSettings>(initial, ignoreRepeated: true)
    }

    var current: AyuMessageShotSettings {
        lock.lock()
        let value = cached
        lock.unlock()
        return value
    }

    var signal: Signal<AyuMessageShotSettings, NoError> {
        return promise.get()
    }

    func update(_ f: (inout AyuMessageShotSettings) -> Void) {
        lock.lock()
        var updated = cached
        f(&updated)
        let changed = updated != cached
        if changed {
            cached = updated
            AyuMessageShotSettingsStorage.saveToDefaults(updated)
        }
        lock.unlock()
        if changed {
            promise.set(updated)
        }
    }

    private static func loadFromDefaults() -> AyuMessageShotSettings {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(AyuMessageShotSettings.self, from: data) else {
            return AyuMessageShotSettings()
        }
        return decoded
    }

    private static func saveToDefaults(_ settings: AyuMessageShotSettings) {
        guard let data = try? JSONEncoder().encode(settings) else {
            return
        }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }
}

public enum AyuMessageShotSettingsStore {
    private static let storage = AyuMessageShotSettingsStorage()

    public static var current: AyuMessageShotSettings {
        return storage.current
    }

    public static func update(_ f: (inout AyuMessageShotSettings) -> Void) {
        storage.update(f)
    }

    public static var signal: Signal<AyuMessageShotSettings, NoError> {
        return storage.signal
    }
}
