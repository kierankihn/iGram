import Foundation
import InAppSettings
import InputDataUI
import LoomCore
import LoomTelegram
import SwiftSignalKit
import TelegramContext
import TGUIKit

enum AyuSettingsLoomLibrary {
    static func filterRecord(_ filter: AyuRegexFilter) -> Value {
        var fields: [String: Value] = [
            "id": .string(String(filter.id)),
            "text": .string(filter.text),
            "enabled": .bool(filter.enabled),
            "caseInsensitive": .bool(filter.caseInsensitive),
            "reversed": .bool(filter.reversed),
            "exclusionPeerIds": .list(filter.exclusionPeerIds.map { .int(Int($0)) }),
        ]
        if let peerId = filter.peerId {
            fields["peerId"] = .int(Int(peerId))
        } else {
            fields["peerId"] = .null
        }
        return .record(fields)
    }

    static func record(_ s: AyuSettings) -> Value {
        var fields: [String: Value] = [:]
        fields["ready"] = .bool(true)
        fields["isGhostModeActive"] = .bool(s.isGhostModeActive)

        fields["sendReadMessages"] = .bool(s.sendReadMessages)
        fields["sendReadStories"] = .bool(s.sendReadStories)
        fields["sendOnlinePackets"] = .bool(s.sendOnlinePackets)
        fields["sendUploadProgress"] = .bool(s.sendUploadProgress)
        fields["sendOfflinePacketAfterOnline"] = .bool(s.sendOfflinePacketAfterOnline)
        fields["markReadAfterAction"] = .bool(s.markReadAfterAction)
        fields["useScheduledMessages"] = .bool(s.useScheduledMessages)
        fields["sendWithoutSound"] = .int(Int(s.sendWithoutSound.rawValue))
        fields["suggestGhostModeBeforeViewingStory"] = .bool(s.suggestGhostModeBeforeViewingStory)

        fields["saveDeletedMessages"] = .bool(s.saveDeletedMessages)
        fields["saveMessagesHistory"] = .bool(s.saveMessagesHistory)
        fields["saveForBots"] = .bool(s.saveForBots)
        fields["semiTransparentDeletedMessages"] = .bool(s.semiTransparentDeletedMessages)
        fields["deletedMark"] = .string(s.deletedMark)
        fields["editedMark"] = .string(s.editedMark)

        fields["filtersEnabled"] = .bool(s.filtersEnabled)
        fields["filtersEnabledInChats"] = .bool(s.filtersEnabledInChats)
        fields["hideFromBlocked"] = .bool(s.hideFromBlocked)
        fields["filterZalgo"] = .bool(s.filterZalgo)
        fields["shadowBanIds"] = .list(s.shadowBanIds.map { .int(Int($0)) })
        fields["regexFilters"] = .list(s.regexFilters.map(filterRecord))

        fields["disableAds"] = .bool(s.disableAds)
        fields["disableStories"] = .bool(s.disableStories)
        fields["disableCustomBackgrounds"] = .bool(s.disableCustomBackgrounds)
        fields["showOnlyAddedEmojisAndStickers"] = .bool(s.showOnlyAddedEmojisAndStickers)
        fields["collapseSimilarChannels"] = .bool(s.collapseSimilarChannels)
        fields["hideSimilarChannels"] = .bool(s.hideSimilarChannels)
        fields["disableGreetingSticker"] = .bool(s.disableGreetingSticker)
        fields["unlimitedRecentStickers"] = .bool(s.unlimitedRecentStickers)
        fields["hideAllChatsFolder"] = .bool(s.hideAllChatsFolder)
        fields["channelBottomButton"] = .int(Int(s.channelBottomButton.rawValue))
        fields["quickAdminShortcuts"] = .bool(s.quickAdminShortcuts)
        fields["localPremium"] = .bool(s.localPremium)
        fields["disableNotificationsDelay"] = .bool(s.disableNotificationsDelay)
        fields["disableOpenLinkWarning"] = .bool(s.disableOpenLinkWarning)
        fields["stickerConfirmation"] = .bool(s.stickerConfirmation)
        fields["gifConfirmation"] = .bool(s.gifConfirmation)
        fields["voiceConfirmation"] = .bool(s.voiceConfirmation)
        fields["roundConfirmation"] = .bool(s.roundConfirmation)
        fields["hideNotificationCounters"] = .bool(s.hideNotificationCounters)
        fields["hideNotificationBadge"] = .bool(s.hideNotificationBadge)
        fields["translationProvider"] = .int(Int(s.translationProvider.rawValue))
        fields["improveLinkPreviews"] = .bool(s.improveLinkPreviews)
        fields["increaseWebviewHeight"] = .bool(s.increaseWebviewHeight)
        fields["increaseWebviewWidth"] = .bool(s.increaseWebviewWidth)
        fields["spoofWebviewAsAndroid"] = .bool(s.spoofWebviewAsAndroid)

        fields["showMessageSeconds"] = .bool(s.showMessageSeconds)
        fields["showPeerId"] = .int(Int(s.showPeerId.rawValue))
        fields["hidePremiumStatuses"] = .bool(s.hidePremiumStatuses)
        fields["simpleQuotesAndReplies"] = .bool(s.simpleQuotesAndReplies)
        fields["replaceBottomInfoWithIcons"] = .bool(s.replaceBottomInfoWithIcons)
        fields["removeMessageTail"] = .bool(s.removeMessageTail)
        fields["messageBubbleRadius"] = .int(Int(s.messageBubbleRadius))
        fields["wideMultiplier"] = .double(s.wideMultiplier)
        fields["showChannelReactions"] = .bool(s.showChannelReactions)
        fields["showGroupReactions"] = .bool(s.showGroupReactions)
        fields["showPrivateChatReactions"] = .bool(s.showPrivateChatReactions)
        fields["hideFastShare"] = .bool(s.hideFastShare)
        fields["avatarCorners"] = .int(Int(s.avatarCorners))
        fields["singleCornerRadius"] = .bool(s.singleCornerRadius)
        fields["adaptiveCoverColor"] = .bool(s.adaptiveCoverColor)
        fields["monoFont"] = .string(s.monoFont)
        fields["mainFont"] = .string(s.mainFont)
        fields["appIcon"] = .string(s.appIcon)
        fields["showMessageShot"] = .bool(s.showMessageShot)

        fields["showReactionsPanelInContextMenu"] = .int(Int(s.showReactionsPanelInContextMenu.rawValue))
        fields["showViewsPanelInContextMenu"] = .int(Int(s.showViewsPanelInContextMenu.rawValue))
        fields["showHideMessageInContextMenu"] = .int(Int(s.showHideMessageInContextMenu.rawValue))
        fields["showUserMessagesInContextMenu"] = .int(Int(s.showUserMessagesInContextMenu.rawValue))
        fields["showMessageDetailsInContextMenu"] = .int(Int(s.showMessageDetailsInContextMenu.rawValue))
        fields["showRepeatMessageInContextMenu"] = .int(Int(s.showRepeatMessageInContextMenu.rawValue))
        fields["showAddFilterInContextMenu"] = .int(Int(s.showAddFilterInContextMenu.rawValue))
        fields["showReadInContextMenu"] = .int(Int(s.showReadInContextMenu.rawValue))

        fields["showAttachButtonInMessageField"] = .bool(s.showAttachButtonInMessageField)
        fields["showCommandsButtonInMessageField"] = .bool(s.showCommandsButtonInMessageField)
        fields["showEmojiButtonInMessageField"] = .bool(s.showEmojiButtonInMessageField)
        fields["showMicrophoneButtonInMessageField"] = .bool(s.showMicrophoneButtonInMessageField)
        fields["showAutoDeleteButtonInMessageField"] = .bool(s.showAutoDeleteButtonInMessageField)
        fields["showGiftButtonInMessageField"] = .bool(s.showGiftButtonInMessageField)
        fields["showAttachPopup"] = .bool(s.showAttachPopup)
        fields["showEmojiPopup"] = .bool(s.showEmojiPopup)

        fields["showGhostToggleInChatList"] = .bool(s.showGhostToggleInChatList)
        fields["showStreamerToggleInChatList"] = .bool(s.showStreamerToggleInChatList)
        fields["showGhostToggleInStatusItem"] = .bool(s.showGhostToggleInStatusItem)
        fields["showStreamerToggleInStatusItem"] = .bool(s.showStreamerToggleInStatusItem)
        fields["streamerMode"] = .bool(s.streamerMode)
        return .record(fields)
    }

