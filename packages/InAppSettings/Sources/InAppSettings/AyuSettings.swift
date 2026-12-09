import Foundation
import SwiftSignalKit

public enum AyuPeerIdDisplay: Int32, Codable, Equatable {
    case hidden = 0
    case telegramApi = 1
    case botApi = 2
}

public enum AyuChannelBottomButton: Int32, Codable, Equatable {
    case hidden = 0
    case muteUnmute = 1
    case discussWithFallback = 2
}

public enum AyuContextMenuVisibility: Int32, Codable, Equatable {
    case hidden = 0
    case visible = 1
    case visibleWithModifier = 2
}

public enum AyuTranslationProvider: Int32, Codable, Equatable {
    case telegram = 0
    case google = 1
    case yandex = 2
    case native = 3
}

public enum AyuSendWithoutSoundOption: Int32, Codable, Equatable {
    case never = 0
    case inGhostMode = 1
    case always = 2
}

public struct AyuRegexFilter: Codable, Equatable {
    public var id: Int64
    public var text: String
    public var enabled: Bool
    public var caseInsensitive: Bool
    public var reversed: Bool
    public var peerId: Int64?
    public var exclusionPeerIds: [Int64]

    public init(
        id: Int64 = Int64.random(in: 1...Int64.max),
        text: String,
        enabled: Bool = true,
        caseInsensitive: Bool = false,
        reversed: Bool = false,
        peerId: Int64? = nil,
        exclusionPeerIds: [Int64] = []
    ) {
        self.id = id
        self.text = text
        self.enabled = enabled
        self.caseInsensitive = caseInsensitive
        self.reversed = reversed
        self.peerId = peerId
        self.exclusionPeerIds = exclusionPeerIds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = (try? container.decodeIfPresent(Int64.self, forKey: .id)) ?? Int64.random(in: 1...Int64.max)
        self.text = (try? container.decodeIfPresent(String.self, forKey: .text)) ?? ""
        self.enabled = (try? container.decodeIfPresent(Bool.self, forKey: .enabled)) ?? true
        self.caseInsensitive = (try? container.decodeIfPresent(Bool.self, forKey: .caseInsensitive)) ?? false
        self.reversed = (try? container.decodeIfPresent(Bool.self, forKey: .reversed)) ?? false
        self.peerId = (try? container.decodeIfPresent(Int64.self, forKey: .peerId)) ?? nil
        self.exclusionPeerIds = (try? container.decodeIfPresent([Int64].self, forKey: .exclusionPeerIds)) ?? []
    }
}

public struct AyuSettings: Codable, Equatable {
    public var sendReadMessages: Bool = true
    public var sendReadStories: Bool = true
    public var sendOnlinePackets: Bool = true
    public var sendUploadProgress: Bool = true
    public var sendOfflinePacketAfterOnline: Bool = false
    public var markReadAfterAction: Bool = true
    public var useScheduledMessages: Bool = false
    public var sendWithoutSound: AyuSendWithoutSoundOption = .never
    public var suggestGhostModeBeforeViewingStory: Bool = true

    public var saveDeletedMessages: Bool = true
    public var saveMessagesHistory: Bool = true
    public var saveForBots: Bool = false
    public var semiTransparentDeletedMessages: Bool = false
    public var deletedMark: String = "🧹"
    public var editedMark: String = ""

    public var filtersEnabled: Bool = false
    public var filtersEnabledInChats: Bool = false
    public var hideFromBlocked: Bool = false
    public var filterZalgo: Bool = false
    public var shadowBanIds: [Int64] = []
    public var regexFilters: [AyuRegexFilter] = []

