import Foundation

/// One reading → word entry: left and right part-of-speech ids, and a cost (lower = likelier).
struct Entry {
    var reading: String
    var lid: UInt16
    var rid: UInt16
    var cost: Int16
    var word: String
}

/// Writes a conversion dictionary file ("KMCD", version 1), the format Keymade reads
/// memory-mapped. Little-endian:
///
/// - header, 48 bytes: magic "KMCD", version, reading count, entry count, matrix size,
///   unknown-word id, then the offsets of the five parts below, then 0;
/// - readings, sorted by their UTF-8 bytes, 12 bytes each: text offset (u32), length (u16),
///   0 (u16), first entry (u32); a reading's entries run to the next reading's first entry;
/// - the reading texts;
/// - entries, 12 bytes each: left id, right id, cost (i16), word length (u16), word offset (u32);
///   a reading's entries are sorted by cost;
/// - the word texts (each distinct word once);
/// - the connection matrix: size × size i16, row = right id of the first word, column =
///   left id of the next (id 0 = start and end of the text).
enum DictionaryFile {
    static let magic: UInt32 = 0x4443_4D4B   // "KMCD"
    static let version: UInt32 = 1
    static let headerSize = 48

    static func build(_ list: [Entry], matrixSize: Int, matrix: [Int16], unknownID: UInt16 = 0) -> Data {
        precondition(matrix.count == matrixSize * matrixSize)
        let sorted = list.map { (Array($0.reading.utf8), $0) }.sorted { a, b in
            if a.0 != b.0 { return a.0.lexicographicallyPrecedes(b.0) }
            if a.1.cost != b.1.cost { return a.1.cost < b.1.cost }
            if a.1.word != b.1.word { return Array(a.1.word.utf8).lexicographicallyPrecedes(Array(b.1.word.utf8)) }
            return (a.1.lid, a.1.rid) < (b.1.lid, b.1.rid)
        }
        var readingIndex = Data(), readingText = Data(), entries = Data(), wordText = Data()
        var readingCount = 0
        var words: [String: Int] = [:]
        func put16(_ d: inout Data, _ v: UInt16) { withUnsafeBytes(of: v.littleEndian) { d.append(contentsOf: $0) } }
        func put32(_ d: inout Data, _ v: Int) { withUnsafeBytes(of: UInt32(v).littleEndian) { d.append(contentsOf: $0) } }
        var last: [UInt8]?
        for (n, (key, e)) in sorted.enumerated() {
            if key != last {
                put32(&readingIndex, readingText.count)
                put16(&readingIndex, UInt16(key.count))
                put16(&readingIndex, 0)
                put32(&readingIndex, n)
                readingText.append(contentsOf: key)
                readingCount += 1
                last = key
            }
            let w = Array(e.word.utf8)
            let off: Int
            if let o = words[e.word] { off = o } else { off = wordText.count; words[e.word] = off; wordText.append(contentsOf: w) }
            put16(&entries, e.lid)
            put16(&entries, e.rid)
            put16(&entries, UInt16(bitPattern: e.cost))
            put16(&entries, UInt16(w.count))
            put32(&entries, off)
        }
        var out = Data()
        let rIndex = headerSize, rText = rIndex + readingIndex.count, ent = rText + readingText.count
        let wText = ent + entries.count, mat = wText + wordText.count
        put32(&out, Int(magic)); put32(&out, Int(version))
        put32(&out, readingCount); put32(&out, sorted.count); put32(&out, matrixSize); put32(&out, Int(unknownID))
        put32(&out, rIndex); put32(&out, rText); put32(&out, ent); put32(&out, wText); put32(&out, mat); put32(&out, 0)
        out.append(readingIndex); out.append(readingText); out.append(entries); out.append(wordText)
        for v in matrix { put16(&out, UInt16(bitPattern: v)) }
        return out
    }
}
