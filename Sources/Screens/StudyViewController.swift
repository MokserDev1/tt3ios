import UIKit
import AVFoundation

final class StudyViewController: StageViewController, AnimationManagerListener {
    private let layout = XMLConfigParser.parseLayout(name: "study")
    private let config = XMLConfigParser.parseStudyConfig()

    private let coreImg = UIImageView()
    private let homeBtn = UIButton(type: .custom)
    private let bgImg = UIImageView()
    private let startBtn = UIButton(type: .custom)
    private let entryImg = UIImageView()
    private let remainderContainer = UIView()
    private let remainderPrefixLabel = UILabel()
    private let remainderTextLabel = UILabel()
    private let remindImg = UIImageView()

    private let choicesContainer = UIView()
    private let choicesBg = UIImageView()
    private let choiceAbove1 = UILabel()
    private let choiceAbove2 = UILabel()
    private let choiceAbove3 = UILabel()
    private var choiceButtons: [UIButton] = []

    private let resultContainer = UIView()
    private let resultImg = UIImageView()
    private let rightCountImg = UIImageView()
    private let cancelBtn = UIButton(type: .custom)

    private let hintRoot = UIView()
    private let hintBg = UIImageView()
    private let hintCloseBtn = UIButton(type: .custom)

    private var bgPlayer: AVAudioPlayer?
    private var isFirstEnter = false
    private var entries: [StudyEntryConfig] = []
    private var currentEntry: StudyEntryConfig?
    private var rightCount = 0

    private var knockTimer: Timer?
    private var remindStartWork: DispatchWorkItem?
    private var remindStepWorks: [DispatchWorkItem] = []

    private let remindImages = ["countdown_5", "countdown_4", "countdown_3", "countdown_2", "countdown_1"]

    override func viewDidLoad() {
        super.viewDidLoad()
        setupViews()
        isFirstEnter = !UserDefaults.standard.bool(forKey: "first_enter_study")
        if isFirstEnter {
            UserDefaults.standard.set(true, forKey: "first_enter_study")
            hintBg.image = ResourceLoader.shared.loadDrawable(named: "help_study")
            hintRoot.isHidden = false
        }
    }

