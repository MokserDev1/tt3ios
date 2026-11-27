import UIKit
import AVFoundation

protocol AnimationManagerListener: AnyObject {
    func onPreAnimation(_ anim: TomAnimation)
    func onPostAnimation(_ anim: TomAnimation)
}

protocol CaptureListener: AnyObject {
    func onCaptureStart()
    func onCaptureEnd()
    func onCapturePlayStart()
    func onCapturePlayEnd()
    func onCaptureVideoFinish()
}

final class AnimationPlayer: NSObject, AVAudioPlayerDelegate {
    let type: String
    private var configItems: [PlayerFrameItem]
    private let backupItems: [PlayerFrameItem]
    private var scheduledWorkItems: [DispatchWorkItem] = []
    private var finishWorkItem: DispatchWorkItem?
    private var audioPlayers: [AVAudioPlayer] = []
    private weak var target: UIImageView?

    var onPlayFrame: ((String, Int) -> Void)?
    var onPlayUncontrollable: (() -> Void)?
    var onPlayFinish: (() -> Void)?

    init(type: String, items: [PlayerFrameItem]) {
        self.type = type
        self.configItems = items
        self.backupItems = items
        super.init()
    }

    func hideFramesTemporary(start: Int, end: Int) {
        guard start >= 0, start < end, end <= configItems.count else { return }
        configItems.removeSubrange(start..<end)
    }

    private func recoverFrames() {
        configItems = backupItems
    }

    func start(target: UIImageView) {
        stopAnimationOnly()
        stopAudioOnly()
        self.target = target

        var offsetMs = 0
        for (index, item) in configItems.enumerated() {
            let work = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                if let img = ResourceLoader.shared.loadAssetImage(resName: item.resName) {
                    self.target?.image = img
                }
                self.onPlayFrame?(item.resName, index)
                if item.isUncontrollable {
                    self.onPlayUncontrollable?()
                }
                if let audio = item.audioResName, !audio.isEmpty {
                    self.playAudio(resName: audio)
                }
                if index == self.configItems.count - 1 {
                    let finishWork = DispatchWorkItem { [weak self] in
                        self?.onPlayFinish?()
                    }
                    self.finishWorkItem = finishWork
                    DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(item.durationMs), execute: finishWork)
                }
            }
            scheduledWorkItems.append(work)
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(offsetMs), execute: work)
            offsetMs += item.durationMs
        }
    }

    func stop() {
        stopAnimationOnly()
        stopAudioOnly()
        recoverFrames()
    }

    private func stopAnimationOnly() {
        for item in scheduledWorkItems {
            item.cancel()
        }
        scheduledWorkItems.removeAll()
        finishWorkItem?.cancel()
        finishWorkItem = nil
    }

    private func stopAudioOnly() {
        for p in audioPlayers {
            p.delegate = nil
            p.stop()
        }
        audioPlayers.removeAll()
    }

    private func playAudio(resName: String) {
        guard let url = ResourceLoader.shared.audioURL(resName: resName) else { return }
        do {
            let player = try AVAudioPlayer(contentsOf: url)
            player.delegate = self
            player.prepareToPlay()
            player.play()
            audioPlayers.append(player)
        } catch {
            print("[AnimationPlayer] Audio error for \(resName): \(error)")
        }
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        audioPlayers.removeAll { $0 === player }
    }

    func audioFrameRes() -> String? {
        return configItems.first(where: { !($0.audioResName ?? "").isEmpty })?.resName
    }

    func audioRes() -> String? {
        return configItems.first(where: { !($0.audioResName ?? "").isEmpty })?.audioResName
    }

    func frameIndex(of frame: String) -> Int {
        return configItems.firstIndex(where: { $0.resName == frame }) ?? -1
    }
}

final class TomAnimation {
    let desc: AnimationDesc
    let gestures: [GestureDesc]
    let conditions: [ConditionDesc]
    let player: AnimationPlayer

    private(set) var isRunning = false
    private(set) var isControllable = true
    private(set) var playFrame = -1