    private static func toggleField(_ id: String, on s: inout AyuSettings) {
        switch id {
        case "ghostMode": s.setGhostModeActive(!s.isGhostModeActive)

        case "sendReadMessages": s.sendReadMessages.toggle()
        case "sendReadStories": s.sendReadStories.toggle()
        case "sendOnlinePackets": s.sendOnlinePackets.toggle()
        case "sendUploadProgress": s.sendUploadProgress.toggle()
        case "sendOfflinePacketAfterOnline": s.sendOfflinePacketAfterOnline.toggle()
        case "markReadAfterAction": s.markReadAfterAction.toggle()
        case "useScheduledMessages": s.useScheduledMessages.toggle()
        case "suggestGhostModeBeforeViewingStory": s.suggestGhostModeBeforeViewingStory.toggle()

        case "saveDeletedMessages": s.saveDeletedMessages.toggle()
        case "saveMessagesHistory": s.saveMessagesHistory.toggle()
        case "saveForBots": s.saveForBots.toggle()
        case "semiTransparentDeletedMessages": s.semiTransparentDeletedMessages.toggle()

        case "filtersEnabled": s.filtersEnabled.toggle()
        case "filtersEnabledInChats": s.filtersEnabledInChats.toggle()
        case "hideFromBlocked": s.hideFromBlocked.toggle()
        case "filterZalgo": s.filterZalgo.toggle()

        case "disableAds": s.disableAds.toggle()
        case "disableStories": s.disableStories.toggle()
        case "disableCustomBackgrounds": s.disableCustomBackgrounds.toggle()
        case "showOnlyAddedEmojisAndStickers": s.showOnlyAddedEmojisAndStickers.toggle()
        case "collapseSimilarChannels": s.collapseSimilarChannels.toggle()
        case "hideSimilarChannels": s.hideSimilarChannels.toggle()
        case "disableGreetingSticker": s.disableGreetingSticker.toggle()
        case "unlimitedRecentStickers": s.unlimitedRecentStickers.toggle()
        case "hideAllChatsFolder": s.hideAllChatsFolder.toggle()
        case "quickAdminShortcuts": s.quickAdminShortcuts.toggle()
        case "localPremium": s.localPremium.toggle()
        case "disableNotificationsDelay": s.disableNotificationsDelay.toggle()
        case "disableOpenLinkWarning": s.disableOpenLinkWarning.toggle()
        case "stickerConfirmation": s.stickerConfirmation.toggle()
        case "gifConfirmation": s.gifConfirmation.toggle()
        case "voiceConfirmation": s.voiceConfirmation.toggle()
        case "roundConfirmation": s.roundConfirmation.toggle()
        case "hideNotificationCounters": s.hideNotificationCounters.toggle()
        case "hideNotificationBadge": s.hideNotificationBadge.toggle()
        case "improveLinkPreviews": s.improveLinkPreviews.toggle()
        case "increaseWebviewHeight": s.increaseWebviewHeight.toggle()
        case "increaseWebviewWidth": s.increaseWebviewWidth.toggle()
        case "spoofWebviewAsAndroid": s.spoofWebviewAsAndroid.toggle()

        case "showMessageSeconds": s.showMessageSeconds.toggle()
        case "hidePremiumStatuses": s.hidePremiumStatuses.toggle()
        case "simpleQuotesAndReplies": s.simpleQuotesAndReplies.toggle()
        case "replaceBottomInfoWithIcons": s.replaceBottomInfoWithIcons.toggle()
        case "removeMessageTail": s.removeMessageTail.toggle()
        case "showChannelReactions": s.showChannelReactions.toggle()
        case "showGroupReactions": s.showGroupReactions.toggle()
        case "showPrivateChatReactions": s.showPrivateChatReactions.toggle()
        case "hideFastShare": s.hideFastShare.toggle()
        case "singleCornerRadius": s.singleCornerRadius.toggle()
        case "adaptiveCoverColor": s.adaptiveCoverColor.toggle()
        case "showMessageShot": s.showMessageShot.toggle()

        case "showAttachButtonInMessageField": s.showAttachButtonInMessageField.toggle()
        case "showCommandsButtonInMessageField": s.showCommandsButtonInMessageField.toggle()
        case "showEmojiButtonInMessageField": s.showEmojiButtonInMessageField.toggle()
        case "showMicrophoneButtonInMessageField": s.showMicrophoneButtonInMessageField.toggle()
        case "showAutoDeleteButtonInMessageField": s.showAutoDeleteButtonInMessageField.toggle()
        case "showGiftButtonInMessageField": s.showGiftButtonInMessageField.toggle()
        case "showAttachPopup": s.showAttachPopup.toggle()
        case "showEmojiPopup": s.showEmojiPopup.toggle()

        case "showGhostToggleInChatList": s.showGhostToggleInChatList.toggle()
        case "showStreamerToggleInChatList": s.showStreamerToggleInChatList.toggle()
        case "showGhostToggleInStatusItem": s.showGhostToggleInStatusItem.toggle()
        case "showStreamerToggleInStatusItem": s.showStreamerToggleInStatusItem.toggle()
        case "streamerMode": s.streamerMode.toggle()

        default: break
        }
    }

