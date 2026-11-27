import UIKit

struct DetectedGesture {
    var rect: CGRect
    var type: String
}

final class GestureDetector {
    static let shared = GestureDetector()

    private let gestureDistance: CGFloat = 30.0
    var isWatchGesture = false
    var directionBaseGesture: GestureDesc?
    var onGestureChanged: ((DetectedGesture) -> Void)?

    private var originPoint: CGPoint = .zero
    private var currentPoint: CGPoint = .zero
    private var isMoved = false
    private var currentDirection: Int = -1

    private init() {}

    func reset() {
        isWatchGesture = true
        isMoved = false
        currentDirection = -1
        directionBaseGesture = nil
    }

    func handleTouchBegan(at basePoint: CGPoint) {
        guard isWatchGesture else { return }
        originPoint = basePoint
        currentPoint = basePoint
        isMoved = false
        currentDirection = -1
        directionBaseGesture = nil
    }

    func handleTouchMoved(at basePoint: CGPoint) {
        guard isWatchGesture else { return }
        currentPoint = basePoint
        currentDirection = detectDirection()
        if currentDirection != -1 {
            isMoved = true
            emitGesture()
        }
    }

    func handleTouchEnded(at basePoint: CGPoint) {
        guard isWatchGesture else { return }
        currentPoint = basePoint
        if !isMoved {
            emitGesture()
        }
    }

    private func detectDirection() -> Int {
        let dx = currentPoint.x - originPoint.x
        let dy = currentPoint.y - originPoint.y
        if abs(dx) > gestureDistance || abs(dy) > gestureDistance {
            if abs(dx) > abs(dy) {
                return dx > 0 ? 2 : 3
            } else {
                return dy > 0 ? 0 : 1
            }
        }
        return -1
    }

    private func emitGesture() {
        let l = min(originPoint.x, currentPoint.x)
        let t = min(originPoint.y, currentPoint.y)
        let r = max(originPoint.x, currentPoint.x)
        let b = max(originPoint.y, currentPoint.y)
        let rect = CGRect(x: l, y: t, width: r - l, height: b - t)

        let type: String
        switch currentDirection {
        case 0: type = "top_to_bottom_move"
        case 1: type = "bottom_to_top_move"
        case 2: type = "left_to_right_move"
        case 3: type = "right_to_left_move"
        default: type = "click"
        }

        let g = DetectedGesture(rect: rect, type: type)
        let shouldEmit: Bool
        if let base = directionBaseGesture {
            shouldEmit = (type == "click") || (base.type != type) || !base.contains(rect: rect)
        } else {
            shouldEmit = true
        }

        if shouldEmit {
            onGestureChanged?(g)
        }
        originPoint = currentPoint
    }
}