    var onPlayFrame: ((TomAnimation, String, Int) -> Void)?
    var onPlayFinish: ((TomAnimation) -> Void)?

    init(desc: AnimationDesc, gestures: [GestureDesc], conditions: [ConditionDesc], player: AnimationPlayer) {
        self.desc = desc
        self.gestures = gestures
        self.conditions = conditions
        self.player = player

        player.onPlayFrame = { [weak self] resName, frame in
            guard let self = self else { return }
            self.playFrame = frame
            self.onPlayFrame?(self, resName, frame)
        }
        player.onPlayUncontrollable = { [weak self] in
            self?.isControllable = false
        }
        player.onPlayFinish = { [weak self] in
            guard let self = self else { return }
            self.isControllable = true
            self.playFrame = -1
            self.onPlayFinish?(self)
        }
    }

    var type: String { desc.type }
    var theme: String { desc.theme }
    var isFreeTime: Bool { desc.isFreeTime }
    var isStillType: Bool { desc.isStillType }
    var isRecordType: Bool { desc.isRecordType }
    var isTalkType: Bool { desc.isTalkType }

    func play(target: UIImageView) {
        isRunning = true
        isControllable = true
        playFrame = -1
        player.start(target: target)
    }

    func stop() {
        isRunning = false
        isControllable = true
        player.stop()
    }

    func randomFriendType() -> String? {
        guard !desc.friendTypes.isEmpty else { return nil }
        return desc.friendTypes.randomElement()
    }

    func checkConditions(manager: AnimationManager) -> Bool {
        if conditions.isEmpty { return true }
        let prePass = conditions.filter { $0.isPrePass }
        let optionalPass = conditions.filter { !$0.isPrePass }

        for c in prePass {
            if !evaluateCondition(c, manager: manager) { return false }
        }
        if optionalPass.isEmpty { return true }
        for c in optionalPass {
            if evaluateCondition(c, manager: manager) { return true }
        }
        return false
    }

    private func evaluateCondition(_ c: ConditionDesc, manager: AnimationManager) -> Bool {
        let rawResult: Bool
        let className = c.type.components(separatedBy: ".").last ?? c.type

        switch className {
        case "LastCertainAnimRunningCondition":
            let targetType = c.data.first ?? ""
            if let cur = manager.currentAnim, cur.isRunning, cur.type == targetType {
                rawResult = true
            } else {
                rawResult = false
            }

        case "LastCertainAnimsRunnedCondition":
            let size = Int(c.data.first ?? "0") ?? 0
            let types = Set(c.data.dropFirst())
            let history = manager.nonStillAnimHistory()
            if history.count < size {
                rawResult = false
            } else {
                rawResult = history.suffix(size).allSatisfy { types.contains($0.type) }
            }

        case "LastCertainAnimsRunnedMinTimesCondition":
            let size = Int(c.data.first ?? "0") ?? 0
            let minTimes = c.data.count > 1 ? (Int(c.data[1]) ?? 0) : 0
            let types = Set(c.data.dropFirst(2))
            let history = manager.nonStillAnimHistory()
            if history.count < size {
                rawResult = false
            } else {
                let count = history.suffix(size).filter { types.contains($0.type) }.count
                rawResult = count >= minTimes
            }

        case "LastCertainAnimsRunnedWithinCertainDurationCondition":
            let size = Int(c.data.first ?? "0") ?? 0
            let maxDurationMs = c.data.count > 1 ? (Double(c.data[1]) ?? 0) : 0
            let types = Set(c.data.dropFirst(2))
            let history = manager.nonStillAnimHistory()
            let times = manager.nonStillAnimStartTimeHistory()
            if history.count < size || times.count < size {
                rawResult = false
            } else {
                let recentAnims = Array(history.suffix(size))
                let recentTimes = Array(times.suffix(size))
                let allMatch = recentAnims.allSatisfy { types.contains($0.type) }
                let spanMs = (recentTimes.last! - recentTimes.first!) * 1000.0
                rawResult = allMatch && spanMs <= maxDurationMs
            }

        case "LastCertainAnimsRunnedWithoutNumConstraintCondition":
            let types = Set(c.data)
            let history = manager.nonStillAnimHistory()
            if history.count < types.count {
                rawResult = false
            } else {
                var matched = Set<String>()
                var found = false
                for anim in history.reversed() {
                    if !types.contains(anim.type) { break }
                    matched.insert(anim.type)
                    if matched.count == types.count {
                        found = true
                        break
                    }
                }
                rawResult = found
            }

        default:
            rawResult = true
        }

        return c.isReverseCheck ? !rawResult : rawResult
    }
}

