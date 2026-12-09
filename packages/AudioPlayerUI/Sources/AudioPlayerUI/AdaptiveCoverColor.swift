import Cocoa
import AudioPlayerCore
import ImageDecodeXPC
import InAppSettings
import Postbox
import SwiftSignalKit
import TelegramCore

enum AdaptiveCoverColor {
    static func averageColor(for song: APSongItem) -> Signal<NSColor?, NoError> {
        guard let resource = song.coverResource else {
            return .single(nil)
        }
        let dataSignal = song.account.postbox.mediaBox.resourceData(resource)
            |> filter { $0.complete }
            |> take(1)
            |> deliverOn(Queue(queue: ImageDecodeClient.synchronousQueue))
            |> map { data -> NSColor? in
                guard let bytes = data.read(),
                      let cgImage = isolatedCGImage(data: bytes, maxPixelSize: 64) else {
                    return nil
                }
                return Self.averageColor(from: cgImage)
            }
        let fetchSignal: Signal<Void, NoError>
        if let reference = song.coverFileMediaReference {
            fetchSignal = fetchedMediaResource(
                mediaBox: song.account.postbox.mediaBox,
                userLocation: .other,
                userContentType: .image,
                reference: reference.resourceReference(resource),
                statsCategory: .image
            )
            |> map { _ in Void() }
            |> `catch` { _ in .complete() }
        } else {
            fetchSignal = .complete()
        }
        return Signal { subscriber in
            let fetchDisposable = fetchSignal.start()
            let dataDisposable = dataSignal.start(next: { color in
                subscriber.putNext(color)
                subscriber.putCompletion()
            })
            return ActionDisposable {
                fetchDisposable.dispose()
                dataDisposable.dispose()
            }
        }
    }

    static func hexString(_ color: NSColor, alpha: CGFloat) -> String {
        let srgb = color.usingColorSpace(.sRGB) ?? color
        let r = Int(round(max(0, min(1, srgb.redComponent)) * 255))
        let g = Int(round(max(0, min(1, srgb.greenComponent)) * 255))
        let b = Int(round(max(0, min(1, srgb.blueComponent)) * 255))
        return String(format: "#%02x%02x%02x@%.2f", r, g, b, alpha)
    }

    static func rgbHex(_ color: NSColor) -> String {
        let srgb = color.usingColorSpace(.sRGB) ?? color
        let r = Int(round(max(0, min(1, srgb.redComponent)) * 255))
        let g = Int(round(max(0, min(1, srgb.greenComponent)) * 255))
        let b = Int(round(max(0, min(1, srgb.blueComponent)) * 255))
        return String(format: "#%02x%02x%02x", r, g, b)
    }

    private static func averageColor(from image: CGImage) -> NSColor? {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: 1,
            pixelsHigh: 1,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .calibratedRGB,
            bytesPerRow: 4,
            bitsPerPixel: 32
        ) else {
            return nil
        }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        guard let graphicsContext = NSGraphicsContext(bitmapImageRep: rep) else {
            return nil
        }
        NSGraphicsContext.current = graphicsContext
        graphicsContext.imageInterpolation = .medium
        let cgContext = graphicsContext.cgContext
        cgContext.interpolationQuality = .medium
        cgContext.draw(image, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        guard let color = rep.colorAt(x: 0, y: 0)?.usingColorSpace(.sRGB),
              color.alphaComponent > 0.05 else {
            return nil
        }
        return NSColor(srgbRed: color.redComponent, green: color.greenComponent, blue: color.blueComponent, alpha: 1.0)
    }
}
