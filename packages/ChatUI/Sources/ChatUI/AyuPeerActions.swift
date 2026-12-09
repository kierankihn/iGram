import Cocoa
import AlertsUI
import ChatModeTypes
import FoundationUtils
import InAppSettings
import LocalAnimations
import Localization
import Postbox
import SwiftSignalKit
import TelegramContext
import TelegramCore
import TelegramTheme
import TelegramUtils
import TGUIKit

public func ayuIsShadowBanned(_ peerId: PeerId) -> Bool {
    return AyuSettingsStore.current.shadowBanIds.contains(peerId.toInt64())
}

public func ayuToggleShadowBan(peerId: PeerId, window: Window?) {
    let rawId = peerId.toInt64()
    var nowBanned = false
    AyuSettingsStore.update { settings in
        if let index = settings.shadowBanIds.firstIndex(of: rawId) {
            settings.shadowBanIds.remove(at: index)
            nowBanned = false
        } else {
            settings.shadowBanIds.append(rawId)
            nowBanned = true
        }
    }
    if let window {
        showModalText(for: window, text: nowBanned ? L.ayu.peerShadowBanAdded : L.ayu.peerShadowBanRemoved)
    }
}

public func ayuShadowBanMenuItem(peerId: PeerId, window: Window?) -> ContextMenuItem {
    let isBanned = ayuIsShadowBanned(peerId)
    return ContextMenuItem(
        isBanned ? L.ayu.peerRemoveShadowBan : L.ayu.peerShadowBan,
        handler: {
            ayuToggleShadowBan(peerId: peerId, window: window)
        },
        itemImage: isBanned ? MenuAnimation.menu_unblock.value : MenuAnimation.menu_ban.value
    )
}

public func ayuResolveFirstMessageId(
    context: any AccountContextProtocol,
    peerId: PeerId,
    threadId: Int64?
) -> Signal<MessageId?, NoError> {
    return context.engine.messages.searchMessageIdByTimestamp(
        peerId: peerId,
        threadId: threadId,
        timestamp: 1
    )
    |> take(1)
    |> map { messageId -> MessageId? in
        if let messageId {
            if messageId.peerId == peerId {
                return messageId
            }
            if peerId.namespace != Namespaces.Peer.SecretChat {
                return MessageId(peerId: peerId, namespace: Namespaces.Message.Cloud, id: threadId.map { Int32(clamping: $0) } ?? 1)
            }
            return messageId
        }
        if peerId.namespace == Namespaces.Peer.SecretChat {
            return nil
        }
        return MessageId(peerId: peerId, namespace: Namespaces.Message.Cloud, id: threadId.map { Int32(clamping: $0) } ?? 1)
    }
}

public func ayuJumpToBeginning(
    context: any AccountContextProtocol,
    peerId: PeerId,
    threadId: Int64? = nil,
    chatInteraction: ChatInteraction? = nil,
    openAtMessage: ((MessageId?) -> Void)? = nil
) {
    if let chatInteraction {
        if chatInteraction.hiddenChatsFloor != nil {
            chatInteraction.jumpToDate(Date(timeIntervalSince1970: 1))
            return
        }
        let signal = ayuResolveFirstMessageId(context: context, peerId: peerId, threadId: threadId) |> deliverOnMainQueue
        _ = showModalProgress(signal: signal, for: context.window).start(next: { [weak chatInteraction] messageId in
            guard let chatInteraction, let messageId else {
                return
            }
            chatInteraction.focusMessageId(
                nil,
                .init(messageId: messageId, string: nil),
                .top(id: 0, innerId: nil, animated: true, focus: .init(focus: false), inset: 40)
            )
        })
        return
    }
    let signal = ayuResolveFirstMessageId(context: context, peerId: peerId, threadId: threadId) |> deliverOnMainQueue
    _ = showModalProgress(signal: signal, for: context.window).start(next: { messageId in
        if let openAtMessage {
            openAtMessage(messageId)
        } else {
            ChatUIHooks.shared.navigateToChatWithFocus(
                context.bindings.rootNavigation(),
                context,
                .peer(peerId),
                ChatFocusTarget(messageId: messageId),
                nil
            )
        }
    })
}

private func ayuCollectOwnMessageIds(
    context: any AccountContextProtocol,
    peerId: PeerId,
    threadId: Int64?,
    state: SearchMessagesState?,
    accumulated: [MessageId]
) -> Signal<[MessageId], NoError> {
    let location: SearchMessagesLocation = .peer(
        peerId: peerId,
        fromId: context.peerId,
        tags: nil,
        reactions: nil,
        threadId: threadId,
        minDate: nil,
        maxDate: nil
    )
    return context.engine.messages.searchMessages(
        location: location,
        query: "",
        state: state,
        limit: 100
    )
    |> take(1)
    |> mapToSignal { result, nextState -> Signal<[MessageId], NoError> in
        var seen = Set(accumulated)
        var ids = accumulated
        for message in result.messages {
            if message.id.namespace == Namespaces.Message.Cloud,
               (message.author == nil || message.author?.id == context.peerId),
               seen.insert(message.id).inserted {
                ids.append(message.id)
            }
        }
        if result.completed || state == nextState {
            return .single(ids)
        }
        return ayuCollectOwnMessageIds(
            context: context,
            peerId: peerId,
            threadId: threadId,
            state: nextState,
            accumulated: ids
        )
    }
}

