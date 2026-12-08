import Foundation

/// make-packs mozc  <mozc dictionary_oss folder> <out folder>
/// make-packs rime  <folder with rime-pinyin-simp, rime-luna-pinyin, rime-essay> <out folder>
/// make-packs words <folder of <code>_50k.txt lists> <alphabets.json> <out folder>
///
/// Writes one folder per pack: ja-mozc, zh-hans, zh-hant, words-<code>.

func fail(_ message: String) -> Never {
    FileHandle.standardError.write((message + "\n").data(using: .utf8)!)
    exit(1)
}

func lines(_ path: String) throws -> [Substring] {
    try String(contentsOfFile: path, encoding: .utf8).split(separator: "\n")
}

func folder(_ out: String, _ name: String) throws -> URL {
    let url = URL(fileURLWithPath: out).appendingPathComponent(name)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// Japanese from Mozc's open dictionary: dictionary00–09.txt are "reading lid rid cost word",
/// connection_single_column.txt the matrix, id.def the parts of speech.
func mozc(_ dir: String, _ out: String) throws {
    let ids = try lines(dir + "/id.def")
    let unknown = ids.first { $0.contains("名詞,一般,*,*,*,*,*") }.flatMap { UInt16($0.split(separator: " ")[0]) } ?? 0
    var entries: [Entry] = []
    for i in 0...9 {
        for line in try lines(dir + "/dictionary0\(i).txt") {
            let f = line.split(separator: "\t", omittingEmptySubsequences: false)
            guard f.count >= 5, let l = UInt16(f[1]), let r = UInt16(f[2]), let c = Int(f[3]) else { continue }
            entries.append(Entry(reading: String(f[0]), lid: l, rid: r, cost: Int16(clamping: c), word: String(f[4])))
        }
    }
    let conn = try lines(dir + "/connection_single_column.txt")
    guard let size = Int(conn[0]) else { fail("bad connection file") }
    let matrix = conn.dropFirst().prefix(size * size).map { Int16(clamping: Int($0) ?? 0) }
    let to = try folder(out, "ja-mozc")
    try DictionaryFile.build(entries, matrixSize: size, matrix: Array(matrix), unknownID: unknown)
        .write(to: to.appendingPathComponent("conversion.dict"))
    print("ja-mozc: \(entries.count) entries")
}

/// Chinese from Rime: Simplified from pinyin_simp (words with weights); Traditional from
/// luna_pinyin's readings (a share per reading of a character) and essay's frequencies.
func rime(_ dir: String, _ out: String) throws {
    func rows(_ file: String) throws -> [[Substring]] {
        let text = try String(contentsOfFile: dir + "/" + file, encoding: .utf8)
        let body = text.components(separatedBy: "\n...\n").last ?? text
        return body.split(separator: "\n").filter { !$0.hasPrefix("#") }.map { $0.split(separator: "\t", omittingEmptySubsequences: false) }
    }
    typealias Word = (word: String, syllables: [String], weight: Double)
    func write(_ words: [Word], to name: String, zhuyin: Bool) throws {
        let total = max(1, words.reduce(0) { $0 + $1.weight })
        func cost(_ w: Double, plus: Int = 0) -> Int16 { Int16(clamping: Int(500 * -log((w + 0.5) / total)) + plus) }
        var letters: [Entry] = [], digits: [Entry] = [], bopomofo: [Entry] = []
        for w in words {
            let joined = w.syllables.joined()
            let c = cost(w.weight)
            letters.append(Entry(reading: joined, lid: 0, rid: 0, cost: c, word: w.word))
            digits.append(Entry(reading: Pinyin.t9(joined), lid: 0, rid: 0, cost: c, word: w.word))
            // Abbreviations: the initials of a common word of 2–4 syllables ("bj" → 北京).
            if (2...4).contains(w.syllables.count), w.weight >= 50 {
                letters.append(Entry(reading: String(w.syllables.compactMap(\.first)), lid: 0, rid: 0, cost: cost(w.weight, plus: 2500), word: w.word))
            }
            if zhuyin, case let z = w.syllables.compactMap(Pinyin.zhuyin), z.count == w.syllables.count {
                bopomofo.append(Entry(reading: z.joined(), lid: 0, rid: 0, cost: c, word: w.word))
            }
        }
        let to = try folder(out, name)
        try DictionaryFile.build(letters, matrixSize: 1, matrix: [0]).write(to: to.appendingPathComponent("conversion.dict"))
        try DictionaryFile.build(digits, matrixSize: 1, matrix: [0]).write(to: to.appendingPathComponent("t9.dict"))
        if zhuyin {
            try DictionaryFile.build(bopomofo, matrixSize: 1, matrix: [0]).write(to: to.appendingPathComponent("zhuyin.dict"))
        }
        print("\(name): \(words.count) words")
    }
    let simp: [Word] = try rows("rime-pinyin-simp/pinyin_simp.dict.yaml").compactMap { f in
        guard f.count >= 2 else { return nil }
        return (String(f[0]), f[1].split(separator: " ").map(String.init), f.count > 2 ? Double(f[2]) ?? 0 : 0)
    }
    try write(simp, to: "zh-hans", zhuyin: false)
    var freq: [String: Double] = [:]
    for f in try rows("rime-essay/essay.txt") where f.count >= 2 { freq[String(f[0])] = Double(f[1]) ?? 0 }
    var readings: [String: [(String, Double)]] = [:]
    var hant: [Word] = []
    var listed = Set<String>()
    for f in try rows("rime-luna-pinyin/luna_pinyin.dict.yaml") where f.count >= 2 {
        let word = String(f[0]), syl = f[1].split(separator: " ").map(String.init)
        var share = 1.0
        if f.count > 2, f[2].hasSuffix("%"), let p = Double(f[2].dropLast()) { share = p / 100 }
        if word.count == 1 { readings[word, default: []].append((syl[0], share)) }
        hant.append((word, syl, (freq[word] ?? 0) * share))
        listed.insert(word)
    }
    // Essay's other words, read with each character's commonest reading.
    for (word, f) in freq where !listed.contains(word) && word.count > 1 && f >= 2 {
        let syl = word.map { ch in readings[String(ch)]?.max { $0.1 < $1.1 }?.0 }
        guard syl.allSatisfy({ $0 != nil }) else { continue }
        hant.append((word, syl.map { $0! }, f))
    }
    try write(hant, to: "zh-hant", zhuyin: true)
}

/// Word lists: "<word> <count>" lines, commonest first; kept when spelled with the
/// language's own letters (Serbian turned into Cyrillic, as Keymade's Serbian keyboard is).
func words(_ dir: String, _ alphabetsFile: String, _ out: String) throws {
    let alphabets = try JSONDecoder().decode([String: String].self, from: Data(contentsOf: URL(fileURLWithPath: alphabetsFile)))
    let files = try FileManager.default.contentsOfDirectory(atPath: dir).filter { $0.hasSuffix("_50k.txt") }
    for file in files.sorted() {
        let code = String(file.dropLast("_50k.txt".count))
        guard let letters = alphabets[code] else { continue }
        let alphabet = Set(letters).union("'’-")
        var list: [String] = []
        for line in try lines(dir + "/" + file) {
            let f = line.split(separator: " ")
            guard f.count == 2, let n = Int(f[1]), n >= 3 else { continue }
            var w = f[0].lowercased()
            if code == "sr" { w = serbianCyrillic(w) }
            if code == "ro" { w = w.replacingOccurrences(of: "ş", with: "ș").replacingOccurrences(of: "ţ", with: "ț") }
            guard w.count > 1 || n > 1000, w.first!.isLetter, w.allSatisfy(alphabet.contains) else { continue }
            list.append(w)
        }
        let to = try folder(out, "words-\(code)")
        try list.joined(separator: "\n").write(to: to.appendingPathComponent("words.txt"), atomically: true, encoding: .utf8)
        print("words-\(code): \(list.count) words")
    }
}

func serbianCyrillic(_ latin: String) -> String {
    let pairs: [(String, String)] = [("lj", "љ"), ("nj", "њ"), ("dž", "џ"), ("a", "а"), ("b", "б"), ("c", "ц"), ("č", "ч"), ("ć", "ћ"),
        ("d", "д"), ("đ", "ђ"), ("e", "е"), ("f", "ф"), ("g", "г"), ("h", "х"), ("i", "и"), ("j", "ј"), ("k", "к"), ("l", "л"),
        ("m", "м"), ("n", "н"), ("o", "о"), ("p", "п"), ("r", "р"), ("s", "с"), ("š", "ш"), ("t", "т"), ("u", "у"), ("v", "в"),
        ("z", "з"), ("ž", "ж")]
    var out = "", rest = Substring(latin)
    outer: while !rest.isEmpty {
        for (l, c) in pairs where rest.hasPrefix(l) { out += c; rest = rest.dropFirst(l.count); continue outer }
        out.append(rest.removeFirst())
    }
    return out
}

let args = CommandLine.arguments
do {
    switch (args.count > 1 ? args[1] : "", args.count) {
    case ("mozc", 4): try mozc(args[2], args[3])
    case ("rime", 4): try rime(args[2], args[3])
    case ("words", 5): try words(args[2], args[3], args[4])
    default: fail("usage: make-packs mozc <dir> <out> | rime <dir> <out> | words <dir> <alphabets.json> <out>")
    }
} catch {
    fail("\(error)")
}
