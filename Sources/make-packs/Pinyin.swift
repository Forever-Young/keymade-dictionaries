import Foundation

/// Pinyin spellings: the 9-key digits of a syllable and its Zhuyin (bopomofo) spelling.
enum Pinyin {
    /// The 9-key pad's digit for a letter (abc → 2 … wxyz → 9).
    static func t9(_ letters: String) -> String {
        String(letters.compactMap { ch -> Character? in
            switch ch {
            case "a", "b", "c": "2"
            case "d", "e", "f": "3"
            case "g", "h", "i": "4"
            case "j", "k", "l": "5"
            case "m", "n", "o": "6"
            case "p", "q", "r", "s": "7"
            case "t", "u", "v", "ü": "8"
            case "w", "x", "y", "z": "9"
            default: nil
            }
        })
    }

    /// The 9-key pad's letters for each digit, for its labels.
    static let t9Letters: [Character: String] = ["2": "abc", "3": "def", "4": "ghi", "5": "jkl", "6": "mno",
                                                         "7": "pqrs", "8": "tuv", "9": "wxyz"]

    static let initials: [(String, String)] = [
        ("zh", "ㄓ"), ("ch", "ㄔ"), ("sh", "ㄕ"), ("b", "ㄅ"), ("p", "ㄆ"), ("m", "ㄇ"), ("f", "ㄈ"), ("d", "ㄉ"),
        ("t", "ㄊ"), ("n", "ㄋ"), ("l", "ㄌ"), ("g", "ㄍ"), ("k", "ㄎ"), ("h", "ㄏ"), ("j", "ㄐ"), ("q", "ㄑ"),
        ("x", "ㄒ"), ("r", "ㄖ"), ("z", "ㄗ"), ("c", "ㄘ"), ("s", "ㄙ"),
    ]

    static let finals: [String: String] = [
        "a": "ㄚ", "o": "ㄛ", "e": "ㄜ", "ai": "ㄞ", "ei": "ㄟ", "ao": "ㄠ", "ou": "ㄡ", "an": "ㄢ", "en": "ㄣ",
        "ang": "ㄤ", "eng": "ㄥ", "ong": "ㄨㄥ", "er": "ㄦ", "eh": "ㄝ",
        "i": "ㄧ", "ia": "ㄧㄚ", "ie": "ㄧㄝ", "iao": "ㄧㄠ", "iu": "ㄧㄡ", "ian": "ㄧㄢ", "in": "ㄧㄣ",
        "iang": "ㄧㄤ", "ing": "ㄧㄥ", "iong": "ㄩㄥ",
        "u": "ㄨ", "ua": "ㄨㄚ", "uo": "ㄨㄛ", "uai": "ㄨㄞ", "ui": "ㄨㄟ", "uan": "ㄨㄢ", "un": "ㄨㄣ", "uang": "ㄨㄤ",
        "v": "ㄩ", "ve": "ㄩㄝ", "van": "ㄩㄢ", "vn": "ㄩㄣ", "ue": "ㄩㄝ",
    ]

    static let whole: [String: String] = [
        "zhi": "ㄓ", "chi": "ㄔ", "shi": "ㄕ", "ri": "ㄖ", "zi": "ㄗ", "ci": "ㄘ", "si": "ㄙ",
        "yi": "ㄧ", "ya": "ㄧㄚ", "yo": "ㄧㄛ", "ye": "ㄧㄝ", "yai": "ㄧㄞ", "yao": "ㄧㄠ", "you": "ㄧㄡ", "yan": "ㄧㄢ",
        "yin": "ㄧㄣ", "yang": "ㄧㄤ", "ying": "ㄧㄥ", "yong": "ㄩㄥ", "yu": "ㄩ", "yue": "ㄩㄝ", "yuan": "ㄩㄢ", "yun": "ㄩㄣ",
        "wu": "ㄨ", "wa": "ㄨㄚ", "wo": "ㄨㄛ", "wai": "ㄨㄞ", "wei": "ㄨㄟ", "wan": "ㄨㄢ", "wen": "ㄨㄣ",
        "wang": "ㄨㄤ", "weng": "ㄨㄥ",
    ]

    /// A toneless pinyin syllable in Zhuyin ("zhong" → "ㄓㄨㄥ", "lü"/"lv" → "ㄌㄩ"); nil when it isn't one.
    static func zhuyin(_ syllable: String) -> String? {
        let s = syllable.lowercased().replacingOccurrences(of: "ü", with: "v")
        if let w = whole[s] ?? (finals[s].flatMap { s.hasPrefix("i") || s.hasPrefix("u") || s.hasPrefix("v") ? nil : $0 }) {
            return w
        }
        for (ini, z) in initials where s.hasPrefix(ini) {
            var fin = String(s.dropFirst(ini.count))
            // After j, q, x the u is ü.
            if ["j", "q", "x"].contains(ini), fin.hasPrefix("u") { fin = "v" + fin.dropFirst() }
            guard let f = finals[fin] else { return nil }
            return z + f
        }
        return nil
    }

    /// Zhuyin tone marks, left out of readings (the dictionaries are toneless).
    static let toneMarks: Set<Character> = ["ˊ", "ˇ", "ˋ", "˙"]

    /// Is this Zhuyin (bopomofo letters or tone marks)?
    static func isZhuyin(_ ch: Character) -> Bool {
        toneMarks.contains(ch) || ch.unicodeScalars.allSatisfy { (0x3105...0x312F).contains($0.value) }
    }
}
