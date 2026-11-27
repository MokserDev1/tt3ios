import XCTest
@testable import OriginalGame

final class OriginalGameTests: XCTestCase {
    func testContextAndLayoutsParse() {
        let ctx = XMLConfigParser.parseContextConfig()
        XCTAssertEqual(ctx.baseWidth, 480)
        XCTAssertEqual(ctx.baseHeight, 800)

        for layoutName in ["main", "milk", "study", "dance", "help", "capture_dialog", "capture_transform"] {
            let layout = XMLConfigParser.parseLayout(name: layoutName)
            XCTAssertFalse(layout.isEmpty, "Layout \(layoutName) should not be empty")
        }
    }

    func testAllAnimationsAndResourcesExist() {
        let manager = AnimationManager.shared
        XCTAssertFalse(manager.animations.isEmpty, "Animations should be loaded")
        XCTAssertNotNil(manager.animation(ofType: "to_come_on"))
        XCTAssertNotNil(manager.animation(ofType: "stand"))
        XCTAssertNotNil(manager.animation(ofType: "yawn"))
        XCTAssertNotNil(manager.animation(ofType: "listen"))
        XCTAssertNotNil(manager.animation(ofType: "speak"))
        XCTAssertNotNil(manager.animation(ofType: "dance_dance1"))
        XCTAssertNotNil(manager.animation(ofType: "milk_startup"))
        XCTAssertNotNil(manager.animation(ofType: "study_startup"))
    }

    func testMilkAndBubbleConfigs() {
        let milk = XMLConfigParser.parseMilkConfig()
        XCTAssertEqual(milk.milks.count, 4)
        XCTAssertEqual(milk.milks[0].playType, "game1")
        XCTAssertEqual(milk.milks[1].playType, "game2")
        XCTAssertTrue(milk.milks[1].isContainBomb)
        XCTAssertEqual(milk.milks[2].playType, "game3")
        XCTAssertTrue(milk.milks[2].isAllowUserMove)
        XCTAssertEqual(milk.milks[3].playType, "none")

        let bubble = XMLConfigParser.parseBubbleConfig()
        XCTAssertEqual(bubble.animations.count, 8)
        XCTAssertEqual(bubble.bubbleBarrelMappings.count, 4)
    }

    func testStudyConfigHas23Entries() {
        let study = XMLConfigParser.parseStudyConfig()
        XCTAssertEqual(study.entries.count, 23)
        for entry in study.entries {
            XCTAssertNotNil(ResourceLoader.shared.loadDrawable(named: entry.image), "Missing drawable: \(entry.image)")
        }
    }

    func testMainViewControllerInstantiatesAndLayouts() {
        let vc = MainViewController()
        vc.loadViewIfNeeded()
        vc.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        vc.view.layoutIfNeeded()
        XCTAssertGreaterThan(vc.stageView.bounds.width, 0)
        XCTAssertGreaterThan(vc.stageView.bounds.height, 0)
    }
}
