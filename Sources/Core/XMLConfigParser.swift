import Foundation
import CoreGraphics

final class XMLConfigParser: NSObject, XMLParserDelegate {
    private enum Mode {
        case context
        case layout
        case animationConfig
        case playerConfig
        case milkConfig
        case bubbleConfig
        case studyConfig
    }

    private var mode: Mode = .context
    private var stack: [String] = []
    private var textBuffer = ""

    // Context
    private var contextConfig = ContextConfig()

    // Layout
    private var viewDescs: [ViewDesc] = []
    private var curViewDesc: ViewDesc?

    // AnimationConfig
    private var animItems: [AnimationConfigItem] = []
    private var curAnimItem: AnimationConfigItem?
    private var curGesture: GestureDesc?
    private var curCondition: ConditionDesc?

    // PlayerConfig
    private var playerItems: [PlayerFrameItem] = []
    private var curPlayerItem: PlayerFrameItem?

    // MilkConfig
    private var milkConfig = MilkConfig()
    private var curMilk: MilkBottleConfig?
    private var curBurp: BurpConfig?

    // BubbleConfig
    private var bubbleConfig = BubbleConfig()
    private var curBubbleAnim: BubbleAnimationConfig?
    private var curImgAnimItem: ImgAnimItemConfig?
    private var curImgAnimTarget: String = ""
    private var curMapping: BubbleBarrelMapping?

    // StudyConfig
    private var studyConfig = StudyConfig()
    private var curStudyEntry: StudyEntryConfig?

    static func parseContextConfig() -> ContextConfig {
        guard let data = ResourceLoader.shared.assetData(relativePath: "configs/context_config.xml") else {
            return ContextConfig()
        }
        let p = XMLConfigParser()
        p.mode = .context
        p.run(data: data)
        return p.contextConfig
    }

    static func parseLayout(name: String) -> [String: ViewDesc] {
        guard let data = ResourceLoader.shared.assetData(relativePath: "configs/layout/\(name)_base_dimen.xml") else {
            return [:]
        }
        let p = XMLConfigParser()
        p.mode = .layout
        p.run(data: data)
        var dict: [String: ViewDesc] = [:]
        for d in p.viewDescs { dict[d.id] = d }
        return dict
    }

    static func parseAnimationConfig() -> [AnimationConfigItem] {
        guard let data = ResourceLoader.shared.assetData(relativePath: "configs/animation_config.xml") else {
            return []
        }
        let p = XMLConfigParser()
        p.mode = .animationConfig
        p.run(data: data)
        return p.animItems
    }

    static func parsePlayerConfig(resName: String) -> [PlayerFrameItem] {
        let path = resName.hasSuffix(".xml") ? resName : "\(resName).xml"
        guard let data = ResourceLoader.shared.assetData(relativePath: path) else {
            return []
        }
        let p = XMLConfigParser()
        p.mode = .playerConfig
        p.run(data: data)
        return p.playerItems
    }

    static func parseMilkConfig() -> MilkConfig {
        guard let data = ResourceLoader.shared.assetData(relativePath: "configs/milk_config.xml") else {
            return MilkConfig()
        }
        let p = XMLConfigParser()
        p.mode = .milkConfig
        p.run(data: data)
        return p.milkConfig
    }

    static func parseBubbleConfig() -> BubbleConfig {
        guard let data = ResourceLoader.shared.assetData(relativePath: "configs/bubble_config.xml") else {
            return BubbleConfig()
        }
        let p = XMLConfigParser()
        p.mode = .bubbleConfig
        p.run(data: data)
        return p.bubbleConfig
    }

    static func parseStudyConfig() -> StudyConfig {
        guard let data = ResourceLoader.shared.assetData(relativePath: "configs/study_config.xml") else {
            return StudyConfig()
        }
        let p = XMLConfigParser()
        p.mode = .studyConfig
        p.run(data: data)
        return p.studyConfig
    }

    private func run(data: Data) {
        let parser = XMLParser(data: data)
        parser.delegate = self
        parser.parse()
    }

