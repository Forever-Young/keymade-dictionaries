#!/usr/bin/env python3
"""Writes each language's word list, "word count" lines commonest first, for make-packs.

    make_wordlists.py <out folder> <folder of older <code>_50k.txt lists> <spelling tool> \
        <folder of Hunspell dictionaries, <code>.aff and <code>.dic> [codes]

Words come from wordfreq where it has the language: it unites Wikipedia, subtitles, news,
books, web text, Twitter and Reddit, so one source's habits (subtitles typed without
accents: "perche", "didn" cut from "didn't") weigh little. Other languages keep their
older list (FrequencyWords' subtitles, or counted from Wikipedia), which also fills up
wordfreq's shorter lists.

Then a spelling filter. A word goes when a twin of it with accents or an apostrophe is
written at least RATIO times as often ("perché" for "perche", "don't" for "dont", "didn't"
for "didn") and the spell checker rejects it ("mas" next to "más" stays). In a language other than
English, an English word the checker rejects goes when English writes it FOREIGN_RATIO
times as often ("children" in Italian web text). Two words run together go when the
checker rejects them and both halves are common ("porfavor", "thankyou", "незнаю").

The checker is macOS's where it knows the language, else LibreOffice's Hunspell dictionary
(Catalan, Croatian, Serbian, Slovak, Persian…), read with spylls. Basque, Welsh, Maltese
and Macedonian have neither: there only words outside the language's OWN_TOP commonest
go, a twin written LONE_RATIO times as often, or English written LONE_FOREIGN times as
often.
Needs wordfreq and spylls (pip install wordfreq spylls).
"""
import collections
import os
import subprocess
import sys
import unicodedata

from wordfreq import get_frequency_dict

OUT, OLD, SPELLING, HUNSPELL = sys.argv[1:5]

WORDFREQ = ("ar bg ca cs da de el en es fa fi fr he hu is it lt lv mk nb nl pl pt ro ru sk sl "
            "sv tr uk").split()
# Croatian, Bosnian and Serbian: wordfreq has only a mixed "sh" list, so their own lists stay.
OLDER = "bs hr sr et sq eu gl be cy ga mt".split()
# The macOS spell checker's languages for each code (any of them accepting a word keeps it).
CHECKER = {
    "en": "en,en_GB,en_CA,en_AU", "pt": "pt_PT,pt_BR", "nb": "nb,nn",
    **{c: c for c in "ar bg cs da de el es fi fr ga he hu is it lt nl pl ro ru sl sv tr uk".split()},
}
# Hunspell dictionaries (in HUNSPELL) for the languages macOS doesn't check.
HUNSPELL_LANGS = "ca bs et gl hr lv sk sq sr be fa".split()
CANDIDATES = 70000   # read this many, so the list still has KEEP after the filter
KEEP = 50000
RATIO = 5
LONE_RATIO = 10
LONE_FOREIGN = 30
OWN_TOP = 2000
SUFFIXES = ("t", "s", "m", "d", "ll", "re", "ve")   # "didn" + "'t"
FOREIGN_RATIO = 10
# Pronouns written onto the end of a verb, so a word ending in one isn't two words.
ENCLITICS = {
    "es": {"me", "te", "se", "lo", "la", "le", "nos", "os", "los", "las", "les"},
    "it": {"mi", "ti", "si", "ci", "vi", "lo", "la", "li", "le", "gli", "ne"},
    "ca": {"me", "te", "se", "lo", "la", "li", "ho", "nos", "vos", "los", "les", "hi", "ne"},
    "gl": {"me", "te", "se", "o", "a", "lle", "nos", "vos", "os", "as", "lles"},
    "ro": {"mi", "ti", "si", "l", "o", "le", "i"},
}
# Not split: Persian writes "می‌کنم" with a non-joiner that keyboards often lack, and the
# Belarusian dictionary misses many words of the list ("сталіна").
NO_SPLIT = {"fa", "be"}
COMMON = 1000   # both halves of a run-together word are among this many commonest
ENGLISH = {w.replace("’", "'"): f for w, f in get_frequency_dict("en", wordlist="best").items()}


def fold(word):
    """The word without accents on Latin and Greek letters (Cyrillic й, ё, ў and the
    like are letters of their own)."""
    out = []
    for ch in unicodedata.normalize("NFD", word):
        if unicodedata.category(ch) == "Mn" and out and (out[-1].isascii() or "\u0370" <= out[-1] <= "\u03ff"):
            continue
        out.append(ch)
    return unicodedata.normalize("NFC", "".join(out))


def marks(word):
    return sum(1 for ch in unicodedata.normalize("NFD", word) if unicodedata.category(ch) == "Mn") + word.count("'")


