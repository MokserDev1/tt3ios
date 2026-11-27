import UIKit
import Photos

final class MainViewController: StageViewController, AnimationManagerListener, CaptureListener {
    private let mainLayout = XMLConfigParser.parseLayout(name: "main")
    private let dialogLayout = XMLConfigParser.parseLayout(name: "capture_dialog")
    private let transformLayout = XMLConfigParser.parseLayout(name: "capture_transform")
    private let helpLayout = XMLConfigParser.parseLayout(name: "help")

    private let coreImg = UIImageView()
    private let itemsContainer = UIView()
    private let captureBtn = UIButton(type: .custom)
    private let captureHintLabel = UILabel()
    private let helpBtn = UIButton(type: .custom)
    private let milkBtn = UIButton(type: .custom)
    private let studyBtn = UIButton(type: .custom)
    private let danceBtn = UIButton(type: .custom)

    // Capture Dialog Overlay
    private let captureDialogRoot = UIView()
    private let captureDialogBg = UIImageView()
    private let playBgBtn = UIButton(type: .custom)
    private let playImg = UIImageView()
    private let playLabel = UILabel()
    private let photoBgBtn = UIButton(type: .custom)
    private let photoImg = UIImageView()
    private let photoLabel = UILabel()
    private let mailBgBtn = UIButton(type: .custom)
    private let mailImg = UIImageView()
    private let mailLabel = UILabel()
    private let captureDialogCloseBtn = UIButton(type: .custom)

    // Capture Transform Overlay
    private let captureTransformRoot = UIView()
    private let captureTransformBg = UIImageView()
    private let photoLargeImg = UIImageView()
    private let transformLabel = UILabel()
    private let loadingBg = UIImageView()
    private let loadingBar = UIImageView()
    private let captureTransformCloseBtn = UIButton(type: .custom)

    // Help Overlay
    private let helpRoot = UIView()
    private let helpBg = UIImageView()
    private let helpCloseBtn = UIButton(type: .custom)

    private var isJustCreate = true
    private var isHelpShowBeforeAnim = false
    private var isCaptureActive = false
    private var isSendEmail = false
    private var captureImgIndex = 0
    private var captureHintNum = 5
    private var captureFlashTimer: Timer?
    private var captureCountdownStartWork: DispatchWorkItem?
    private var captureCountdownTickTimer: Timer?
    private var progressTimer: Timer?
    private var progressStep = 0
    private var progressTotalSteps = 10

