import UIKit

final class StageViewController: UIViewController {
    let stageView = UIView()
    let baseWidth: CGFloat = 480
    let baseHeight: CGFloat = 800

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .portrait }
    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        stageView.clipsToBounds = true
        view.addSubview(stageView)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let safe = view.safeAreaLayoutGuide.layoutFrame
        guard safe.width > 0, safe.height > 0 else { return }
        let scale = min(safe.width / baseWidth, safe.height / baseHeight)
        let w = baseWidth * scale
        let h = baseHeight * scale
        stageView.frame = CGRect(
            x: safe.minX + (safe.width - w) * 0.5,
            y: safe.minY + (safe.height - h) * 0.5,
            width: w,
            height: h
        )
        layoutStageSubviews()
    }

    func layoutStageSubviews() {
        // Subclasses override to position views using `scaledRect(_:)`
    }

    func scaledRect(_ desc: ViewDesc) -> CGRect {
        let sx = stageView.bounds.width / baseWidth
        let sy = stageView.bounds.height / baseHeight
        return CGRect(
            x: desc.x * sx,
            y: desc.y * sy,
            width: desc.width * sx,
            height: desc.height * sy
        )
    }

    func scaledRect(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> CGRect {
        let sx = stageView.bounds.width / baseWidth
        let sy = stageView.bounds.height / baseHeight
        return CGRect(x: x * sx, y: y * sy, width: width * sx, height: height * sy)
    }

    func toBasePoint(_ pointInStage: CGPoint) -> CGPoint {
        guard stageView.bounds.width > 0, stageView.bounds.height > 0 else { return .zero }
        return CGPoint(
            x: (pointInStage.x / stageView.bounds.width) * baseWidth,
            y: (pointInStage.y / stageView.bounds.height) * baseHeight
        )
    }
}
