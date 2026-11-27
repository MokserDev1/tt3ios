import Foundation
import CoreGraphics

struct ContextConfig {
    var baseWidth: CGFloat = 480
    var baseHeight: CGFloat = 800
}

struct ViewDesc {
    var id: String
    var x: CGFloat
    var y: CGFloat
    var width: CGFloat
    var height: CGFloat

    var rect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }
}

struct GestureDesc {
    var l: CGFloat
    var t: CGFloat
    var r: CGFloat
    var b: CGFloat
    var type: String

    func contains(type gestureType: String) -> Bool {
        if type == "all" { return true }
        return type == gestureType
    }

    func contains(rect: CGRect) -> Bool {
        return rect.minX >= l && rect.maxX <= r && rect.minY >= t && rect.maxY <= b
    }
}

struct ConditionDesc {
    var type: String
    var data: [String]
    var isReverseCheck: Bool = false
    var isPrePass: Bool = false
}

struct AnimationDesc {
    var type: String
    var resName: String
    var theme: String = "default"
    var friendTypes: [String] = []
    var isStillType: Bool = false
    var isFreeTime: Bool = false
    var isRecordType: Bool = false
    var isTalkType: Bool = false
}

struct AnimationConfigItem {
    var animation: AnimationDesc
    var gestures: [GestureDesc] = []
    var conditionDescs: [ConditionDesc] = []
}

struct PlayerFrameItem {
    var resName: String
    var durationMs: Int
    var audioResName: String?
    var isUncontrollable: Bool = false
}

struct BurpConfig {
    var anim: String
    var bubbleNum: Int
}

struct MilkBottleConfig {
    var brand: String
    var playType: String = "none"
    var isContainBomb: Bool = false
    var isAllowUserMove: Bool = false
    var burps: [BurpConfig] = []
}

struct MilkConfig {
    var animEnter: String = "milk_startup"
    var animDrink: String = "milk_drink"
    var animAfterBurp: String = "milk_after_burp"
    var animGameWin: String = "milk_game_win"
    var animGameLose: String = "milk_game_lose"
    var audioBg: String = "audios/milk_bg"
    var milks: [MilkBottleConfig] = []
}

struct ImgAnimItemConfig {
    var img: String
    var durationMs: Int
}

struct BubbleAnimationConfig {
    var growImg: String
    var activeAnim: [ImgAnimItemConfig]
    var bombAnim: [ImgAnimItemConfig]
    var dieAnim: [ImgAnimItemConfig]
    var explodeAnim: [ImgAnimItemConfig]
}

struct BubbleBarrelMapping {
    var bubble: String
    var barrel: String
}

struct BubbleConfig {
    var animations: [BubbleAnimationConfig] = []
    var initX: CGFloat = 210
    var initY: CGFloat = 310
    var moveIntervalMs: Int = 15
    var moveStep: CGFloat = 4
    var maxBubblesInScreen: Int = 100
    var explodeAudio: String = "audios/milk_explode"
    var bombAudio: String = "audios/milk_bomb"
    var inBarrelAudio: String = "audios/milk_in_barrel"
    var bubbleBarrelMappings: [BubbleBarrelMapping] = []
}

struct StudyEntryConfig {
    var image: String
    var rightChoiceKey: String

    var displayTitle: String {
        StudyStrings.localized(key: rightChoiceKey)
    }
}

struct StudyConfig {
    var animEnter: String = "study_startup"
    var animLeave: String = "study_good_bye"
    var animCorrect: String = "study_yes"
    var animIncorrect: String = "study_no"
    var animWin: String = "study_win"
    var animLose: String = "study_lose"
    var animSad: String = "study_sad"
    var audioBg: String = "audios/study_bg"
    var entries: [StudyEntryConfig] = []
}

enum StudyStrings {
    private static let map: [String: String] = [
        "Football": "Football",
        "Tennis": "Tennis",
        "FieldHockey": "Field Hockey",
        "Badminton": "Badminton",
        "Volleyball": "Volleyball",
        "TableTennis": "Table tennis",
        "Basketball": "Basketball",
        "Swimming": "Swimming",
        "Bicycle": "Bicycle",
        "Gymnastics": "Gymnastics",
        "Equestrian": "Equestrian",
        "Archery": "Archery",
        "Shooting": "Shooting",
        "Fencing": "Fencing",
        "Weightlifting": "Weightlifting",
        "Boxing": "Boxing",
        "Judo": "Judo",
        "Wrestling": "Wrestling",
        "Taekwondo": "Taekwondo",
        "Canoeing": "Canoeing",
        "Rowing": "Rowing",
        "Sailing": "Sailing",
        "WaterBallet": "Water ballet"
    ]

    static func localized(key: String) -> String {
        return map[key] ?? key
    }
}
