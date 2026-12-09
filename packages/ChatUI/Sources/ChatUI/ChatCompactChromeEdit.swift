import Cocoa
import InAppSettings
import TelegramUtils
import DateUtils
import Localization
import Postbox
import TelegramCore
import TelegramTheme
import TelegramContext
import TGUIKit

extension ChatCompactChrome {
    struct Edit {
        let label: ChatHostSelectableText?
        let frame: CGRect?
        let icon: CGImage?
        let iconFrame: CGRect?
        let deletedLabel: ChatHostSelectableText?
        let deletedFrame: CGRect?
        let deletedIcon: CGImage?
        let deletedIconFrame: CGRect?
        let lead: CGFloat
        let fullDateSuffix: String

        var hasVisual: Bool {
            label != nil || icon != nil || deletedLabel != nil || deletedIcon != nil
        }
    }

    private enum StatusIconKind: String {
        case edited
        case deleted
    }

    private static let statusIconLock = NSLock()
    private static var statusIcons: [String: CGImage] = [:]

    private static let chatSecondsDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .medium
        formatter.dateStyle = .none
        formatter.timeZone = NSTimeZone.local
        return formatter
    }()

    static func formatMessageTime(_ date: Date) -> String {
        if AyuSettingsStore.current.showMessageSeconds {
            return chatSecondsDateFormatter.string(from: date)
        }
        return DateSelectorUtil.chatDateFormatter.string(from: date)
    }

    private static func statusIcon(_ kind: StatusIconKind, color: NSColor) -> CGImage {
        let scale = System.backingScale
        let key = "\(kind.rawValue)|\(color.argb)|\(scale)"
        statusIconLock.lock()
        if let cached = statusIcons[key] {
            statusIconLock.unlock()
            return cached
        }
        statusIconLock.unlock()
        let source: NSImage
        switch kind {
        case .edited:
            source = NSImage(named: "Icon_SuggestPost_Edit") ?? TelegramThemeHooks.shared.image(.iconEditorPaint)
        case .deleted:
            source = TelegramThemeHooks.shared.image(.menuDelete)
        }
        let tinted = source.precomposed(color, scale: scale)
        let targetSize = CGSize(width: 11, height: 11)
        let fitted = source.size.width > 0 && source.size.height > 0 ? source.size.aspectFitted(targetSize) : targetSize
        let drawRect = CGRect(x: (targetSize.width - fitted.width) / 2, y: (targetSize.height - fitted.height) / 2, width: fitted.width, height: fitted.height)
        let image = generateImage(targetSize, contextGenerator: { size, ctx in
            ctx.clear(CGRect(origin: .zero, size: size))
            ctx.draw(tinted, in: drawRect)
        }, scale: scale) ?? tinted
        statusIconLock.lock()
        if statusIcons.count >= 64 {
            statusIcons.removeAll(keepingCapacity: true)
        }
        statusIcons[key] = image
        statusIconLock.unlock()
        return image
    }

    static func supportsEdit(_ message: Message, interaction: ChatInteraction) -> Bool {
        true
    }

    static func edit(_ message: Message, interaction: ChatInteraction, presentation: TelegramPresentationTheme, isIncoming: Bool, lead: CGFloat, isList: Bool = false,
                     color: NSColor? = nil, group: [Message] = []) -> Edit?? {
        let attribute = group.compactMap(\.editedAttribute).min(by: { $0.date < $1.date }) ?? message.editedAttribute
        let isDeleted = message.ayuDeletedAttribute != nil || group.contains(where: { $0.ayuDeletedAttribute != nil })
        guard attribute != nil || isDeleted else { return .some(nil) }
        guard supportsEdit(message, interaction: interaction) else { return nil }
        let context = interaction.interactionContext
        let suffix = attribute.map { " (\(DateSelectorUtil.chatFullDateFormatter.string(from: Date(timeIntervalSince1970: TimeInterval($0.date)))))" } ?? ""
        let editVisible = attribute.map { !$0.isHidden && !interaction.isLogInteraction && !message.isScheduledMessage && message.id.peerId != context.peerId } ?? false
        guard editVisible || isDeleted else {
            return Edit(label: nil, frame: nil, icon: nil, iconFrame: nil, deletedLabel: nil, deletedFrame: nil, deletedIcon: nil, deletedIconFrame: nil, lead: lead, fullDateSuffix: suffix)
        }
        let settings = AyuSettingsStore.current
        let statusColor = color ?? (isList ? presentation.colors.grayText : presentation.chat.grayText(isIncoming, true))
        let font: NSFont = isList ? .normal(.short) : .normal(.small)
        let bounds = NSMakeSize(.greatestFiniteMagnitude, ChatCompactRowGeometry.rightHeight).bounds
        var x = lead

        var editLabel: ChatHostSelectableText?
        var editFrame: CGRect?
        var editIcon: CGImage?
        var editIconFrame: CGRect?
        if editVisible {
            if settings.replaceBottomInfoWithIcons {
                let icon = statusIcon(.edited, color: statusColor)
                var rect = bounds.focus(icon.backingSize)
                rect.origin.x = x + 2
                editIcon = icon
                editIconFrame = rect
                x = rect.maxX
            } else {
                let text = !settings.editedMark.isEmpty
                    ? settings.editedMark
                    : (primaryEdit(message, interaction: interaction, group: group)?.label ?? L.chat.messageEdited)
                let string = NSAttributedString.initialize(string: text, color: statusColor, font: font)
                guard let label = line(string, interactions: TextViewInteractions()) else { return nil }
                var rect = bounds.focus(label.layoutSize)
                rect.origin.x = x + 2
                editLabel = label
                editFrame = rect
                x = rect.maxX
            }
        }

        var deletedLabel: ChatHostSelectableText?
        var deletedFrame: CGRect?
        var deletedIcon: CGImage?
        var deletedIconFrame: CGRect?
        if isDeleted {
            if settings.replaceBottomInfoWithIcons {
                let icon = statusIcon(.deleted, color: statusColor)
                var rect = bounds.focus(icon.backingSize)
                rect.origin.x = x + 2
                deletedIcon = icon
                deletedIconFrame = rect
                x = rect.maxX
            } else if !settings.deletedMark.isEmpty {
                let string = NSAttributedString.initialize(string: settings.deletedMark, color: statusColor, font: font)
                guard let label = line(string, interactions: TextViewInteractions()) else { return nil }
                var rect = bounds.focus(label.layoutSize)
                rect.origin.x = x + 2
                deletedLabel = label
                deletedFrame = rect
                x = rect.maxX
            }
        }

        return Edit(label: editLabel, frame: editFrame, icon: editIcon, iconFrame: editIconFrame,
                    deletedLabel: deletedLabel, deletedFrame: deletedFrame, deletedIcon: deletedIcon, deletedIconFrame: deletedIconFrame,
                    lead: x, fullDateSuffix: suffix)
    }

    static func primaryEdit(_ message: Message, interaction: ChatInteraction, group: [Message] = []) -> (label: String, time: String)? {
        let context = interaction.interactionContext
        guard let attribute = group.compactMap(\.editedAttribute).min(by: { $0.date < $1.date }) ?? message.editedAttribute,
              !attribute.isHidden, !interaction.isLogInteraction, !message.isScheduledMessage, message.id.peerId != context.peerId,
              primaryEditedDate(context) else { return nil }
        let date = Date(timeIntervalSince1970: TimeInterval(attribute.date))
        if Calendar.current.isDateInToday(date) {
            return (L.chatRow.edited("\(L.time.today) \(L.time.at)"), formatMessageTime(date))
        } else if Calendar.current.isDateInYesterday(date) {
            return (L.chatRow.edited("\(L.time.yesterday) \(L.time.at)"), formatMessageTime(date))
        }
        return (L.chat.messageEdited, DateUtils.string(forLastSeen: attribute.date))
    }

    private static func primaryEditedDate(_ context: any AccountContextProtocol) -> Bool {
        #if LOOM_BENCH
        if ProcessInfo.processInfo.environment["SCREENLAB_PRIMARY_EDITED_DATE"] == "1" { return true }
        #endif
        return context.appConfiguration.getBoolValue("message_primary_edited_date", orElse: false)
    }

    static func stampTime(_ message: Message, group: [Message] = [], interaction: ChatInteraction, date: Date) -> String {
        if message.timestamp == scheduleWhenOnlineTimestamp { return L.chat.dateScheduledUntilOnline }
        return primaryEdit(message, interaction: interaction, group: group)?.time
            ?? ChatCompactTextItem.repeatPrefix(message) + (interaction.mode == .scheduled ? botPrefix(message) : "") + formatMessageTime(date)
    }

    static func supportsEdit(_ messages: [Message], interaction: ChatInteraction) -> Bool {
        messages.allSatisfy { supportsEdit($0, interaction: interaction) }
    }

    static func addEdit(_ edit: Edit, stamp: CGRect) -> ChatLoomTextBubble.Text?? {
        guard let label = edit.label, let rect = edit.frame else { return .some(nil) }
        let origin = rect.offsetBy(dx: stamp.minX, dy: stamp.minY)
        guard ChatLoomTextBubble.valid(origin) else { return nil }
        return ChatLoomTextBubble.Text(label, drawingSize: label.host.size, origin: origin.origin)
    }

    static func addEditExtras(_ edit: Edit, stamp: CGRect, families: inout ChatLoomBubbleFamilies, to extras: inout ChatLoomTextBubble.Extras) -> Bool {
        if let icon = edit.icon, let frame = edit.iconFrame {
            let placed = frame.offsetBy(dx: stamp.minX, dy: stamp.minY)
            guard ChatLoomTextBubble.valid(placed) else { return false }
            extras.marks.append(ChatLoomTextBubble.Check(image: icon, frame: placed))
            families.insert(.status)
        }
        if let icon = edit.deletedIcon, let frame = edit.deletedIconFrame {
            let placed = frame.offsetBy(dx: stamp.minX, dy: stamp.minY)
            guard ChatLoomTextBubble.valid(placed) else { return false }
            extras.marks.append(ChatLoomTextBubble.Check(image: icon, frame: placed))
            families.insert(.status)
        }
        if let label = edit.deletedLabel, let frame = edit.deletedFrame {
            let placed = frame.offsetBy(dx: stamp.minX, dy: stamp.minY)
            guard let used = ChatLoomTextBubble.textFamilies(label), ChatLoomTextBubble.valid(placed) else { return false }
            families.formUnion(used)
            families.insert(.status)
            extras.parts.append(ChatLoomTextBubble.Part(suffix: "dm", text: ChatLoomTextBubble.Text(label, drawingSize: label.layoutSize, origin: placed.origin)))
        }
        return true
    }

    static func appendEdit(_ edit: Edit, stamp: CGRect, to chrome: inout ChatLoomDrawnRowChrome) {
        if let label = edit.label, let frame = edit.frame {
            chrome.parts.append(.init(suffix: "le", text: .init(label, drawingSize: label.layoutSize, origin: frame.origin.offsetBy(dx: stamp.minX, dy: stamp.minY))))
            chrome.families.insert(.status)
        }
        if let icon = edit.icon, let frame = edit.iconFrame {
            chrome.marks.append(.init(image: icon, frame: frame.offsetBy(dx: stamp.minX, dy: stamp.minY)))
            chrome.families.insert(.status)
        }
        if let label = edit.deletedLabel, let frame = edit.deletedFrame {
            chrome.parts.append(.init(suffix: "ldm", text: .init(label, drawingSize: label.layoutSize, origin: frame.origin.offsetBy(dx: stamp.minX, dy: stamp.minY))))
            chrome.families.insert(.status)
        }
        if let icon = edit.deletedIcon, let frame = edit.deletedIconFrame {
            chrome.marks.append(.init(image: icon, frame: frame.offsetBy(dx: stamp.minX, dy: stamp.minY)))
            chrome.families.insert(.status)
        }
    }

    static func addEdit(_ edit: Edit, stamp: CGRect, to chrome: inout ChatLoomDrawnChrome) -> Bool {
        if let label = edit.label, let frame = edit.frame {
            let origin = frame.offsetBy(dx: stamp.minX, dy: stamp.minY).origin
            guard chrome.add("le", label, at: origin) != nil else { return false }
            chrome.families.insert(.status)
        }
        if let icon = edit.icon, let frame = edit.iconFrame {
            guard chrome.mark(icon, frame: frame.offsetBy(dx: stamp.minX, dy: stamp.minY)) else { return false }
            chrome.families.insert(.status)
        }
        if let label = edit.deletedLabel, let frame = edit.deletedFrame {
            let origin = frame.offsetBy(dx: stamp.minX, dy: stamp.minY).origin
            guard chrome.add("ldm", label, at: origin) != nil else { return false }
            chrome.families.insert(.status)
        }
        if let icon = edit.deletedIcon, let frame = edit.deletedIconFrame {
            guard chrome.mark(icon, frame: frame.offsetBy(dx: stamp.minX, dy: stamp.minY)) else { return false }
            chrome.families.insert(.status)
        }
        return true
    }
}
