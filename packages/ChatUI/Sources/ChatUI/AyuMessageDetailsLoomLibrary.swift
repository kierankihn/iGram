import Cocoa
import InputDataUI
import LoomCore
import LoomTelegram
import MessageUtils
import Postbox
import TelegramCore
import TGUIKit

enum AyuMessageDetailsLoomLibrary {
    static func make(arguments: LoomScreenArguments) -> LoomLibraries? {
        guard let message = arguments.native("message", as: Message.self) else {
            return nil
        }
        let libraries = LoomLibraries([LoomTelegramLibraries.ayuMessageDetails])
        libraries.implementSource("ayuMessageDetails.details") { _, _, update in
            update(record(for: message))
            return {}
        }
        libraries.implementAction("ayuMessageDetails.copy") { args, _ in
            copyToClipboard(args[0].text)
        }
        return libraries
    }

    private static func peerKind(_ peerId: PeerId) -> String {
        if peerId.namespace == Namespaces.Peer.CloudChannel {
            return "channel"
        }
        if peerId.namespace == Namespaces.Peer.CloudGroup {
            return "group"
        }
        if peerId.namespace == Namespaces.Peer.SecretChat {
            return "secret"
        }
        return "user"
    }

    private static func mediaType(for media: Media?) -> String {
        guard let media else {
            return ""
        }
        if let file = media as? TelegramMediaFile {
            if file.isSticker || file.isAnimatedSticker || file.isVideoSticker {
                return "sticker"
            }
            if file.isVoice {
                return "voice"
            }
            if file.isInstantVideo {
                return "videoNote"
            }
            if file.isAnimated && file.isVideo {
                return "gif"
            }
            if file.isVideoFile {
                return "video"
            }
            if file.isMusic {
                return "audio"
            }
            return "document"
        }
        if media is TelegramMediaImage {
            return "photo"
        }
        if media is TelegramMediaPoll {
            return "poll"
        }
        if media is TelegramMediaMap {
            return "location"
        }
        if media is TelegramMediaContact {
            return "contact"
        }
        if media is TelegramMediaDice {
            return "dice"
        }
        if media is TelegramMediaWebpage {
            return "webpage"
        }
        if media is TelegramMediaGame {
            return "game"
        }
        if media is TelegramMediaInvoice {
            return "invoice"
        }
        if media is TelegramMediaStory {
            return "story"
        }
        if media is TelegramMediaTodo {
            return "todo"
        }
        if media is TelegramMediaPaidContent {
            return "paidContent"
        }
        if media is TelegramMediaGiveaway || media is TelegramMediaGiveawayResults {
            return "giveaway"
        }
        if media is TelegramMediaAction {
            return "action"
        }
        return "other"
    }

    private static func primaryMedia(for message: Message) -> Media? {
        if let media = message.anyMedia {
            return media
        }
        return message.media.first
    }

    private static func resolvedFileAndImage(for media: Media?) -> (TelegramMediaFile?, TelegramMediaImage?) {
        if let file = media as? TelegramMediaFile {
            return (file, nil)
        }
        if let image = media as? TelegramMediaImage {
            return (nil, image)
        }
        if let webpage = media as? TelegramMediaWebpage, case let .Loaded(content) = webpage.content {
            return (content.file, content.image)
        }
        return (nil, nil)
    }

    private static func stickerSet(for file: TelegramMediaFile?) -> (name: String?, id: Int?) {
        guard let reference = file?.stickerReference else {
            return (nil, nil)
        }
        switch reference {
        case let .name(name):
            return (name, nil)
        case let .id(id, _):
            return (nil, Int(id))
        default:
            return (nil, nil)
        }
    }

    private static func record(for message: Message) -> Value {
        var fields: [String: Value] = [:]
        fields["messageId"] = .int(Int(message.id.id))
        fields["chatId"] = .int(Int(message.id.peerId.id._internalGetInt64Value()))
        fields["chatKind"] = .string(peerKind(message.id.peerId))

        if let author = message.author ?? message.effectiveAuthor {
            fields["senderId"] = .int(Int(author.id.id._internalGetInt64Value()))
            fields["senderKind"] = .string(peerKind(author.id))
        } else {
            fields["senderId"] = .null
            fields["senderKind"] = .string("")
        }

        fields["date"] = .int(Int(message.timestamp))
        fields["editDate"] = message.editedAttribute.map { .int(Int($0.date)) } ?? .null

        if let forwardInfo = message.forwardInfo {
            let forwardName = forwardInfo.author?.displayTitle ?? forwardInfo.authorSignature ?? forwardInfo.source?.displayTitle
            fields["forwardName"] = forwardName.map(Value.string) ?? .null
            if let forwardPeerId = forwardInfo.author?.id ?? forwardInfo.source?.id {
                fields["forwardId"] = .int(Int(forwardPeerId.id._internalGetInt64Value()))
                fields["forwardKind"] = .string(peerKind(forwardPeerId))
            } else {
                fields["forwardId"] = .null
                fields["forwardKind"] = .string("")
            }
            fields["forwardDate"] = .int(Int(forwardInfo.date))
        } else {
            fields["forwardName"] = .null
            fields["forwardId"] = .null
            fields["forwardKind"] = .string("")
            fields["forwardDate"] = .null
        }

        let views = message.attributes.compactMap { $0 as? ViewCountMessageAttribute }.first?.count
        let forwards = message.attributes.compactMap { $0 as? ForwardCountMessageAttribute }.last?.count
        fields["views"] = views.map(Value.int) ?? .null
        fields["forwards"] = forwards.map(Value.int) ?? .null

        let media = primaryMedia(for: message)
        fields["mediaType"] = .string(mediaType(for: media))

        let (file, image) = resolvedFileAndImage(for: media)
        fields["fileName"] = file?.fileName.map(Value.string) ?? .null
        fields["fileSize"] = file?.size.map { .int(Int($0)) } ?? .null
        fields["mimeType"] = file.map { .string($0.mimeType) } ?? .null

        if let dimensions = file?.dimensions {
            fields["width"] = .int(Int(dimensions.width))
            fields["height"] = .int(Int(dimensions.height))
        } else if let dimensions = image.flatMap({ largestImageRepresentation($0.representations)?.dimensions }) {
            fields["width"] = .int(Int(dimensions.width))
            fields["height"] = .int(Int(dimensions.height))
        } else {
            fields["width"] = .null
            fields["height"] = .null
        }

        fields["duration"] = file?.duration.map { .double(Double($0)) } ?? .null

        let sticker = stickerSet(for: file)
        fields["stickerSetName"] = sticker.name.map(Value.string) ?? .null
        fields["stickerSetId"] = sticker.id.map(Value.int) ?? .null

        fields["groupingKey"] = message.groupingKey.map { .int(Int($0)) } ?? .null

        let autoremove = message.attributes.compactMap { $0 as? AutoremoveTimeoutMessageAttribute }.first?.timeout
        let autoclear = message.attributes.compactMap { $0 as? AutoclearTimeoutMessageAttribute }.first?.timeout
        let timer = autoremove ?? autoclear
        fields["autoDeleteTimer"] = timer.map { .int(Int($0)) } ?? .null

        fields["deletedAt"] = message.ayuDeletedAttribute.map { .int(Int($0.deletedAt)) } ?? .null

        return .record(fields)
    }
}