    override func viewDidLoad() {
        super.viewDidLoad()
        setupViews()
        NotificationCenter.default.addObserver(self, selector: #selector(handleAppPause), name: .appWillPause, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleAppResume), name: .appDidResume, object: nil)
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func setupViews() {
        coreImg.contentMode = .scaleToFill
        coreImg.image = ResourceLoader.shared.loadDrawable(named: "theme_default_startup")
        coreImg.isUserInteractionEnabled = true
        stageView.addSubview(coreImg)

        itemsContainer.isHidden = true
        stageView.addSubview(itemsContainer)

        captureBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "capture"), for: .normal)
        captureBtn.addTarget(self, action: #selector(onCaptureTapped), for: .touchUpInside)
        itemsContainer.addSubview(captureBtn)

        captureHintLabel.textColor = .red
        captureHintLabel.font = .boldSystemFont(ofSize: 24)
        captureHintLabel.textAlignment = .center
        itemsContainer.addSubview(captureHintLabel)

        helpBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "info"), for: .normal)
        helpBtn.addTarget(self, action: #selector(onHelpTapped), for: .touchUpInside)
        itemsContainer.addSubview(helpBtn)

        milkBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "milk"), for: .normal)
        milkBtn.addTarget(self, action: #selector(onMilkTapped), for: .touchUpInside)
        itemsContainer.addSubview(milkBtn)

        studyBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "study"), for: .normal)
        studyBtn.addTarget(self, action: #selector(onStudyTapped), for: .touchUpInside)
        itemsContainer.addSubview(studyBtn)

        danceBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "dance"), for: .normal)
        danceBtn.addTarget(self, action: #selector(onDanceTapped), for: .touchUpInside)
        itemsContainer.addSubview(danceBtn)

        setupCaptureDialog()
        setupCaptureTransform()
        setupHelpOverlay()
    }

    private func setupCaptureDialog() {
        captureDialogRoot.isHidden = true
        stageView.addSubview(captureDialogRoot)

        captureDialogBg.image = ResourceLoader.shared.loadDrawable(named: "capture_dialog_bg")
        captureDialogBg.contentMode = .scaleToFill
        captureDialogRoot.addSubview(captureDialogBg)

        let btnNormal = ResourceLoader.shared.loadDrawable(named: "capture_button_1")
        let btnPressed = ResourceLoader.shared.loadDrawable(named: "capture_button_2")

        for (btn, imgView, iconName, label, text, action) in [
            (playBgBtn, playImg, "capture_play", playLabel, "Play", #selector(onDialogPlay)),
            (photoBgBtn, photoImg, "capture_photo", photoLabel, "Photos", #selector(onDialogPhoto)),
            (mailBgBtn, mailImg, "capture_mail", mailLabel, "Mail", #selector(onDialogMail))
        ] {
            btn.setBackgroundImage(btnNormal, for: .normal)
            btn.setBackgroundImage(btnPressed, for: .highlighted)
            btn.addTarget(self, action: action, for: .touchUpInside)
            captureDialogRoot.addSubview(btn)

            imgView.image = ResourceLoader.shared.loadDrawable(named: iconName)
            imgView.isUserInteractionEnabled = false
            captureDialogRoot.addSubview(imgView)

            label.text = text
            label.textColor = .black
            label.font = .systemFont(ofSize: 18, weight: .medium)
            label.isUserInteractionEnabled = false
            captureDialogRoot.addSubview(label)
        }

        captureDialogCloseBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "capture_close"), for: .normal)
        captureDialogCloseBtn.addTarget(self, action: #selector(onDialogClose), for: .touchUpInside)
        captureDialogRoot.addSubview(captureDialogCloseBtn)
    }

    private func setupCaptureTransform() {
        captureTransformRoot.isHidden = true
        stageView.addSubview(captureTransformRoot)

        captureTransformBg.image = ResourceLoader.shared.loadDrawable(named: "capture_transform_bg")
        captureTransformBg.contentMode = .scaleToFill
        captureTransformRoot.addSubview(captureTransformBg)

        photoLargeImg.image = ResourceLoader.shared.loadDrawable(named: "capture_photo_large")
        captureTransformRoot.addSubview(photoLargeImg)

        transformLabel.text = "Converting Video..."
        transformLabel.textColor = .white
        transformLabel.font = .systemFont(ofSize: 18, weight: .medium)
        transformLabel.textAlignment = .center
        captureTransformRoot.addSubview(transformLabel)

        loadingBg.image = ResourceLoader.shared.loadDrawable(named: "capture_loading_bg")
        captureTransformRoot.addSubview(loadingBg)

        loadingBar.image = ResourceLoader.shared.loadDrawable(named: "capture_loading")
        captureTransformRoot.addSubview(loadingBar)

        captureTransformCloseBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "capture_close"), for: .normal)
        captureTransformCloseBtn.addTarget(self, action: #selector(onTransformClose), for: .touchUpInside)
        captureTransformRoot.addSubview(captureTransformCloseBtn)
    }

    private func setupHelpOverlay() {
        helpRoot.isHidden = true
        stageView.addSubview(helpRoot)

        helpBg.contentMode = .scaleToFill
        helpRoot.addSubview(helpBg)

        helpCloseBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "capture_close"), for: .normal)
        helpCloseBtn.addTarget(self, action: #selector(onHelpClose), for: .touchUpInside)
        helpRoot.addSubview(helpCloseBtn)
    }

    override func layoutStageSubviews() {
        if let d = mainLayout["coreImg"] { coreImg.frame = scaledRect(d) }
        itemsContainer.frame = stageView.bounds
        if let d = mainLayout["capture"] { captureBtn.frame = scaledRect(d) }
        if let d = mainLayout["captureHint"] { captureHintLabel.frame = scaledRect(d) }
        if let d = mainLayout["help"] { helpBtn.frame = scaledRect(d) }
        if let d = mainLayout["milkBtn"] { milkBtn.frame = scaledRect(d) }
        if let d = mainLayout["studyBtn"] { studyBtn.frame = scaledRect(d) }
        if let d = mainLayout["dance"] { danceBtn.frame = scaledRect(d) }

        captureDialogRoot.frame = stageView.bounds
        if let d = dialogLayout["captureDialogBg"] { captureDialogBg.frame = scaledRect(d) }
        if let d = dialogLayout["playBg"] { playBgBtn.frame = scaledRect(d) }
        if let d = dialogLayout["playImg"] { playImg.frame = scaledRect(d) }
        if let d = dialogLayout["playText"] { playLabel.frame = scaledRect(d) }
        if let d = dialogLayout["photoBg"] { photoBgBtn.frame = scaledRect(d) }
        if let d = dialogLayout["photoImg"] { photoImg.frame = scaledRect(d) }
        if let d = dialogLayout["photoText"] { photoLabel.frame = scaledRect(d) }
        if let d = dialogLayout["mailBg"] { mailBgBtn.frame = scaledRect(d) }
        if let d = dialogLayout["mailImg"] { mailImg.frame = scaledRect(d) }
        if let d = dialogLayout["mailText"] { mailLabel.frame = scaledRect(d) }
        if let d = dialogLayout["captureDialogClose"] { captureDialogCloseBtn.frame = scaledRect(d) }

        captureTransformRoot.frame = stageView.bounds
        if let d = transformLayout["captureTransformBg"] { captureTransformBg.frame = scaledRect(d) }
        if let d = transformLayout["photoLargeImg"] { photoLargeImg.frame = scaledRect(d) }
        if let d = transformLayout["transformText"] { transformLabel.frame = scaledRect(d) }
        if let d = transformLayout["loadingBg"] { loadingBg.frame = scaledRect(d) }
        if let d = transformLayout["loading"] {
            var r = scaledRect(d)
            let frac = progressTotalSteps > 0 ? CGFloat(progressStep) / CGFloat(progressTotalSteps) : 0
            r.size.width *= min(1, max(0, frac))
            loadingBar.frame = r
        }
        if let d = transformLayout["captureTransformClose"] { captureTransformCloseBtn.frame = scaledRect(d) }

        helpRoot.frame = stageView.bounds
        if let d = helpLayout["helpBg"] { helpBg.frame = scaledRect(d) }
        if let d = helpLayout["close"] { helpCloseBtn.frame = scaledRect(d) }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        inResume()
        if !UserDefaults.standard.bool(forKey: "first_enter_main") {
            UserDefaults.standard.set(true, forKey: "first_enter_main")
            isHelpShowBeforeAnim = true
            showHelp()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        handleAppPause()
    }

    @objc private func handleAppPause() {
        if isCaptureActive {
            isCaptureActive = false
            AnimationManager.shared.captureListener = nil
            AnimationManager.shared.stopCapture()
            updateUIWhenCaptureEnd()
        }
        inPause()
    }

    @objc private func handleAppResume() {
        guard isViewLoaded, view.window != nil else { return }
        inResume()
    }

    private func inResume() {
        AnimationManager.shared.targetView = coreImg
        AnimationManager.shared.currentTheme = "default"
        AnimationManager.shared.clearAnimHistory()

        if isHelpShowBeforeAnim {
            if helpRoot.isHidden {
                AnimationManager.shared.listener = self
                AnimationManager.shared.playAnimType("to_come_on")
                isHelpShowBeforeAnim = false
            }
        } else if isJustCreate {
            AnimationManager.shared.listener = self
            AnimationManager.shared.playAnimType("to_come_on")
            isJustCreate = false
        } else {
            AnimationManager.shared.stopCurrentAnim()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                AnimationManager.shared.playStill(theme: "default")
                AnimationManager.shared.playAnimType("stand")
            }
        }

        if captureDialogRoot.isHidden && helpRoot.isHidden {
            GestureDetector.shared.onGestureChanged = { g in
                AnimationManager.shared.playGesture(g)
            }
            GestureDetector.shared.reset()
            AnimationManager.shared.recoverAfterCapture()
            AccelerometerManager.shared.onShakeDetected = {
                AnimationManager.shared.playAnimType("poke_head_swing")
            }
            AccelerometerManager.shared.startWatch()
        }

        if !captureDialogRoot.isHidden {
            enableSaveVideo(!AnimationManager.shared.isExistCaptureVideoFile())
        }
    }

    private func inPause() {
        AnimationManager.shared.stopRecord()
        AnimationManager.shared.stopPlayRecord()
        AccelerometerManager.shared.stopWatch()
        AnimationManager.shared.stopCurrentAnim()
        AnimationManager.shared.clearAnimHistory()
        stopConvertCapturedVideo()
    }

    // MARK: - AnimationManagerListener

    func onPreAnimation(_ anim: TomAnimation) {}

    func onPostAnimation(_ anim: TomAnimation) {
        if anim.type == "to_come_on" {
            AnimationManager.shared.listener = nil
            itemsContainer.isHidden = false
        }
    }

    // MARK: - Button Actions

    @objc private func onCaptureTapped() {
        if !isCaptureActive {
            AnimationManager.shared.captureListener = self
            AnimationManager.shared.startCapture()
        } else {
            AnimationManager.shared.stopCapture()
        }
    }

    @objc private func onHelpTapped() {
        showHelp()
    }

    @objc private func onMilkTapped() {
        let vc = MilkViewController()
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: false)
    }

    @objc private func onStudyTapped() {
        let vc = StudyViewController()
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: false)
    }

    @objc private func onDanceTapped() {
        let vc = DanceViewController()
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: false)
    }

    // MARK: - Help Overlay

    private func showHelp() {
        lockMainUI(true)
        GestureDetector.shared.isWatchGesture = false
        inPause()
        helpBg.image = ResourceLoader.shared.loadDrawable(named: "help")
        helpRoot.isHidden = false
    }

    @objc private func onHelpClose() {
        helpBg.image = nil
        helpRoot.isHidden = true
        inResume()
        lockMainUI(false)
    }

    private func lockMainUI(_ lock: Bool) {
        [captureBtn, helpBtn, milkBtn, studyBtn, danceBtn].forEach { $0.isEnabled = !lock }
    }

    // MARK: - CaptureListener

    func onCaptureStart() {
        isCaptureActive = true
        milkBtn.isHidden = true
        studyBtn.isHidden = true
        helpBtn.isHidden = true
        danceBtn.isHidden = true
        captureHintLabel.text = ""
        captureHintNum = 5
        captureImgIndex = 0

        captureFlashTimer?.invalidate()
        captureFlashTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let name = self.captureImgIndex % 2 == 0 ? "capture_1" : "capture_2"
            self.captureBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: name), for: .normal)
            self.captureImgIndex += 1
        }
        captureFlashTimer?.fire()

        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.isCaptureActive else { return }
            self.captureCountdownTickTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] t in
                guard let self = self else { t.invalidate(); return }
                self.captureHintLabel.text = "\(self.captureHintNum)"
                self.captureHintNum -= 1
                if self.captureHintNum < 0 {
                    t.invalidate()
                    AnimationManager.shared.stopCapture()
                }
            }
            self.captureCountdownTickTimer?.fire()
        }
        captureCountdownStartWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 55.0, execute: work)
    }

    func onCaptureEnd() {
        isCaptureActive = false
        updateUIWhenCaptureEnd()
        lockMainUI(true)
        GestureDetector.shared.isWatchGesture = false
        inPause()
        captureDialogRoot.isHidden = false
        enableSaveVideo(true)
    }

    private func updateUIWhenCaptureEnd() {
        captureFlashTimer?.invalidate()
        captureFlashTimer = nil
        captureCountdownStartWork?.cancel()
        captureCountdownStartWork = nil
        captureCountdownTickTimer?.invalidate()
        captureCountdownTickTimer = nil
        captureHintLabel.text = ""
        captureBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "capture"), for: .normal)
        milkBtn.isHidden = false
        studyBtn.isHidden = false
        helpBtn.isHidden = false
        danceBtn.isHidden = false
    }

    func onCapturePlayStart() {}
    func onCapturePlayEnd() {}

    func onCaptureVideoFinish() {
        progressTimer?.invalidate()
        progressTimer = nil
        progressStep = progressTotalSteps
        layoutStageSubviews()
        loadingBg.isHidden = true
        loadingBar.isHidden = true
        enableSaveVideo(false)

        if let videoURL = AnimationManager.shared.captureVideoURL {
            saveVideoToPhotos(url: videoURL)
        }

        if isSendEmail {
            captureTransformRoot.isHidden = true
            presentShareSheet()
        } else {
            transformLabel.text = "Your video was saved to Photos"
        }
    }

    // MARK: - Capture Dialog Actions

    @objc private func onDialogPlay() {
        let vc = CapturePlayViewController()
        vc.modalPresentationStyle = .fullScreen
        present(vc, animated: true)
    }

    @objc private func onDialogPhoto() {
        isSendEmail = false
        startConvertCapturedVideo()
    }

    @objc private func onDialogMail() {
        if !AnimationManager.shared.isExistCaptureVideoFile() {
            isSendEmail = true
            startConvertCapturedVideo()
        } else {
            presentShareSheet()
        }
    }

    @objc private func onDialogClose() {
        captureDialogRoot.isHidden = true
        inResume()
        lockMainUI(false)
    }

    @objc private func onTransformClose() {
        stopConvertCapturedVideo()
    }

    private func enableSaveVideo(_ enabled: Bool) {
        photoBgBtn.isEnabled = enabled
        let bgName = enabled ? "capture_button_1" : "capture_button_gray"
        let iconName = enabled ? "capture_photo" : "capture_photo_gray"
        photoBgBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: bgName), for: .normal)
        photoImg.image = ResourceLoader.shared.loadDrawable(named: iconName)
    }

    private func startConvertCapturedVideo() {
        playBgBtn.isEnabled = false
        photoBgBtn.isEnabled = false
        mailBgBtn.isEnabled = false

        AnimationManager.shared.captureListener = self
        transformLabel.text = "Converting Video..."
        loadingBg.isHidden = false
        loadingBar.isHidden = false
        captureTransformRoot.isHidden = false

        let imgCount = AnimationManager.shared.captureFrames.count + 15
        progressTotalSteps = max(10, Int(Double(imgCount) * 0.25) + 4)
        progressStep = 0
        layoutStageSubviews()

        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] t in
            guard let self = self else { t.invalidate(); return }
            if self.progressStep < self.progressTotalSteps - 1 {
                self.progressStep += 1
                self.layoutStageSubviews()
            }
        }

        AnimationManager.shared.convertCapturedVideo()
    }

    private func stopConvertCapturedVideo() {
        AnimationManager.shared.stopConvertCapturedVideo()
        progressTimer?.invalidate()
        progressTimer = nil
        captureTransformRoot.isHidden = true
        playBgBtn.isEnabled = true
        mailBgBtn.isEnabled = true
    }

    private func saveVideoToPhotos(url: URL) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else { return }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }, completionHandler: nil)
        }
    }

    private func presentShareSheet() {
        guard let url = AnimationManager.shared.captureVideoURL else { return }
        let items: [Any] = ["It is from Talking Tom3", url]
        let ac = UIActivityViewController(activityItems: items, applicationActivities: nil)
        if let pop = ac.popoverPresentationController {
            pop.sourceView = stageView
            pop.sourceRect = mailBgBtn.frame
        }
        present(ac, animated: true)
    }

    // MARK: - Touch Routing to Tom

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard captureDialogRoot.isHidden, captureTransformRoot.isHidden, helpRoot.isHidden,
              let t = touches.first else { return }
        GestureDetector.shared.handleTouchBegan(at: toBasePoint(t.location(in: stageView)))
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard captureDialogRoot.isHidden, captureTransformRoot.isHidden, helpRoot.isHidden,
              let t = touches.first else { return }
        GestureDetector.shared.handleTouchMoved(at: toBasePoint(t.location(in: stageView)))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard captureDialogRoot.isHidden, captureTransformRoot.isHidden, helpRoot.isHidden,
              let t = touches.first else { return }
        GestureDetector.shared.handleTouchEnded(at: toBasePoint(t.location(in: stageView)))
    }
}
