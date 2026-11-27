import UIKit

final class CapturePlayViewController: StageViewController, CaptureListener {
    private let coreImg = UIImageView()
    private let playEndButton = UIButton(type: .custom)

    override func viewDidLoad() {
        super.viewDidLoad()
        coreImg.contentMode = .scaleToFill
        stageView.addSubview(coreImg)

        playEndButton.setImage(ResourceLoader.shared.loadDrawable(named: "play_end"), for: .normal)
        playEndButton.addTarget(self, action: #selector(onPlayEndTapped), for: .touchUpInside)
        stageView.addSubview(playEndButton)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        AnimationManager.shared.targetView = coreImg
        AnimationManager.shared.captureListener = self
        AnimationManager.shared.playCapture()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        AnimationManager.shared.stopPlayCapture()
    }

    override func layoutStageSubviews() {
        coreImg.frame = stageView.bounds
        let imgSize = playEndButton.image(for: .normal)?.size ?? CGSize(width: 60, height: 60)
        let sx = stageView.bounds.width / baseWidth
        playEndButton.frame = CGRect(
            x: 10 * sx,
            y: 10 * sx,
            width: imgSize.width * sx,
            height: imgSize.height * sx
        )
    }

    @objc private func onPlayEndTapped() {
        AnimationManager.shared.stopPlayCapture()
    }

    func onCaptureStart() {}
    func onCaptureEnd() {}
    func onCapturePlayStart() {}
    func onCapturePlayEnd() {
        dismiss(animated: true)
    }
    func onCaptureVideoFinish() {}
}
