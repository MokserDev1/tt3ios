import UIKit
import AVFoundation

final class VideoExporter {
    static let shared = VideoExporter()

    private var isCancelled = false
    private let exportQueue = DispatchQueue(label: "com.oooo3d.talkingtom.videoexport", qos: .userInitiated)

    private init() {}

    func cancel() {
        isCancelled = true
    }

    static func trimRecordedWav(url: URL, keepTrailingSeconds: TimeInterval) -> URL? {
        guard let data = try? Data(contentsOf: url), data.count > 44 else { return nil }
        let pcm = data.subdata(in: 44..<data.count)
        let bytesPerSecond = 44100 // 22050 Hz * 2 bytes
        let keepBytes = min(pcm.count, Int(keepTrailingSeconds * Double(bytesPerSecond)))
        let startOffset = max(0, ((pcm.count - keepBytes) / 256) * 256)
        let trimmedPCM = pcm.subdata(in: startOffset..<pcm.count)
        let outURL = URL(fileURLWithPath: url.path + "_trim.wav")
        let wav = VoiceRecorder.buildWavData(pcm: trimmedPCM, sampleRate: 22050)
        do {
            try wav.write(to: outURL)
            return outURL
        } catch {
            return nil
        }
    }

    func exportVideo(
        frames: [String],
        frameTypes: [String],
        recordedAudios: [URL],
        outputURL: URL,
        completion: @escaping (Bool) -> Void
    ) {
        isCancelled = false
        exportQueue.async { [weak self] in
            guard let self = self else { return }
            let ok = self.renderMP4(
                frames: frames,
                frameTypes: frameTypes,
                recordedAudios: recordedAudios,
                outputURL: outputURL
            )
            completion(ok && !self.isCancelled)
        }
    }

