import Foundation
import Postbox
import TelegramCore
import SwiftSignalKit
import InAppSettings
import TelegramContext

public struct AyuCompiledRegexFilter {
    public let id: Int64
    public let regex: NSRegularExpression
    public let reversed: Bool
    public let peerId: Int64?
    public let exclusionPeerIds: Set<Int64>
}

private final class AyuCompiledRegexCache {
    static let shared = AyuCompiledRegexCache()

    private let lock = NSLock()
    private var lastFilters: [AyuRegexFilter] = []
    private var compiled: [AyuCompiledRegexFilter] = []

    func compiledFilters(for filters: [AyuRegexFilter]) -> [AyuCompiledRegexFilter] {
        guard !filters.isEmpty else {
            return []
        }
        lock.lock()
        if filters == lastFilters {
            let result = compiled
            lock.unlock()
            return result
        }
        var result: [AyuCompiledRegexFilter] = []
        result.reserveCapacity(filters.count)
        for filter in filters {
            guard filter.enabled, !filter.text.isEmpty else {
                continue
            }
            var options: NSRegularExpression.Options = []
            if filter.caseInsensitive {
                options.insert(.caseInsensitive)
            }
            guard let regex = try? NSRegularExpression(pattern: filter.text, options: options) else {
                continue
            }
            result.append(AyuCompiledRegexFilter(
                id: filter.id,
                regex: regex,
                reversed: filter.reversed,
                peerId: filter.peerId,
                exclusionPeerIds: Set(filter.exclusionPeerIds)
            ))
        }
        lastFilters = filters
        compiled = result
        lock.unlock()
        return result
    }
}

public enum AyuBlockedPeersCache {
    private final class AccountEntry {
        let promise = ValuePromise<Set<PeerId>>(Set(), ignoreRepeated: true)
        let disposable = MetaDisposable()
        weak var observedContext: BlockedPeersContext?
    }

    private static let lock = NSLock()
    private static var entries: [AccountRecordId: AccountEntry] = [:]

    public static func blockedPeerIds(for context: any AccountContextProtocol) -> Signal<Set<PeerId>, NoError> {
        let accountId = context.account.id
        lock.lock()
        let entry: AccountEntry
        if let existing = entries[accountId] {
            entry = existing
        } else {
            let created = AccountEntry()
            entries[accountId] = created
            entry = created
        }
        lock.unlock()

        let ensureSubscribed: () -> Void = { [weak context, weak entry] in
            guard let context, let entry else {
                return
            }
            let blockedContext = context.blockedPeersContext
            if entry.observedContext === blockedContext {
                return
            }
            entry.observedContext = blockedContext
            entry.disposable.set((blockedContext.state |> deliverOnMainQueue).start(next: { [weak blockedContext, weak entry] state in
                guard let entry else {
                    return
                }
                if state.canLoadMore && !state.isLoadingMore && state.peers.count < 5000 {
                    blockedContext?.loadMore()
                }
                entry.promise.set(Set(state.peers.map { $0.peerId }))
            }))
        }

        if Queue.mainQueue().isCurrent() {
            ensureSubscribed()
        } else {
            Queue.mainQueue().async(ensureSubscribed)
        }

        return entry.promise.get()
    }
}

private struct AyuFilterSettingsSlice: Equatable {
    let filtersEnabled: Bool
    let filtersEnabledInChats: Bool
    let hideFromBlocked: Bool
    let filterZalgo: Bool
    let disableAds: Bool
    let shadowBanIds: Set<Int64>
    let regexFilters: [AyuRegexFilter]

    init(_ settings: AyuSettings) {
        self.filtersEnabled = settings.filtersEnabled
        self.filtersEnabledInChats = settings.filtersEnabledInChats
        self.hideFromBlocked = settings.hideFromBlocked
        self.filterZalgo = settings.filterZalgo
        self.disableAds = settings.disableAds
        self.shadowBanIds = Set(settings.shadowBanIds)
        self.regexFilters = settings.regexFilters
    }
}

public struct AyuChatFilterState: Equatable {
    public let filtersEnabled: Bool
    public let filtersEnabledInChats: Bool
    public let hideFromBlocked: Bool
    public let filterZalgo: Bool
    public let disableAds: Bool
    public let shadowBanIds: Set<Int64>
    public let regexFilters: [AyuRegexFilter]
    public let hiddenMessages: Set<MessageId>
    public let blockedPeerIds: Set<PeerId>

    public init(
        filtersEnabled: Bool = false,
        filtersEnabledInChats: Bool = false,
        hideFromBlocked: Bool = false,
        filterZalgo: Bool = false,
        disableAds: Bool = false,
        shadowBanIds: Set<Int64> = Set(),
        regexFilters: [AyuRegexFilter] = [],
        hiddenMessages: Set<MessageId> = Set(),
        blockedPeerIds: Set<PeerId> = Set()
    ) {
        self.filtersEnabled = filtersEnabled
        self.filtersEnabledInChats = filtersEnabledInChats
        self.hideFromBlocked = hideFromBlocked
        self.filterZalgo = filterZalgo
        self.disableAds = disableAds
        self.shadowBanIds = shadowBanIds
        self.regexFilters = regexFilters
        self.hiddenMessages = hiddenMessages
        self.blockedPeerIds = blockedPeerIds
    }

