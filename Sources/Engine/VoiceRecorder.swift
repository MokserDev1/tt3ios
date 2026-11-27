import Foundation
import AVFoundation

final class VoiceRecorder: NSObject, AVAudioPlayerDelegate {
    static let shared = VoiceRecorder()

    var onRecordStart: (() -> Void)?
    var onRecording: (() -> Void)?
    var onRecordFinish: ((URL) -> Void)?
    var onPlayRecordFinish: ((URL) -> Void)?

    private let sampleRate: Double = 22050
    private let voiceSpeed: Double = 1.35
    private let voiceGain: Int32 = 3
    private let lowThresholdDb: Float = -34.0
    private let minValidFrames = 2
    private let maxProtectQuietFrames = 5

    private var engine: AVAudioEngine?
    private var isMonitoring = false
    private var isPausedForCallback = false
    private var isCapturingSpeech = false
    private var validCount = 0
    private var quietCount = 0
    private var pcmBuffer = Data()
    private var preBuffer: [Data] = []
    private let maxPreBuffers = 5

    private var audioPlayer: AVAudioPlayer?
    private var currentPlayingURL: URL?

    private let recordDir: URL = {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("TomAudio", isDirectory: true)
        try? FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        return tmp
    }()

    private override init() {
        super.init()
    }