    private func setupViews() {
        coreImg.contentMode = .scaleToFill
        coreImg.image = ResourceLoader.shared.loadDrawable(named: "theme_study_startup")
        stageView.addSubview(coreImg)

        homeBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "home"), for: .normal)
        homeBtn.addTarget(self, action: #selector(onHomeTapped), for: .touchUpInside)
        homeBtn.isHidden = true
        stageView.addSubview(homeBtn)

        bgImg.image = ResourceLoader.shared.loadDrawable(named: "study_entry_bg")
        bgImg.contentMode = .scaleToFill
        stageView.addSubview(bgImg)

        startBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "study_start"), for: .normal)
        startBtn.addTarget(self, action: #selector(onStartTapped), for: .touchUpInside)
        stageView.addSubview(startBtn)

        entryImg.contentMode = .scaleToFill
        entryImg.isHidden = true
        stageView.addSubview(entryImg)

        remainderContainer.isHidden = true
        stageView.addSubview(remainderContainer)
        remainderPrefixLabel.text = "Remainder:"
        remainderPrefixLabel.textColor = .white
        remainderPrefixLabel.textAlignment = .right
        remainderPrefixLabel.font = .systemFont(ofSize: 16, weight: .medium)
        remainderContainer.addSubview(remainderPrefixLabel)

        remainderTextLabel.textColor = .white
        remainderTextLabel.font = .boldSystemFont(ofSize: 16)
        remainderContainer.addSubview(remainderTextLabel)

        remindImg.isHidden = true
        stageView.addSubview(remindImg)

        choicesContainer.isHidden = true
        stageView.addSubview(choicesContainer)
        choicesBg.image = ResourceLoader.shared.loadDrawable(named: "study_option_frame")
        choicesContainer.addSubview(choicesBg)

        for (lbl, txt) in [
            (choiceAbove1, "On the blackboard,"),
            (choiceAbove2, "choose the correct"),
            (choiceAbove3, "word!")
        ] {
            lbl.text = txt
            lbl.textColor = .white
            lbl.font = .systemFont(ofSize: 15, weight: .medium)
            choicesContainer.addSubview(lbl)
        }

        for i in 0..<3 {
            let btn = UIButton(type: .custom)
            btn.tag = i
            btn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "study_option_default"), for: .normal)
            btn.setTitleColor(.black, for: .normal)
            btn.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
            btn.addTarget(self, action: #selector(onChoiceTapped(_:)), for: .touchUpInside)
            choicesContainer.addSubview(btn)
            choiceButtons.append(btn)
        }

        resultContainer.isHidden = true
        stageView.addSubview(resultContainer)
        resultImg.image = ResourceLoader.shared.loadDrawable(named: "study_result")
        resultContainer.addSubview(resultImg)
        resultContainer.addSubview(rightCountImg)
        cancelBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "study_ok"), for: .normal)
        cancelBtn.addTarget(self, action: #selector(onResultOkTapped), for: .touchUpInside)
        resultContainer.addSubview(cancelBtn)

        hintRoot.isHidden = true
        stageView.addSubview(hintRoot)
        hintBg.contentMode = .scaleToFill
        hintRoot.addSubview(hintBg)
        hintCloseBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "capture_close"), for: .normal)
        hintCloseBtn.addTarget(self, action: #selector(onHintCloseTapped), for: .touchUpInside)
        hintRoot.addSubview(hintCloseBtn)
    }

    override func layoutStageSubviews() {
        if let d = layout["coreImg"] { coreImg.frame = scaledRect(d) }
        if let d = layout["home"] { homeBtn.frame = scaledRect(d) }
        if let d = layout["bg"] { bgImg.frame = scaledRect(d) }
        if let d = layout["start"] { startBtn.frame = scaledRect(d) }
        if let d = layout["entry"] { entryImg.frame = scaledRect(d) }

        remainderContainer.frame = stageView.bounds
        if let d = layout["remainderPrefix"] { remainderPrefixLabel.frame = scaledRect(d) }
        if let d = layout["remainderText"] { remainderTextLabel.frame = scaledRect(d) }
        if let d = layout["remind"] { remindImg.frame = scaledRect(d) }

        choicesContainer.frame = stageView.bounds
        if let d = layout["choicesBg"] { choicesBg.frame = scaledRect(d) }
        if let d = layout["choiceAboveText1"] { choiceAbove1.frame = scaledRect(d) }
        if let d = layout["choiceAboveText2"] { choiceAbove2.frame = scaledRect(d) }
        if let d = layout["choiceAboveText3"] { choiceAbove3.frame = scaledRect(d) }
        for (i, key) in ["choice1", "choice2", "choice3"].enumerated() {
            if let d = layout[key] { choiceButtons[i].frame = scaledRect(d) }
        }

        resultContainer.frame = stageView.bounds
        if let d = layout["resultImg"] { resultImg.frame = scaledRect(d) }
        if let d = layout["rightCount"] { rightCountImg.frame = scaledRect(d) }
        if let d = layout["cancel"] { cancelBtn.frame = scaledRect(d) }

        hintRoot.frame = stageView.bounds
        if let d = layout["hintBg"] { hintBg.frame = scaledRect(d) }
        if let d = layout["close"] { hintCloseBtn.frame = scaledRect(d) }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        AnimationManager.shared.targetView = coreImg
        AnimationManager.shared.currentTheme = "study"
        AnimationManager.shared.listener = self

        startBgAudio()
        if !isFirstEnter {
            startGame()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopKnock()
        stopRemind()
        bgPlayer?.stop()
        bgPlayer = nil
        AnimationManager.shared.stopCurrentAnim()
        AnimationManager.shared.listener = nil
    }

    private func startBgAudio() {
        guard let url = ResourceLoader.shared.audioURL(resName: config.audioBg) else { return }
        bgPlayer = try? AVAudioPlayer(contentsOf: url)
        bgPlayer?.numberOfLoops = -1
        bgPlayer?.prepareToPlay()
        bgPlayer?.play()
    }

    private func startGame() {
        homeBtn.isHidden = false
        homeBtn.isEnabled = true
        startBtn.isHidden = false
        bgImg.isHidden = false
        entryImg.isHidden = true
        remainderContainer.isHidden = true
        remindImg.isHidden = true
        choicesContainer.isHidden = true
        resultContainer.isHidden = true

        rightCount = 0
        prepareEntries()
        startKnock()
    }

    private func prepareEntries() {
        var pool = config.entries.shuffled()
        entries = Array(pool.prefix(10))
        pool.removeAll()
    }

    private func startKnock() {
        stopKnock()
        AnimationManager.shared.playAnimType(config.animEnter)
        knockTimer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            AnimationManager.shared.playAnimType(self.config.animEnter)
        }
    }

    private func stopKnock() {
        knockTimer?.invalidate()
        knockTimer = nil
    }

    private func startRemind() {
        stopRemind()
        let startWork = DispatchWorkItem { [weak self] in
            guard let self = self else { return }
            for i in 0...self.remindImages.count {
                let work = DispatchWorkItem { [weak self] in
                    guard let self = self else { return }
                    if i < self.remindImages.count {
                        self.remindImg.isHidden = false
                        self.remindImg.image = ResourceLoader.shared.loadDrawable(named: self.remindImages[i])
                        if i == 0 {
                            AnimationManager.shared.playAnimType(self.config.animSad)
                        }
                    } else {
                        self.remindImg.isHidden = true
                        self.nextEntry()
                    }
                }
                self.remindStepWorks.append(work)
                DispatchQueue.main.asyncAfter(deadline: .now() + .seconds(i), execute: work)
            }
        }
        remindStartWork = startWork
        DispatchQueue.main.asyncAfter(deadline: .now() + 15.0, execute: startWork)
    }

    private func stopRemind() {
        remindImg.isHidden = true
        remindStartWork?.cancel()
        remindStartWork = nil
        for w in remindStepWorks { w.cancel() }
        remindStepWorks.removeAll()
    }

    private func nextEntry() {
        remainderTextLabel.text = "\(max(0, entries.count - 1))"
        if entries.isEmpty {
            choicesContainer.isHidden = true
            resultContainer.isHidden = false
            rightCountImg.image = ResourceLoader.shared.loadDrawable(named: "study_n_\(min(10, rightCount))")
            let anim = rightCount >= 8 ? config.animWin : config.animLose
            AnimationManager.shared.playAnimType(anim)
            return
        }

        startRemind()
        let idx = Int.random(in: 0..<entries.count)
        let entry = entries.remove(at: idx)
        currentEntry = entry

        let rightTitle = entry.displayTitle
        var others = config.entries.map { $0.displayTitle }.filter { $0 != rightTitle }.shuffled()
        var choices = Array(others.prefix(2))
        others.removeAll()
        choices.insert(rightTitle, at: Int.random(in: 0...2))

        for (i, btn) in choiceButtons.enumerated() {
            btn.setTitle(choices[i], for: .normal)
            btn.setTitleColor(.black, for: .normal)
            btn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "study_option_default"), for: .normal)
            btn.isEnabled = true
        }
        entryImg.image = ResourceLoader.shared.loadDrawable(named: entry.image)
    }

    // MARK: - Actions

    @objc private func onHintCloseTapped() {
        isFirstEnter = false
        hintBg.image = nil
        hintRoot.isHidden = true
        startGame()
    }

    @objc private func onStartTapped() {
        startBtn.isHidden = true
        bgImg.isHidden = true
        entryImg.isHidden = false
        remainderContainer.isHidden = false
        stopKnock()
        nextEntry()
        choicesContainer.isHidden = false
    }

    @objc private func onChoiceTapped(_ sender: UIButton) {
        guard let entry = currentEntry else { return }
        stopRemind()
        let rightTitle = entry.displayTitle
        let chosen = sender.title(for: .normal) ?? ""
        let isCorrect = (chosen == rightTitle)

        AnimationManager.shared.playAnimType(isCorrect ? config.animCorrect : config.animIncorrect)
        if isCorrect {
            rightCount += 1
        } else {
            sender.setTitleColor(.white, for: .normal)
            sender.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "study_option_wrong"), for: .normal)
        }

        for btn in choiceButtons {
            btn.isEnabled = false
            if btn.title(for: .normal) == rightTitle {
                btn.setTitleColor(.white, for: .normal)
                btn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "study_option_right"), for: .normal)
            }
        }
    }

    @objc private func onResultOkTapped() {
        startGame()
    }

    @objc private func onHomeTapped() {
        homeBtn.isEnabled = false
        startBtn.isHidden = true
        bgImg.isHidden = false
        entryImg.isHidden = true
        remainderContainer.isHidden = true
        remindImg.isHidden = true
        choicesContainer.isHidden = true
        resultContainer.isHidden = true
        stopKnock()
        stopRemind()
        AnimationManager.shared.playAnimType(config.animLeave)
    }

    // MARK: - AnimationManagerListener

    func onPreAnimation(_ anim: TomAnimation) {}

    func onPostAnimation(_ anim: TomAnimation) {
        if anim.type == config.animCorrect || anim.type == config.animIncorrect {
            nextEntry()
        } else if anim.type == config.animLeave {
            AnimationManager.shared.listener = nil
            anim.stop()
            dismiss(animated: false)
        }
    }
}
