import AVFoundation
import CoreVideo
import Metal
import RealityKit
import UIKit

/// Errors from photo/clip capture. Top-level (not nested in the main-actor class) so the
/// render-thread writer can use it freely.
enum ARCaptureError: Error, Equatable {
    case busy
    case snapshotFailed
    case unsupportedFormat
    case recordingFailed(String)
    case cancelled
}

/// Captures exactly what the AR view renders — live camera + dish, never the SwiftUI overlays.
/// Photo: `ARView.snapshot`. Clip: frames copied out of RealityKit's post-process callback and
/// encoded to a silent, portrait H.264 .mp4 (~30 fps) — the format every social app accepts.
@MainActor
final class ARCaptureService {
    private weak var arView: ARView?
    private var activeClip: ClipWriter?

    init(arView: ARView) {
        self.arView = arView
    }

    var isRecording: Bool { activeClip != nil }

    func capturePhoto() async throws -> UIImage {
        guard let arView else { throw ARCaptureError.snapshotFailed }
        return try await withCheckedThrowingContinuation { continuation in
            arView.snapshot(saveToHDR: false) { image in
                if let image {
                    continuation.resume(returning: image)
                } else {
                    continuation.resume(throwing: ARCaptureError.snapshotFailed)
                }
            }
        }
    }

    /// Records `duration` seconds of the AR view into `url` and returns it when the file is complete.
    func recordClip(duration: TimeInterval, to url: URL) async throws -> URL {
        guard let arView, activeClip == nil else { throw ARCaptureError.busy }
        try? FileManager.default.removeItem(at: url)

        let writer = ClipWriter(outputURL: url, duration: duration)
        activeClip = writer
        arView.renderCallbacks.postProcess = Self.makePostProcess(for: writer)

        // Watchdog: if frames stop arriving (session paused, app backgrounded), never hang.
        let watchdog = Task {
            try? await Task.sleep(for: .seconds(duration + 4))
            if !Task.isCancelled { writer.cancel() }
        }
        defer {
            watchdog.cancel()
            arView.renderCallbacks.postProcess = nil
            activeClip = nil
        }
        return try await writer.result()
    }

    func cancelRecording() {
        activeClip?.cancel()
    }

    /// Built in a nonisolated context so the closure is not main-actor isolated:
    /// RealityKit calls it on its render thread.
    nonisolated private static func makePostProcess(for writer: ClipWriter) -> (ARView.PostProcessContext) -> Void {
        { context in writer.process(context) }
    }
}

/// Render-thread half of clip recording. Mutable state is guarded by `lock`; AVAssetWriter
/// appends and finishing run on the serial `queue` in GPU-completion order.
private final class ClipWriter: @unchecked Sendable {
    private enum State {
        case waiting, recording, finishing, done
    }

    private let outputURL: URL
    private let duration: TimeInterval
    private let frameInterval: TimeInterval = 1.0 / 30.0
    private let queue = DispatchQueue(label: "com.bernardodr.FoodAR.clip-writer")
    private let lock = NSLock()

    // Guarded by `lock`.
    private var state: State = .waiting
    private var startTime: TimeInterval?
    private var lastFrameTime: TimeInterval = -.infinity
    private var width = 0
    private var height = 0
    private var pixelFormat: MTLPixelFormat = .bgra8Unorm
    private var textureCache: CVMetalTextureCache?
    private var writer: AVAssetWriter?
    private var input: AVAssetWriterInput?
    private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var continuation: CheckedContinuation<URL, Error>?
    private var pendingResult: Result<URL, Error>?

    // Only touched on `queue`.
    private var inputFinished = false

    init(outputURL: URL, duration: TimeInterval) {
        self.outputURL = outputURL
        self.duration = duration
    }

    func result() async throws -> URL {
        try await withCheckedThrowingContinuation { continuation in
            lock.lock()
            if let pendingResult {
                lock.unlock()
                continuation.resume(with: pendingResult)
            } else {
                self.continuation = continuation
                lock.unlock()
            }
        }
    }

    /// Called by RealityKit on its render thread for every frame while recording is active.
    func process(_ context: ARView.PostProcessContext) {
        guard let blit = context.commandBuffer.makeBlitCommandEncoder() else { return }
        // Pass the frame through unchanged — the user keeps seeing the normal AR view.
        blit.copy(from: context.sourceColorTexture, to: context.targetColorTexture)
        encodeFrameIfNeeded(context, blit: blit)
        blit.endEncoding()
    }

    func cancel() {
        lock.lock()
        guard state != .done else {
            lock.unlock()
            return
        }
        state = .done
        let writer = self.writer
        lock.unlock()
        queue.async {
            self.inputFinished = true
            if writer?.status == .writing { writer?.cancelWriting() }
            self.complete(.failure(ARCaptureError.cancelled))
        }
    }

    // MARK: Render thread

