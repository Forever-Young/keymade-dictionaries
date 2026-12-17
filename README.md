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
| `words-ar`, `-bg`, `-ca`, `-cs`, `-da`, `-de`, `-el`, `-en`, `-es`, `-fa`, `-fi`, `-fr`, `-he`, `-hu`, `-is`, `-it`, `-lt`, `-lv`, `-mk`, `-nb`, `-nl`, `-pl`, `-pt`, `-ro`, `-ru`, `-sk`, `-sl`, `-sv`, `-tr`, `-uk` | Glide typing and next words; spelling and suggestions where iOS has no dictionary | [wordfreq](https://github.com/rspeer/wordfreq) (Wikipedia, subtitles, news, books, web text, Twitter, Reddit); pairs from [OpenSubtitles 2018](https://opus.nlpl.eu/OpenSubtitles.php) and that language's [Wikipedia](https://dumps.wikimedia.org) | CC BY-SA 4.0 |
| `words-bs`, `-hr`, `-sr`, `-et`, `-sq`, `-eu`, `-gl` | Spelling, suggestions, glide typing, next words | [FrequencyWords](https://github.com/hermitdave/FrequencyWords) (OpenSubtitles 2018); pairs from OpenSubtitles 2018 and Wikipedia | CC BY-SA 4.0 |
| `words-be`, `-cy`, `-ga`, `-mt` | Spelling, suggestions, glide typing, next words | That language's Wikipedia, words and pairs | CC BY-SA 4.0 |

Every word list goes through a spelling filter (`scripts/make_wordlists.py`). A word goes when
a twin with accents or an apostrophe is written at least 5 times as often and the macOS spell
checker rejects it ("perche" next to "perché", "dont" next to "don't", "didn" cut from
"didn't"); when it is English, the checker rejects it and English writes it 10 times as often
(in another language's list); or when it is two common words run together ("porfavor",
"незнаю"). For a language the checker doesn't know, a twin must be written 10 times as often.
Croatian, Bosnian and Serbian keep FrequencyWords: wordfreq has only a mixed Serbo-Croatian
list.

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
  commonest words of the list; a pair never crosses a sentence end or punctuation. Since v4
  counted from subtitles (what people say: "thank you", "good night") and from Wikipedia, as
  shares of each source weighted 60 : 40, given back on the Wikipedia count's scale
  (`scripts/merge_pairs.py`).

The `.dict` format is described in `Sources/make-packs/DictionaryFile.swift`. The catalog
lists each pack's id, language, kind, version, URL, size and SHA-256; the app checks the
hash before unpacking.

## Building

Needs macOS with Swift, `git`, `curl`, `bzcat`, `python3` and `aa`; the script puts wordfreq
in its own Python environment (`<work>/venv`).

```sh
PACK_VERSION=3 scripts/make_packs.sh work v4   # sources in work/src, packs in work/packs, uploads in work/out
gh release create v4 work/out/*                 # catalog.json and every .aar
```

`PACK_VERSION` raises the word packs' version so installed copies are replaced; packs that
didn't change keep their old release's address in the catalog, so they aren't downloaded
again. The Wikipedia word lists are counted with `scripts/count_words.py` and the pairs
with `scripts/count_pairs.py`, from the first 120 MB of each compressed dump
(`PAIRS_BYTES`), and from subtitles with `scripts/count_pairs_text.py`, from the first 60 MB
of each language's compressed OpenSubtitles text (`SUBS_BYTES`). Counted pairs are kept in
`work/src/pairs` and `work/src/subpairs`, and word lists in `work/src/lists`, so a rebuild
doesn't fetch the sources again; the first build downloads several GB.

### Releases

- **v1**: Japanese and Chinese conversion; word lists for the 14 languages iOS has no
  spelling dictionary for.
- **v2**: word lists for the other 24 languages, for glide typing (only those uploaded;
  the catalog points the v1 packs at their v1 addresses).
- **v3**: next-word pairs (`pairs.txt`) in every word pack, word packs at version 2;
  the conversion packs stay at their v1 addresses.
- **v4**: word lists from wordfreq with a spelling filter, pairs from subtitles and
  Wikipedia, new word packs for Arabic, Persian and Hebrew; word packs at version 3, the
  conversion packs still at their v1 addresses.