    func startMonitoring() {
        guard !isMonitoring else { return }
        AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
            guard granted else { return }
            DispatchQueue.main.async {
                self?.beginEngine()
            }
        }
    }

    private func beginEngine() {
        guard !isMonitoring else { return }
        let engine = AVAudioEngine()
        let input = engine.inputNode
        let hwFormat = input.outputFormat(forBus: 0)
        guard hwFormat.sampleRate > 0, hwFormat.channelCount > 0 else { return }

        guard let targetFormat = AVAudioFormat(
            commonFormat: .pcmFormatInt16,
            sampleRate: sampleRate,
            channels: 1,
            interleaved: true
        ) else { return }

        guard let converter = AVAudioConverter(from: hwFormat, to: targetFormat) else { return }

        input.installTap(onBus: 0, bufferSize: 2048, format: hwFormat) { [weak self] buffer, _ in
            self?.processInputBuffer(buffer, converter: converter, targetFormat: targetFormat)
        }

        do {
            try engine.start()
            self.engine = engine
            self.isMonitoring = true
            self.isPausedForCallback = false
        } catch {
            print("[VoiceRecorder] Engine start error: \(error)")
        }
    }

    func stopMonitoring() {
        guard isMonitoring else { return }
        isMonitoring = false
        isCapturingSpeech = false
        engine?.inputNode.removeTap(onBus: 0)
        engine?.stop()
        engine = nil
        pcmBuffer.removeAll()
        preBuffer.removeAll()
    }

    func resumeMonitoring(after delay: TimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.isPausedForCallback = false
        }
    }

    private func processInputBuffer(
        _ buffer: AVAudioPCMBuffer,
        converter: AVAudioConverter,
        targetFormat: AVAudioFormat
    ) {
        guard isMonitoring, !isPausedForCallback else { return }

        let ratio = targetFormat.sampleRate / buffer.format.sampleRate
        let capacity = AVAudioFrameCount(Double(buffer.frameLength) * ratio) + 32
        guard let outBuffer = AVAudioPCMBuffer(pcmFormat: targetFormat, frameCapacity: capacity) else { return }

        var error: NSError?
        var consumed = false
        converter.convert(to: outBuffer, error: &error) { _, outStatus in
            if consumed {
                outStatus.pointee = .noDataNow
                return nil
            }
            consumed = true
            outStatus.pointee = .haveData
            return buffer
        }
        guard error == nil, outBuffer.frameLength > 0, let int16Ptr = outBuffer.int16ChannelData?[0] else { return }

        let sampleCount = Int(outBuffer.frameLength)
        var sumSq: Double = 0
        for i in 0..<sampleCount {
            let s = Double(int16Ptr[i]) / 32768.0
            sumSq += s * s
        }
        let rms = sqrt(sumSq / Double(max(1, sampleCount)))
        let db = Float(20.0 * log10(max(rms, 1e-7)))
        let chunk = Data(bytes: int16Ptr, count: sampleCount * 2)

        if db >= lowThresholdDb {
            quietCount = 0
            validCount += 1
            if !isCapturingSpeech {
                preBuffer.append(chunk)
                if preBuffer.count > maxPreBuffers {
                    preBuffer.removeFirst()
                }
                if validCount >= minValidFrames {
                    isCapturingSpeech = true
                    pcmBuffer.removeAll()
                    for pre in preBuffer { pcmBuffer.append(pre) }
                    preBuffer.removeAll()
                    DispatchQueue.main.async { [weak self] in
                        self?.onRecordStart?()
                    }
                }
            } else {
                pcmBuffer.append(chunk)
                DispatchQueue.main.async { [weak self] in
                    self?.onRecording?()
                }
            }
        } else {
            validCount = 0
            if isCapturingSpeech {
                pcmBuffer.append(chunk)
                quietCount += 1
                if quietCount >= maxProtectQuietFrames {
                    isCapturingSpeech = false
                    quietCount = 0
                    isPausedForCallback = true
                    let captured = pcmBuffer
                    pcmBuffer.removeAll()
                    finalizeWav(from: captured)
                }
            } else {
                preBuffer.append(chunk)
                if preBuffer.count > maxPreBuffers {
                    preBuffer.removeFirst()
                }
            }
        }
    }

    private func finalizeWav(from rawPCM: Data) {
        let url = recordDir.appendingPathComponent("\(Int(Date().timeIntervalSince1970 * 1000)).wav")
        let speedPCM = resampleSpeedAndGain(rawPCM: rawPCM, speed: voiceSpeed, gain: voiceGain)
        let wav = Self.buildWavData(pcm: speedPCM, sampleRate: UInt32(sampleRate))
        do {
            try wav.write(to: url)
            DispatchQueue.main.async { [weak self] in
                self?.onRecordFinish?(url)
            }
        } catch {
            print("[VoiceRecorder] Write wav error: \(error)")
            isPausedForCallback = false
        }
    }

    private func resampleSpeedAndGain(rawPCM: Data, speed: Double, gain: Int32) -> Data {
        let sampleCount = rawPCM.count / 2
        guard sampleCount > 0 else { return Data() }
        var out = Data()
        out.reserveCapacity(rawPCM.count)

        rawPCM.withUnsafeBytes { rawPtr in
            let samples = rawPtr.bindMemory(to: Int16.self)
            var outIndex = 0
            var srcIndex = 0
            while srcIndex < sampleCount {
                let amplified = Int32(samples[srcIndex]) * gain
                let clamped = Int16(max(Int32(Int16.min), min(Int32(Int16.max), amplified)))
                var le = clamped.littleEndian
                withUnsafeBytes(of: &le) { out.append(contentsOf: $0) }
                outIndex += 1
                srcIndex = Int(Double(outIndex) * speed)
            }
        }
        return out
    }

    static func buildWavData(pcm: Data, sampleRate: UInt32) -> Data {
        var header = Data()
        let dataSize = UInt32(pcm.count)
        let chunkSize = dataSize + 36
        let byteRate = sampleRate * 2
        let blockAlign: UInt16 = 2
        let bitsPerSample: UInt16 = 16

        func appendU32(_ v: UInt32) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { header.append(contentsOf: $0) }
        }
        func appendU16(_ v: UInt16) {
            var le = v.littleEndian
            withUnsafeBytes(of: &le) { header.append(contentsOf: $0) }
        }

        header.append("RIFF".data(using: .ascii)!)
        appendU32(chunkSize)
        header.append("WAVE".data(using: .ascii)!)
        header.append("fmt ".data(using: .ascii)!)
        appendU32(16)
        appendU16(1)
        appendU16(1)
        appendU32(sampleRate)
        appendU32(byteRate)
        appendU16(blockAlign)
        appendU16(bitsPerSample)
        header.append("data".data(using: .ascii)!)
        appendU32(dataSize)
        header.append(pcm)
        return header
    }

    func play(url: URL) {
        stopPlayback()
        do {
            let p = try AVAudioPlayer(contentsOf: url)
            p.delegate = self
            p.prepareToPlay()
            p.play()
            audioPlayer = p
            currentPlayingURL = url
        } catch {
            print("[VoiceRecorder] Playback error: \(error)")
        }
    }

    func stopPlayback() {
        audioPlayer?.delegate = nil
        audioPlayer?.stop()
        audioPlayer = nil
        currentPlayingURL = nil
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let finishedURL = currentPlayingURL
        audioPlayer = nil
        currentPlayingURL = nil
        if let url = finishedURL {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.onPlayRecordFinish?(url)
            }
        }
    }
}
