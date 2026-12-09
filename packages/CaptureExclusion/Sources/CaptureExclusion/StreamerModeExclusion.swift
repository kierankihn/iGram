import AppKit
import Foundation

public final class StreamerModeExclusion {
    public static let shared = StreamerModeExclusion()

    private final class WeakWindowBox {
        weak var window: NSWindow?
        init(_ window: NSWindow) {
            self.window = window
        }
    }

    private var enabled: Bool = false
    private var observers: [NSObjectProtocol] = []
    private var modifiedWindows: [ObjectIdentifier: WeakWindowBox] = [:]

    public var isEnabled: Bool {
        enabled
    }

    public init() {}

    deinit {
        removeObservers()
    }

    public func setEnabled(_ newValue: Bool) {
        if !Thread.isMainThread {
            DispatchQueue.main.async {
                self.setEnabled(newValue)
            }
            return
        }
        guard enabled != newValue else {
            if newValue {
                applyToAllWindows()
            }
            return
        }
        enabled = newValue
        if newValue {
            installObservers()
            applyToAllWindows()
        } else {
            removeObservers()
            restoreAllWindows()
        }
    }

    public func apply(to window: NSWindow) {
        if !Thread.isMainThread {
            DispatchQueue.main.async {
                self.apply(to: window)
            }
            return
        }
        guard enabled else { return }
        exclude(window)
    }

    private func exclude(_ window: NSWindow) {
        if window.sharingType != .none {
            window.sharingType = .none
            modifiedWindows[ObjectIdentifier(window)] = WeakWindowBox(window)
        } else if modifiedWindows[ObjectIdentifier(window)] == nil {
            modifiedWindows[ObjectIdentifier(window)] = WeakWindowBox(window)
        }
    }

    private func applyToAllWindows() {
        guard enabled else { return }
        pruneReleasedWindows()
        let app: NSApplication? = NSApp
        for window in app?.windows ?? [] {
            exclude(window)
        }
    }

    private func restoreAllWindows() {
        let boxes = Array(modifiedWindows.values)
        modifiedWindows.removeAll()
        for box in boxes {
            if let window = box.window, window.sharingType == .none {
                window.sharingType = .readOnly
            }
        }
        let app: NSApplication? = NSApp
        for window in app?.windows ?? [] {
            if window.sharingType == .none {
                window.sharingType = .readOnly
            }
        }
    }

    private func pruneReleasedWindows() {
        modifiedWindows = modifiedWindows.filter { $0.value.window != nil }
    }

    private func installObservers() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default

        let windowNotifications: [Notification.Name] = [
            NSWindow.didBecomeKeyNotification,
            NSWindow.didBecomeMainNotification,
            NSWindow.didExposeNotification,
            NSWindow.didChangeOcclusionStateNotification,
            NSWindow.willBeginSheetNotification,
            NSWindow.didUpdateNotification,
        ]
        for name in windowNotifications {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
                guard let self, self.enabled else { return }
                if let window = notification.object as? NSWindow {
                    if window.sharingType != .none {
                        self.exclude(window)
                    }
                }
            })
        }

        let sweepNotifications: [Notification.Name] = [
            NSApplication.willFinishLaunchingNotification,
            NSApplication.didFinishLaunchingNotification,
            NSApplication.didBecomeActiveNotification,
            NSPopover.willShowNotification,
            NSPopover.didShowNotification,
        ]
        for name in sweepNotifications {
            observers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] notification in
                guard let self, self.enabled else { return }
                if let popover = notification.object as? NSPopover,
                   let window = popover.contentViewController?.view.window {
                    self.exclude(window)
                }
                self.applyToAllWindows()
            })
        }

        observers.append(center.addObserver(forName: NSMenu.didBeginTrackingNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self, self.enabled else { return }
            self.applyToAllWindows()
            DispatchQueue.main.async {
                self.applyToAllWindows()
            }
        })
    }

    private func removeObservers() {
        let center = NotificationCenter.default
        for observer in observers {
            center.removeObserver(observer)
        }
        observers.removeAll()
    }
}