final class AnimationManager {
    static let shared = AnimationManager()

    private(set) var animations: [TomAnimation] = []
    private var freeTimeAnims: [TomAnimation] = []
    private var unFreeTimeAnims: [TomAnimation] = []
    private var candidateFreeTimeAnims: [TomAnimation] = []
    private var themeStillAnims: [String: TomAnimation] = [:]

    private(set) var recordAnimType: String?
    private(set) var talkAnimType: String?
    var currentTheme: String = "default"

    weak var targetView: UIImageView?
    weak var listener: AnimationManagerListener?
    weak var captureListener: CaptureListener?

    private(set) var currentAnim: TomAnimation?
    private var animHistory: [TomAnimation] = []
    private var animStartTimeHistory: [TimeInterval] = []
    private var freeTimeWorkItem: DispatchWorkItem?
    private var isWatchAnimations = true

    // Voice & Capture state
    private var isToResumeRecordAfterAnimFinish = false
    private(set) var isCapture = false
    private(set) var isCapturePlay = false
    var isConvertingCaptureVideo = false

    private(set) var captureAnimTypes: [String] = []
    private(set) var captureAnimStartTimes: [TimeInterval] = []
    private(set) var captureFrames: [String] = []
    private(set) var captureFrameTypes: [String] = []
    private(set) var captureAudioFiles: [URL] = []
    private(set) var captureAudioStartTimes: [TimeInterval] = []
    private(set) var captureAudioEndTimes: [TimeInterval] = []
    private var captureFirstAnim: TomAnimation?
    private var captureFirstFrame: Int = 0
    private var captureEndTime: TimeInterval = 0
    private var capturePlayWorkItems: [DispatchWorkItem] = []
    private var recordFileBeforeCapture: URL?
    var captureVideoURL: URL?

    private init() {
        loadConfigs()
    }

    private func loadConfigs() {
        let items = XMLConfigParser.parseAnimationConfig()
        for item in items {
            let playerFrames = item.animation.resName.isEmpty
                ? []
                : XMLConfigParser.parsePlayerConfig(resName: item.animation.resName)
            let player = AnimationPlayer(type: item.animation.type, items: playerFrames)
            let anim = TomAnimation(
                desc: item.animation,
                gestures: item.gestures,
                conditions: item.conditionDescs,
                player: player
            )
            anim.onPlayFrame = { [weak self] a, resName, _ in
                self?.handlePlayFrame(a, resName: resName)
            }
            anim.onPlayFinish = { [weak self] a in
                self?.handlePlayFinish(a)
            }

            animations.append(anim)
            if anim.isFreeTime {
                freeTimeAnims.append(anim)
            } else {
                unFreeTimeAnims.append(anim)
            }
            if anim.isRecordType { recordAnimType = anim.type }
            if anim.isTalkType { talkAnimType = anim.type }
            if anim.isStillType && themeStillAnims[anim.theme] == nil {
                themeStillAnims[anim.theme] = anim
            }
        }
    }

    func animation(ofType type: String) -> TomAnimation? {
        return animations.first { $0.type == type }
    }

    func animation(for gesture: DetectedGesture) -> (TomAnimation, GestureDesc)? {
        for anim in unFreeTimeAnims {
            guard anim.theme == currentTheme else { continue }
            for g in anim.gestures {
                if g.contains(type: gesture.type),
                   g.contains(rect: gesture.rect),
                   anim.checkConditions(manager: self) {
                    return (anim, g)
                }
            }
        }
        return nil
    }

