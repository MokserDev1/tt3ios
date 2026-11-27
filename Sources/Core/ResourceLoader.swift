import UIKit

final class ResourceLoader {
    static let shared = ResourceLoader()

    private var imageCache: [String: UIImage] = [:]
    private let cacheLock = NSLock()

    private init() {}

    private var isChineseLocale: Bool {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.lowercased().hasPrefix("zh")
    }

    func assetURL(relativePath: String) -> URL? {
        let clean = relativePath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if let resURL = Bundle.main.resourceURL {
            let direct = resURL.appendingPathComponent("assets").appendingPathComponent(clean)
            if FileManager.default.fileExists(atPath: direct.path) {
                return direct
            }
        }
        let ns = clean as NSString
        let dir = ns.deletingLastPathComponent
        let file = ns.lastPathComponent
        let ext = (file as NSString).pathExtension
        let name = (file as NSString).deletingPathExtension

        let subDir = dir.isEmpty ? "assets" : "assets/\(dir)"
        if let url = Bundle.main.url(forResource: name, withExtension: ext.isEmpty ? nil : ext, subdirectory: subDir) {
            return url
        }
        return nil
    }

    func assetData(relativePath: String) -> Data? {
        guard let url = assetURL(relativePath: relativePath) else { return nil }
        return try? Data(contentsOf: url)
    }

    /// Loads an image from `assets/` (e.g., `imgs/default_stand/stand_001` -> `.jpg` or `.png`).
    func loadAssetImage(resName: String, cached: Bool = false) -> UIImage? {
        let trimmed = resName.trimmingCharacters(in: .whitespacesAndNewlines)
        if cached {
            cacheLock.lock()
            let hit = imageCache[trimmed]
            cacheLock.unlock()
            if let hit = hit { return hit }
        }

        let extensions = (trimmed as NSString).pathExtension.isEmpty ? ["jpg", "png"] : [""]
        for ext in extensions {
            let path = ext.isEmpty ? trimmed : "\(trimmed).\(ext)"
            if let url = assetURL(relativePath: path), let img = UIImage(contentsOfFile: url.path) {
                if cached {
                    cacheLock.lock()
                    imageCache[trimmed] = img
                    cacheLock.unlock()
                }
                return img
            }
        }
        return nil
    }

    /// Loads a drawable from `drawables/` (or `drawables-zh/` when device locale is Chinese).
    func loadDrawable(named name: String) -> UIImage? {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        cacheLock.lock()
        if let hit = imageCache["drawable:\(clean)"] {
            cacheLock.unlock()
            return hit
        }
        cacheLock.unlock()

        let subdirs = isChineseLocale ? ["drawables-zh", "drawables"] : ["drawables"]
        let exts = ["png", "jpg", "jpeg"]

        for sub in subdirs {
            for ext in exts {
                if let url = Bundle.main.url(forResource: clean, withExtension: ext, subdirectory: sub),
                   let img = UIImage(contentsOfFile: url.path) {
                    cacheLock.lock()
                    imageCache["drawable:\(clean)"] = img
                    cacheLock.unlock()
                    return img
                }
            }
        }
        return nil
    }

    func audioURL(resName: String) -> URL? {
        let clean = resName.trimmingCharacters(in: .whitespacesAndNewlines)
        let path = clean.hasSuffix(".wav") ? clean : "\(clean).wav"
        return assetURL(relativePath: path)
    }

    func clearTransientCache() {
        cacheLock.lock()
        imageCache.removeAll()
        cacheLock.unlock()
    }
}
