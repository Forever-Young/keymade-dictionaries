# Keymade dictionaries

Dictionaries that the Keymade keyboard downloads when a layout needs them: kana-to-kanji
conversion for Japanese, pinyin and Zhuyin conversion for Chinese, and word lists: for
languages iOS has no spelling dictionary for, and (since v2) for the others too, because
glide typing needs every word with its rank. The packs are published as release assets;
this repository holds the code that builds them.

The app reads `catalog.json` from the latest release:
`https://github.com/Forever-Young/keymade-dictionaries/releases/latest/download/catalog.json`

## Packs

| Pack | For | Made from | Licence of the pack |
|---|---|---|---|
| `ja-mozc` | Japanese kana → kanji | [Mozc](https://github.com/google/mozc) open dictionary (IPAdic, Okinawa dictionary) | BSD 3-Clause and the IPAdic / Okinawa dictionary licences (in the pack) |
| `zh-hans` | Simplified Chinese: pinyin, 9-key pinyin | [rime-pinyin-simp](https://github.com/rime/rime-pinyin-simp) | Apache 2.0 |
| `zh-hant` | Traditional Chinese: pinyin, 9-key pinyin, Zhuyin | [rime-luna-pinyin](https://github.com/rime/rime-luna-pinyin), [rime-essay](https://github.com/rime/rime-essay) | LGPL 3.0 |
| `words-bs`, `-ca`, `-et`, `-eu`, `-gl`, `-hr`, `-lv`, `-mk`, `-sk`, `-sq`, `-sr` | Spelling and suggestions | [FrequencyWords](https://github.com/hermitdave/FrequencyWords) (OpenSubtitles 2018) | CC BY-SA 4.0 |
| `words-be`, `-cy`, `-mt` | Spelling and suggestions | That language's [Wikipedia](https://dumps.wikimedia.org) | CC BY-SA 4.0 |

Each pack contains its licence or a `SOURCE.txt` saying where it came from. Serbian is
written in Cyrillic, as Keymade's Serbian keyboard is.

## What is in a pack

A pack is an Apple Archive (`.aar`, LZFSE) of one folder:

- `conversion.dict`: readings → words (kana for Japanese, pinyin letters for Chinese, with
  initials as abbreviations: `bj` → 北京);
- `t9.dict`: the same keyed by 9-key digits (Chinese);
- `zhuyin.dict`: keyed by Zhuyin, toneless (Traditional Chinese);
- `collocation.txt`: word pairs that go together (Japanese);
- `words.txt`: one word per line, commonest first (word lists).

The `.dict` format is described in `Sources/make-packs/DictionaryFile.swift`. The catalog
lists each pack's id, language, kind, version, URL, size and SHA-256; the app checks the
hash before unpacking.

## Building

Needs macOS with Swift, `git`, `curl`, `bzcat`, `python3` and `aa`.

```sh
scripts/make_packs.sh work v2      # sources in work/src, packs in work/packs, uploads in work/out
gh release create v2 work/out/*    # catalog.json and every .aar
```

Release v2 added the word lists for the languages iOS checks (bg cs da de el en es fi fr
ga hu is it lt nb nl pl pt ro ru sl sv tr uk) and only uploaded those: its catalog points the
v1 packs at their v1 addresses, so installed copies stay as they are.

`PACK_VERSION=2` raises the packs' version so installed copies are replaced. The Wikipedia
word lists are counted with `scripts/count_words.py`; the first build downloads about
500 MB of sources.