    private static func parseBracketList(_ raw: String) -> [String] {
        let t = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard t.hasPrefix("[") && t.hasSuffix("]") else {
            return t.isEmpty ? [] : [t]
        }
        let inner = String(t.dropFirst().dropLast())
        return inner.split(separator: ",").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        stack.append(elementName)
        textBuffer = ""

        switch mode {
        case .layout:
            if elementName == "ViewDesc" {
                curViewDesc = ViewDesc(id: "", x: 0, y: 0, width: 0, height: 0)
            }
        case .animationConfig:
            if elementName == "Item" {
                curAnimItem = AnimationConfigItem(animation: AnimationDesc(type: "", resName: ""))
            } else if elementName == "Gesture" {
                curGesture = GestureDesc(l: 0, t: 0, r: 0, b: 0, type: "click")
            } else if elementName == "ConditionDesc" {
                curCondition = ConditionDesc(type: "", data: [])
            }
        case .playerConfig:
            if elementName == "Item" {
                curPlayerItem = PlayerFrameItem(resName: "", durationMs: 100)
            }
        case .milkConfig:
            if elementName == "Milk" {
                curMilk = MilkBottleConfig(brand: "")
            } else if elementName == "Burp" {
                curBurp = BurpConfig(anim: "", bubbleNum: 0)
            }
        case .bubbleConfig:
            if elementName == "BubbleAnimation" {
                curBubbleAnim = BubbleAnimationConfig(growImg: "", activeAnim: [], bombAnim: [], dieAnim: [], explodeAnim: [])
            } else if elementName == "activeAnim" || elementName == "bombAnim" || elementName == "dieAnim" || elementName == "explodeAnim" {
                curImgAnimTarget = elementName
            } else if elementName == "ImgAnimItem" {
                curImgAnimItem = ImgAnimItemConfig(img: "", durationMs: 100)
            } else if elementName == "BubbleBarrelMapping" {
                curMapping = BubbleBarrelMapping(bubble: "", barrel: "")
            }
        case .studyConfig:
            if elementName == "Entry" {
                curStudyEntry = StudyEntryConfig(image: "", rightChoiceKey: "")
            }
        case .context:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        textBuffer += string
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        let val = textBuffer.trimmingCharacters(in: .whitespacesAndNewlines)
        let parent = stack.count >= 2 ? stack[stack.count - 2] : ""

        switch mode {
        case .context:
            if elementName == "baseWidth", let v = Double(val) { contextConfig.baseWidth = CGFloat(v) }
            if elementName == "baseHeight", let v = Double(val) { contextConfig.baseHeight = CGFloat(v) }

        case .layout:
            if elementName == "ViewDesc", let v = curViewDesc {
                viewDescs.append(v)
                curViewDesc = nil
            } else if curViewDesc != nil {
                switch elementName {
                case "id": curViewDesc?.id = val
                case "x": curViewDesc?.x = CGFloat(Double(val) ?? 0)
                case "y": curViewDesc?.y = CGFloat(Double(val) ?? 0)
                case "width": curViewDesc?.width = CGFloat(Double(val) ?? 0)
                case "height": curViewDesc?.height = CGFloat(Double(val) ?? 0)
                default: break
                }
            }

        case .animationConfig:
            if elementName == "Item", let item = curAnimItem {
                animItems.append(item)
                curAnimItem = nil
            } else if elementName == "Gesture", let g = curGesture {
                curAnimItem?.gestures.append(g)
                curGesture = nil
            } else if elementName == "ConditionDesc", let c = curCondition {
                curAnimItem?.conditionDescs.append(c)
                curCondition = nil
            } else if parent == "animation" {
                switch elementName {
                case "type": curAnimItem?.animation.type = val
                case "resName": curAnimItem?.animation.resName = val
                case "theme": curAnimItem?.animation.theme = val
                case "friendTypes": curAnimItem?.animation.friendTypes = Self.parseBracketList(val)
                case "isStillType": curAnimItem?.animation.isStillType = (val == "true")
                case "isFreeTime": curAnimItem?.animation.isFreeTime = (val == "true")
                case "isRecordType": curAnimItem?.animation.isRecordType = (val == "true")
                case "isTalkType": curAnimItem?.animation.isTalkType = (val == "true")
                default: break
                }
            } else if parent == "Gesture" {
                switch elementName {
                case "l": curGesture?.l = CGFloat(Double(val) ?? 0)
                case "t": curGesture?.t = CGFloat(Double(val) ?? 0)
                case "r": curGesture?.r = CGFloat(Double(val) ?? 0)
                case "b": curGesture?.b = CGFloat(Double(val) ?? 0)
                case "type": curGesture?.type = val
                default: break
                }
            } else if parent == "ConditionDesc" {
                switch elementName {
                case "type": curCondition?.type = val
                case "data": curCondition?.data = Self.parseBracketList(val)
                case "isReverseCheck": curCondition?.isReverseCheck = (val == "true")
                case "isPrePass": curCondition?.isPrePass = (val == "true")
                default: break
                }
            }

        case .playerConfig:
            if elementName == "Item", let item = curPlayerItem {
                playerItems.append(item)
                curPlayerItem = nil
            } else if curPlayerItem != nil {
                switch elementName {
                case "resName": curPlayerItem?.resName = val
                case "duration": curPlayerItem?.durationMs = Int(val) ?? 100
                case "audioResName": curPlayerItem?.audioResName = val
                case "isUncontrollable": curPlayerItem?.isUncontrollable = (val == "true")
                default: break
                }
            }

        case .milkConfig:
            if elementName == "Milk", let m = curMilk {
                milkConfig.milks.append(m)
                curMilk = nil
            } else if elementName == "Burp", let b = curBurp {
                curMilk?.burps.append(b)
                curBurp = nil
            } else if parent == "Milk" {
                switch elementName {
                case "brand": curMilk?.brand = val
                case "playType": curMilk?.playType = val
                case "isContainBomb": curMilk?.isContainBomb = (val == "true")
                case "isAllowUserMove": curMilk?.isAllowUserMove = (val == "true")
                default: break
                }
            } else if parent == "Burp" {
                switch elementName {
                case "anim": curBurp?.anim = val
                case "bubbleNum": curBurp?.bubbleNum = Int(val) ?? 0
                default: break
                }
            } else if parent == "MilkConfig" {
                switch elementName {
                case "animEnter": milkConfig.animEnter = val
                case "animDrink": milkConfig.animDrink = val
                case "animAfterBurp": milkConfig.animAfterBurp = val
                case "animGameWin": milkConfig.animGameWin = val
                case "animGameLose": milkConfig.animGameLose = val
                case "audioBg": milkConfig.audioBg = val
                default: break
                }
            }

        case .bubbleConfig:
            if elementName == "BubbleAnimation", let ba = curBubbleAnim {
                bubbleConfig.animations.append(ba)
                curBubbleAnim = nil
            } else if elementName == "ImgAnimItem", let item = curImgAnimItem {
                switch curImgAnimTarget {
                case "activeAnim": curBubbleAnim?.activeAnim.append(item)
                case "bombAnim": curBubbleAnim?.bombAnim.append(item)
                case "dieAnim": curBubbleAnim?.dieAnim.append(item)
                case "explodeAnim":
                    // bubble_config.xml has duplicate explodeAnim on BubbleAnimation 1; keep first
                    if curBubbleAnim?.explodeAnim.isEmpty == true {
                        curBubbleAnim?.explodeAnim.append(item)
                    }
                default: break
                }
                curImgAnimItem = nil
            } else if elementName == "BubbleBarrelMapping", let m = curMapping {
                bubbleConfig.bubbleBarrelMappings.append(m)
                curMapping = nil
            } else if parent == "growAnim" && elementName == "img" {
                curBubbleAnim?.growImg = val
            } else if parent == "ImgAnimItem" {
                if elementName == "img" { curImgAnimItem?.img = val }
                if elementName == "duration" { curImgAnimItem?.durationMs = Int(val) ?? 100 }
            } else if parent == "BubbleBarrelMapping" {
                if elementName == "bubble" { curMapping?.bubble = val }
                if elementName == "barrel" { curMapping?.barrel = val }
            } else if parent == "BubbleConfig" {
                switch elementName {
                case "initX": bubbleConfig.initX = CGFloat(Double(val) ?? 210)
                case "initY": bubbleConfig.initY = CGFloat(Double(val) ?? 310)
                case "moveInterval": bubbleConfig.moveIntervalMs = Int(val) ?? 15
                case "moveStep": bubbleConfig.moveStep = CGFloat(Double(val) ?? 4)
                case "maxBubblesInSreen": bubbleConfig.maxBubblesInScreen = Int(val) ?? 100
                case "explodeAudio": bubbleConfig.explodeAudio = val
                case "bombAudio": bubbleConfig.bombAudio = val
                case "inBarrelAudio": bubbleConfig.inBarrelAudio = val
                default: break
                }
            }

        case .studyConfig:
            if elementName == "Entry", let e = curStudyEntry {
                studyConfig.entries.append(e)
                curStudyEntry = nil
            } else if parent == "Entry" {
                if elementName == "image" { curStudyEntry?.image = val }
                if elementName == "rightChoice" { curStudyEntry?.rightChoiceKey = val }
            } else if parent == "StudyConfig" {
                switch elementName {
                case "animEnter": studyConfig.animEnter = val
                case "animLeave": studyConfig.animLeave = val
                case "animCorrect": studyConfig.animCorrect = val
                case "animIncorrect": studyConfig.animIncorrect = val
                case "animWin": studyConfig.animWin = val
                case "animLose": studyConfig.animLose = val
                case "animSad": studyConfig.animSad = val
                case "audioBg": studyConfig.audioBg = val
                default: break
                }
            }
        }

        _ = stack.popLast()
        textBuffer = ""
    }
}