    private func renderMP4(
        frames: [String],
        frameTypes: [String],
        recordedAudios: [URL],
        outputURL: URL
    ) -> Bool {
        try? FileManager.default.removeItem(at: outputURL)
        let width = 480
        let height = 800
        let fps: Int32 = 10 // 100ms per frame

        guard let writer = try? AVAssetWriter(outputURL: outputURL, fileType: .mp4) else {
            return false
        }

        let videoSettings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height
        ]
        let videoInput = AVAssetWriterInput(mediaType: .video, outputSettings: videoSettings)
        videoInput.expectsMediaDataInRealTime = false

        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: videoInput,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height
            ]
        )

        guard writer.canAdd(videoInput) else { return false }
        writer.add(videoInput)

        // Build mixed audio track as temporary WAV if possible
        let audioFileURL = buildMixedAudioWav(frames: frames, frameTypes: frameTypes, recordedAudios: recordedAudios)
        var audioReader: AVAssetReader?
        var audioReaderOutput: AVAssetReaderTrackOutput?
        var audioWriterInput: AVAssetWriterInput?

        if let audioURL = audioFileURL {
            let asset = AVURLAsset(url: audioURL)
            if let track = asset.tracks(withMediaType: .audio).first,
               let reader = try? AVAssetReader(asset: asset) {
                let outputSettings: [String: Any] = [
                    AVFormatIDKey: kAudioFormatLinearPCM,
                    AVSampleRateKey: 22050,
                    AVNumberOfChannelsKey: 1,
                    AVLinearPCMBitDepthKey: 16,
                    AVLinearPCMIsFloatKey: false,
                    AVLinearPCMIsBigEndianKey: false,
                    AVLinearPCMIsNonInterleaved: false
                ]
                let readerOut = AVAssetReaderTrackOutput(track: track, outputSettings: outputSettings)
                if reader.canAdd(readerOut) {
                    reader.add(readerOut)
                    let aacSettings: [String: Any] = [
                        AVFormatIDKey: kAudioFormatMPEG4AAC,
                        AVSampleRateKey: 22050,
                        AVNumberOfChannelsKey: 1,
                        AVEncoderBitRateKey: 64000
                    ]
                    let aInput = AVAssetWriterInput(mediaType: .audio, outputSettings: aacSettings)
                    aInput.expectsMediaDataInRealTime = false
                    if writer.canAdd(aInput) {
                        writer.add(aInput)
                        audioReader = reader
                        audioReaderOutput = readerOut
                        audioWriterInput = aInput
                    }
                }
            }
        }

        guard writer.startWriting() else { return false }
        writer.startSession(atSourceTime: .zero)

        // Append all video frames + 15 outro frames of welcome_jpg
        var allImages: [UIImage] = []
        for frameName in frames {
            if isCancelled { break }
            if let img = ResourceLoader.shared.loadAssetImage(resName: frameName) {
                allImages.append(img)
            }
        }
        if let outro = ResourceLoader.shared.loadDrawable(named: "welcome_jpg") ?? ResourceLoader.shared.loadDrawable(named: "welcome") {
            for _ in 0..<15 {
                allImages.append(outro)
            }
        }

        let group = DispatchGroup()

        group.enter()
        let vQueue = DispatchQueue(label: "com.oooo3d.talkingtom.vwrite")
        var frameIdx = 0
        videoInput.requestMediaDataWhenReady(on: vQueue) { [weak self] in
            while videoInput.isReadyForMoreMediaData {
                if self?.isCancelled == true || frameIdx >= allImages.count {
                    videoInput.markAsFinished()
                    group.leave()
                    return
                }
                let time = CMTime(value: CMTimeValue(frameIdx), timescale: fps)
                if let pb = Self.pixelBuffer(from: allImages[frameIdx], width: width, height: height) {
                    adaptor.append(pb, withPresentationTime: time)
                }
                frameIdx += 1
            }
        }

        if let aReader = audioReader, let aOut = audioReaderOutput, let aIn = audioWriterInput {
            aReader.startReading()
            group.enter()
            let aQueue = DispatchQueue(label: "com.oooo3d.talkingtom.awrite")
            aIn.requestMediaDataWhenReady(on: aQueue) { [weak self] in
                while aIn.isReadyForMoreMediaData {
                    if self?.isCancelled == true {
                        aIn.markAsFinished()
                        group.leave()
                        return
                    }
                    if let sample = aOut.copyNextSampleBuffer() {
                        aIn.append(sample)
                    } else {
                        aIn.markAsFinished()
                        group.leave()
                        return
                    }
                }
            }
        }

        group.wait()

        if isCancelled {
            writer.cancelWriting()
            return false
        }

        let finishSem = DispatchSemaphore(value: 0)
        writer.finishWriting {
            finishSem.signal()
        }
        finishSem.wait()
        if let aUrl = audioFileURL {
            try? FileManager.default.removeItem(at: aUrl)
        }
        return writer.status == .completed
    }

    private func buildMixedAudioWav(
        frames: [String],
        frameTypes: [String],
        recordedAudios: [URL]
    ) -> URL? {
        guard !frames.isEmpty else { return nil }
        var wholePCM = Data()
        var recIdx = 0

        // Group consecutive frames by animation type
        var i = 0
        while i < frames.count {
            let type = frameTypes[i]
            var j = i + 1
            while j < frames.count && frameTypes[j] == type {
                j += 1
            }
            let segmentFrames = Array(frames[i..<j])
            let durationSec = Double(segmentFrames.count) * 0.1

            if type == AnimationManager.shared.talkAnimType, recIdx < recordedAudios.count {
                let url = recordedAudios[recIdx]
                recIdx += 1
                appendWavBody(from: url, maxDurationSec: durationSec, into: &wholePCM)
            } else if let anim = AnimationManager.shared.animation(ofType: type),
                      let audioRes = anim.player.audioRes(),
                      let audioURL = ResourceLoader.shared.audioURL(resName: audioRes) {
                let frameRes = anim.player.audioFrameRes() ?? ""
                let audioIndex = max(0, segmentFrames.firstIndex(of: frameRes) ?? 0)
                if audioIndex > 0 {
                    appendSilence(seconds: Double(audioIndex) * 0.1, into: &wholePCM)
                }
                let availSec = Double(segmentFrames.count - audioIndex) * 0.1
                appendWavBody(from: audioURL, maxDurationSec: availSec, into: &wholePCM)
            } else {
                appendSilence(seconds: durationSec, into: &wholePCM)
            }
            i = j
        }

        // 15 outro frames = 1.5s silence
        appendSilence(seconds: 1.5, into: &wholePCM)

        let outURL = FileManager.default.temporaryDirectory.appendingPathComponent("tmp_whole_audio.wav")
        let wav = VoiceRecorder.buildWavData(pcm: wholePCM, sampleRate: 22050)
        do {
            try wav.write(to: outURL)
            return outURL
        } catch {
            return nil
        }
    }

    private func appendWavBody(from url: URL, maxDurationSec: Double, into out: inout Data) {
        guard let data = try? Data(contentsOf: url), data.count > 44 else {
            appendSilence(seconds: maxDurationSec, into: &out)
            return
        }
        let body = data.subdata(in: 44..<data.count)
        let targetBytes = Int(maxDurationSec * 44100.0)
        if body.count >= targetBytes {
            out.append(body.subdata(in: 0..<targetBytes))
        } else {
            out.append(body)
            let pad = targetBytes - body.count
            out.append(Data(count: pad))
        }
    }

    private func appendSilence(seconds: Double, into out: inout Data) {
        let bytes = max(0, Int(seconds * 44100.0))
        out.append(Data(count: bytes))
    }

    private static func pixelBuffer(from image: UIImage, width: Int, height: Int) -> CVPixelBuffer? {
        var pb: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            width,
            height,
            kCVPixelFormatType_32ARGB,
            attrs as CFDictionary,
            &pb
        )
        guard status == kCVReturnSuccess, let buffer = pb else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }

        guard let ctx = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        ) else { return nil }

        ctx.setFillColor(UIColor.black.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        if let cg = image.cgImage {
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return buffer
    }
}