    public var disableAds: Bool = true
    public var disableStories: Bool = false
    public var disableCustomBackgrounds: Bool = false
    public var showOnlyAddedEmojisAndStickers: Bool = false
    public var collapseSimilarChannels: Bool = true
    public var hideSimilarChannels: Bool = false
    public var disableGreetingSticker: Bool = false
    public var unlimitedRecentStickers: Bool = false
    public var hideAllChatsFolder: Bool = false
    public var channelBottomButton: AyuChannelBottomButton = .discussWithFallback
    public var quickAdminShortcuts: Bool = true
    public var localPremium: Bool = false
    public var disableNotificationsDelay: Bool = false
    public var disableOpenLinkWarning: Bool = false
    public var stickerConfirmation: Bool = false
    public var gifConfirmation: Bool = false
    public var voiceConfirmation: Bool = false
    public var roundConfirmation: Bool = false
    public var hideNotificationCounters: Bool = false
    public var hideNotificationBadge: Bool = false
    public var translationProvider: AyuTranslationProvider = .telegram
    public var improveLinkPreviews: Bool = false
    public var increaseWebviewHeight: Bool = false
    public var increaseWebviewWidth: Bool = false
    public var spoofWebviewAsAndroid: Bool = false

    public var showMessageSeconds: Bool = false
    public var showPeerId: AyuPeerIdDisplay = .botApi
    public var hidePremiumStatuses: Bool = false
    public var simpleQuotesAndReplies: Bool = false
    public var replaceBottomInfoWithIcons: Bool = true
    public var removeMessageTail: Bool = false
    public var messageBubbleRadius: Int32 = 16
    public var wideMultiplier: Double = 1.0
    public var showChannelReactions: Bool = true
    public var showGroupReactions: Bool = true
    public var showPrivateChatReactions: Bool = true
    public var hideFastShare: Bool = false
    public var avatarCorners: Int32 = 23
    public var singleCornerRadius: Bool = false
    public var adaptiveCoverColor: Bool = true
    public var monoFont: String = ""
    public var mainFont: String = ""
    public var appIcon: String = ""
    public var showMessageShot: Bool = true

    public var showReactionsPanelInContextMenu: AyuContextMenuVisibility = .visible
    public var showViewsPanelInContextMenu: AyuContextMenuVisibility = .visible
    public var showHideMessageInContextMenu: AyuContextMenuVisibility = .hidden
    public var showUserMessagesInContextMenu: AyuContextMenuVisibility = .visibleWithModifier
    public var showMessageDetailsInContextMenu: AyuContextMenuVisibility = .visibleWithModifier
    public var showRepeatMessageInContextMenu: AyuContextMenuVisibility = .hidden
    public var showAddFilterInContextMenu: AyuContextMenuVisibility = .visible
    public var showReadInContextMenu: AyuContextMenuVisibility = .visible

    public var showAttachButtonInMessageField: Bool = true
    public var showCommandsButtonInMessageField: Bool = true
    public var showEmojiButtonInMessageField: Bool = true
    public var showMicrophoneButtonInMessageField: Bool = true
    public var showAutoDeleteButtonInMessageField: Bool = true
    public var showGiftButtonInMessageField: Bool = true
    public var showAttachPopup: Bool = true
    public var showEmojiPopup: Bool = true

    public var showGhostToggleInChatList: Bool = true
    public var showStreamerToggleInChatList: Bool = false
    public var showGhostToggleInStatusItem: Bool = true
    public var showStreamerToggleInStatusItem: Bool = false
    public var streamerMode: Bool = false

    public init() {}

    public var isGhostModeActive: Bool {
        !sendReadMessages && !sendReadStories && !sendOnlinePackets && !sendUploadProgress && sendOfflinePacketAfterOnline
    }

    public mutating func setGhostModeActive(_ active: Bool) {
        sendReadMessages = !active
        sendReadStories = !active
        sendOnlinePackets = !active
        sendUploadProgress = !active
        sendOfflinePacketAfterOnline = active
    }

