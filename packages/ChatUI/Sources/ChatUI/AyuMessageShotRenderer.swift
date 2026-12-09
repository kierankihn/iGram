import AppKit
import ChatHistoryModel
import ChatModeTypes
import Foundation
import HostedRows
import InAppSettings
import LoomCore
import LoomNative
import LoomUI
import Postbox
import SwiftSignalKit
import TelegramContext
import TelegramCore
import TelegramTheme
import TGUIKit

struct AyuMessageShotRenderOutput {
    let image: NSImage
    let cgImage: CGImage
    let size: CGSize
    let pngData: Data
}

enum AyuMessageShotRenderer {
    private static let canvasWidth: CGFloat = 480
    private static let verticalPadding: CGFloat = 16
    private static let maxCanvasHeight: CGFloat = 4096

    static func fetchSourceData(
        context: any AccountContextProtocol,
        peerId: PeerId,
        messageIds: [MessageId]
    ) -> Signal<(peer: Peer?, messages: [Message]), NoError> {
        let uniqueIds = Array(Set(messageIds))
        guard !uniqueIds.isEmpty else {
            return .single((nil, []))
        }
        let messageSignals = uniqueIds.map { id in
            context.engine.data.get(TelegramEngine.EngineData.Item.Messages.Message(id: id))
        }
        let peerSignal = context.engine.data.get(TelegramEngine.EngineData.Item.Peer.Peer(id: peerId))
        return combineLatest(peerSignal, combineLatest(messageSignals))
            |> map { peer, engineMessages in
                let messages = engineMessages.compactMap { $0?._asMessage() }.sorted { $0.index < $1.index }
                return (peer?._asPeer(), messages)
            }
    }

    static func render(
        context: any AccountContextProtocol,
        peerId: PeerId,
        peer: Peer?,
        messages: [Message],
        settings: AyuMessageShotSettings,
        presentation: TelegramPresentationTheme = theme
    ) -> Signal<AyuMessageShotRenderOutput?, NoError> {
        return Signal { subscriber in
            let cancelled = Atomic<Bool>(value: false)
            DispatchQueue.main.async {
                guard !cancelled.with({ $0 }) else { return }
                guard let captured = renderCGImageOnMain(
                    context: context,
                    peerId: peerId,
                    peer: peer,
                    messages: messages,
                    settings: settings,
                    presentation: presentation
                ) else {
                    subscriber.putNext(nil)
                    subscriber.putCompletion()
                    return
                }
                DispatchQueue.global(qos: .userInitiated).async {
                    guard !cancelled.with({ $0 }) else { return }
                    let rep = NSBitmapImageRep(cgImage: captured.cgImage)
                    guard let png = rep.representation(using: .png, properties: [:]) else {
                        DispatchQueue.main.async {
                            subscriber.putNext(nil)
                            subscriber.putCompletion()
                        }
                        return
                    }
                    let image = NSImage(cgImage: captured.cgImage, size: captured.size)
                    let output = AyuMessageShotRenderOutput(
                        image: image,
                        cgImage: captured.cgImage,
                        size: captured.size,
                        pngData: png
                    )
                    DispatchQueue.main.async {
                        guard !cancelled.with({ $0 }) else { return }
                        subscriber.putNext(output)
                        subscriber.putCompletion()
                    }
                }
            }
            return ActionDisposable {
                _ = cancelled.swap(true)
            }
        }
    }