    public func mayDropMessages(peerId: PeerId?, peer: Peer?) -> Bool {
        if !hiddenMessages.isEmpty || !shadowBanIds.isEmpty {
            return true
        }
        if hideFromBlocked && !blockedPeerIds.isEmpty {
            return true
        }
        if filtersEnabled {
            let isBroadcastChannel: Bool
            if let channel = peer as? TelegramChannel, case .broadcast = channel.info {
                isBroadcastChannel = true
            } else {
                isBroadcastChannel = false
            }
            if isBroadcastChannel || filtersEnabledInChats {
                if !AyuMessageFilter.applicableFilters(for: regexFilters, chatPeerId: peerId).isEmpty {
                    return true
                }
            }
        }
        return false
    }

    public static func signal(context: any AccountContextProtocol, peerId: PeerId) -> Signal<AyuChatFilterState, NoError> {
        let settingsSlice: Signal<AyuFilterSettingsSlice, NoError> = AyuSettingsStore.signal
            |> map { AyuFilterSettingsSlice($0) }
            |> distinctUntilChanged

        let hiddenForPeer: Signal<Set<MessageId>, NoError> = AyuHiddenMessages.signal
            |> map { ids in
                var filtered = Set<MessageId>()
                for id in ids where id.peerId == peerId {
                    filtered.insert(id)
                }
                return filtered
            }
            |> distinctUntilChanged

        let blockedIds: Signal<Set<PeerId>, NoError> = settingsSlice
            |> map { $0.hideFromBlocked }
            |> distinctUntilChanged
            |> mapToSignal { [weak context] hideFromBlocked -> Signal<Set<PeerId>, NoError> in
                guard hideFromBlocked, let context else {
                    return .single(Set())
                }
                return AyuBlockedPeersCache.blockedPeerIds(for: context)
            }
            |> distinctUntilChanged

        return combineLatest(settingsSlice, hiddenForPeer, blockedIds)
            |> map { settings, hidden, blocked in
                AyuChatFilterState(
                    filtersEnabled: settings.filtersEnabled,
                    filtersEnabledInChats: settings.filtersEnabledInChats,
                    hideFromBlocked: settings.hideFromBlocked,
                    filterZalgo: settings.filterZalgo,
                    disableAds: settings.disableAds,
                    shadowBanIds: settings.shadowBanIds,
                    regexFilters: settings.regexFilters,
                    hiddenMessages: hidden,
                    blockedPeerIds: blocked
                )
            }
            |> distinctUntilChanged
    }
}

public enum AyuMessageFilter {
    public static func applicableFilters(for filters: [AyuRegexFilter], chatPeerId: PeerId?) -> [AyuCompiledRegexFilter] {
        let compiled = AyuCompiledRegexCache.shared.compiledFilters(for: filters)
        guard !compiled.isEmpty else {
            return []
        }
        let chatIdInt64 = chatPeerId?.toInt64()
        return compiled.filter { filter in
            if let targetPeerId = filter.peerId {
                return chatIdInt64 == targetPeerId
            }
            if let chatIdInt64 {
                return !filter.exclusionPeerIds.contains(chatIdInt64)
            }
            return true
        }
    }

    private static func isOwnOutgoingMessage(_ message: Message, accountPeerId: PeerId?) -> Bool {
        if !message.flags.contains(.Incoming) {
            return true
        }
        if let accountPeerId, message.author?.id == accountPeerId {
            return true
        }
        return false
    }

