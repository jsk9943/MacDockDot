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

    func reset() { schedule = SampleSchedule() }
    func invalidateBrightness() { schedule.invalidateBrightness() }

    func begin(at now: Double, policy: TrackingPolicy, tracking: Bool, needsAppearance: Bool) -> Bool {
        guard !sampling, !tracking || needsAppearance || schedule.firstAttempt,
              schedule.ready(at: now, policy: policy) else { return false }
        sampling = true
        schedule.started(at: now)
        return true
    }

    func finish() { sampling = false }
    func failed(at now: Double) { schedule.failed(at: now) }
    func accept(_ sample: ContrastSample) { schedule.succeeded(sample.brightness) }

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