    private static func renderCGImageOnMain(
        context: any AccountContextProtocol,
        peerId: PeerId,
        peer: Peer?,
        messages: [Message],
        settings: AyuMessageShotSettings,
        presentation: TelegramPresentationTheme
    ) -> (cgImage: CGImage, size: CGSize)? {
        guard !messages.isEmpty else { return nil }

        let interaction = ChatInteraction(
            chatLocation: .peer(peerId),
            context: context,
            mode: .history,
            disableSelectAbility: true
        )
        if let peer {
            interaction.update { $0.updatedPeer { _ in peer } }
        }

        let entries = buildEntries(messages: messages, settings: settings, presentation: presentation)
        let initialSize = NSSize(width: canvasWidth, height: 0)
        var items: [HostedRowItem] = []
        items.reserveCapacity(entries.count)
        for entry in entries {
            let item = makeRowItem(initialSize, entry: entry, interaction: interaction, presentation: presentation)
            _ = item.makeSize(canvasWidth)
            item.premeasuredWidth = canvasWidth
            items.append(item)
        }

        let rowsHeight = items.reduce(CGFloat(0)) { $0 + $1.height }
        guard rowsHeight > 0 else { return nil }

        let totalHeight = min(maxCanvasHeight, ceil(rowsHeight + verticalPadding * 2))
        let canvasSize = NSSize(width: canvasWidth, height: totalHeight)
        let listHeight = max(1, totalHeight - verticalPadding * 2)
        let listFrame = NSRect(x: 0, y: verticalPadding, width: canvasWidth, height: listHeight)

        let container = View(frame: NSRect(origin: .zero, size: canvasSize))
        container.wantsLayer = true
        container.backgroundColor = .clear

        if settings.showBackground {
            let background = BackgroundView(frame: container.bounds)
            background.useSharedAnimationPhase = false
            background.backgroundMode = presentation.controllerBackgroundMode
            container.addSubview(background)
        }

        interaction.getGradientOffsetRect = { NSRect(origin: .zero, size: canvasSize) }

        guard let list = ChatLoomHistoryList(
            context: context,
            frame: listFrame,
            bubbleShape: .direct,
            textOffset: 0,
            drawnOptions: .init(measures: true, families: .all)
        ) else {
            return nil
        }

        list.updateTheme(presentation)
        list.view.frame = listFrame
        container.addSubview(list.view)
        list.set(
            newestFirst: Array(items.reversed()),
            animated: false,
            drawnWidth: .init(points: canvasWidth, epoch: 0, isSettled: true)
        )
        list.loomView?.updateNow()
        container.layoutSubtreeIfNeeded()
        container.displayIfNeeded()

        guard let rootLayer = container.layer else { return nil }
        let scale = min(2.0, max(1.0, NSScreen.main?.backingScaleFactor ?? 2.0))
        let pixelWidth = Int(ceil(canvasSize.width * scale))
        let pixelHeight = Int(ceil(canvasSize.height * scale))
        guard pixelWidth > 0, pixelHeight > 0 else { return nil }

        let colorSpace = CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let ctx = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }

        if rootLayer.isGeometryFlipped {
            ctx.translateBy(x: 0, y: CGFloat(pixelHeight))
            ctx.scaleBy(x: scale, y: -scale)
        } else {
            ctx.scaleBy(x: scale, y: scale)
        }

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        rootLayer.render(in: ctx)
        CATransaction.commit()

