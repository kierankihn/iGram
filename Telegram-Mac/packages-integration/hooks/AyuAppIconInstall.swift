import AppKit
import CoreImage
import Foundation
import InAppSettings
import SwiftSignalKit

enum AyuAppIcon {
    static let availableIds: [String] = [
        "",
        "classic",
        "dark",
        "monochrome",
        "extera",
        "alpha",
    ]

    private static var cachedId: String?
    private static var cachedImage: NSImage?
    private static var observers: [NSObjectProtocol] = []
    private static let disposable = MetaDisposable()

    static func install() {
        let center = NotificationCenter.default
        if observers.isEmpty {
            let launchNames: [Notification.Name] = [
                NSApplication.willFinishLaunchingNotification,
                NSApplication.didFinishLaunchingNotification,
                NSApplication.didBecomeActiveNotification,
            ]
            for name in launchNames {
                observers.append(center.addObserver(forName: name, object: nil, queue: .main) { _ in
                    let id = AyuSettingsStore.current.appIcon
                    if !id.isEmpty {
                        apply(id, force: true)
                    }
                })
            }
        }

        let signal = AyuSettingsStore.signal
            |> map { $0.appIcon }
            |> distinctUntilChanged
            |> deliverOnMainQueue
        disposable.set(signal.start(next: { id in
            apply(id, force: true)
        }))
    }

    static func apply(_ id: String, force: Bool = false) {
        if !Thread.isMainThread {
            DispatchQueue.main.async {
                apply(id, force: force)
            }
            return
        }
        guard let app = NSApp else { return }
        if id.isEmpty {
            cachedId = ""
            cachedImage = nil
            if force || app.applicationIconImage != nil {
                app.applicationIconImage = nil
            }
            return
        }
        if !force, cachedId == id, let cachedImage, app.applicationIconImage === cachedImage {
            return
        }
        let icon = image(for: id)
        cachedId = id
        cachedImage = icon
        app.applicationIconImage = icon
    }

    static func image(for id: String) -> NSImage? {
        switch id {
        case "":
            return nil
        case "classic":
            return renderSquircleIcon(
                topColor: NSColor(srgbRed: 0.216, green: 0.682, blue: 0.886, alpha: 1.0),
                bottomColor: NSColor(srgbRed: 0.118, green: 0.588, blue: 0.784, alpha: 1.0),
                planeMain: NSColor.white,
                planeFoldMid: NSColor(srgbRed: 0.824, green: 0.894, blue: 0.941, alpha: 1.0),
                planeFoldDark: NSColor(srgbRed: 0.678, green: 0.808, blue: 0.898, alpha: 1.0),
                borderColor: NSColor(white: 1.0, alpha: 0.18)
            )
        case "dark":
            return renderSquircleIcon(
                topColor: NSColor(srgbRed: 0.165, green: 0.184, blue: 0.220, alpha: 1.0),
                bottomColor: NSColor(srgbRed: 0.067, green: 0.075, blue: 0.098, alpha: 1.0),
                planeMain: NSColor(srgbRed: 0.235, green: 0.698, blue: 0.976, alpha: 1.0),
                planeFoldMid: NSColor(srgbRed: 0.145, green: 0.545, blue: 0.835, alpha: 1.0),
                planeFoldDark: NSColor(srgbRed: 0.098, green: 0.420, blue: 0.690, alpha: 1.0),
                borderColor: NSColor(white: 1.0, alpha: 0.12)
            )
        case "monochrome":
            if let base = defaultAppIconImage(), let mono = renderMonochrome(from: base) {
                return mono
            }
            return renderSquircleIcon(
                topColor: NSColor(white: 0.34, alpha: 1.0),
                bottomColor: NSColor(white: 0.16, alpha: 1.0),
                planeMain: NSColor(white: 0.96, alpha: 1.0),
                planeFoldMid: NSColor(white: 0.82, alpha: 1.0),
                planeFoldDark: NSColor(white: 0.68, alpha: 1.0),
                borderColor: NSColor(white: 1.0, alpha: 0.16)
            )
        case "extera":
            return renderSquircleIcon(
                topColor: NSColor(srgbRed: 0.518, green: 0.369, blue: 0.969, alpha: 1.0),
                bottomColor: NSColor(srgbRed: 0.294, green: 0.184, blue: 0.761, alpha: 1.0),
                planeMain: NSColor.white,
                planeFoldMid: NSColor(srgbRed: 0.875, green: 0.847, blue: 1.0, alpha: 1.0),
                planeFoldDark: NSColor(srgbRed: 0.765, green: 0.714, blue: 0.965, alpha: 1.0),
                borderColor: NSColor(white: 1.0, alpha: 0.20)
            )
        case "alpha":
            if let bundled = NSImage(named: "AppIconAlpha") {
                return bundled
            }
            return renderSquircleIcon(
                topColor: NSColor(srgbRed: 0.969, green: 0.514, blue: 0.239, alpha: 1.0),
                bottomColor: NSColor(srgbRed: 0.878, green: 0.251, blue: 0.176, alpha: 1.0),
                planeMain: NSColor.white,
                planeFoldMid: NSColor(srgbRed: 0.980, green: 0.847, blue: 0.808, alpha: 1.0),
                planeFoldDark: NSColor(srgbRed: 0.941, green: 0.722, blue: 0.663, alpha: 1.0),
                borderColor: NSColor(white: 1.0, alpha: 0.22)
            )
        default:
            if let named = NSImage(named: id) {
                return named
            }
            return nil
        }
    }

