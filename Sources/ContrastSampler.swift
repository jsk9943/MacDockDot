import ScreenCaptureKit

struct ContrastSample {
    let depth: CGFloat
    let brightness: [Double]
    let appearance: Appearance
}

@MainActor
final class ContrastSampler {
    private var schedule = SampleSchedule()
    private var sampling = false
    private var wallpaperSource: DispatchSourceFileSystemObject?
    private var pendingRefresh: DispatchWorkItem?

    func reset() {
        wallpaperSource?.cancel()
        wallpaperSource = nil
        pendingRefresh?.cancel()
        pendingRefresh = nil
        schedule = SampleSchedule()
    }

    // The wallpaper store replaces its index atomically. Observe the directory
    // without reading the index or the wallpaper. If unavailable, keep polling
    // the Dock at its usual interval.
    func observeWallpaper(onChange: @escaping () -> Void) {
        guard wallpaperSource == nil else { return }
        let store = URL.applicationSupportDirectory.appending(path: "com.apple.wallpaper/Store")
        let fd = open(store.path, O_EVTONLY)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd, eventMask: .write, queue: .main)
        source.setCancelHandler { close(fd) }
        source.setEventHandler { [weak self] in
            guard let self else { return }
            self.schedule.wallpaperChanged(at: ProcessInfo.processInfo.systemUptime)
            // Let the Dock start compositing the new background. Coalesce
            // successive writes and use the existing tick for later samples.
            self.pendingRefresh?.cancel()
            let refresh = DispatchWorkItem(block: onChange)
            self.pendingRefresh = refresh
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.15, execute: refresh)
        }
        wallpaperSource = source
        source.activate()
    }

    func invalidateBrightness() { schedule.invalidateBrightness() }

    func begin(at now: Double, policy: TrackingPolicy, tracking: Bool, needsAppearance: Bool,
               revealing: Bool, settled: Bool) -> Bool {
        guard !sampling, !tracking || needsAppearance || schedule.firstAttempt,
              schedule.ready(at: now, policy: policy, revealing: revealing, settled: settled) else { return false }
        sampling = true
        schedule.started(at: now)
        return true
    }

    func finish() { sampling = false }
    func failed(at now: Double) { schedule.failed(at: now) }
    func accept(_ sample: ContrastSample) -> Bool { schedule.succeeded(sample.brightness) }

    // One strip supplies both contrast choices and all native-dot covers.
    func capture(_ row: DockRow, native: CGFloat?, cover: Bool, options: DotOptions,
                 previous: Appearance?) async throws -> ContrastSample {
        let image = try await SCScreenshotManager.captureImage(in: row.strip)
        return try await Task.detached(priority: .utility) {
            guard let pixels = Samples(image: image, rect: row.strip) else { throw CocoaError(.fileReadCorruptFile) }
            let depth = native ?? (cover ? pixels.nativeInset(for: row) : nil) ?? 8
            let brightness = pixels.brightness(row: row, inset: options.inset(from: depth))
            let colors = pixels.appearance(row: row, native: depth, brightness: brightness,
                                           previous: previous, coverNative: cover)
            return ContrastSample(depth: depth, brightness: brightness, appearance: colors)
        }.value
    }
}
