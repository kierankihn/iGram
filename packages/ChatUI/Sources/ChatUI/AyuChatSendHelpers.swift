import AlertsUI
import ChatHistoryModel
import ChatModeTypes
import Foundation
import InAppSettings
import Postbox
import SwiftSignalKit
import TelegramContext
import TelegramCore
import TelegramMediaUtils
import TGUIKit

enum AyuSendConfirmationKind {
    case sticker
    case gif
    case voice
    case round
}

func ayuMarkReadAfterAction(context: any AccountContextProtocol, peerId: PeerId, threadId: Int64?) {
    let settings = AyuSettingsStore.current
    guard !settings.sendReadMessages, settings.markReadAfterAction else {
        return
    }
    _ = context.engine.messages.ayuForceReadHistory(peerId: peerId, threadId: threadId).start()
}

func ayuEffectiveSilent(_ silent: Bool) -> Bool {
    if silent {
        return true
    }
    let settings = AyuSettingsStore.current
    switch settings.sendWithoutSound {
    case .never:
        return false
    case .inGhostMode:
        return settings.isGhostModeActive
    case .always:
        return true
    }
}

func ayuAutoSchedule(
    context: any AccountContextProtocol,
    peerId: PeerId,
    mode: ChatMode,
    customChatContents: ChatCustomContentsProtocol?,
    sendPaidMessageStars: StarsAmount?
) -> ChatInteraction.Schedule? {
    let settings = AyuSettingsStore.current
    guard !settings.sendOnlinePackets, settings.useScheduledMessages else {
        return nil
    }
    guard customChatContents == nil, sendPaidMessageStars == nil else {
        return nil
    }
    guard peerId.namespace != Namespaces.Peer.SecretChat else {
        return nil
    }
    switch mode {
    case .history, .thread:
        return ChatInteraction.Schedule(date: Date(timeIntervalSince1970: TimeInterval(context.timestamp) + 12), repeatPeriod: nil)
    default:
        return nil
    }
}

func ayuSendConfirmationKind(for file: TelegramMediaFile) -> AyuSendConfirmationKind? {
    if file.isInstantVideo {
        return .round
    }
    if file.isVoice {
        return .voice
    }
    if file.isSticker || file.isAnimatedSticker || file.isVideoSticker {
        return .sticker
    }
    if file.isAnimated {
        return .gif
    }
    return nil
}

func ayuSendConfirmationKind(for medias: [Media]) -> AyuSendConfirmationKind? {
    for media in medias {
        if let file = media as? TelegramMediaFile, let kind = ayuSendConfirmationKind(for: file) {
            return kind
        }
    }
    return nil
}

func ayuSendConfirmationKind(for containers: [MediaSenderContainer]) -> AyuSendConfirmationKind? {
    for container in containers {
        if container is VoiceSenderContainer {
            return .voice
        }
        if container is VideoMessageSenderContainer {
            return .round
        }
    }
    return nil
}

func ayuSendConfirmationKind(for result: ChatContextResult) -> AyuSendConfirmationKind? {
    switch result {
    case let .internalReference(reference):
        if let file = reference.file, let kind = ayuSendConfirmationKind(for: file) {
            return kind
        }
    case .externalReference:
        break
    }
    switch result.type {
    case "sticker":
        return .sticker
    case "gif":
        return .gif
    case "voice":
        return .voice
    default:
        return nil
    }
}

func ayuNeedsSendConfirmation(for kind: AyuSendConfirmationKind?) -> Bool {
    guard let kind else {
        return false
    }
    let settings = AyuSettingsStore.current
    switch kind {
    case .sticker:
        return settings.stickerConfirmation
    case .gif:
        return settings.gifConfirmation
    case .voice:
        return settings.voiceConfirmation
    case .round:
        return settings.roundConfirmation
    }
}

func ayuConfirmSendIfNeeded(
    window: Window,
    kind: AyuSendConfirmationKind?,
    confirm: @escaping () -> Void,
    cancel: @escaping () -> Void = {}
) {
    guard let kind, ayuNeedsSendConfirmation(for: kind) else {
        confirm()
        return
    }
    let info: String
    switch kind {
    case .sticker:
        info = L.ayu.confirmSticker
    case .gif:
        info = L.ayu.confirmGif
    case .voice:
        info = L.ayu.confirmVoice
    case .round:
        info = L.ayu.confirmRound
    }
    verifyAlert_button(
        for: window,
        header: L.ayu.confirmTitle,
        information: info,
        ok: L.modal.send,
        cancel: L.modal.cancel,
        successHandler: { _ in
            confirm()
        },
        cancelHandler: cancel
    )
}