    public static func filterEntries(
        _ entries: [MessageHistoryEntry],
        state: AyuChatFilterState,
        peerId: PeerId?,
        peer: Peer?,
        accountPeerId: PeerId?
    ) -> [MessageHistoryEntry] {
        guard !entries.isEmpty else {
            return entries
        }

        let resolvedPeerId = peerId ?? peer?.id ?? entries.first?.message.id.peerId
        let resolvedPeer = peer ?? resolvedPeerId.flatMap { id in entries.first?.message.peers[id] }

        guard state.mayDropMessages(peerId: resolvedPeerId, peer: resolvedPeer) else {
            return entries
        }

        let isBroadcastChannel: Bool
        if let channel = resolvedPeer as? TelegramChannel, case .broadcast = channel.info {
            isBroadcastChannel = true
        } else {
            isBroadcastChannel = false
        }

        let regexFilters: [AyuCompiledRegexFilter]
        if state.filtersEnabled && (isBroadcastChannel || state.filtersEnabledInChats) {
            regexFilters = applicableFilters(for: state.regexFilters, chatPeerId: resolvedPeerId)
        } else {
            regexFilters = []
        }

        var groupTexts: [Int64: String] = [:]
        if !regexFilters.isEmpty {
            for entry in entries {
                if let groupingKey = entry.message.groupingKey, !entry.message.text.isEmpty {
                    if let existing = groupTexts[groupingKey] {
                        groupTexts[groupingKey] = existing + "\n" + entry.message.text
                    } else {
                        groupTexts[groupingKey] = entry.message.text
                    }
                }
            }
        }

        let hasHidden = !state.hiddenMessages.isEmpty
        let hasShadowBans = !state.shadowBanIds.isEmpty
        let hasBlocked = state.hideFromBlocked && !state.blockedPeerIds.isEmpty
        let hasRegex = !regexFilters.isEmpty

        return entries.filter { entry in
            let message = entry.message

            if hasHidden && state.hiddenMessages.contains(message.id) {
                return false
            }

            if isOwnOutgoingMessage(message, accountPeerId: accountPeerId) {
                return true
            }

            if hasShadowBans, let authorId = message.author?.id, state.shadowBanIds.contains(authorId.toInt64()) {
                return false
            }

            if hasBlocked, let authorId = message.author?.id, state.blockedPeerIds.contains(authorId) {
                return false
            }

            if hasRegex {
                let textToMatch: String
                if let groupingKey = message.groupingKey, let combined = groupTexts[groupingKey] {
                    textToMatch = combined
                } else {
                    textToMatch = message.text
                }
                let range = NSRange(location: 0, length: textToMatch.utf16.count)
                for filter in regexFilters {
                    let matched = filter.regex.firstMatch(in: textToMatch, options: [], range: range) != nil
                    if filter.reversed ? !matched : matched {
                        return false
                    }
                }
            }

            return true
        }
    }

    @inline(__always)
    private static func isZalgoCombiningMark(_ u: UInt16) -> Bool {
        return (u >= 0x0300 && u <= 0x036F)
            || (u >= 0x1AB0 && u <= 0x1AFF)
            || (u >= 0x1DC0 && u <= 0x1DFF)
            || (u >= 0x20D0 && u <= 0x20FF)
            || (u >= 0xFE20 && u <= 0xFE2F)
    }

    public static func filterZalgoText(_ text: String) -> (text: String, offsetMap: [Int])? {
        var scanRun = 0
        var hasZalgo = false
        for u in text.utf16 {
            if isZalgoCombiningMark(u) {
                scanRun += 1
                if scanRun > 2 {
                    hasZalgo = true
                    break
                }
            } else {
                scanRun = 0
            }
        }
        guard hasZalgo else {
            return nil
        }

        let units = Array(text.utf16)
        let count = units.count
        var output: [UInt16] = []
        output.reserveCapacity(count)
        var offsetMap = [Int](repeating: 0, count: count + 1)

        var i = 0
        while i < count {
            if isZalgoCombiningMark(units[i]) {
                var j = i + 1
                while j < count && isZalgoCombiningMark(units[j]) {
                    j += 1
                }
                let runLength = j - i
                if runLength > 2 {
                    let currentOutputCount = output.count
                    for k in i ..< j {
                        offsetMap[k] = currentOutputCount
                    }
                } else {
                    for k in i ..< j {
                        offsetMap[k] = output.count
                        output.append(units[k])
                    }
                }
                i = j
            } else {
                offsetMap[i] = output.count
                output.append(units[i])
                i += 1
            }
        }
        offsetMap[count] = output.count

        return (String(decoding: output, as: UTF16.self), offsetMap)
    }

    public static func stripZalgo(from message: Message) -> Message {
        guard !message.text.isEmpty, let (filteredText, offsetMap) = filterZalgoText(message.text) else {
            return message
        }
        var updated = message.withUpdatedText(filteredText)
        let maxIndex = offsetMap.count - 1
        var attributes = updated.attributes
        var changedAttributes = false
        for i in 0 ..< attributes.count {
            if let textEntities = attributes[i] as? TextEntitiesMessageAttribute {
                var adjusted: [MessageTextEntity] = []
                adjusted.reserveCapacity(textEntities.entities.count)
                for entity in textEntities.entities {
                    let clampedLower = max(0, min(entity.range.lowerBound, maxIndex))
                    let clampedUpper = max(clampedLower, min(entity.range.upperBound, maxIndex))
                    let newLower = offsetMap[clampedLower]
                    let newUpper = offsetMap[clampedUpper]
                    if newLower < newUpper {
                        adjusted.append(MessageTextEntity(range: newLower ..< newUpper, type: entity.type))
                    }
                }
                attributes[i] = TextEntitiesMessageAttribute(entities: adjusted)
                changedAttributes = true
            }
        }
        if changedAttributes {
            updated = updated.withUpdatedAttributes(attributes)
        }
        return updated
    }
}
