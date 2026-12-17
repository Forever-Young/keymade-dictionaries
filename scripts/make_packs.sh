#!/bin/sh
# Builds every pack and the catalog.
#
#   scripts/make_packs.sh <work folder> [release tag]
#
# Fetches the sources into <work>/src, builds the packs into <work>/packs and writes
# <work>/out/*.aar and catalog.json, with URLs pointing at this repo's release <tag>
# (default: the latest release). Upload everything in <work>/out to that release.
set -eu
WORK=$(mkdir -p "$1" && cd "$1" && pwd)
TAG=${2:-}
REPO=https://github.com/Forever-Young/keymade-dictionaries
if [ -n "$TAG" ]; then BASE=$REPO/releases/download/$TAG/; else BASE=$REPO/releases/latest/download/; fi
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SRC=$WORK/src
OUT=$WORK/out
PACKS=$WORK/packs
mkdir -p "$SRC" "$OUT"

fetch() {  # repo folder
  [ -d "$SRC/$2" ] || git clone -q --depth 1 "$1" "$SRC/$2"
}
# KEEP_CONVERSION=<catalog URL>: leave the Japanese and Chinese packs as that catalog has them
# (same address, same version), so phones don't download them again; only word packs build.
KEEP_CONVERSION=${KEEP_CONVERSION:-}
if [ -z "$KEEP_CONVERSION" ]; then
fetch https://github.com/rime/rime-pinyin-simp.git rime-pinyin-simp
fetch https://github.com/rime/rime-luna-pinyin.git rime-luna-pinyin
fetch https://github.com/rime/rime-essay.git rime-essay
if [ ! -d "$SRC/mozc" ]; then
  git clone -q --depth 1 --filter=blob:none --sparse https://github.com/google/mozc.git "$SRC/mozc"
  (cd "$SRC/mozc" && git sparse-checkout set src/data/dictionary_oss)
fi
fi
MOZC=$SRC/mozc/src/data/dictionary_oss

# Word lists, for every keyboard language but Korean, Japanese and Chinese (they convert
# instead): from wordfreq where it has the language (scripts/make_wordlists.py), else the
# older sources, FrequencyWords' subtitles (OLDER_LANGS) or that language's Wikipedia
# (WIKI_LANGS). All of them go through make_wordlists.py's spelling filter.
FREQ=$SRC/freq
LISTS=$SRC/lists
mkdir -p "$FREQ"
WORDFREQ_LANGS="ar bg ca cs da de el en es fa fi fr he hu is it lt lv mk nb nl pl pt ro ru sk sl sv tr uk"
OLDER_LANGS="bs hr sr et sq eu gl"
WIKI_LANGS="be cy mt ga"
LANGS="$WORDFREQ_LANGS $OLDER_LANGS $WIKI_LANGS"
# FrequencyWords also fills up wordfreq's shorter lists.
for l in $OLDER_LANGS bg da el fa is ro hu lt lv sk sl tr; do
  src=$l; [ "$l" = nb ] && src=no   # FrequencyWords names Norwegian Bokmål "no"
  [ -s "$FREQ/${l}_50k.txt" ] || curl -sfL -o "$FREQ/${l}_50k.txt" \
    "https://raw.githubusercontent.com/hermitdave/FrequencyWords/master/content/2018/$src/${src}_50k.txt"
done
for l in $WIKI_LANGS; do
  if [ ! -s "$FREQ/${l}_50k.txt" ]; then
    curl -sfL "https://dumps.wikimedia.org/${l}wiki/latest/${l}wiki-latest-pages-articles.xml.bz2" | bzcat \
      | python3 -I "$ROOT/scripts/count_words.py" > "$FREQ/${l}_50k.txt"
  fi
done