    func playGesture(_ gesture: DetectedGesture) {
        guard let (anim, baseG) = animation(for: gesture) else { return }
        var dirG = baseG
        dirG.type = gesture.type
        GestureDetector.shared.directionBaseGesture = dirG
        play(anim)
    }

    func playAnimType(_ type: String) {
        guard let anim = animation(ofType: type) else { return }
        currentTheme = anim.theme
        play(anim)
    }

    func playFreeTime() {
        var attempts = 0
        while attempts < 50 {
            attempts += 1
            if candidateFreeTimeAnims.isEmpty {
                candidateFreeTimeAnims = freeTimeAnims.filter { $0.theme == currentTheme }
                if candidateFreeTimeAnims.isEmpty { return }
            }
            let idx = Int.random(in: 0..<candidateFreeTimeAnims.count)
            let anim = candidateFreeTimeAnims.remove(at: idx)
            if anim.theme == currentTheme && anim.checkConditions(manager: self) {
                play(anim)
                return
            }
        }
    }

    func playStill(theme: String) {
        if let anim = themeStillAnims[theme] {
            play(anim)
        }
    }

    private func play(_ anim: TomAnimation) {
        if isCapturePlay {
            if playCheck(anim) {
                currentAnim = anim
            }
            return
        }
        guard currentAnim == nil || currentAnim!.isControllable else { return }
        if playCheck(anim) {
            if let prev = currentAnim, prev.isTalkType, !anim.isTalkType {
                VoiceRecorder.shared.stopPlayback()
                isToResumeRecordAfterAnimFinish = true
                if isCapture {
                    captureAudioEndTimes.append(Date().timeIntervalSince1970)
                }
            }
            if isCapture {
                captureAnimTypes.append(anim.type)
                captureAnimStartTimes.append(Date().timeIntervalSince1970)
            }
            currentAnim = anim
        }
    }

    private func playCheck(_ anim: TomAnimation) -> Bool {
        guard let target = targetView else { return false }
        if !anim.isStillType {
            freeTimeWorkItem?.cancel()
            freeTimeWorkItem = nil
        }
        if let prev = currentAnim {
            prev.stop()
            listener?.onPostAnimation(prev)
        }
        listener?.onPreAnimation(anim)
        anim.play(target: target)
        animHistory.append(anim)
        animStartTimeHistory.append(Date().timeIntervalSince1970)
        return true
    }

    func stopCurrentAnim() {
        freeTimeWorkItem?.cancel()
        freeTimeWorkItem = nil
        currentAnim?.stop()
        currentAnim = nil
    }

    func clearAnimHistory() {
        animHistory.removeAll()
        animStartTimeHistory.removeAll()
    }

    func nonStillAnimHistory() -> [TomAnimation] {
        return animHistory.filter { !$0.isStillType }
    }

    func nonStillAnimStartTimeHistory() -> [TimeInterval] {
        var result: [TimeInterval] = []
        for (i, a) in animHistory.enumerated() where !a.isStillType {
            if i < animStartTimeHistory.count {
                result.append(animStartTimeHistory[i])
            }
        }
        return result
    }

    private func handlePlayFrame(_ anim: TomAnimation, resName: String) {
        if isCapture {
            captureFrames.append(resName)
            captureFrameTypes.append(anim.type)
        }
    }

    private func handlePlayFinish(_ anim: TomAnimation) {
        guard isWatchAnimations else { return }
        currentAnim = nil
        listener?.onPostAnimation(anim)

        if let nextType = anim.randomFriendType(), anim.isRunning {
            playAnimType(nextType)
            return
        }

        if isToResumeRecordAfterAnimFinish {
            isToResumeRecordAfterAnimFinish = false
            VoiceRecorder.shared.resumeMonitoring(after: 1.0)
        }

        if anim.isRunning {
            if anim.isRecordType || anim.isTalkType {
                play(anim)
            } else {
                playStill(theme: anim.theme)
                let work = DispatchWorkItem { [weak self] in
                    self?.playFreeTime()
                }
                freeTimeWorkItem = work
                DispatchQueue.main.async(execute: work)
            }
        }
    }

