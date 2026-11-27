import UIKit
import AVFoundation
import AudioToolbox

final class MilkViewController: StageViewController, AnimationManagerListener {
    private let layout = XMLConfigParser.parseLayout(name: "milk")
    private let milkConfig = XMLConfigParser.parseMilkConfig()
    private let bubbleConfig = XMLConfigParser.parseBubbleConfig()

    private let coreImg = UIImageView()
    private let homeBtn = UIButton(type: .custom)
    private var bottleButtons: [UIButton] = []
    private let comingSoonLabel = UILabel()

    private let barrelGroup = UIView()
    private var barrelViews: [UIImageView] = []

    private let wrongBgGroup = UIView()
    private var wrongBgViews: [UIImageView] = []
    private var wrongViews: [UIImageView] = []

    private let hintRoot = UIView()
    private let hintBg = UIImageView()
    private let hintCloseBtn = UIButton(type: .custom)

    private let bubbleLayer = UIView()
    private var bgPlayer: AVAudioPlayer?
    private var sfxPlayers: [AVAudioPlayer] = []

    private var isFirstEnter = false
    private var currentMilk: MilkBottleConfig?
    private var burpIndex = 0
    private var wrongPoints: Float = 0
    private var isGameLose = false
    private var pendingAfterStartup: (() -> Void)?

    // Bubble Game State
    private final class BubbleItem {
        let view = UIView()
        let bubbleImgView = UIImageView()
        let bombImgView = UIImageView()
        let animConfig: BubbleAnimationConfig
        var isBomb = false
        var isLiving = false
        var isActive = false
        var isExploding = false
        var isBombing = false
        var dieType = 0 // 0=normal, 1=explode, 2=bombExplode
        var pickType = -1 // 0=right, 1=wrong
        var pickBarrelIndex = -1
        var x: CGFloat = 210
        var y: CGFloat = 310
        var size: CGFloat = 14
        var vx: CGFloat = 0
        var vy: CGFloat = 0
        var scale: CGFloat = 0.1
        var activeTimer: Timer?
        var moveBounds: [CGRect] = []
        var barrelBounds: [CGRect] = []
        var dragLastPoint: CGPoint = .zero

        init(animConfig: BubbleAnimationConfig) {
            self.animConfig = animConfig
        }
    }

    private var activeBubbles: [BubbleItem] = []
    private var bubbleNonBombCount = 0
    private var bubbleExplodeCount = 0
    private var bubblePickCount = 0
    private var isBubbleWorkable = false
    private var bubbleMoveTimer: Timer?

    override func viewDidLoad() {
        super.viewDidLoad()
        setupViews()
        isFirstEnter = !UserDefaults.standard.bool(forKey: "first_enter_milk")
        if isFirstEnter {
            UserDefaults.standard.set(true, forKey: "first_enter_milk")
            hintBg.image = ResourceLoader.shared.loadDrawable(named: "help_milk")
            hintRoot.isHidden = false
        }
    }

