// Reads words, one per line, and prints 1 for each that the macOS spell checker accepts in
// any of the languages given (comma separated), else 0; for make_wordlists.py.
//
//     swiftc -O scripts/spelling.swift -o spelling && printf 'perche\nperché\n' | ./spelling it
import AppKit

let languages = CommandLine.arguments[1].split(separator: ",").map(String.init)
    .filter { NSSpellChecker.shared.availableLanguages.contains($0) }
let checker = NSSpellChecker.shared
func accepted(_ word: String) -> Bool {
    let forms = [word, word.prefix(1).uppercased() + word.dropFirst()]
    return languages.contains { language in
        forms.contains { form in
            checker.checkSpelling(of: form, startingAt: 0, language: language, wrap: false,
                                  inSpellDocumentWithTag: 0, wordCount: nil).location == NSNotFound
        }
    }
}
var out: [String] = []
while let line = readLine() {
    out.append(languages.isEmpty || accepted(line) ? "1" : "0")
}
print(out.joined(separator: "\n"))