        guard let cgImage = ctx.makeImage() else { return nil }
        return (cgImage, canvasSize)
    }

    private static func buildEntries(
        messages: [Message],
        settings: AyuMessageShotSettings,
        presentation: TelegramPresentationTheme
    ) -> [ChatHistoryEntry] {
        let renderType: ChatItemRenderType = presentation.bubbled ? .bubble : .list
        let calendar = Calendar.current
        var entries: [ChatHistoryEntry] = []
        var previousDay: Date?
        var previousAuthorId: PeerId?
        var previousTimestamp: Int32?

        for message in messages {
            let transformed = transformMessage(message, settings: settings)
            let additionData = MessageEntryAdditionalData(
                chatTheme: presentation,
                isRevealed: settings.revealSpoilers ? true : false
            )
            let entryData = ChatHistoryEntryData(nil, additionData, nil, isFakeMessage: false, isBelow: false)
            let day = calendar.startOfDay(for: Date(timeIntervalSince1970: TimeInterval(transformed.timestamp)))

            if settings.showDate, previousDay != day {
                entries.append(.DateEntry(transformed.index, renderType, presentation, entryData))
            }

            let sameGroup: Bool
            if let prevAuthor = previousAuthorId,
               let prevTime = previousTimestamp,
               prevAuthor == transformed.author?.id,
               previousDay == day,
               abs(transformed.timestamp - prevTime) < simpleDif {
                sameGroup = true
            } else {
                sameGroup = false
            }

            let itemType: ChatItemType = sameGroup
                ? .Short(rank: nil, rankType: .none, header: .short)
                : .Full(rank: nil, rankType: .none, header: .normal)

            entries.append(.MessageEntry(transformed, transformed.index, true, renderType, itemType, nil, entryData))

            previousDay = day
            previousAuthorId = transformed.author?.id
            previousTimestamp = transformed.timestamp
        }

        return entries
    }

    private static func transformMessage(_ message: Message, settings: AyuMessageShotSettings) -> Message {
        let attributes: [MessageAttribute] = message.attributes.compactMap { attribute in
            if !settings.showReactions {
                if attribute is ReactionsMessageAttribute
                    || attribute is PendingReactionsMessageAttribute
                    || attribute is PendingStarsReactionsMessageAttribute {
                    return nil
                }
            }
            if settings.revealSpoilers {
                if attribute is MediaSpoilerMessageAttribute {
                    return nil
                }
                if let textEntities = attribute as? TextEntitiesMessageAttribute {
                    let filtered = textEntities.entities.filter { entity in
                        if case .Spoiler = entity.type {
                            return false
                        }
                        return true
                    }
                    return TextEntitiesMessageAttribute(entities: filtered)
                }
            }
            return attribute
        }

        var peers = message.peers
        var author = message.author
        if !settings.showHeaderDecorations {
            if let currentAuthor = author {
                let stripped = stripHeaderDecorations(currentAuthor)
                author = stripped
                peers[stripped.id] = stripped
            }
        }

        var associated = message.associatedMessages
        if !settings.showColorfulReplies {
            var updatedAssociated = SimpleDictionary<MessageId, Message>()
            for (msgId, assoc) in associated {
                var assocPeers = assoc.peers
                var assocAuthor = assoc.author
                if let current = assocAuthor {
                    let stripped = stripReplyColors(current)
                    assocAuthor = stripped
                    assocPeers[stripped.id] = stripped
                }
                for (pid, p) in assoc.peers {
                    assocPeers[pid] = stripReplyColors(p)
                }
                updatedAssociated[msgId] = Message(
                    stableId: assoc.stableId,
                    stableVersion: assoc.stableVersion,
                    id: assoc.id,
                    globallyUniqueId: assoc.globallyUniqueId,
                    groupingKey: assoc.groupingKey,
                    groupInfo: assoc.groupInfo,
                    threadId: assoc.threadId,
                    timestamp: assoc.timestamp,
                    flags: assoc.flags,
                    tags: assoc.tags,
                    globalTags: assoc.globalTags,
                    localTags: assoc.localTags,
                    customTags: assoc.customTags,
                    forwardInfo: assoc.forwardInfo,
                    author: assocAuthor,
                    text: assoc.text,
                    attributes: assoc.attributes,
                    media: assoc.media,
                    peers: assocPeers,
                    associatedMessages: assoc.associatedMessages,
                    associatedMessageIds: assoc.associatedMessageIds,
                    associatedMedia: assoc.associatedMedia,
                    associatedThreadInfo: assoc.associatedThreadInfo,
                    associatedStories: assoc.associatedStories
                )
            }
            associated = updatedAssociated
        }

        return Message(
            stableId: message.stableId,
            stableVersion: message.stableVersion,
            id: message.id,
            globallyUniqueId: message.globallyUniqueId,
            groupingKey: message.groupingKey,
            groupInfo: message.groupInfo,
            threadId: message.threadId,
            timestamp: message.timestamp,
            flags: message.flags,
            tags: message.tags,
            globalTags: message.globalTags,
            localTags: message.localTags,
            customTags: message.customTags,
            forwardInfo: message.forwardInfo,
            author: author,
            text: message.text,
            attributes: attributes,
            media: message.media,
            peers: peers,
            associatedMessages: associated,
            associatedMessageIds: message.associatedMessageIds,
            associatedMedia: message.associatedMedia,
            associatedThreadInfo: message.associatedThreadInfo,
            associatedStories: message.associatedStories
        )
    }

    private static func stripHeaderDecorations(_ peer: Peer) -> Peer {
        if let user = peer as? TelegramUser {
            return user.withUpdatedEmojiStatus(nil).withUpdatedBackgroundEmojiId(nil)
        }
        if let channel = peer as? TelegramChannel {
            return channel.withUpdatedEmojiStatus(nil).withUpdatedBackgroundEmojiId(nil)
        }
        return peer
    }

    private static func stripReplyColors(_ peer: Peer) -> Peer {
        if let user = peer as? TelegramUser {
            return TelegramUser(
                id: user.id,
                accessHash: user.accessHash,
                firstName: user.firstName,
                lastName: user.lastName,
                username: user.username,
                phone: user.phone,
                photo: user.photo,
                botInfo: user.botInfo,
                restrictionInfo: user.restrictionInfo,
                flags: user.flags,
                emojiStatus: user.emojiStatus,
                usernames: user.usernames,
                storiesHidden: user.storiesHidden,
                nameColor: nil,
                backgroundEmojiId: nil,
                profileColor: user.profileColor,
                profileBackgroundEmojiId: user.profileBackgroundEmojiId,
                subscriberCount: user.subscriberCount,
                verificationIconFileId: user.verificationIconFileId,
                linkedCommunityId: user.linkedCommunityId
            )
        }
        if let channel = peer as? TelegramChannel {
            return channel.withUpdatedNameColor(nil).withUpdatedBackgroundEmojiId(nil)
        }
        return peer
    }

    private static func makeRowItem(
        _ initialSize: NSSize,
        entry: ChatHistoryEntry,
        interaction: ChatInteraction,
        presentation: TelegramPresentationTheme
    ) -> HostedRowItem {
        if let audio = ChatCompactGroupedAudioItem.make(initialSize, entry: entry, interaction: interaction, presentation: presentation) {
            return audio
        }
        if let audio = ChatCompactMediaAudioItem.make(initialSize, entry: entry, interaction: interaction, presentation: presentation) {
            return audio
        }
        if let sticker = ChatCompactStickerItem.make(initialSize, entry: entry, interaction: interaction, presentation: presentation) {
            return sticker
        }
        if let location = ChatCompactLocationItem.make(initialSize, entry: entry, interaction: interaction, presentation: presentation) {
            return location
        }
        if let media = ChatCompactMediaItem.make(initialSize, entry: entry, interaction: interaction, presentation: presentation) {
            return media
        }
        if let separator = ChatLoomHistorySeparatorItem.make(initialSize, entry: entry, interaction: interaction, presentation: presentation) {
            return separator
        }
        if let attachment = ChatCompactAttachmentItem.make(initialSize, entry: entry, interaction: interaction, presentation: presentation) {
            return attachment
        }
        if let story = ChatCompactStoryMentionItem.makeMention(initialSize, entry: entry, interaction: interaction, presentation: presentation, channelCommentButton: nil) {
            return story
        }
        if let gift = ChatCompactGiftCardItem.makeGift(initialSize, entry: entry, interaction: interaction, presentation: presentation, channelCommentButton: nil) {
            return gift
        }
        if let action = ChatCompactActionCardItem.makeAction(initialSize, entry: entry, interaction: interaction, presentation: presentation, channelCommentButton: nil) {
            return action
        }
        if let update = ChatCompactPhotoUpdateItem.makePhotoUpdate(initialSize, entry: entry, interaction: interaction, presentation: presentation, channelCommentButton: nil) {
            return update
        }
        if ChatLoomHistoryServiceItem.handles(entry),
           let service = ChatLoomHistoryServiceItem.make(initialSize, entry: entry, interaction: interaction, presentation: presentation, channelCommentButton: nil) {
            return service
        }
        if let card = ChatCompactServiceCardItem.make(initialSize, entry: entry, interaction: interaction, presentation: presentation, channelCommentButton: nil) {
            return card
        }
        if let text = ChatCompactTextItem(initialSize, entry: entry, interaction: interaction, presentation: presentation, channelCommentButton: nil) {
            return text
        }
        if let card = ChatCompactCardItem.make(initialSize, entry: entry, interaction: interaction, presentation: presentation, channelCommentButton: nil) {
            return card
        }
        return ChatLoomHistoryItems.fallback(initialSize, entry: entry, interaction: interaction, presentation: presentation, channelCommentButton: nil)
    }
}