    private static func defaultAppIconImage() -> NSImage? {
        if let named = NSImage(named: NSImage.applicationIconName) {
            return named
        }
        return NSWorkspace.shared.icon(forFile: Bundle.main.bundlePath)
    }

    private static func renderMonochrome(from source: NSImage) -> NSImage? {
        let size = NSSize(width: 512, height: 512)
        var rect = NSRect(origin: .zero, size: size)
        guard let cgSource = source.cgImage(forProposedRect: &rect, context: nil, hints: nil) else {
            return nil
        }
        let ciInput = CIImage(cgImage: cgSource)
        guard let filter = CIFilter(name: "CIColorControls") else {
            return nil
        }
        filter.setValue(ciInput, forKey: kCIInputImageKey)
        filter.setValue(0.0, forKey: kCIInputSaturationKey)
        filter.setValue(1.06, forKey: kCIInputContrastKey)
        guard let output = filter.outputImage else {
            return nil
        }
        let context = CIContext(options: nil)
        guard let cgOutput = context.createCGImage(output, from: ciInput.extent) else {
            return nil
        }
        return NSImage(cgImage: cgOutput, size: size)
    }

    private static func renderSquircleIcon(
        topColor: NSColor,
        bottomColor: NSColor,
        planeMain: NSColor,
        planeFoldMid: NSColor,
        planeFoldDark: NSColor,
        borderColor: NSColor
    ) -> NSImage {
        let side: CGFloat = 512
        let size = NSSize(width: side, height: side)
        return NSImage(size: size, flipped: false) { bounds in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            let inset = side * 0.098
            let box = bounds.insetBy(dx: inset, dy: inset)
            let radius = box.width * 0.225
            let squircle = NSBezierPath(roundedRect: box, xRadius: radius, yRadius: radius)

            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -side * 0.018), blur: side * 0.036, color: NSColor(white: 0, alpha: 0.30).cgColor)
            bottomColor.setFill()
            squircle.fill()
            ctx.restoreGState()

            ctx.saveGState()
            squircle.addClip()
            if let space = CGColorSpace(name: CGColorSpace.sRGB),
               let gradient = CGGradient(
                   colorsSpace: space,
                   colors: [bottomColor.cgColor, topColor.cgColor] as CFArray,
                   locations: [0.0, 1.0]
               ) {
                ctx.drawLinearGradient(
                    gradient,
                    start: CGPoint(x: box.midX, y: box.minY),
                    end: CGPoint(x: box.midX, y: box.maxY),
                    options: []
                )
            }
            ctx.restoreGState()

            borderColor.setStroke()
            squircle.lineWidth = side * 0.006
            squircle.stroke()

            func pt(_ nx: CGFloat, _ ny: CGFloat) -> CGPoint {
                CGPoint(
                    x: box.minX + box.width * nx,
                    y: box.minY + box.height * (1.0 - ny)
                )
            }

            let tip = pt(0.775, 0.265)
            let leftWing = pt(0.185, 0.495)
            let leftInner = pt(0.365, 0.562)
            let foldBottom = pt(0.422, 0.742)
            let foldInner = pt(0.515, 0.648)
            let rightWing = pt(0.678, 0.768)

            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -side * 0.014), blur: side * 0.028, color: NSColor(white: 0, alpha: 0.18).cgColor)
            let mainPath = NSBezierPath()
            mainPath.move(to: tip)
            mainPath.line(to: leftWing)
            mainPath.line(to: leftInner)
            mainPath.line(to: tip)
            mainPath.close()
            mainPath.move(to: tip)
            mainPath.line(to: foldInner)
            mainPath.line(to: rightWing)
            mainPath.line(to: tip)
            mainPath.close()
            planeMain.setFill()
            mainPath.fill()
            ctx.restoreGState()

            let midPath = NSBezierPath()
            midPath.move(to: tip)
            midPath.line(to: leftInner)
            midPath.line(to: foldBottom)
            midPath.line(to: foldInner)
            midPath.close()
            planeFoldMid.setFill()
            midPath.fill()

            let darkPath = NSBezierPath()
            darkPath.move(to: foldBottom)
            darkPath.line(to: leftInner)
            darkPath.line(to: foldInner)
            darkPath.close()
            planeFoldDark.setFill()
            darkPath.fill()

            return true
        }
    }
}

func installAyuAppIcon() {
    AyuAppIcon.install()
}
