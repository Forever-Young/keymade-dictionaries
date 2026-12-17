#!/usr/bin/env python3
"""Merges next-word pairs counted from subtitles and from Wikipedia into one list.

    merge_pairs.py words.txt <wikipedia pairs> <subtitle pairs> > pairs.txt

Either file may be missing or empty. Each source's counts are taken as shares of its own
total, weighted SUBTITLES to WIKIPEDIA (what people say counts more than how an
encyclopedia writes), and given back as counts on the Wikipedia list's scale, so the
app's thresholds (a pair seen 20 or 30 times) keep their meaning. Only words of the word
list count (its first 30,000); each word keeps its 12 commonest followers, commonest
first, in the word list's order.
"""
import collections
import os
import sys

SUBTITLES, WIKIPEDIA = 0.6, 0.4
TOP_WORDS = 30000
FOLLOWERS = 12
MIN_COUNT = 3

words = []
with open(sys.argv[1], encoding="utf-8") as f:
    for line in f:
        w = line.strip()
        if w:
            words.append(w)
known = set(words[:TOP_WORDS])


def read(path):
    counts = {}
    if os.path.exists(path):
        with open(path, encoding="utf-8") as f:
            for line in f:
                parts = line.split()
                if len(parts) == 3 and parts[0] in known and parts[1] in known:
                    counts[(parts[0], parts[1])] = int(parts[2])
    return counts


wiki, subs = read(sys.argv[2]), read(sys.argv[3])
wiki_total, subs_total = sum(wiki.values()), sum(subs.values())
scale = wiki_total or subs_total
merged = collections.Counter()
for pair in set(wiki) | set(subs):
    share = 0.0
    if wiki_total and subs_total:
        share = WIKIPEDIA * wiki.get(pair, 0) / wiki_total + SUBTITLES * subs.get(pair, 0) / subs_total
    elif wiki_total:
        share = wiki[pair] / wiki_total
    else:
        share = subs[pair] / subs_total
    merged[pair] = round(share * scale)

follow = collections.defaultdict(list)
for (a, b), n in merged.items():
    if n >= MIN_COUNT:
        follow[a].append((n, b))
for a in words[:TOP_WORDS]:
    if a in follow:
        for n, b in sorted(follow[a], key=lambda x: (-x[0], x[1]))[:FOLLOWERS]:
            print(a, b, n)
print(f"{os.path.basename(sys.argv[1])}: {len(wiki)} Wikipedia pairs, {len(subs)} subtitle pairs, "
      f"{sum(len(v) for v in follow.values())} kept", file=sys.stderr)