def read(code):
    if code in WORDFREQ:
        freq = get_frequency_dict(code, wordlist="best")
        top = sorted(freq.items(), key=lambda kv: -kv[1])[:CANDIDATES]
        rows = [(w.replace("’", "'"), max(1, round(f * 1e9))) for w, f in top]
        # wordfreq's small lists (Danish, Bulgarian, Persian…) run short: FrequencyWords'
        # words fill them up, ranked after wordfreq's.
        if len(rows) < CANDIDATES and os.path.exists(os.path.join(OLD, f"{code}_50k.txt")):
            have = {w for w, _ in rows}
            floor = rows[-1][1] if rows else 1
            extra = [w for w, _ in older(code) if w not in have]
            rows += [(w, max(1, floor * (len(extra) - i) // (len(extra) + 1))) for i, w in enumerate(extra)]
        return rows
    return older(code)


def older(code):
    rows = []
    with open(os.path.join(OLD, f"{code}_50k.txt"), encoding="utf-8") as f:
        for line in f:
            parts = line.split()
            if len(parts) == 2 and parts[1].isdigit():
                rows.append((parts[0].lower().replace("’", "'"), int(parts[1])))
    return rows


def rejected(code, words):
    """The words the language's spell checker rejects (None: no checker)."""
    words = sorted(words)
    if code in CHECKER:
        if not words:
            return set()
        run = subprocess.run([SPELLING, CHECKER[code]], input="\n".join(words), capture_output=True, text=True, check=True)
        return {w for w, ok in zip(words, run.stdout.split("\n")) if ok == "0"}
    if code in HUNSPELL_LANGS:
        from spylls.hunspell import Dictionary
        d = Dictionary.from_files(os.path.join(HUNSPELL, code))
        return {w for w in words if not (d.lookup(w) or d.lookup(w[:1].upper() + w[1:]))}
    return None


def filtered(code, rows):
    count = {}
    for w, n in rows:
        count[w] = count.get(w, 0) + n
    ranked = sorted(count, key=lambda w: -count[w])
    own_top = set(ranked[:OWN_TOP])
    by_fold = collections.defaultdict(list)
    by_plain = collections.defaultdict(list)
    for w in count:
        by_fold[fold(w)].append(w)
        if "'" in w:
            by_plain[w.replace("'", "")].append(w)
    checked = code in CHECKER or code in HUNSPELL_LANGS
    total = sum(count.values())
    reason = {}
    # Twins with accents or an apostrophe.
    for w, n in count.items():
        twins = [t for t in by_fold[fold(w)] if t != w and marks(t) > marks(w)]
        if "'" not in w:
            twins += by_plain.get(w, [])
            twins += [w + "'" + s for s in SUFFIXES if w + "'" + s in count]
        best = max(twins, key=lambda t: count[t], default=None)
        if best and count[best] >= (RATIO if checked else LONE_RATIO) * n and (checked or w not in own_top):
            reason[w] = best
    # English words in another language's list.
    latin = sum(1 for w in ranked[:200] if w[0].isascii()) > 100
    if code != "en" and latin:
        for w in count:
            if w in reason:
                continue
            share = count[w] / total
            if checked and ENGLISH.get(w, 0) >= FOREIGN_RATIO * share:
                reason[w] = "English"
            elif not checked and w not in own_top and ENGLISH.get(w, 0) >= LONE_FOREIGN * share:
                reason[w] = "English"
    # Two common words run together.
    common = set(ranked[:COMMON])
    def run_together(w, i):
        a, b = w[:i], w[i:]
        # One half a short word ("por", "of", "не"), and not a pronoun a verb takes on its
        # end ("dejame", "dimmi").
        return (a in common and b in common and min(len(a), len(b)) <= 3
                and not (code in ENCLITICS and b in ENCLITICS[code]))
    if checked and code not in NO_SPLIT:
        for w in count:
            if w in reason or len(w) < 5 or "'" in w:
                continue
            cut = next((i for i in range(2, len(w) - 1) if run_together(w, i)), None)
            if cut:
                reason[w] = f"{w[:cut]} {w[cut:]}"
    # Only what the checker rejects goes.
    bad = rejected(code, reason) if checked else set(reason)
    drop = {w for w in reason if w in bad}
    kept = [(w, count[w]) for w in ranked if w not in drop]
    examples = ", ".join(f"{w}→{reason[w]}" for w in sorted(drop, key=lambda w: -count[w])[:8])
    print(f"{code}: {len(drop)} dropped ({examples})", file=sys.stderr)
    for kind in ("English", " "):
        some = [w for w in sorted(drop, key=lambda w: -count[w]) if (reason[w] == kind if kind == "English" else " " in reason[w])][:25]
        print(f"   {kind.strip() or 'joined'}: {' '.join(some)}", file=sys.stderr)
    return kept[:KEEP]


os.makedirs(OUT, exist_ok=True)
for code in sys.argv[5:] or WORDFREQ + OLDER:
    rows = filtered(code, read(code))
    with open(os.path.join(OUT, f"{code}_50k.txt"), "w", encoding="utf-8") as f:
        for w, n in rows:
            f.write(f"{w} {n}\n")
