#!/usr/bin/env python3
"""Counts which word follows which in a Wikipedia dump read from stdin (pages-articles XML),
for Keymade's next-word suggestions, and prints "word next count" lines.

    bzcat xxwiki-latest-pages-articles.xml.bz2 | scripts/count_pairs.py xx_50k.txt > pairs.txt

Only words of the language's word list (its first 30,000) count, so names and markup
leftovers drop out. A pair never crosses a sentence end, a line or punctuation other than
an apostrophe. For each word the 12 commonest followers seen at least 3 times are kept,
for the 30,000 commonest words. Markup is skipped as count_words.py does.
"""
import collections
import io
import re
import sys

# A dump read only in part may end in the middle of a character.
sys.stdin = io.TextIOWrapper(sys.stdin.buffer, encoding="utf-8", errors="replace")

TEMPLATE = re.compile(r"\{\{[^{}]*\}\}")
LINK = re.compile(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]")
REF = re.compile(r"<ref[^>]*/>|<ref[^>]*>.*?</ref>", re.S)
TAG = re.compile(r"<[^>]*>|&[a-z]+;")
# Runs of words separated only by spaces (an apostrophe inside a word is part of it).
WORD = re.compile(r"[^\W\d_]+(?:['’][^\W\d_]+)*")
# A chunk never starts right after a digit and a hyphen ("1-я улица"): that word is an ending.
CHUNK = re.compile(r"(?<!\d-)[^\W\d_]+(?:['’][^\W\d_]+)*(?:[  ]+[^\W\d_]+(?:['’][^\W\d_]+)*)*")
BRACES = re.compile(r"(\{\{|\}\})")

TOP_WORDS = 30000
FOLLOWERS = 12
MIN_COUNT = 3

words = []
with open(sys.argv[1], encoding="utf-8") as f:
    for line in f:
        w = line.split(" ")[0].strip().lower().replace("’", "'")
        if w:
            words.append(w)
known = set(words[:TOP_WORDS])

pairs = collections.Counter()
in_text = False
depth = 0
for line in sys.stdin:
    if "<text" in line:
        in_text = True
    if not in_text:
        continue
    if "</text>" in line:
        in_text = False
        depth = 0
    s = line.strip()
    if depth or "{{" in s:
        kept = []
        for part in BRACES.split(s):
            if part == "{{":
                depth += 1
            elif part == "}}":
                depth = max(0, depth - 1)
            elif depth == 0:
                kept.append(part)
        s = " ".join(kept).strip()
    if not s or s[0] in "{|!=*#:;<" and not s.startswith("*") or s.startswith("[[") and ":" in s[:20]:
        continue
    s = s.replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", '"').replace("&amp;", "&")
    s = REF.sub(" ", s)
    s = TEMPLATE.sub(" ", s)
    s = LINK.sub(r"\1", s)
    s = TAG.sub(" ", s)
    s = s.replace("'''", "").replace("''", "")
    for chunk in CHUNK.findall(s):
        ws = [w.lower().replace("’", "'") for w in WORD.findall(chunk)]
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