    private func encodeFrameIfNeeded(_ context: ARView.PostProcessContext, blit: MTLBlitCommandEncoder) {
        lock.lock()
        defer { lock.unlock() }
        guard state == .waiting || state == .recording else { return }

        let source = context.sourceColorTexture
        if state == .waiting {
            do {
                // H.264 needs even dimensions; drop at most one pixel row/column.
                try setUpWriter(device: context.device,
                                width: source.width & ~1,
                                height: source.height & ~1,
                                format: source.pixelFormat)
            } catch {
                state = .done
                let failure = error
                queue.async { self.complete(.failure(failure)) }
                return
            }
            startTime = context.time
            state = .recording
        }

        guard let startTime else { return }
        let elapsed = context.time - startTime
        if elapsed >= duration {
            state = .finishing
            queue.async { self.finishWriting() }
            return
        }
        guard elapsed - lastFrameTime >= frameInterval * 0.9,
              let adaptor, let input, input.isReadyForMoreMediaData,
              let pool = adaptor.pixelBufferPool, let textureCache else { return }

        var pixelBuffer: CVPixelBuffer?
        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &pixelBuffer) == kCVReturnSuccess,
              let pixelBuffer else { return }
        var cvTexture: CVMetalTexture?
        guard CVMetalTextureCacheCreateTextureFromImage(nil, textureCache, pixelBuffer, nil,
                                                        pixelFormat, width, height, 0, &cvTexture) == kCVReturnSuccess,
              let cvTexture, let destination = CVMetalTextureGetTexture(cvTexture) else { return }

        blit.copy(from: source, sourceSlice: 0, sourceLevel: 0,
                  sourceOrigin: MTLOrigin(x: 0, y: 0, z: 0),
                  sourceSize: MTLSize(width: width, height: height, depth: 1),
                  to: destination, destinationSlice: 0, destinationLevel: 0,
                  destinationOrigin: MTLOrigin(x: 0, y: 0, z: 0))
        lastFrameTime = elapsed

        let presentationTime = CMTime(seconds: elapsed, preferredTimescale: 600)
        context.commandBuffer.addCompletedHandler { _ in
            self.queue.async {
                withExtendedLifetime(cvTexture) {
                    self.append(pixelBuffer, at: presentationTime)
                }
            }
        }
    }

    /// Caller holds `lock`.
    private func setUpWriter(device: MTLDevice, width: Int, height: Int, format: MTLPixelFormat) throws {
        guard width > 0, height > 0, format == .bgra8Unorm || format == .bgra8Unorm_srgb else {
            throw ARCaptureError.unsupportedFormat
        }
        var cache: CVMetalTextureCache?
        guard CVMetalTextureCacheCreate(nil, nil, device, nil, &cache) == kCVReturnSuccess, let cache else {
            throw ARCaptureError.recordingFailed("Couldn't create a texture cache.")
        }
        let writer = try AVAssetWriter(outputURL: outputURL, fileType: .mp4)
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 12_000_000,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel,
                AVVideoExpectedSourceFrameRateKey: 30,
            ] as [String: Any],
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = true
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height,
                kCVPixelBufferMetalCompatibilityKey as String: true,
            ]
        )
        guard writer.canAdd(input) else {
            throw ARCaptureError.recordingFailed("Couldn't configure the video track.")
        }
        writer.add(input)
        guard writer.startWriting() else {
            throw ARCaptureError.recordingFailed(writer.error?.localizedDescription ?? "Couldn't start writing.")
        }
        writer.startSession(atSourceTime: .zero)

        self.width = width
        self.height = height
        self.pixelFormat = format
        self.textureCache = cache
        self.writer = writer
        self.input = input
        self.adaptor = adaptor
    }

    // MARK: Writer queue

    private func append(_ pixelBuffer: CVPixelBuffer, at time: CMTime) {
        guard !inputFinished else { return }
        lock.lock()
        let adaptor = self.adaptor
        let input = self.input
        let writer = self.writer
        lock.unlock()
        guard let adaptor, let input, writer?.status == .writing, input.isReadyForMoreMediaData else { return }
        adaptor.append(pixelBuffer, withPresentationTime: time)
    }

    private func finishWriting() {
        guard !inputFinished else { return }
        inputFinished = true
        lock.lock()
        let writer = self.writer
        let input = self.input
        lock.unlock()
        guard let writer, let input, writer.status == .writing else {
            complete(.failure(ARCaptureError.recordingFailed("The recording didn't start.")))
            return
        }
        input.markAsFinished()
        let url = outputURL
        writer.finishWriting {
            self.lock.lock()
            self.state = .done
            self.lock.unlock()
            if writer.status == .completed {
                self.complete(.success(url))
            } else {
                self.complete(.failure(ARCaptureError.recordingFailed(writer.error?.localizedDescription ?? "Couldn't save the clip.")))
            }
        }
    }

    private func complete(_ result: Result<URL, Error>) {
        lock.lock()
        if let continuation {
            self.continuation = nil
            lock.unlock()
            continuation.resume(with: result)
        } else {
            if pendingResult == nil { pendingResult = result }
            lock.unlock()
        }
    }
}
