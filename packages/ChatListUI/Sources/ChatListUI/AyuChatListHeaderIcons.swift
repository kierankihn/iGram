import Cocoa
import CoreGraphics
import LoomUI

final class AyuChatListHeaderImageSource: LoomImageSource {
    enum Kind: String {
        case ghost
        case streamer
    }

    private static let prefix = "ayu-header:"
    private static let iconSize = CGSize(width: 26, height: 26)

    static func iconName(kind: Kind, active: Bool, colorHex: String) -> String {
        return "\(prefix)\(kind.rawValue):\(active ? "1" : "0"):\(colorHex)"
    }

    func handles(_ name: String) -> Bool {
        return name.hasPrefix(Self.prefix)
    }

    func imageSize(_ name: String, scale: CGFloat) -> CGSize? {
        guard handles(name) else { return nil }
        return Self.iconSize
    }

    func loadImage(_ name: String, size: CGSize, scale: CGFloat, update: @escaping (_ image: CGImage?, _ animated: Bool) -> Void) -> LoomImageRequest? {
        guard handles(name) else { return nil }
        let suffix = String(name.dropFirst(Self.prefix.count))
        let parts = suffix.split(separator: ":", maxSplits: 2).map(String.init)
        guard parts.count == 3, let kind = Kind(rawValue: parts[0]) else {
            update(nil, false)
            return nil
        }
        let active = parts[1] == "1"
        let color = Self.parseHexColor(parts[2])
        let renderScale = max(1, scale)
        let image = Self.renderIcon(kind: kind, active: active, color: color, scale: renderScale)
        update(image, false)
        return nil
    }

    private static func parseHexColor(_ hex: String) -> CGColor {
        let cleaned = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        var rgb: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&rgb)
        let r: CGFloat
        let g: CGFloat
        let b: CGFloat
        let a: CGFloat
        if cleaned.count == 8 {
            r = CGFloat((rgb >> 24) & 0xff) / 255.0
            g = CGFloat((rgb >> 16) & 0xff) / 255.0
            b = CGFloat((rgb >> 8) & 0xff) / 255.0
            a = CGFloat(rgb & 0xff) / 255.0
        } else {
            r = CGFloat((rgb >> 16) & 0xff) / 255.0
            g = CGFloat((rgb >> 8) & 0xff) / 255.0
            b = CGFloat(rgb & 0xff) / 255.0
            a = 1.0
        }
        return NSColor(srgbRed: r, green: g, blue: b, alpha: a).cgColor
    }

    private static func renderIcon(kind: Kind, active: Bool, color: CGColor, scale: CGFloat) -> CGImage? {
        let pixelWidth = Int(ceil(iconSize.width * scale))
        let pixelHeight = Int(ceil(iconSize.height * scale))
        let bytesPerRow = (pixelWidth * 4 + 63) & ~63
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGBitmapInfo.byteOrder32Little.rawValue | CGImageAlphaInfo.premultipliedFirst.rawValue
        guard let ctx = CGContext(
            data: nil,
            width: pixelWidth,
            height: pixelHeight,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: bitmapInfo
        ) else {
            return nil
        }

        ctx.scaleBy(x: scale, y: scale)
        ctx.setAllowsAntialiasing(true)
        ctx.setShouldAntialias(true)

        if active, let badgeColor = color.copy(alpha: 0.14) {
            ctx.setFillColor(badgeColor)
            ctx.fillEllipse(in: CGRect(x: 0.5, y: 0.5, width: 25, height: 25))
        }

        switch kind {
        case .ghost:
            drawGhost(in: ctx, active: active, color: color)
        case .streamer:
            drawStreamer(in: ctx, active: active, color: color)
        }

        return ctx.makeImage()
    }

    private static func drawGhost(in ctx: CGContext, active: Bool, color: CGColor) {
        let body = CGMutablePath()
        body.move(to: CGPoint(x: 6.5, y: 14.0))
        body.addArc(center: CGPoint(x: 13.0, y: 14.0), radius: 6.5, startAngle: .pi, endAngle: 0, clockwise: true)
        body.addLine(to: CGPoint(x: 19.5, y: 6.8))
        body.addLine(to: CGPoint(x: 17.3, y: 8.5))
        body.addLine(to: CGPoint(x: 15.1, y: 6.6))
        body.addLine(to: CGPoint(x: 13.0, y: 8.5))
        body.addLine(to: CGPoint(x: 10.9, y: 6.6))
        body.addLine(to: CGPoint(x: 8.7, y: 8.5))
        body.addLine(to: CGPoint(x: 6.5, y: 6.8))
        body.closeSubpath()

        let leftEye = CGRect(x: 9.5, y: 13.2, width: 2.3, height: 2.3)
        let rightEye = CGRect(x: 14.2, y: 13.2, width: 2.3, height: 2.3)

        if active {
            ctx.setFillColor(color)
            ctx.addPath(body)
            ctx.fillPath()
            ctx.saveGState()
            ctx.setBlendMode(.clear)
            ctx.fillEllipse(in: leftEye)
            ctx.fillEllipse(in: rightEye)
            ctx.restoreGState()
        } else {
            ctx.setStrokeColor(color)
            ctx.setLineWidth(1.5)
            ctx.setLineJoin(.round)
            ctx.setLineCap(.round)
            ctx.addPath(body)
            ctx.strokePath()
            ctx.setFillColor(color)
            ctx.fillEllipse(in: leftEye)
            ctx.fillEllipse(in: rightEye)
        }
    }

    private static func drawStreamer(in ctx: CGContext, active: Bool, color: CGColor) {
        let eye = CGMutablePath()
        eye.move(to: CGPoint(x: 4.8, y: 13.0))
        eye.addQuadCurve(to: CGPoint(x: 21.2, y: 13.0), control: CGPoint(x: 13.0, y: 20.2))
        eye.addQuadCurve(to: CGPoint(x: 4.8, y: 13.0), control: CGPoint(x: 13.0, y: 5.8))
        eye.closeSubpath()

        let pupil = CGRect(x: 10.5, y: 10.5, width: 5.0, height: 5.0)

        if active {
            ctx.setFillColor(color)
            ctx.addPath(eye)
            ctx.fillPath()
            ctx.saveGState()
            ctx.setBlendMode(.clear)
            ctx.fillEllipse(in: pupil)
            ctx.setLineWidth(3.4)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: 6.5, y: 6.5))
            ctx.addLine(to: CGPoint(x: 19.5, y: 19.5))
            ctx.strokePath()
            ctx.restoreGState()
            ctx.setStrokeColor(color)
            ctx.setLineWidth(1.7)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: 6.5, y: 6.5))
            ctx.addLine(to: CGPoint(x: 19.5, y: 19.5))
            ctx.strokePath()
        } else {
            ctx.setStrokeColor(color)
            ctx.setLineWidth(1.5)
            ctx.setLineJoin(.round)
            ctx.setLineCap(.round)
            ctx.addPath(eye)
            ctx.strokePath()
            ctx.strokeEllipse(in: pupil)
            ctx.saveGState()
            ctx.setBlendMode(.clear)
            ctx.setLineWidth(3.0)
            ctx.move(to: CGPoint(x: 6.5, y: 6.5))
            ctx.addLine(to: CGPoint(x: 19.5, y: 19.5))
            ctx.strokePath()
            ctx.restoreGState()
            ctx.setStrokeColor(color)
            ctx.setLineWidth(1.6)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: 6.5, y: 6.5))
            ctx.addLine(to: CGPoint(x: 19.5, y: 19.5))
            ctx.strokePath()
        }
    }
}