    // MARK: - Voice Recording Integration

    func startRecord() {
        VoiceRecorder.shared.onRecordStart = { [weak self] in self?.onRecordStart() }
        VoiceRecorder.shared.onRecording = { [weak self] in self?.onRecording() }
        VoiceRecorder.shared.onRecordFinish = { [weak self] url in self?.onRecordFinish(url) }
        VoiceRecorder.shared.onPlayRecordFinish = { [weak self] url in self?.onPlayRecordFinish(url) }
        VoiceRecorder.shared.startMonitoring()
    }

    func stopRecord() {
        VoiceRecorder.shared.stopMonitoring()
    }

    func stopPlayRecord() {
        VoiceRecorder.shared.stopPlayback()
    }

    private func onRecordStart() {
        if let cur = currentAnim, (cur.type == "yawn" || (!cur.isFreeTime && !cur.isStillType)) {
            isToResumeRecordAfterAnimFinish = true
            return
        }
        VoiceRecorder.shared.resumeMonitoring(after: 0.1)
        isToResumeRecordAfterAnimFinish = false
        freeTimeWorkItem?.cancel()
        if let recType = recordAnimType {
            playAnimType(recType)
        }
    }

    private func onRecording() {
        if let cur = currentAnim, cur.isRecordType {
            VoiceRecorder.shared.resumeMonitoring(after: 0.1)
            isToResumeRecordAfterAnimFinish = false
        } else {
            isToResumeRecordAfterAnimFinish = true
        }
    }

    private func onRecordFinish(_ fileURL: URL) {
        if let cur = currentAnim, cur.isRecordType {
            isToResumeRecordAfterAnimFinish = false
            if isCapture {
                captureAudioFiles.append(fileURL)
                captureAudioStartTimes.append(Date().timeIntervalSince1970)
            } else {
                recordFileBeforeCapture = fileURL
            }
            VoiceRecorder.shared.play(url: fileURL)
            if let talkType = talkAnimType {
                playAnimType(talkType)
            }
        } else {
            isToResumeRecordAfterAnimFinish = true
        }
    }

    private func onPlayRecordFinish(_ fileURL: URL) {
        if isCapture {
            captureAudioEndTimes.append(Date().timeIntervalSince1970)
        } else {
            try? FileManager.default.removeItem(at: fileURL)
        }
        VoiceRecorder.shared.resumeMonitoring(after: 0.1)
        isToResumeRecordAfterAnimFinish = false
        playFreeTime()
    }

    // MARK: - Capture & Video Export

    func startCapture() {
        captureAnimTypes.removeAll()
        captureAnimStartTimes.removeAll()
        captureFrames.removeAll()
        captureFrameTypes.removeAll()
        captureAudioFiles.removeAll()
        captureAudioStartTimes.removeAll()
        captureAudioEndTimes.removeAll()
        captureVideoURL = nextCaptureVideoURL()

        if let cur = currentAnim {
            captureFirstAnim = cur
            captureFirstFrame = max(0, cur.playFrame)
            captureAnimTypes.append(cur.type)
            captureAnimStartTimes.append(Date().timeIntervalSince1970)
        } else {
            captureFirstAnim = nil
            captureFirstFrame = 0
        }
        isCapture = true
        isCapturePlay = false
        captureListener?.onCaptureStart()
    }

    func stopCapture() {
        playFreeTime()
        isCapture = false
        captureEndTime = Date().timeIntervalSince1970

        if captureAudioEndTimes.count == captureAudioStartTimes.count + 1,
           let preFile = recordFileBeforeCapture,
           let firstAnimStart = captureAnimStartTimes.first,
           let firstAudioEnd = captureAudioEndTimes.first {
            captureAudioStartTimes.insert(firstAnimStart, at: 0)
            if let trimmed = VideoExporter.trimRecordedWav(
                url: preFile,
                keepTrailingSeconds: max(0, firstAudioEnd - firstAnimStart)
            ) {
                captureAudioFiles.insert(trimmed, at: 0)
            }
        }

        isWatchAnimations = false
        GestureDetector.shared.isWatchGesture = false
        stopRecord()
        captureListener?.onCaptureEnd()
    }

