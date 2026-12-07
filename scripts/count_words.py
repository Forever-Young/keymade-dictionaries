#!/usr/bin/env python3
"""Counts words in a Wikipedia dump read from stdin (pages-articles XML) and prints the
commonest 50,000 as "word count" lines, the format of FrequencyWords' lists.

    bzcat mtwiki-latest-pages-articles.xml.bz2 | tools/dict/count_words.py > mt_50k.txt

Markup is skipped roughly: lines that start like markup, templates ({{ }}, even across lines),
[[ ]] link targets, citations and tags. Words are runs of letters (with an apostrophe inside, as in Welsh or Maltese "ta'").
"""
import collections
import re
import sys

TEMPLATE = re.compile(r"\{\{[^{}]*\}\}")
LINK = re.compile(r"\[\[(?:[^|\]]*\|)?([^\]]*)\]\]")
REF = re.compile(r"<ref[^>]*/>|<ref[^>]*>.*?</ref>", re.S)
TAG = re.compile(r"<[^>]*>|&[a-z]+;")
WORD = re.compile(r"[^\W\d_]+(?:['’][^\W\d_]+)*")

BRACES = re.compile(r"(\{\{|\}\})")

counts = collections.Counter()
in_text = False
depth = 0  # inside {{ }} templates, which can span many lines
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
    for w in WORD.findall(s):
        counts[w.lower()] += 1

for word, n in counts.most_common(50000):
    print(word, n)
