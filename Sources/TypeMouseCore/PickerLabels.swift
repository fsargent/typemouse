/// Name-based labels for the window picker: Slack is "s", unless another visible app also
/// starts with "s". Then both get two letters from their names ("sl" and "sa").
///
/// The labels are prefix-free: a one-letter label never starts a longer one.
public enum PickerLabels {
    public struct Item: Equatable, Sendable {
        public let windowID: UInt32
        public let appID: String  // bundle identifier, or name when there is none
        public let appName: String

        public init(windowID: UInt32, appID: String, appName: String) {
            self.windowID = windowID
            self.appID = appID
            self.appName = appName
        }
    }

    /// - Parameters:
    ///   - pins: letter -> app id. A pinned app uses its letter instead of its first letter, and owns it:
    ///     other apps skip pinned letters and use the next letter of their name.
    ///   - windowKeys: characters that tell apart several windows of one app (the hint characters).
    ///   - useInputOrder: assign window keys in item order. By default, use window ID order.
    /// - Returns: window id -> label.
    public static func assign(
        _ items: [Item], pins: [Character: String] = [:], windowKeys: [Character], useInputOrder: Bool = false
    ) -> [UInt32: String] {
        let pinnedKey = Dictionary(
            pins.map { ($0.value, Character($0.key.lowercased())) }, uniquingKeysWith: { a, _ in a })
        let windowKeys = Hints.unique(windowKeys.map { Character($0.lowercased()) })

        // Group windows by app and preserve their input order.
        var windows: [String: [UInt32]] = [:]
        var names: [String: String] = [:]
        for item in items {
            windows[item.appID, default: []].append(item.windowID)
            names[item.appID] = item.appName
        }
        if !useInputOrder {
            for id in windows.keys { windows[id]!.sort() }
        }

        // First key per app, then apps grouped by that key. Pinned letters belong to their app only.
        let reserved = Set(pinnedKey.filter { windows[$0.key] != nil }.values)
        var buckets: [Character: [String]] = [:]
        for id in windows.keys {
            let key =
                pinnedKey[id]
                ?? letters(names[id] ?? id).first(where: { !reserved.contains($0) })
                ?? Array("abcdefghijklmnopqrstuvwxyz").first(where: { !reserved.contains($0) })
                ?? "a"
            buckets[key, default: []].append(id)
        }

        var result: [UInt32: String] = [:]
        for (key, apps) in buckets {
            let sortedApps = apps.sorted {
                (names[$0] ?? $0).localizedCaseInsensitiveCompare(names[$1] ?? $1) == .orderedAscending
            }
            let total = sortedApps.reduce(0) { $0 + windows[$1]!.count }

            if total == 1 {
                result[windows[sortedApps[0]]![0]] = String(key)
            } else if sortedApps.count == 1 {
                // One app, several windows: the app letter plus a window key.
                let ids = windows[sortedApps[0]]!
                for (id, suffix) in zip(ids, Hints.generate(count: ids.count, alphabet: windowKeys)) {
                    result[id] = String(key) + suffix
                }
            } else {
                // Several apps share the letter: each takes the next unused letter of its name.
                var used = Set<Character>()
                for app in sortedApps {
                    // Letters after the key's place in the name: "Cursor" moved to "u" continues with "r".
                    let name = letters(names[app] ?? app)
                    let rest = name.firstIndex(of: key).map { Array(name[(name.index(after: $0))...]) } ?? name
                    let candidates = rest + windowKeys + Array("abcdefghijklmnopqrstuvwxyz")
                    guard let second = candidates.first(where: { !used.contains($0) }) else { continue }
                    used.insert(second)
                    let prefix = String(key) + String(second)
                    let ids = windows[app]!
                    if ids.count == 1 {
                        result[ids[0]] = prefix
                    } else {
                        for (id, suffix) in zip(ids, Hints.generate(count: ids.count, alphabet: windowKeys)) {
                            result[id] = prefix + suffix
                        }
                    }
                }
            }
        }
        return result
    }

    /// Lowercase ASCII letters of a name, in order ("1Password" -> "password").
    static func letters(_ name: String) -> [Character] {
        name.lowercased().filter { $0.isASCII && $0.isLetter }.map { $0 }
    }
}
