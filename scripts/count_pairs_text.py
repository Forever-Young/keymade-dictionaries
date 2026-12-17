#!/usr/bin/env python3
"""Counts which word follows which in plain text read from stdin (one subtitle line per
line, as OPUS OpenSubtitles has it), for Keymade's next-word suggestions, and prints
"word next count" lines, as count_pairs.py does for Wikipedia.

    gzip -dc xx.txt.gz | scripts/count_pairs_text.py words.txt [--serbian] > pairs.txt

Subtitles are what people say, so they give "thank you", "good night", "grazie mille",
which an encyclopedia rarely writes. Only words of the language's word list (its first
30,000) count. A pair never crosses a line, a sentence end or punctuation other than an
apostrophe. For each word the 12 commonest followers seen at least 3 times are kept.
`--serbian` writes Latin-script Serbian in Cyrillic first, as the word list is.
"""
import collections
import io
import re
import sys

sys.stdin = io.TextIOWrapper(sys.stdin.buffer, encoding="utf-8", errors="replace")

WORD = re.compile(r"[^\W\d_]+(?:['’][^\W\d_]+)*")
CHUNK = re.compile(r"[^\W\d_]+(?:['’][^\W\d_]+)*(?:[  ]+[^\W\d_]+(?:['’][^\W\d_]+)*)*")
TOP_WORDS = 30000
FOLLOWERS = 12
MIN_COUNT = 3

SERBIAN = [("lj", "љ"), ("nj", "њ"), ("dž", "џ"), ("a", "а"), ("b", "б"), ("c", "ц"), ("č", "ч"), ("ć", "ћ"),
           ("d", "д"), ("đ", "ђ"), ("e", "е"), ("f", "ф"), ("g", "г"), ("h", "х"), ("i", "и"), ("j", "ј"),
           ("k", "к"), ("l", "л"), ("m", "м"), ("n", "н"), ("o", "о"), ("p", "п"), ("r", "р"), ("s", "с"),
           ("š", "ш"), ("t", "т"), ("u", "у"), ("v", "в"), ("z", "з"), ("ž", "ж")]


def cyrillic(word):
    out, i = [], 0
    while i < len(word):
        for latin, cyr in SERBIAN:
            if word.startswith(latin, i):
                out.append(cyr)
                i += len(latin)
                break
        else:
            out.append(word[i])
            i += 1
    return "".join(out)


words = []
with open(sys.argv[1], encoding="utf-8") as f:
    for line in f:
        w = line.split(" ")[0].strip().lower().replace("’", "'")
        if w:
            words.append(w)
known = set(words[:TOP_WORDS])
serbian = "--serbian" in sys.argv

pairs = collections.Counter()
for line in sys.stdin:
    for chunk in CHUNK.findall(line):
        ws = [w.lower().replace("’", "'") for w in WORD.findall(chunk)]
        if serbian:
            ws = [cyrillic(w) for w in ws]
        for a, b in zip(ws, ws[1:]):
            if a in known and b in known:
                pairs[(a, b)] += 1

follow = collections.defaultdict(list)
for (a, b), n in pairs.items():
    if n >= MIN_COUNT:
        follow[a].append((n, b))
for a in words[:TOP_WORDS]:
    if a in follow:
        for n, b in sorted(follow[a], key=lambda x: (-x[0], x[1]))[:FOLLOWERS]:
            print(a, b, n)