# wordfreq in its own Python environment; the macOS spell checker for the filter.
[ -x "$WORK/venv/bin/python" ] || { python3 -m venv "$WORK/venv" && "$WORK/venv/bin/pip" -q install wordfreq spylls; }
# LibreOffice's Hunspell dictionaries, to check the languages macOS can't.
HUNSPELL=$SRC/hunspell
mkdir -p "$HUNSPELL"
LO=https://raw.githubusercontent.com/LibreOffice/dictionaries/master
for d in ca:ca/dictionaries/ca bs:bs_BA/bs_BA et:et_EE/et_EE gl:gl/gl_ES hr:hr_HR/hr_HR lv:lv_LV/lv_LV \
         sk:sk_SK/sk_SK sq:sq_AL/sq_AL sr:sr/sr-Latn be:be_BY/be-official fa:fa_IR/fa-IR; do
  code=${d%%:*} path=${d#*:}
  [ -s "$HUNSPELL/$code.dic" ] || { curl -sfL -o "$HUNSPELL/$code.aff" "$LO/$path.aff" && curl -sfL -o "$HUNSPELL/$code.dic" "$LO/$path.dic"; }
done
mkdir -p "$WORK/bin"
swiftc -O "$ROOT/scripts/spelling.swift" -o "$WORK/bin/spelling"
[ -d "$LISTS" ] || "$WORK/venv/bin/python" -I "$ROOT/scripts/make_wordlists.py" "$LISTS" "$FREQ" "$WORK/bin/spelling" "$HUNSPELL"

(cd "$ROOT" && swift build -c release -q)
TOOL=$ROOT/.build/release/make-packs
rm -rf "$PACKS"
[ -n "$KEEP_CONVERSION" ] || "$TOOL" mozc "$MOZC" "$PACKS"
[ -n "$KEEP_CONVERSION" ] || "$TOOL" rime "$SRC" "$PACKS"
"$TOOL" words "$LISTS" "$ROOT/alphabets.json" "$PACKS"

# Each pack carries the licences of what it was made from.
if [ -z "$KEEP_CONVERSION" ]; then
cp "$MOZC/collocation.txt" "$PACKS/ja-mozc/"
cp "$MOZC/README.txt" "$PACKS/ja-mozc/LICENSE-dictionary.txt"
cp "$SRC/mozc/LICENSE" "$PACKS/ja-mozc/LICENSE-mozc.txt"
cp "$SRC/rime-pinyin-simp/LICENSE" "$PACKS/zh-hans/LICENSE.txt"
cp "$SRC/rime-luna-pinyin/LICENSE" "$PACKS/zh-hant/LICENSE.txt"
printf 'Made from the Mozc open dictionary (see LICENSE-dictionary.txt):\nhttps://github.com/google/mozc\nBuilt by %s\n' "$REPO" > "$PACKS/ja-mozc/SOURCE.txt"
printf 'Made from rime-pinyin-simp (Apache-2.0):\nhttps://github.com/rime/rime-pinyin-simp\nBuilt by %s\n' "$REPO" > "$PACKS/zh-hans/SOURCE.txt"
printf 'Made from rime-luna-pinyin and rime-essay (LGPL-3.0); this pack is LGPL-3.0 too:\nhttps://github.com/rime/rime-luna-pinyin\nhttps://github.com/rime/rime-essay\nBuilt by %s\n' "$REPO" > "$PACKS/zh-hant/SOURCE.txt"
fi
for l in $WORDFREQ_LANGS; do
  printf 'Word list made from wordfreq (Wikipedia, subtitles, news, books, web text, Twitter, Reddit), CC BY-SA 4.0:\nhttps://github.com/rspeer/wordfreq\nBuilt by %s\n' "$REPO" > "$PACKS/words-$l/SOURCE.txt"
done
for l in $OLDER_LANGS; do
  printf 'Word list made from FrequencyWords (OpenSubtitles 2018), CC BY-SA 4.0:\nhttps://github.com/hermitdave/FrequencyWords\nBuilt by %s\n' "$REPO" > "$PACKS/words-$l/SOURCE.txt"
done
for l in $WIKI_LANGS; do
  printf 'Word list counted from the %s Wikipedia, CC BY-SA 4.0:\nhttps://dumps.wikimedia.org/%swiki/\nBuilt by %s\n' "$l" "$l" "$REPO" > "$PACKS/words-$l/SOURCE.txt"
done

# Next-word pairs for every word-list language: counted from the start of its Wikipedia
# (PAIRS_BYTES of the compressed dump, 120 MB by default) and of its OpenSubtitles 2018 text
# (SUBS_BYTES, 60 MB; Belarusian, Welsh, Irish and Maltese have none), each against the word
# list just built, then merged with subtitles weighing more (scripts/merge_pairs.py).
# Serbian's word list is in Cyrillic, as its Wikipedia mostly is; its subtitles are turned
# into Cyrillic.
PAIRS=$SRC/pairs
SUBS=$SRC/subs
SUBPAIRS=$SRC/subpairs
mkdir -p "$PAIRS" "$SUBS" "$SUBPAIRS"
for l in $LANGS; do
  wiki=$l; [ "$l" = nb ] && wiki=no
  if [ ! -s "$PAIRS/$l.txt" ]; then
    curl -sfL "https://dumps.wikimedia.org/${wiki}wiki/latest/${wiki}wiki-latest-pages-articles.xml.bz2" \
      | head -c "${PAIRS_BYTES:-120000000}" | bzcat 2>/dev/null \
      | python3 -I "$ROOT/scripts/count_pairs.py" "$PACKS/words-$l/words.txt" > "$PAIRS/$l.tmp" && mv "$PAIRS/$l.tmp" "$PAIRS/$l.txt"
  fi
  case " be cy ga mt " in *" $l "*) continue;; esac
  if [ ! -s "$SUBS/$l.txt.gz" ]; then
    curl -sfL --retry 3 -r "0-${SUBS_BYTES:-60000000}" -o "$SUBS/$l.part" \
      "https://object.pouta.csc.fi/OPUS-OpenSubtitles/v2018/mono/$wiki.txt.gz" && mv "$SUBS/$l.part" "$SUBS/$l.txt.gz"
  fi
  if [ ! -s "$SUBPAIRS/$l.txt" ]; then
    serbian=; [ "$l" = sr ] && serbian=--serbian
    gzip -dc "$SUBS/$l.txt.gz" 2>/dev/null | python3 -I "$ROOT/scripts/count_pairs_text.py" "$PACKS/words-$l/words.txt" $serbian \
      > "$SUBPAIRS/$l.tmp" && mv "$SUBPAIRS/$l.tmp" "$SUBPAIRS/$l.txt"
  fi