    public init(from decoder: Decoder) throws {
        let defaults = AyuSettings()
        let c = try decoder.container(keyedBy: CodingKeys.self)

        self.sendReadMessages = (try? c.decodeIfPresent(Bool.self, forKey: .sendReadMessages)) ?? defaults.sendReadMessages
        self.sendReadStories = (try? c.decodeIfPresent(Bool.self, forKey: .sendReadStories)) ?? defaults.sendReadStories
        self.sendOnlinePackets = (try? c.decodeIfPresent(Bool.self, forKey: .sendOnlinePackets)) ?? defaults.sendOnlinePackets
        self.sendUploadProgress = (try? c.decodeIfPresent(Bool.self, forKey: .sendUploadProgress)) ?? defaults.sendUploadProgress
        self.sendOfflinePacketAfterOnline = (try? c.decodeIfPresent(Bool.self, forKey: .sendOfflinePacketAfterOnline)) ?? defaults.sendOfflinePacketAfterOnline
        self.markReadAfterAction = (try? c.decodeIfPresent(Bool.self, forKey: .markReadAfterAction)) ?? defaults.markReadAfterAction
        self.useScheduledMessages = (try? c.decodeIfPresent(Bool.self, forKey: .useScheduledMessages)) ?? defaults.useScheduledMessages
        self.sendWithoutSound = (try? c.decodeIfPresent(AyuSendWithoutSoundOption.self, forKey: .sendWithoutSound)) ?? defaults.sendWithoutSound
        self.suggestGhostModeBeforeViewingStory = (try? c.decodeIfPresent(Bool.self, forKey: .suggestGhostModeBeforeViewingStory)) ?? defaults.suggestGhostModeBeforeViewingStory

        self.saveDeletedMessages = (try? c.decodeIfPresent(Bool.self, forKey: .saveDeletedMessages)) ?? defaults.saveDeletedMessages
        self.saveMessagesHistory = (try? c.decodeIfPresent(Bool.self, forKey: .saveMessagesHistory)) ?? defaults.saveMessagesHistory
        self.saveForBots = (try? c.decodeIfPresent(Bool.self, forKey: .saveForBots)) ?? defaults.saveForBots
        self.semiTransparentDeletedMessages = (try? c.decodeIfPresent(Bool.self, forKey: .semiTransparentDeletedMessages)) ?? defaults.semiTransparentDeletedMessages
        self.deletedMark = (try? c.decodeIfPresent(String.self, forKey: .deletedMark)) ?? defaults.deletedMark
        self.editedMark = (try? c.decodeIfPresent(String.self, forKey: .editedMark)) ?? defaults.editedMark

        self.filtersEnabled = (try? c.decodeIfPresent(Bool.self, forKey: .filtersEnabled)) ?? defaults.filtersEnabled
        self.filtersEnabledInChats = (try? c.decodeIfPresent(Bool.self, forKey: .filtersEnabledInChats)) ?? defaults.filtersEnabledInChats
        self.hideFromBlocked = (try? c.decodeIfPresent(Bool.self, forKey: .hideFromBlocked)) ?? defaults.hideFromBlocked
        self.filterZalgo = (try? c.decodeIfPresent(Bool.self, forKey: .filterZalgo)) ?? defaults.filterZalgo
        self.shadowBanIds = (try? c.decodeIfPresent([Int64].self, forKey: .shadowBanIds)) ?? defaults.shadowBanIds
        self.regexFilters = (try? c.decodeIfPresent([AyuRegexFilter].self, forKey: .regexFilters)) ?? defaults.regexFilters

        self.disableAds = (try? c.decodeIfPresent(Bool.self, forKey: .disableAds)) ?? defaults.disableAds
        self.disableStories = (try? c.decodeIfPresent(Bool.self, forKey: .disableStories)) ?? defaults.disableStories
        self.disableCustomBackgrounds = (try? c.decodeIfPresent(Bool.self, forKey: .disableCustomBackgrounds)) ?? defaults.disableCustomBackgrounds
        self.showOnlyAddedEmojisAndStickers = (try? c.decodeIfPresent(Bool.self, forKey: .showOnlyAddedEmojisAndStickers)) ?? defaults.showOnlyAddedEmojisAndStickers
        self.collapseSimilarChannels = (try? c.decodeIfPresent(Bool.self, forKey: .collapseSimilarChannels)) ?? defaults.collapseSimilarChannels
        self.hideSimilarChannels = (try? c.decodeIfPresent(Bool.self, forKey: .hideSimilarChannels)) ?? defaults.hideSimilarChannels
        self.disableGreetingSticker = (try? c.decodeIfPresent(Bool.self, forKey: .disableGreetingSticker)) ?? defaults.disableGreetingSticker
        self.unlimitedRecentStickers = (try? c.decodeIfPresent(Bool.self, forKey: .unlimitedRecentStickers)) ?? defaults.unlimitedRecentStickers
        self.hideAllChatsFolder = (try? c.decodeIfPresent(Bool.self, forKey: .hideAllChatsFolder)) ?? defaults.hideAllChatsFolder
        self.channelBottomButton = (try? c.decodeIfPresent(AyuChannelBottomButton.self, forKey: .channelBottomButton)) ?? defaults.channelBottomButton
        self.quickAdminShortcuts = (try? c.decodeIfPresent(Bool.self, forKey: .quickAdminShortcuts)) ?? defaults.quickAdminShortcuts
        self.localPremium = (try? c.decodeIfPresent(Bool.self, forKey: .localPremium)) ?? defaults.localPremium
        self.disableNotificationsDelay = (try? c.decodeIfPresent(Bool.self, forKey: .disableNotificationsDelay)) ?? defaults.disableNotificationsDelay
        self.disableOpenLinkWarning = (try? c.decodeIfPresent(Bool.self, forKey: .disableOpenLinkWarning)) ?? defaults.disableOpenLinkWarning
        self.stickerConfirmation = (try? c.decodeIfPresent(Bool.self, forKey: .stickerConfirmation)) ?? defaults.stickerConfirmation
        self.gifConfirmation = (try? c.decodeIfPresent(Bool.self, forKey: .gifConfirmation)) ?? defaults.gifConfirmation
        self.voiceConfirmation = (try? c.decodeIfPresent(Bool.self, forKey: .voiceConfirmation)) ?? defaults.voiceConfirmation
        self.roundConfirmation = (try? c.decodeIfPresent(Bool.self, forKey: .roundConfirmation)) ?? defaults.roundConfirmation
        self.hideNotificationCounters = (try? c.decodeIfPresent(Bool.self, forKey: .hideNotificationCounters)) ?? defaults.hideNotificationCounters
        self.hideNotificationBadge = (try? c.decodeIfPresent(Bool.self, forKey: .hideNotificationBadge)) ?? defaults.hideNotificationBadge
        self.translationProvider = (try? c.decodeIfPresent(AyuTranslationProvider.self, forKey: .translationProvider)) ?? defaults.translationProvider
        self.improveLinkPreviews = (try? c.decodeIfPresent(Bool.self, forKey: .improveLinkPreviews)) ?? defaults.improveLinkPreviews
        self.increaseWebviewHeight = (try? c.decodeIfPresent(Bool.self, forKey: .increaseWebviewHeight)) ?? defaults.increaseWebviewHeight
        self.increaseWebviewWidth = (try? c.decodeIfPresent(Bool.self, forKey: .increaseWebviewWidth)) ?? defaults.increaseWebviewWidth
        self.spoofWebviewAsAndroid = (try? c.decodeIfPresent(Bool.self, forKey: .spoofWebviewAsAndroid)) ?? defaults.spoofWebviewAsAndroid

        self.showMessageSeconds = (try? c.decodeIfPresent(Bool.self, forKey: .showMessageSeconds)) ?? defaults.showMessageSeconds
        self.showPeerId = (try? c.decodeIfPresent(AyuPeerIdDisplay.self, forKey: .showPeerId)) ?? defaults.showPeerId
        self.hidePremiumStatuses = (try? c.decodeIfPresent(Bool.self, forKey: .hidePremiumStatuses)) ?? defaults.hidePremiumStatuses
        self.simpleQuotesAndReplies = (try? c.decodeIfPresent(Bool.self, forKey: .simpleQuotesAndReplies)) ?? defaults.simpleQuotesAndReplies
        self.replaceBottomInfoWithIcons = (try? c.decodeIfPresent(Bool.self, forKey: .replaceBottomInfoWithIcons)) ?? defaults.replaceBottomInfoWithIcons
        self.removeMessageTail = (try? c.decodeIfPresent(Bool.self, forKey: .removeMessageTail)) ?? defaults.removeMessageTail
        self.messageBubbleRadius = (try? c.decodeIfPresent(Int32.self, forKey: .messageBubbleRadius)) ?? defaults.messageBubbleRadius
        self.wideMultiplier = (try? c.decodeIfPresent(Double.self, forKey: .wideMultiplier)) ?? defaults.wideMultiplier
        self.showChannelReactions = (try? c.decodeIfPresent(Bool.self, forKey: .showChannelReactions)) ?? defaults.showChannelReactions
        self.showGroupReactions = (try? c.decodeIfPresent(Bool.self, forKey: .showGroupReactions)) ?? defaults.showGroupReactions
        self.showPrivateChatReactions = (try? c.decodeIfPresent(Bool.self, forKey: .showPrivateChatReactions)) ?? defaults.showPrivateChatReactions
        self.hideFastShare = (try? c.decodeIfPresent(Bool.self, forKey: .hideFastShare)) ?? defaults.hideFastShare
        self.avatarCorners = (try? c.decodeIfPresent(Int32.self, forKey: .avatarCorners)) ?? defaults.avatarCorners
        self.singleCornerRadius = (try? c.decodeIfPresent(Bool.self, forKey: .singleCornerRadius)) ?? defaults.singleCornerRadius
        self.adaptiveCoverColor = (try? c.decodeIfPresent(Bool.self, forKey: .adaptiveCoverColor)) ?? defaults.adaptiveCoverColor
        self.monoFont = (try? c.decodeIfPresent(String.self, forKey: .monoFont)) ?? defaults.monoFont
        self.mainFont = (try? c.decodeIfPresent(String.self, forKey: .mainFont)) ?? defaults.mainFont
        self.appIcon = (try? c.decodeIfPresent(String.self, forKey: .appIcon)) ?? defaults.appIcon
        self.showMessageShot = (try? c.decodeIfPresent(Bool.self, forKey: .showMessageShot)) ?? defaults.showMessageShot

        self.showReactionsPanelInContextMenu = (try? c.decodeIfPresent(AyuContextMenuVisibility.self, forKey: .showReactionsPanelInContextMenu)) ?? defaults.showReactionsPanelInContextMenu
        self.showViewsPanelInContextMenu = (try? c.decodeIfPresent(AyuContextMenuVisibility.self, forKey: .showViewsPanelInContextMenu)) ?? defaults.showViewsPanelInContextMenu
        self.showHideMessageInContextMenu = (try? c.decodeIfPresent(AyuContextMenuVisibility.self, forKey: .showHideMessageInContextMenu)) ?? defaults.showHideMessageInContextMenu
        self.showUserMessagesInContextMenu = (try? c.decodeIfPresent(AyuContextMenuVisibility.self, forKey: .showUserMessagesInContextMenu)) ?? defaults.showUserMessagesInContextMenu
        self.showMessageDetailsInContextMenu = (try? c.decodeIfPresent(AyuContextMenuVisibility.self, forKey: .showMessageDetailsInContextMenu)) ?? defaults.showMessageDetailsInContextMenu
        self.showRepeatMessageInContextMenu = (try? c.decodeIfPresent(AyuContextMenuVisibility.self, forKey: .showRepeatMessageInContextMenu)) ?? defaults.showRepeatMessageInContextMenu
        self.showAddFilterInContextMenu = (try? c.decodeIfPresent(AyuContextMenuVisibility.self, forKey: .showAddFilterInContextMenu)) ?? defaults.showAddFilterInContextMenu
        self.showReadInContextMenu = (try? c.decodeIfPresent(AyuContextMenuVisibility.self, forKey: .showReadInContextMenu)) ?? defaults.showReadInContextMenu

        self.showAttachButtonInMessageField = (try? c.decodeIfPresent(Bool.self, forKey: .showAttachButtonInMessageField)) ?? defaults.showAttachButtonInMessageField
        self.showCommandsButtonInMessageField = (try? c.decodeIfPresent(Bool.self, forKey: .showCommandsButtonInMessageField)) ?? defaults.showCommandsButtonInMessageField
        self.showEmojiButtonInMessageField = (try? c.decodeIfPresent(Bool.self, forKey: .showEmojiButtonInMessageField)) ?? defaults.showEmojiButtonInMessageField
        self.showMicrophoneButtonInMessageField = (try? c.decodeIfPresent(Bool.self, forKey: .showMicrophoneButtonInMessageField)) ?? defaults.showMicrophoneButtonInMessageField
        self.showAutoDeleteButtonInMessageField = (try? c.decodeIfPresent(Bool.self, forKey: .showAutoDeleteButtonInMessageField)) ?? defaults.showAutoDeleteButtonInMessageField
        self.showGiftButtonInMessageField = (try? c.decodeIfPresent(Bool.self, forKey: .showGiftButtonInMessageField)) ?? defaults.showGiftButtonInMessageField
        self.showAttachPopup = (try? c.decodeIfPresent(Bool.self, forKey: .showAttachPopup)) ?? defaults.showAttachPopup
        self.showEmojiPopup = (try? c.decodeIfPresent(Bool.self, forKey: .showEmojiPopup)) ?? defaults.showEmojiPopup

        self.showGhostToggleInChatList = (try? c.decodeIfPresent(Bool.self, forKey: .showGhostToggleInChatList)) ?? defaults.showGhostToggleInChatList
        self.showStreamerToggleInChatList = (try? c.decodeIfPresent(Bool.self, forKey: .showStreamerToggleInChatList)) ?? defaults.showStreamerToggleInChatList
        self.showGhostToggleInStatusItem = (try? c.decodeIfPresent(Bool.self, forKey: .showGhostToggleInStatusItem)) ?? defaults.showGhostToggleInStatusItem
        self.showStreamerToggleInStatusItem = (try? c.decodeIfPresent(Bool.self, forKey: .showStreamerToggleInStatusItem)) ?? defaults.showStreamerToggleInStatusItem
        self.streamerMode = (try? c.decodeIfPresent(Bool.self, forKey: .streamerMode)) ?? defaults.streamerMode
    }
}

