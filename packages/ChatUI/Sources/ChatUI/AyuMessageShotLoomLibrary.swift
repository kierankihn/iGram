import AppKit
import ChatHistoryModel
import Foundation
import InAppSettings
import InputDataUI
import LoomCore
import LoomTelegram
import LoomUI
import Postbox
import SwiftSignalKit
import TelegramContext
import TelegramCore
import TelegramMediaUtils
import TelegramTheme
import TGUIKit

public func presentAyuMessageShot(
    context: any AccountContextProtocol,
    peerId: PeerId,
    messageIds: [MessageId]
) {
    guard !messageIds.isEmpty else { return }
    LoomScreens.open(
        "chat.ayu.messageshot",
        context: context,
        native: [
            "peerId": peerId,
            "messageIds": messageIds,
        ],
        presentation: .modal
    )
}

final class AyuMessageShotImages: LoomImageSource {
    private static let prefix = "ayuShot:preview:"
    private let fallback: LoomImageSource?
    private var currentName: String = ""
    private var currentImage: CGImage?

    init(fallback: LoomImageSource?) {
        self.fallback = fallback
    }

    func update(image: CGImage?, revision: Int) -> String {
        guard let image else {
            currentName = ""
            currentImage = nil
            return ""
        }
        let name = Self.prefix + String(revision)
        currentName = name
        currentImage = image
        return name
    }

    func handles(_ name: String) -> Bool {
        name.hasPrefix(Self.prefix) || fallback?.handles(name) == true
    }

    func loadImage(_ name: String, size: CGSize, scale: CGFloat, update: @escaping (CGImage?, Bool) -> Void) -> LoomImageRequest? {
        if name.hasPrefix(Self.prefix) {
            update(name == currentName ? currentImage : nil, false)
            return nil
        }
        return fallback?.loadImage(name, size: size, scale: scale, update: update)
    }

    func loadImage(_ name: String, size: CGSize, scale: CGFloat, options: LoomImageOptions, update: @escaping (CGImage?, Bool) -> Void) -> LoomImageRequest? {
        if name.hasPrefix(Self.prefix) {
            update(name == currentName ? currentImage : nil, false)
            return nil
        }
        return fallback?.loadImage(name, size: size, scale: scale, options: options, update: update)
    }
}

enum AyuMessageShotLoomLibrary {
    private final class Session {
        var peer: Peer?
        var messages: [Message] = []
        var settings: AyuMessageShotSettings = AyuMessageShotSettingsStore.current
        var loadedSource: Bool = false
        var loading: Bool = true
        var output: AyuMessageShotRenderOutput?
        var previewName: String = ""
        var revision: Int = 0
        var publish: ((Value) -> Void)?
        let fetchDisposable = MetaDisposable()
        let settingsDisposable = MetaDisposable()
        let renderDisposable = MetaDisposable()
        let sendDisposable = MetaDisposable()

        deinit {
            fetchDisposable.dispose()
            settingsDisposable.dispose()
            renderDisposable.dispose()
            sendDisposable.dispose()
        }
    }

