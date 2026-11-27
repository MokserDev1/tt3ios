import UIKit

final class WelcomeViewController: StageViewController {
    private let bgImageView = UIImageView()
    private var hasTransitioned = false

    override func viewDidLoad() {
        super.viewDidLoad()
        bgImageView.contentMode = .scaleToFill
        bgImageView.image = ResourceLoader.shared.loadDrawable(named: "welcome")
        stageView.addSubview(bgImageView)

        // Pre-warm singletons during splash (just like WelcomeActivity.onCreate + 500ms)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            _ = AnimationManager.shared
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) { [weak self] in
            self?.enterMain()
        }
    }

    override func layoutStageSubviews() {
        bgImageView.frame = stageView.bounds
    }

    private func enterMain() {
        guard !hasTransitioned else { return }
        hasTransitioned = true
        let mainVC = MainViewController()
        mainVC.modalPresentationStyle = .fullScreen
        if let window = view.window {
            window.rootViewController = mainVC
            UIView.transition(with: window, duration: 0.25, options: .transitionCrossDissolve, animations: nil)
        } else {
            present(mainVC, animated: false)
        }
    }
}