done

# The app looks pairs up by binary search: sort by the first word's bytes, keeping each
# word's followers commonest first.
for l in $LANGS; do
  python3 -I "$ROOT/scripts/merge_pairs.py" "$PACKS/words-$l/words.txt" "$PAIRS/$l.txt" "$SUBPAIRS/$l.txt" \
    | LC_ALL=C sort -s -k1,1 > "$PACKS/words-$l/pairs.txt"
  [ -s "$PACKS/words-$l/pairs.txt" ] || continue
  if [ -s "$SUBPAIRS/$l.txt" ]; then
    printf 'Next-word pairs counted from OpenSubtitles 2018 (OPUS, https://opus.nlpl.eu/OpenSubtitles.php; subtitles from https://www.opensubtitles.org)\nand from the %s Wikipedia, CC BY-SA 4.0: https://dumps.wikimedia.org/%swiki/\n' "$l" "$l" >> "$PACKS/words-$l/SOURCE.txt"
  else
    printf 'Next-word pairs counted from the %s Wikipedia, CC BY-SA 4.0:\nhttps://dumps.wikimedia.org/%swiki/\n' "$l" "$l" >> "$PACKS/words-$l/SOURCE.txt"
  fi
done

VERSION=${PACK_VERSION:-1}
entry() {  # id language name [kind]
  aa archive -d "$PACKS/$1" -o "$OUT/$1.aar" -a lzfse
  size=$(stat -f %z "$OUT/$1.aar")
  sum=$(shasum -a 256 "$OUT/$1.aar" | cut -d' ' -f1)
  printf '{"id":"%s","language":"%s","kind":"%s","name":"%s","version":%s,"url":"%s%s.aar","size":%s,"sha256":"%s"}' \
    "$1" "$2" "${4:-conversion}" "$3" "$VERSION" "$BASE" "$1" "$size" "$sum"
}
name() {  # code → English name
  case $1 in ar) echo Arabic;; fa) echo Persian;; he) echo Hebrew;; be) echo Belarusian;; bs) echo Bosnian;; ca) echo Catalan;; cy) echo Welsh;; et) echo Estonian;;
    eu) echo Basque;; gl) echo Galician;; hr) echo Croatian;; lv) echo Latvian;; mk) echo Macedonian;;
    mt) echo Maltese;; sk) echo Slovak;; sq) echo Albanian;; sr) echo Serbian;;
    bg) echo Bulgarian;; cs) echo Czech;; da) echo Danish;; de) echo German;; el) echo Greek;; en) echo English;;
    es) echo Spanish;; fi) echo Finnish;; fr) echo French;; ga) echo Irish;; hu) echo Hungarian;; is) echo Icelandic;;
    it) echo Italian;; lt) echo Lithuanian;; nb) echo Norwegian;; nl) echo Dutch;; pl) echo Polish;; pt) echo Portuguese;;
    ro) echo Romanian;; ru) echo Russian;; sl) echo Slovenian;; sv) echo Swedish;; tr) echo Turkish;; uk) echo Ukrainian;;
    *) echo "$1";; esac
}
rm -f "$OUT"/*.aar
{
  printf '{"packs":['
  if [ -n "$KEEP_CONVERSION" ]; then
    curl -sfL "$KEEP_CONVERSION" | python3 -I -c 'import json, sys
packs = [p for p in json.load(sys.stdin)["packs"] if p["kind"] != "wordList"]
print(",".join(json.dumps(p, ensure_ascii=False, separators=(",", ":")) for p in packs), end="")'
  else
    entry ja-mozc ja "Japanese (kana to kanji)"; printf ','
    entry zh-hans zh-Hans "Simplified Chinese (pinyin)"; printf ','
    entry zh-hant zh-Hant "Traditional Chinese (pinyin, Zhuyin)"
  fi
  for l in $LANGS; do
    printf ','
    entry "words-$l" "$l" "$(name "$l") words" wordList
  done
  printf ']}\n'
} > "$OUT/catalog.json"
ls -la "$OUT"
