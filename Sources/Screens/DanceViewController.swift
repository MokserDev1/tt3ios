import UIKit

final class DanceViewController: StageViewController {
    private let layout = XMLConfigParser.parseLayout(name: "dance")
    private let coreImg = UIImageView()
    private let homeBtn = UIButton(type: .custom)

    override func viewDidLoad() {
        super.viewDidLoad()
        coreImg.contentMode = .scaleToFill
        coreImg.image = ResourceLoader.shared.loadDrawable(named: "theme_dance_startup")
        coreImg.isUserInteractionEnabled = true
        stageView.addSubview(coreImg)

        homeBtn.setBackgroundImage(ResourceLoader.shared.loadDrawable(named: "home"), for: .normal)
        homeBtn.addTarget(self, action: #selector(onHomeTapped), for: .touchUpInside)
        stageView.addSubview(homeBtn)

        AnimationManager.shared.currentTheme = "dance"
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        homeBtn.isEnabled = true
        AnimationManager.shared.targetView = coreImg
        AnimationManager.shared.currentTheme = "dance"
        GestureDetector.shared.onGestureChanged = { g in
            AnimationManager.shared.playGesture(g)
        }
        GestureDetector.shared.reset()
        AnimationManager.shared.playAnimType("dance_dance1")
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        AnimationManager.shared.listener = nil
        AnimationManager.shared.stopCurrentAnim()
        GestureDetector.shared.isWatchGesture = false
    }

    override func layoutStageSubviews() {
        if let d = layout["coreImg"] { coreImg.frame = scaledRect(d) }
        if let d = layout["home"] { homeBtn.frame = scaledRect(d) }
    }

    @objc private func onHomeTapped() {
        homeBtn.isEnabled = false
        dismiss(animated: false)
    }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        GestureDetector.shared.handleTouchBegan(at: toBasePoint(t.location(in: stageView)))
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        GestureDetector.shared.handleTouchMoved(at: toBasePoint(t.location(in: stageView)))
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        guard let t = touches.first else { return }
        GestureDetector.shared.handleTouchEnded(at: toBasePoint(t.location(in: stageView)))
    }
}