    private static func setField(_ id: String, value: Value, on s: inout AyuSettings) {
        switch id {
        case "ghostMode":
            s.setGhostModeActive(value.isTruthy)
        case "sendWithoutSound":
            if let raw = value.asInt, let option = AyuSendWithoutSoundOption(rawValue: Int32(raw)) {
                s.sendWithoutSound = option
            }
        case "deletedMark":
            if let text = value.asString { s.deletedMark = text }
        case "editedMark":
            if let text = value.asString { s.editedMark = text }
        case "channelBottomButton":
            if let raw = value.asInt, let option = AyuChannelBottomButton(rawValue: Int32(raw)) {
                s.channelBottomButton = option
            }
        case "translationProvider":
            if let raw = value.asInt, let option = AyuTranslationProvider(rawValue: Int32(raw)) {
                s.translationProvider = option
            }
        case "showPeerId":
            if let raw = value.asInt, let option = AyuPeerIdDisplay(rawValue: Int32(raw)) {
                s.showPeerId = option
            }
        case "messageBubbleRadius":
            if let raw = value.asInt {
                s.messageBubbleRadius = Int32(min(max(raw, 0), 16))
            }
        case "wideMultiplier":
            if let raw = value.asFiniteDouble {
                s.wideMultiplier = min(max(raw, 1.0), 2.0)
            }
        case "avatarCorners":
            if let raw = value.asInt {
                s.avatarCorners = Int32(min(max(raw, 0), 23))
            }
        case "monoFont":
            if let text = value.asString { s.monoFont = text }
        case "mainFont":
            if let text = value.asString { s.mainFont = text }
        case "appIcon":
            if let text = value.asString { s.appIcon = text }
        case "showReactionsPanelInContextMenu":
            if let raw = value.asInt, let option = AyuContextMenuVisibility(rawValue: Int32(raw)) {
                s.showReactionsPanelInContextMenu = option
            }
        case "showViewsPanelInContextMenu":
            if let raw = value.asInt, let option = AyuContextMenuVisibility(rawValue: Int32(raw)) {
                s.showViewsPanelInContextMenu = option
            }
        case "showHideMessageInContextMenu":
            if let raw = value.asInt, let option = AyuContextMenuVisibility(rawValue: Int32(raw)) {
                s.showHideMessageInContextMenu = option
            }
        case "showUserMessagesInContextMenu":
            if let raw = value.asInt, let option = AyuContextMenuVisibility(rawValue: Int32(raw)) {
                s.showUserMessagesInContextMenu = option
            }
        case "showMessageDetailsInContextMenu":
            if let raw = value.asInt, let option = AyuContextMenuVisibility(rawValue: Int32(raw)) {
                s.showMessageDetailsInContextMenu = option
            }
        case "showRepeatMessageInContextMenu":
            if let raw = value.asInt, let option = AyuContextMenuVisibility(rawValue: Int32(raw)) {
                s.showRepeatMessageInContextMenu = option
            }
        case "showAddFilterInContextMenu":
            if let raw = value.asInt, let option = AyuContextMenuVisibility(rawValue: Int32(raw)) {
                s.showAddFilterInContextMenu = option
            }
        case "showReadInContextMenu":
            if let raw = value.asInt, let option = AyuContextMenuVisibility(rawValue: Int32(raw)) {
                s.showReadInContextMenu = option
            }
        default:
            break
        }
    }

