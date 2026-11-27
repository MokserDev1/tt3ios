import Foundation
import CoreMotion

final class AccelerometerManager {
    static let shared = AccelerometerManager()

    private let motionManager = CMMotionManager()
    private let checkCount = 10
    private let maxDurationSec: TimeInterval = 1.3
    private let minXDistance: Double = 2.0

    private var currentFlag = 0
    private var flagTimes: [TimeInterval] = []
    private var lastMaxX: Double = 0
    private var lastMaxXTime: TimeInterval = 0

    var onShakeDetected: (() -> Void)?

    private init() {}

    func startWatch() {
        reset()
        guard motionManager.isAccelerometerAvailable else { return }
        motionManager.accelerometerUpdateInterval = 0.02
        motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let self = self, let data = data else { return }
            let x = data.acceleration.x * 9.81
            let flag = x < 0 ? -1 : 1
            if flag != self.currentFlag {
                if self.lastMaxX >= self.minXDistance {
                    self.flagTimes.append(self.lastMaxXTime)
                }
                self.lastMaxX = 0
                self.currentFlag = flag
            } else if abs(x) > self.lastMaxX {
                self.lastMaxX = abs(x)
                self.lastMaxXTime = Date().timeIntervalSince1970
            }

            if self.flagTimes.count >= self.checkCount {
                if let first = self.flagTimes.first, let last = self.flagTimes.last, (last - first) <= self.maxDurationSec {
                    self.onShakeDetected?()
                }
                self.reset()
            }
        }
    }

    func stopWatch() {
        motionManager.stopAccelerometerUpdates()
    }

    private func reset() {
        flagTimes.removeAll()
        currentFlag = 0
        lastMaxX = 0
    }
}
