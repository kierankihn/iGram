import CaptureExclusion
import InAppSettings
import SwiftSignalKit

private enum AyuStreamerModeHolder {
    static let disposable = MetaDisposable()
}

func installAyuStreamerMode() {
    StreamerModeExclusion.shared.setEnabled(AyuSettingsStore.current.streamerMode)
    let signal = AyuSettingsStore.signal
        |> map { $0.streamerMode }
        |> distinctUntilChanged
        |> deliverOnMainQueue
    AyuStreamerModeHolder.disposable.set(signal.start(next: { enabled in
        StreamerModeExclusion.shared.setEnabled(enabled)
    }))
}
