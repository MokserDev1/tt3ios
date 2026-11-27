import UIKit
import AVFoundation

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
    ) -> Bool {
        configureAudioSession()

        let window = UIWindow(frame: UIScreen.main.bounds)
        window.backgroundColor = .black
        window.rootViewController = WelcomeViewController()
        window.makeKeyAndVisible()
        self.window = window
        return true
    }

    func applicationWillResignActive(_ application: UIApplication) {
        NotificationCenter.default.post(name: .appWillPause, object: nil)
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        configureAudioSession()
        NotificationCenter.default.post(name: .appDidResume, object: nil)
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(
                .playAndRecord,
                mode: .default,
                options: [.defaultToSpeaker, .allowBluetooth]
            )
            try session.setActive(true)
        } catch {
            print("[AppDelegate] AudioSession error: \(error)")
        }
    }
}

extension Notification.Name {
    static let appWillPause = Notification.Name("TalkingTom3.appWillPause")
    static let appDidResume = Notification.Name("TalkingTom3.appDidResume")
}