    private func setupViews() {
        coreImg.contentMode = .scaleToFill
        coreImg.image = ResourceLoader.shared.loadDrawable(named: "theme_milk_startup")
        stageView.addSubview(coreImg)

        homeBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "home"), for: .normal)
        homeBtn.addTarget(self, action: #selector(onHomeTapped), for: .touchUpInside)
        homeBtn.isHidden = true
        stageView.addSubview(homeBtn)

        for (i, imgName) in ["milk_01", "milk_02", "milk_03", "milk_04"].enumerated() {
            let btn = UIButton(type: .custom)
            btn.tag = i
            btn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: imgName), for: .normal)
            btn.addTarget(self, action: #selector(onBottleTapped(_:)), for: .touchUpInside)
            btn.isHidden = true
            stageView.addSubview(btn)
            bottleButtons.append(btn)
        }

        comingSoonLabel.text = "Wait for the update"
        comingSoonLabel.textColor = .white
        comingSoonLabel.textAlignment = .center
        comingSoonLabel.font = .systemFont(ofSize: 18, weight: .medium)
        comingSoonLabel.backgroundColor = UIColor(patternImage: ResourceLoader.shared.loadDrawable(named: "coming_soon") ?? UIImage())
        comingSoonLabel.isHidden = true
        stageView.addSubview(comingSoonLabel)

        barrelGroup.isHidden = true
        stageView.addSubview(barrelGroup)
        for name in ["barrel_1_new", "barrel_2_new", "barrel_3_new", "barrel_4_new"] {
            let iv = UIImageView(image: ResourceLoader.shared.loadDrawable(named: name))
            iv.contentMode = .scaleToFill
            barrelGroup.addSubview(iv)
            barrelViews.append(iv)
        }

        wrongBgGroup.isHidden = true
        stageView.addSubview(wrongBgGroup)
        for name in ["wrong_1_bg", "wrong_2_bg", "wrong_3_bg"] {
            let iv = UIImageView(image: ResourceLoader.shared.loadDrawable(named: name))
            iv.contentMode = .scaleToFill
            wrongBgGroup.addSubview(iv)
            wrongBgViews.append(iv)
        }
        for name in ["wrong_1", "wrong_2", "wrong_3"] {
            let iv = UIImageView(image: ResourceLoader.shared.loadDrawable(named: name))
            iv.contentMode = .scaleToFill
            iv.isHidden = true
            stageView.addSubview(iv)
            wrongViews.append(iv)
        }

        bubbleLayer.backgroundColor = .clear
        stageView.addSubview(bubbleLayer)
        stageView.bringSubviewToFront(homeBtn)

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
        for (i, key) in ["bottle1", "bottle2", "bottle3", "bottle4"].enumerated() {
            if let d = layout[key] { bottleButtons[i].frame = scaledRect(d) }
        }
        if let d = layout["comingSoon"] { comingSoonLabel.frame = scaledRect(d) }

        barrelGroup.frame = stageView.bounds
        for (i, key) in ["barrel1", "barrel2", "barrel3", "barrel4"].enumerated() {
            if let d = layout[key] { barrelViews[i].frame = scaledRect(d) }
        }

        wrongBgGroup.frame = stageView.bounds
        for (i, key) in ["wrongBg1", "wrongBg2", "wrongBg3"].enumerated() {
            if let d = layout[key] { wrongBgViews[i].frame = scaledRect(d) }
        }
        for (i, key) in ["wrong1", "wrong2", "wrong3"].enumerated() {
            if let d = layout[key] { wrongViews[i].frame = scaledRect(d) }
        }

        bubbleLayer.frame = stageView.bounds
        hintRoot.frame = stageView.bounds
        if let d = layout["hintBg"] { hintBg.frame = scaledRect(d) }
        if let d = layout["close"] { hintCloseBtn.frame = scaledRect(d) }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        AnimationManager.shared.targetView = coreImg
        AnimationManager.shared.currentTheme = "milk"

        if let url = ResourceLoader.shared.audioURL(resName: milkConfig.audioBg) {
            bgPlayer = try? AVAudioPlayer(contentsOf: url)
            bgPlayer?.numberOfLoops = -1
            bgPlayer?.prepareToPlay()
            bgPlayer?.play()
        }

        if !isFirstEnter {
            toInit()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopAllBubbles()
        bgPlayer?.stop()
        bgPlayer = nil
        sfxPlayers.forEach { $0.stop() }
        sfxPlayers.removeAll()
        AnimationManager.shared.stopCurrentAnim()
        AnimationManager.shared.listener = nil
    }

    private func toInit() {
        barrelGroup.isHidden = true
        homeBtn.isHidden = false
        homeBtn.isEnabled = true
        comingSoonLabel.isHidden = true
        wrongBgGroup.isHidden = true
        wrongViews.forEach { $0.isHidden = true }
        bottleButtons.forEach {
            $0.isHidden = true
            $0.isEnabled = true
        }
        stopAllBubbles()
        playStartup(after: nil)
    }

    private func playStartup(after: (() -> Void)?) {
        pendingAfterStartup = after
        AnimationManager.shared.listener = self
        AnimationManager.shared.playAnimType(milkConfig.animEnter)
    }

    private func showBottlesAnimated() {
        for (i, btn) in bottleButtons.enumerated() {
            btn.isHidden = false
            btn.isEnabled = false
            let tx = -btn.frame.maxX
            btn.transform = CGAffineTransform(translationX: tx, y: 0)
            UIView.animate(
                withDuration: 0.8,
                delay: Double(i) * 0.1,
                usingSpringWithDamping: 0.72,
                initialSpringVelocity: 0.5,
                options: [],
                animations: {
                    btn.transform = .identity
                },
                completion: { _ in
                    btn.isEnabled = true
                }
            )
        }
    }

    @objc private func onHintCloseTapped() {
        isFirstEnter = false
        hintBg.image = nil
        hintRoot.isHidden = true
        toInit()
    }

    @objc private func onHomeTapped() {
        homeBtn.isEnabled = false
        stopAllBubbles()
        AnimationManager.shared.listener = nil
        dismiss(animated: false)
    }

    @objc private func onBottleTapped(_ sender: UIButton) {
        guard sender.tag < milkConfig.milks.count else { return }
        let milk = milkConfig.milks[sender.tag]
        currentMilk = milk
        burpIndex = 0
        wrongPoints = 0
        isGameLose = false
        bubbleNonBombCount = 0
        bubbleExplodeCount = 0
        bubblePickCount = 0

        if milk.playType == "none" {
            comingSoonLabel.isHidden = false
            DispatchQueue.main.asyncAfter(deadline: .now() + 5.0) { [weak self] in
                self?.comingSoonLabel.isHidden = true
            }
            return
        }

        bottleButtons.forEach { $0.isEnabled = false }
        comingSoonLabel.isHidden = true
        UIView.animate(withDuration: 0.25, animations: {
            sender.transform = CGAffineTransform(scaleX: 1.25, y: 1.25)
        }, completion: { _ in
            sender.transform = .identity
            self.bottleButtons.forEach { $0.isHidden = true }
        })

        AnimationManager.shared.listener = self
        AnimationManager.shared.playAnimType(milkConfig.animDrink)
    }

    // MARK: - AnimationManagerListener

    func onPreAnimation(_ anim: TomAnimation) {}

    func onPostAnimation(_ anim: TomAnimation) {
        if anim.type == milkConfig.animEnter {
            AnimationManager.shared.listener = nil
            showBottlesAnimated()
            pendingAfterStartup?()
            pendingAfterStartup = nil
        } else if anim.type == milkConfig.animDrink {
            if currentMilk?.playType == "game2" {
                wrongBgGroup.isHidden = false
            } else if currentMilk?.playType == "game3" {
                barrelGroup.isHidden = false
            }
            AnimationManager.shared.listener = nil
            anim.stop()
            triggerNextBurp()
        } else if let milk = currentMilk, burpIndex < milk.burps.count, anim.type == milk.burps[burpIndex].anim {
            let count = milk.burps[burpIndex].bubbleNum
            shootBubbles(count: count)
            burpIndex += 1
            if burpIndex == milk.burps.count {
                anim.stop()
                AnimationManager.shared.listener = nil
                AnimationManager.shared.playAnimType(milkConfig.animAfterBurp)
            }
        } else if anim.type == milkConfig.animGameWin || anim.type == milkConfig.animGameLose {
            wrongBgGroup.isHidden = true
            wrongViews.forEach { $0.isHidden = true }
            anim.stop()
            playStartup(after: nil)
        }
    }

    // MARK: - Burp & Bubble Gameplay

    private func triggerNextBurp() -> Bool {
        guard let milk = currentMilk else { return false }
        if burpIndex >= milk.burps.count {
            AnimationManager.shared.listener = nil
            AnimationManager.shared.playAnimType(milkConfig.animAfterBurp)
            return false
        }
        isBubbleWorkable = true
        AnimationManager.shared.listener = self
        AnimationManager.shared.playAnimType(milk.burps[burpIndex].anim)
        return true
    }

    private func shootBubbles(count: Int) {
        guard isBubbleWorkable, let milk = currentMilk else { return }

        let homeDesc = layout["home"] ?? ViewDesc(id: "home", x: 377, y: 0, width: 88, height: 88)
        let barrelTop = layout["barrel1"]?.y ?? 685
        let bottomLimit = (milk.playType == "game3") ? barrelTop : baseHeight
        let moveDims = [
            CGRect(x: 0, y: 0, width: homeDesc.x, height: bottomLimit),
            CGRect(x: 0, y: homeDesc.y + homeDesc.height, width: baseWidth, height: bottomLimit - (homeDesc.y + homeDesc.height))
        ]

        let barrelDims: [CGRect] = ["barrel1", "barrel2", "barrel3", "barrel4"].compactMap { layout[$0]?.rect }
        let containBomb = milk.isContainBomb && burpIndex > 0

        for i in 0..<count {
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(i * 150)) { [weak self] in
                guard let self = self, self.isBubbleWorkable else { return }
                let animCfg = self.pickBubbleAnimConfig(allowUserMove: milk.isAllowUserMove)
                let b = BubbleItem(animConfig: animCfg)
                b.x = self.bubbleConfig.initX
                b.y = self.bubbleConfig.initY
                b.moveBounds = moveDims
                b.barrelBounds = barrelDims
                if containBomb && i == 0 {
                    b.isBomb = true
                }
                if !b.isBomb {
                    self.bubbleNonBombCount += 1
                }
                self.spawnBubble(b, allowUserMove: milk.isAllowUserMove)
            }
        }
    }

    private func pickBubbleAnimConfig(allowUserMove: Bool) -> BubbleAnimationConfig {
        if allowUserMove {
            let mappedNames = Set(bubbleConfig.bubbleBarrelMappings.map { $0.bubble })
            let filtered = bubbleConfig.animations.filter { mappedNames.contains($0.growImg) }
            if let picked = filtered.randomElement() { return picked }
        }
        return bubbleConfig.animations.randomElement()!
    }

    private func spawnBubble(_ b: BubbleItem, allowUserMove: Bool) {
        b.isLiving = true
        b.bubbleImgView.image = ResourceLoader.shared.loadDrawable(named: b.animConfig.growImg)
        b.bubbleImgView.contentMode = .scaleToFill
        b.bombImgView.image = ResourceLoader.shared.loadDrawable(named: "bomb")
        b.bombImgView.contentMode = .scaleToFill
        b.bombImgView.isHidden = !b.isBomb

        b.view.addSubview(b.bubbleImgView)
        b.view.addSubview(b.bombImgView)
        bubbleLayer.addSubview(b.view)

        var angleDeg = Int.random(in: 0..<360)
        while angleDeg % 90 == 0 { angleDeg = Int.random(in: 0..<360) }
        let rad = Double(angleDeg) * .pi / 180.0
        b.vx = bubbleConfig.moveStep * CGFloat(cos(rad))
        b.vy = bubbleConfig.moveStep * CGFloat(sin(rad))

        if allowUserMove {
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handleBubblePan(_:)))
            b.view.addGestureRecognizer(pan)
        } else {
            let tap = UITapGestureRecognizer(target: self, action: #selector(handleBubbleTap(_:)))
            b.view.addGestureRecognizer(tap)
        }

        activeBubbles.append(b)
        ensureBubbleMoveTimer()
        growBubble(b)
    }

    private func growBubble(_ b: BubbleItem) {
        b.size = 135 * b.scale
        updateBubbleFrame(b)
        if b.scale >= 0.8 {
            b.isActive = true
            let activeMs = b.animConfig.activeAnim.first?.durationMs ?? 8000
            b.activeTimer = Timer.scheduledTimer(withTimeInterval: Double(activeMs) / 1000.0, repeats: false) { [weak self] _ in
                self?.expireBubble(b)
            }
            return
        }
        b.scale = min(0.8, b.scale + 0.07)
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(10)) { [weak self] in
            guard let self = self, b.isLiving else { return }
            self.growBubble(b)
        }
    }

    private func ensureBubbleMoveTimer() {
        guard bubbleMoveTimer == nil else { return }
        let interval = Double(bubbleConfig.moveIntervalMs) / 1000.0
        bubbleMoveTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.stepBubbles()
        }
    }

    private func stepBubbles() {
        if activeBubbles.isEmpty {
            bubbleMoveTimer?.invalidate()
            bubbleMoveTimer = nil
            return
        }
        for b in activeBubbles where b.isLiving && b.isActive && !b.isExploding && !b.isBombing {
            let nx = b.x + b.vx
            let ny = b.y + b.vy
            let rect = CGRect(x: nx, y: ny, width: b.size, height: b.size)
            let inside = b.moveBounds.contains { $0.contains(rect) }
            if inside {
                b.x = nx
                b.y = ny
            } else {
                let testX = CGRect(x: b.x + b.vx, y: b.y, width: b.size, height: b.size)
                let testY = CGRect(x: b.x, y: b.y + b.vy, width: b.size, height: b.size)
                if b.moveBounds.contains(where: { $0.contains(testX) }) {
                    b.x += b.vx
                    b.vy = -b.vy
                } else if b.moveBounds.contains(where: { $0.contains(testY) }) {
                    b.y += b.vy
                    b.vx = -b.vx
                } else {
                    b.vx = -b.vx
                    b.vy = -b.vy
                }
            }
            updateBubbleFrame(b)
        }
    }

    private func updateBubbleFrame(_ b: BubbleItem) {
        b.view.frame = scaledRect(x: b.x, y: b.y, width: b.size, height: b.size)
        b.bubbleImgView.frame = b.view.bounds
        b.bombImgView.frame = b.view.bounds
    }

    private func bubbleForView(_ view: UIView?) -> BubbleItem? {
        guard let v = view else { return nil }
        return activeBubbles.first { $0.view === v }
    }

    @objc private func handleBubbleTap(_ gr: UITapGestureRecognizer) {
        guard let b = bubbleForView(gr.view), b.isLiving, b.isActive else { return }
        b.isActive = false
        b.activeTimer?.invalidate()

        if b.isBomb {
            b.isBombing = true
            b.dieType = 2
            b.bombImgView.isHidden = true
            playSFX(bubbleConfig.bombAudio)
            playImgSequence(b.animConfig.bombAnim, on: b.bubbleImgView) { [weak self] in
                self?.finishBubble(b)
            }
        } else {
            b.isExploding = true
            b.dieType = 1
            bubbleExplodeCount += 1
            playSFX(bubbleConfig.explodeAudio)
            playImgSequence(b.animConfig.explodeAnim, on: b.bubbleImgView) { [weak self] in
                self?.finishBubble(b)
            }
        }
    }

    @objc private func handleBubblePan(_ gr: UIPanGestureRecognizer) {
        guard let b = bubbleForView(gr.view), b.isLiving, b.isActive else { return }
        let pt = toBasePoint(gr.location(in: stageView))
        switch gr.state {
        case .began:
            b.dragLastPoint = pt
        case .changed:
            b.x += pt.x - b.dragLastPoint.x
            b.y += pt.y - b.dragLastPoint.y
            b.dragLastPoint = pt
            updateBubbleFrame(b)

            let bRect = CGRect(x: b.x, y: b.y, width: b.size, height: b.size)
            for (idx, barrelRect) in b.barrelBounds.enumerated() where barrelRect.intersects(bRect) {
                b.isActive = false
                b.activeTimer?.invalidate()
                let barrelName = "barrel\(idx + 1)"
                let matched = bubbleConfig.bubbleBarrelMappings.contains {
                    $0.bubble == b.animConfig.growImg && $0.barrel == barrelName
                }
                b.pickType = matched ? 0 : 1
                b.pickBarrelIndex = idx
                if matched {
                    bubblePickCount += 1
                    playSFX(bubbleConfig.inBarrelAudio)
                } else {
                    AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
                }
                finishBubble(b)
                return
            }
        default:
            break
        }
    }

    private func expireBubble(_ b: BubbleItem) {
        guard b.isLiving, b.isActive, !b.isBombing, !b.isExploding else { return }
        b.isActive = false
        b.dieType = 0
        playImgSequence(b.animConfig.dieAnim, on: b.bubbleImgView) { [weak self] in
            self?.finishBubble(b)
        }
    }

    private func playImgSequence(_ items: [ImgAnimItemConfig], on imageView: UIImageView, completion: @escaping () -> Void) {
        var offset = 0
        for item in items {
            DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(offset)) {
                imageView.image = ResourceLoader.shared.loadDrawable(named: item.img)
            }
            offset += item.durationMs
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(offset), execute: completion)
    }

    private func finishBubble(_ b: BubbleItem) {
        guard b.isLiving else { return }
        b.isLiving = false
        b.isActive = false
        b.activeTimer?.invalidate()
        b.view.removeFromSuperview()
        activeBubbles.removeAll { $0 === b }
        onBubbleDie(b)
    }

    private func onBubbleDie(_ b: BubbleItem) {
        guard let milk = currentMilk else { return }

        if milk.playType == "game2" {
            if b.dieType == 2 {
                wrongPoints += 1.0
            } else if b.dieType == 0 && !b.isBomb {
                wrongPoints += 0.5
            }
            if wrongPoints >= 1.0 { wrongViews[0].isHidden = false }
            if wrongPoints >= 2.0 { wrongViews[1].isHidden = false }
            if wrongPoints >= 3.0 {
                wrongViews[2].isHidden = false
                isBubbleWorkable = false
                isGameLose = true
                stopAllBubbles()
                reportGameResult()
                return
            }
        } else if milk.playType == "game3" {
            if b.pickType == 0, b.pickBarrelIndex >= 0, b.pickBarrelIndex < barrelViews.count {
                let bv = barrelViews[b.pickBarrelIndex]
                UIView.animate(withDuration: 0.15, animations: {
                    bv.transform = CGAffineTransform(scaleX: 1.2, y: 1.2)
                }, completion: { _ in
                    UIView.animate(withDuration: 0.15) {
                        bv.transform = .identity
                    }
                })
            }
        }

        if activeBubbles.isEmpty && isBubbleWorkable {
            if !triggerNextBurp() {
                reportGameResult()
            }
        }
    }

    private func reportGameResult() {
        barrelGroup.isHidden = true
        homeBtn.isHidden = false

        if !isGameLose, let milk = currentMilk {
            let target = Double(bubbleNonBombCount) * 0.8
            if milk.playType == "game1" {
                isGameLose = Double(bubbleExplodeCount) < target
            } else if milk.playType == "game3" {
                isGameLose = Double(bubblePickCount) < target
            }
        }

        let animType = isGameLose ? milkConfig.animGameLose : milkConfig.animGameWin
        isGameLose = false
        AnimationManager.shared.listener = self
        AnimationManager.shared.playAnimType(animType)
        bottleButtons.forEach { $0.isEnabled = true }
    }

    private func stopAllBubbles() {
        isBubbleWorkable = false
        bubbleMoveTimer?.invalidate()
        bubbleMoveTimer = nil
        for b in activeBubbles {
            b.isLiving = false
            b.activeTimer?.invalidate()
            b.view.removeFromSuperview()
        }
        activeBubbles.removeAll()
    }

    private func playSFX(_ resName: String) {
        guard let url = ResourceLoader.shared.audioURL(resName: resName) else { return }
        if let p = try? AVAudioPlayer(contentsOf: url) {
            p.prepareToPlay()
            p.play()
            sfxPlayers.append(p)
            if sfxPlayers.count > 12 {
                sfxPlayers.removeFirst()
            }
        }
    }
}
