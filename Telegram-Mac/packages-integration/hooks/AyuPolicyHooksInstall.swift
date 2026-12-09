import Foundation
import InAppSettings
import SwiftSignalKit
import TelegramCore

private final class AyuPolicyBinding {
    static let shared = AyuPolicyBinding()
    private let disposable = MetaDisposable()

    func start() {
        disposable.set(AyuSettingsStore.signal.start(next: { settings in
            AyuGhostPolicy.values = AyuGhostPolicy.Values(
                sendReadMessages: settings.sendReadMessages,
                sendReadStories: settings.sendReadStories,
                sendOnlinePackets: settings.sendOnlinePackets,
                sendUploadProgress: settings.sendUploadProgress,
                sendOfflinePacketAfterOnline: settings.sendOfflinePacketAfterOnline
            )
            AyuMessageHistoryPolicy.values = AyuMessageHistoryPolicy.Values(
                saveDeletedMessages: settings.saveDeletedMessages,
                saveMessagesHistory: settings.saveMessagesHistory,
                saveForBots: settings.saveForBots
            )
        }))
    }
}

func installAyuPolicyHooks() {
    AyuPolicyBinding.shared.start()
}