private func ayuDeleteMessageIdsInBatches(
    context: any AccountContextProtocol,
    messageIds: [MessageId],
    batchSize: Int = 100
) -> Signal<Int, NoError> {
    guard !messageIds.isEmpty else {
        return .single(0)
    }
    var chain: Signal<Int, NoError> = .complete()
    var index = 0
    while index < messageIds.count {
        let end = min(index + batchSize, messageIds.count)
        let batch = Array(messageIds[index ..< end])
        let deleteBatch: Signal<Int, NoError> = context.engine.messages.deleteMessagesInteractively(
            messageIds: batch,
            type: .forEveryone
        )
        |> mapToSignal { _ -> Signal<Int, NoError> in
            return .complete()
        }
        chain = chain |> then(deleteBatch)
        index = end
    }
    return chain |> then(.single(messageIds.count))
}

public func ayuDeleteMyMessages(
    context: any AccountContextProtocol,
    peer: Peer,
    threadId: Int64? = nil
) {
    verifyAlert(
        for: context.window,
        header: L.ayu.peerDeleteMyMessagesConfirmTitle,
        information: L.ayu.peerDeleteMyMessagesConfirmText(peer.displayTitle),
        ok: L.ayu.peerDeleteMyMessagesConfirmOk,
        isDestructive: true,
        successHandler: { _ in
            let signal = ayuCollectOwnMessageIds(
                context: context,
                peerId: peer.id,
                threadId: threadId,
                state: nil,
                accumulated: []
            )
            |> mapToSignal { messageIds -> Signal<Int, NoError> in
                return ayuDeleteMessageIdsInBatches(context: context, messageIds: messageIds)
            }
            |> deliverOnMainQueue
            _ = showModalProgress(signal: signal, for: context.window).start(next: { count in
                let text = count == 0 ? L.ayu.peerDeleteMyMessagesNone : L.ayu.peerDeleteMyMessagesDone(count)
                showModalText(for: context.window, text: text)
            })
        }
    )
}

public func ayuPeerMenuItems(
    context: any AccountContextProtocol,
    peer: Peer,
    mainPeer: Peer,
    cachedData: CachedPeerData?,
    threadId: Int64? = nil,
    isSavedMessagesThread: Bool = false,
    chatInteraction: ChatInteraction? = nil,
    openAtMessage: ((MessageId?) -> Void)? = nil
) -> [ContextMenuItem] {
    var items: [ContextMenuItem] = []

    if !peer.isCommunity && !mainPeer.isMonoForum {
        items.append(ContextMenuItem(L.ayu.peerJumpToBeginning, handler: {
            ayuJumpToBeginning(
                context: context,
                peerId: peer.id,
                threadId: threadId,
                chatInteraction: chatInteraction,
                openAtMessage: openAtMessage
            )
        }, itemImage: MenuAnimation.menu_sort_up.value))
    }

    if threadId == nil, !isSavedMessagesThread,
       let channel = mainPeer as? TelegramChannel,
       channel.isSupergroup,
       !channel.isMonoForum,
       let cachedChannelData = cachedData as? CachedChannelData,
       let linkedChannelId = cachedChannelData.linkedDiscussionPeerId.peerId {
        items.append(ContextMenuItem(L.ayu.peerOpenLinkedChannel, handler: {
            ChatUIHooks.shared.navigateToChat(context.bindings.rootNavigation(), context, .peer(linkedChannelId))
        }, itemImage: MenuAnimation.menu_channel.value))
    }

    if threadId == nil, !isSavedMessagesThread,
       mainPeer.isUser,
       mainPeer.id != context.peerId,
       !isServicePeer(mainPeer) {
        items.append(ayuShadowBanMenuItem(peerId: mainPeer.id, window: context.window))
    }

    if !isSavedMessagesThread,
       (mainPeer.isGroup || mainPeer.isSupergroup),
       !mainPeer.isMonoForum {
        items.append(ContextMenuItem(L.ayu.peerDeleteMyMessages, handler: {
            ayuDeleteMyMessages(context: context, peer: mainPeer, threadId: threadId)
        }, itemMode: .destruct, itemImage: MenuAnimation.menu_delete.value))
    }

    return items
}