private final class AyuSettingsStorage {
    private static let defaultsKey = "igram.ayu.settings"
    private let lock = NSLock()
    private var cached: AyuSettings
    private let promise: ValuePromise<AyuSettings>

    init() {
        let initial = AyuSettingsStorage.loadFromDefaults()
        self.cached = initial
        self.promise = ValuePromise<AyuSettings>(initial, ignoreRepeated: true)
    }

    var current: AyuSettings {
        lock.lock()
        let value = cached
        lock.unlock()
        return value
    }

    var signal: Signal<AyuSettings, NoError> {
        return promise.get()
    }

    func update(_ f: (inout AyuSettings) -> Void) {
        lock.lock()
        var updated = cached
        f(&updated)
        let changed = updated != cached
        if changed {
            cached = updated
            AyuSettingsStorage.saveToDefaults(updated)
        }
        lock.unlock()
        if changed {
            promise.set(updated)
        }
    }

    private static func loadFromDefaults() -> AyuSettings {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(AyuSettings.self, from: data) else {
            return AyuSettings()
        }
        return decoded
    }

    private static func saveToDefaults(_ settings: AyuSettings) {
        guard let data = try? JSONEncoder().encode(settings) else {
            return
        }
        UserDefaults.standard.set(data, forKey: defaultsKey)
    }
}

public enum AyuSettingsStore {
    private static let storage = AyuSettingsStorage()

    public static var current: AyuSettings {
        return storage.current
    }

    public static func update(_ f: (inout AyuSettings) -> Void) {
        storage.update(f)
    }

    public static var signal: Signal<AyuSettings, NoError> {
        return storage.signal
    }
}