    private static func parseFilterId(_ value: Value) -> Int64? {
        if let raw = value.asInt {
            return Int64(raw)
        }
        return Int64(value.text)
    }

    private static func subpageScreenId(_ id: String) -> String? {
        switch id {
        case "ghost", "settings.ayu.ghost": return "settings.ayu.ghost"
        case "history", "settings.ayu.history": return "settings.ayu.history"
        case "filters", "settings.ayu.filters": return "settings.ayu.filters"
        case "chats", "settings.ayu.chats": return "settings.ayu.chats"
        case "appearance", "settings.ayu.appearance": return "settings.ayu.appearance"
        case "context", "settings.ayu.context": return "settings.ayu.context"
        case "field", "settings.ayu.field": return "settings.ayu.field"
        case "other", "settings.ayu.other": return "settings.ayu.other"
        default: return nil
        }
    }

    static func make(context: any AccountContextProtocol) -> LoomLibraries {
        let libraries: LoomLibraries = LoomLibraries([LoomTelegramLibraries.ayuSettings])

        libraries.implementSource("ayuSettings.state") { _, _, update in
            let disposable = (AyuSettingsStore.signal |> deliverOnMainQueue).start(next: { settings in
                update(record(settings))
            })
            return { disposable.dispose() }
        }

        libraries.implementAction("ayuSettings.toggle") { args, _ in
            guard let id = args.first?.text, !id.isEmpty else { return }
            AyuSettingsStore.update { settings in
                toggleField(id, on: &settings)
            }
        }

        libraries.implementAction("ayuSettings.set") { args, _ in
            guard args.count >= 2 else { return }
            let id = args[0].text
            let value = args[1]
            AyuSettingsStore.update { settings in
                setField(id, value: value, on: &settings)
            }
        }

        libraries.implementAction("ayuSettings.open") { [weak context] args, _ in
            guard let context, let id = args.first?.text, let screenId = subpageScreenId(id) else { return }
            if let controller = LoomScreens.controller(screenId, context: context) {
                context.bindings.rootNavigation().push(controller)
            }
        }

        libraries.implementAction("ayuSettings.addFilter") { args, _ in
            guard let text = args.first?.asString, !text.isEmpty else { return }
            AyuSettingsStore.update { settings in
                var newId = Int64.random(in: 1...Int64.max)
                while settings.regexFilters.contains(where: { $0.id == newId }) {
                    newId = Int64.random(in: 1...Int64.max)
                }
                settings.regexFilters.append(AyuRegexFilter(
                    id: newId,
                    text: text,
                    enabled: true,
                    caseInsensitive: false,
                    reversed: false,
                    peerId: nil,
                    exclusionPeerIds: []
                ))
            }
        }

        libraries.implementAction("ayuSettings.updateFilter") { args, _ in
            guard args.count >= 3, let filterId = parseFilterId(args[0]) else { return }
            let field = args[1].text
            let value = args[2]
            AyuSettingsStore.update { settings in
                guard let index = settings.regexFilters.firstIndex(where: { $0.id == filterId }) else { return }
                switch field {
                case "enabled":
                    settings.regexFilters[index].enabled = value.isTruthy
                case "caseInsensitive":
                    settings.regexFilters[index].caseInsensitive = value.isTruthy
                case "reversed":
                    settings.regexFilters[index].reversed = value.isTruthy
                case "text":
                    if let text = value.asString {
                        settings.regexFilters[index].text = text
                    }
                default:
                    break
                }
            }
        }

        libraries.implementAction("ayuSettings.removeFilter") { args, _ in
            guard let first = args.first, let filterId = parseFilterId(first) else { return }
            AyuSettingsStore.update { settings in
                settings.regexFilters.removeAll(where: { $0.id == filterId })
            }
        }

        libraries.implementAction("ayuSettings.clearShadowBans") { _, _ in
            AyuSettingsStore.update { settings in
                settings.shadowBanIds.removeAll()
            }
        }

        return libraries
    }
}