    func playCapture() {
        guard !captureAnimTypes.isEmpty, let t0 = captureAnimStartTimes.first else {
            captureListener?.onCapturePlayEnd()
            return
        }
        isCapturePlay = true
        capturePlayWorkItems.removeAll()
        captureListener?.onCapturePlayStart()

        if let first = captureFirstAnim, captureFirstFrame > 0 {
            first.player.hideFramesTemporary(start: 0, end: captureFirstFrame)
        }

        for (i, type) in captureAnimTypes.enumerated() {
            let delay = max(0, captureAnimStartTimes[i] - t0)
            let work = DispatchWorkItem { [weak self] in
                self?.playAnimType(type)
            }
            capturePlayWorkItems.append(work)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }

        for (i, url) in captureAudioFiles.enumerated() {
            let delay = max(0, captureAudioStartTimes[i] - t0)
            let work = DispatchWorkItem {
                VoiceRecorder.shared.play(url: url)
            }
            capturePlayWorkItems.append(work)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }

        for endT in captureAudioEndTimes {
            let delay = max(0, endT - t0)
            let work = DispatchWorkItem {
                VoiceRecorder.shared.stopPlayback()
            }
            capturePlayWorkItems.append(work)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
        }

        let totalDuration = max(0.2, captureEndTime - t0)
        let endWork = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            self.currentAnim?.stop()
            VoiceRecorder.shared.stopPlayback()
            self.isCapturePlay = false
            self.captureListener?.onCapturePlayEnd()
        }
        capturePlayWorkItems.append(endWork)
        DispatchQueue.main.asyncAfter(deadline: .now() + totalDuration, execute: endWork)
    }

    func stopPlayCapture() {
        for item in capturePlayWorkItems {
            item.cancel()
        }
        if let last = capturePlayWorkItems.last {
            DispatchQueue.main.async {
                last.perform()
            }
        } else {
            isCapturePlay = false
            captureListener?.onCapturePlayEnd()
        }
    }

    func recoverAfterCapture() {
        for url in captureAudioFiles {
            try? FileManager.default.removeItem(at: url)
        }
        captureAudioFiles.removeAll()
        isWatchAnimations = true
        GestureDetector.shared.isWatchGesture = true
        startRecord()
    }

    func isExistCaptureVideoFile() -> Bool {
        guard let url = captureVideoURL else { return false }
        return FileManager.default.fileExists(atPath: url.path)
    }

    private func nextCaptureVideoURL() -> URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("TalkingTom3", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let df = DateFormatter()
        df.dateFormat = "yyyyMMdd"
        let dateStr = df.string(from: Date())
        var idx = 1
        while true {
            let candidate = dir.appendingPathComponent("TalkingTom3_\(dateStr)_\(idx).mp4")
            if !FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
            idx += 1
        }
    }

    func convertCapturedVideo() {
        isConvertingCaptureVideo = true
        let outputURL = captureVideoURL ?? nextCaptureVideoURL()
        captureVideoURL = outputURL
        VideoExporter.shared.exportVideo(
            frames: captureFrames,
            frameTypes: captureFrameTypes,
            recordedAudios: captureAudioFiles,
            outputURL: outputURL
        ) { [weak self] success in
            DispatchQueue.main.async {
                self?.isConvertingCaptureVideo = false
                if success {
                    self?.captureListener?.onCaptureVideoFinish()
                }
            }
        }
    }

    func stopConvertCapturedVideo() {
        if isConvertingCaptureVideo {
            isConvertingCaptureVideo = false
            captureListener = nil
            VideoExporter.shared.cancel()
        }
    }
}
