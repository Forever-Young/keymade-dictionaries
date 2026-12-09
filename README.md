# Keymade dictionaries

Dictionaries that the Keymade keyboard downloads when a layout needs them: kana-to-kanji
conversion for Japanese, pinyin and Zhuyin conversion for Chinese, and word lists: for
languages iOS has no spelling dictionary for, and (since v2) for the others too, because
glide typing needs every word with its rank. Since v3 every word list also carries the
word pairs behind next-word suggestions. The packs are published as release assets; this
repository holds the code that builds them.

The app reads `catalog.json` from the latest release:
`https://github.com/Forever-Young/keymade-dictionaries/releases/latest/download/catalog.json`

## Packs

| Pack | For | Made from | Licence of the pack |
|---|---|---|---|
| `ja-mozc` | Japanese kana → kanji | [Mozc](https://github.com/google/mozc) open dictionary (IPAdic, Okinawa dictionary) | BSD 3-Clause and the IPAdic / Okinawa dictionary licences (in the pack) |
| `zh-hans` | Simplified Chinese: pinyin, 9-key pinyin | [rime-pinyin-simp](https://github.com/rime/rime-pinyin-simp) | Apache 2.0 |
| `zh-hant` | Traditional Chinese: pinyin, 9-key pinyin, Zhuyin | [rime-luna-pinyin](https://github.com/rime/rime-luna-pinyin), [rime-essay](https://github.com/rime/rime-essay) | LGPL 3.0 |
| `words-bs`, `-ca`, `-et`, `-eu`, `-gl`, `-hr`, `-lv`, `-mk`, `-sk`, `-sq`, `-sr` | Spelling, suggestions, glide typing, next words (iOS has no dictionary for these) | [FrequencyWords](https://github.com/hermitdave/FrequencyWords) (OpenSubtitles 2018); pairs from that language's [Wikipedia](https://dumps.wikimedia.org) | CC BY-SA 4.0 |
| `words-bg`, `-cs`, `-da`, `-de`, `-el`, `-en`, `-es`, `-fi`, `-fr`, `-hu`, `-is`, `-it`, `-lt`, `-nb`, `-nl`, `-pl`, `-pt`, `-ro`, `-ru`, `-sl`, `-sv`, `-tr`, `-uk` | Glide typing and next words (iOS checks the spelling) | FrequencyWords; pairs from that language's Wikipedia | CC BY-SA 4.0 |
| `words-be`, `-cy`, `-ga`, `-mt` | Spelling, suggestions, glide typing, next words | That language's [Wikipedia](https://dumps.wikimedia.org), words and pairs | CC BY-SA 4.0 |

Each pack contains its licence or a `SOURCE.txt` saying where it came from. Serbian is
written in Cyrillic, as Keymade's Serbian keyboard is.

## What is in a pack

A pack is an Apple Archive (`.aar`, LZFSE) of one folder:

- `conversion.dict`: readings → words (kana for Japanese, pinyin letters for Chinese, with
  initials as abbreviations: `bj` → 北京);
- `t9.dict`: the same keyed by 9-key digits (Chinese);
- `zhuyin.dict`: keyed by Zhuyin, toneless (Traditional Chinese);
- `collocation.txt`: word pairs that go together (Japanese);
- `words.txt`: one word per line, commonest first (word lists);
- `pairs.txt`: `word next count` lines, which word follows which, sorted by the first word's
  bytes (the app finds a word by binary search) and each word's followers commonest first
  (word lists, since v3). At most 12 followers seen at least 3 times, for the 30,000
  commonest words of the list; a pair never crosses a sentence end or punctuation.

The `.dict` format is described in `Sources/make-packs/DictionaryFile.swift`. The catalog
lists each pack's id, language, kind, version, URL, size and SHA-256; the app checks the
hash before unpacking.

## Building

Needs macOS with Swift, `git`, `curl`, `bzcat`, `python3` and `aa`.

```sh
PACK_VERSION=2 scripts/make_packs.sh work v3   # sources in work/src, packs in work/packs, uploads in work/out
gh release create v3 work/out/*                 # catalog.json and every .aar
```

`PACK_VERSION` raises the word packs' version so installed copies are replaced; packs that
didn't change keep their old release's address in the catalog, so they aren't downloaded
again. The Wikipedia word lists are counted with `scripts/count_words.py` and the pairs
with `scripts/count_pairs.py`, from the first 120 MB of each compressed dump
(`PAIRS_BYTES`). Counted pairs are kept in `work/src/pairs`, so a rebuild doesn't fetch the
dumps again; the first build downloads a few GB of sources.

### Releases

- **v1**: Japanese and Chinese conversion; word lists for the 14 languages iOS has no
  spelling dictionary for.
- **v2**: word lists for the other 24 languages, for glide typing (only those uploaded;
  the catalog points the v1 packs at their v1 addresses).
- **v3**: next-word pairs (`pairs.txt`) in every word pack, word packs at version 2;
  the conversion packs stay at their v1 addresses.
