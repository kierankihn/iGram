import Foundation
import Postbox
import SwiftSignalKit

private final class AyuHiddenMessagesStorage {
    private static let defaultsKey = "igram.ayu.hiddenMessages"
    private let lock = NSLock()
    private var cached: Set<MessageId>
    private let promise: ValuePromise<Set<MessageId>>

    init() {
        let initial = AyuHiddenMessagesStorage.loadFromDefaults()
        self.cached = initial
        self.promise = ValuePromise<Set<MessageId>>(initial, ignoreRepeated: true)
    }

    func isHidden(_ id: MessageId) -> Bool {
        lock.lock()
        let result = cached.contains(id)
        lock.unlock()
        return result
    }

    func hide(_ ids: [MessageId]) {
        guard !ids.isEmpty else {
            return
        }
        lock.lock()
        var changed = false
        for id in ids {
            if cached.insert(id).inserted {
                changed = true
            }
        }
        let updated: Set<MessageId>?
        if changed {
            updated = cached
            AyuHiddenMessagesStorage.saveToDefaults(cached)
        } else {
            updated = nil
        }
        lock.unlock()
        if let updated {
            promise.set(updated)
        }
    }

    func unhideAll(peerId: PeerId) {
        lock.lock()
        let filtered = cached.filter { $0.peerId != peerId }
        let updated: Set<MessageId>?
        if filtered.count != cached.count {
            cached = filtered
            updated = filtered
            AyuHiddenMessagesStorage.saveToDefaults(filtered)
        } else {
            updated = nil
        }
        lock.unlock()
        if let updated {
            promise.set(updated)
        }
    }

    var signal: Signal<Set<MessageId>, NoError> {
        return promise.get()
    }

    private static func loadFromDefaults() -> Set<MessageId> {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode([MessageId].self, from: data) else {
            return Set()
        }
        return Set(decoded)
    }

    private static func saveToDefaults(_ ids: Set<MessageId>) {
        guard let data = try? JSONEncoder().encode(Array(ids)) else {
            return
        }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }
}

public enum AyuHiddenMessages {
    private static let storage = AyuHiddenMessagesStorage()

    public static func isHidden(_ id: MessageId) -> Bool {
        return storage.isHidden(id)
    }

    public static func hide(_ ids: [MessageId]) {
        storage.hide(ids)
    }

    public static func unhideAll(peerId: PeerId) {
        storage.unhideAll(peerId: peerId)
    }

    public static var signal: Signal<Set<MessageId>, NoError> {
        return storage.signal
    }
}