    static func make(
        context: any AccountContextProtocol,
        peerId: PeerId,
        messageIds: [MessageId],
        images: AyuMessageShotImages
    ) -> LoomLibraries {
        let libraries: LoomLibraries = LoomLibraries([LoomTelegramLibraries.ayuShot])
        let session = Session()

        func emitState() {
            let s = session.settings
            let output = session.output
            let record: Value = .record([
                "ready": .bool(true),
                "loading": .bool(session.loading),
                "hasImage": .bool(output != nil && !session.previewName.isEmpty),
                "previewImage": .string(session.previewName),
                "previewWidth": .double(Double(output?.size.width ?? 0)),
                "previewHeight": .double(Double(output?.size.height ?? 0)),
                "showBackground": .bool(s.showBackground),
                "showDate": .bool(s.showDate),
                "showReactions": .bool(s.showReactions),
                "showHeaderDecorations": .bool(s.showHeaderDecorations),
                "showColorfulReplies": .bool(s.showColorfulReplies),
                "revealSpoilers": .bool(s.revealSpoilers),
            ])
            session.publish?(record)
        }

        func rerender() {
            guard session.loadedSource else { return }
            guard !session.messages.isEmpty else {
                session.loading = false
                session.output = nil
                session.previewName = images.update(image: nil, revision: session.revision)
                emitState()
                return
            }
            session.loading = true
            emitState()
            let currentSettings = session.settings
            let renderSignal = AyuMessageShotRenderer.render(
                context: context,
                peerId: peerId,
                peer: session.peer,
                messages: session.messages,
                settings: currentSettings,
                presentation: theme
            )
            session.renderDisposable.set(renderSignal.start(next: { output in
                session.loading = false
                session.output = output
                session.revision += 1
                session.previewName = images.update(image: output?.cgImage, revision: session.revision)
                emitState()
            }))
        }

        libraries.implementSource("ayuShot.state") { _, _, update in
            session.publish = update
            emitState()

            let sourceSignal = AyuMessageShotRenderer.fetchSourceData(
                context: context,
                peerId: peerId,
                messageIds: messageIds
            ) |> deliverOnMainQueue
            session.fetchDisposable.set(sourceSignal.start(next: { peer, messages in
                session.peer = peer
                session.messages = messages
                session.loadedSource = true
                rerender()
            }))

            let settingsSignal = AyuMessageShotSettingsStore.signal |> deliverOnMainQueue
            session.settingsDisposable.set(settingsSignal.start(next: { settings in
                let changed = session.settings != settings
                session.settings = settings
                if session.loadedSource && changed {
                    rerender()
                } else {
                    emitState()
                }
            }))

            return {
                session.publish = nil
                session.fetchDisposable.set(nil)
                session.settingsDisposable.set(nil)
                session.renderDisposable.set(nil)
                session.sendDisposable.set(nil)
            }
        }

        libraries.implementAction("ayuShot.toggle") { args, _ in
            guard let id = args.first?.asString else { return }
            AyuMessageShotSettingsStore.update { settings in
                switch id {
                case "showBackground":
                    settings.showBackground.toggle()
                case "showDate":
                    settings.showDate.toggle()
                case "showReactions":
                    settings.showReactions.toggle()
                case "showHeaderDecorations":
                    settings.showHeaderDecorations.toggle()
                case "showColorfulReplies":
                    settings.showColorfulReplies.toggle()
                case "revealSpoilers":
                    settings.revealSpoilers.toggle()
                default:
                    break
                }
            }
        }

        libraries.implementAction("ayuShot.copy") { _, call in
            guard let output = session.output else { return }
            let pasteboard = NSPasteboard.general
            pasteboard.clearContents()
            pasteboard.declareTypes([.png, .tiff], owner: nil)
            pasteboard.setData(output.pngData, forType: .png)
            if let tiff = output.image.tiffRepresentation {
                pasteboard.setData(tiff, forType: .tiff)
            }
            call.send("toast", [.string("Ayu.Shot.Copied")])
        }

        libraries.implementAction("ayuShot.save") { [weak context] _, call in
            guard let output = session.output else { return }
            let panel = NSSavePanel()
            panel.allowedFileTypes = ["png"]
            panel.canCreateDirectories = true
            let timestamp = Int(Date().timeIntervalSince1970)
            panel.nameFieldStringValue = "MessageShot-\(timestamp).png"
            let pngData = output.pngData
            let handleResponse: (NSApplication.ModalResponse) -> Void = { response in
                guard response == .OK, let url = panel.url else { return }
                DispatchQueue.global(qos: .userInitiated).async {
                    do {
                        try pngData.write(to: url, options: .atomic)
                        DispatchQueue.main.async {
                            call.send("toast", [.string("Ayu.Shot.Saved")])
                        }
                    } catch {
                    }
                }
            }
            if let window = context?.window ?? NSApp.keyWindow {
                panel.beginSheetModal(for: window, completionHandler: handleResponse)
            } else {
                handleResponse(panel.runModal())
            }
        }

        libraries.implementAction("ayuShot.sendToSaved") { [weak context] _, call in
            guard let context, let output = session.output else { return }
            let pngData = output.pngData
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("MessageShot-\(UUID().uuidString).png")
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try pngData.write(to: tempURL, options: .atomic)
                } catch {
                    return
                }
                DispatchQueue.main.async {
                    let container = MediaSenderContainer(path: tempURL.path, isFile: false)
                    let signal = Sender.enqueue(
                        media: [container],
                        context: context,
                        peerId: context.peerId,
                        replyId: nil,
                        threadId: nil
                    ) |> deliverOnMainQueue
                    session.sendDisposable.set(signal.start(completed: {
                        call.send("toast", [.string("Ayu.Shot.SentToSaved")])
                    }))
                }
            }
        }

        return libraries
    }
}
