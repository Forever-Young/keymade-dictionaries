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
fetch https://github.com/rime/rime-pinyin-simp.git rime-pinyin-simp
fetch https://github.com/rime/rime-luna-pinyin.git rime-luna-pinyin
fetch https://github.com/rime/rime-essay.git rime-essay
if [ ! -d "$SRC/mozc" ]; then
  git clone -q --depth 1 --filter=blob:none --sparse https://github.com/google/mozc.git "$SRC/mozc"
  (cd "$SRC/mozc" && git sparse-checkout set src/data/dictionary_oss)
fi
MOZC=$SRC/mozc/src/data/dictionary_oss

# Word lists: FrequencyWords (subtitles) where it has the language, else counted from that
# language's Wikipedia. FREQ_LANGS are languages iOS has no spell checker for; GLIDE_LANGS,
# languages it has, are for glide typing, which needs every word with its rank.
FREQ=$SRC/freq
mkdir -p "$FREQ"
FREQ_LANGS="bs ca et eu gl hr lv mk sk sq sr"
GLIDE_LANGS="bg cs da de el en es fi fr hu is it lt nb nl pl pt ro ru sl sv tr uk"
WIKI_LANGS="be cy mt ga"
for l in $FREQ_LANGS $GLIDE_LANGS; do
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

(cd "$ROOT" && swift build -c release -q)
TOOL=$ROOT/.build/release/make-packs
rm -rf "$PACKS"
"$TOOL" mozc "$MOZC" "$PACKS"
"$TOOL" rime "$SRC" "$PACKS"
"$TOOL" words "$FREQ" "$ROOT/alphabets.json" "$PACKS"

# Each pack carries the licences of what it was made from.
cp "$MOZC/collocation.txt" "$PACKS/ja-mozc/"
cp "$MOZC/README.txt" "$PACKS/ja-mozc/LICENSE-dictionary.txt"
cp "$SRC/mozc/LICENSE" "$PACKS/ja-mozc/LICENSE-mozc.txt"
cp "$SRC/rime-pinyin-simp/LICENSE" "$PACKS/zh-hans/LICENSE.txt"
cp "$SRC/rime-luna-pinyin/LICENSE" "$PACKS/zh-hant/LICENSE.txt"
printf 'Made from the Mozc open dictionary (see LICENSE-dictionary.txt):\nhttps://github.com/google/mozc\nBuilt by %s\n' "$REPO" > "$PACKS/ja-mozc/SOURCE.txt"
printf 'Made from rime-pinyin-simp (Apache-2.0):\nhttps://github.com/rime/rime-pinyin-simp\nBuilt by %s\n' "$REPO" > "$PACKS/zh-hans/SOURCE.txt"
printf 'Made from rime-luna-pinyin and rime-essay (LGPL-3.0); this pack is LGPL-3.0 too:\nhttps://github.com/rime/rime-luna-pinyin\nhttps://github.com/rime/rime-essay\nBuilt by %s\n' "$REPO" > "$PACKS/zh-hant/SOURCE.txt"
for l in $FREQ_LANGS $GLIDE_LANGS; do
  printf 'Word list made from FrequencyWords (OpenSubtitles 2018), CC BY-SA 4.0:\nhttps://github.com/hermitdave/FrequencyWords\nBuilt by %s\n' "$REPO" > "$PACKS/words-$l/SOURCE.txt"
done
for l in $WIKI_LANGS; do
  printf 'Word list counted from the %s Wikipedia, CC BY-SA 4.0:\nhttps://dumps.wikimedia.org/%swiki/\nBuilt by %s\n' "$l" "$l" "$REPO" > "$PACKS/words-$l/SOURCE.txt"
done

# Next-word pairs for every word-list language, counted from the start of its Wikipedia
# (PAIRS_BYTES of the compressed dump, 120 MB by default) against the word list just built
# (Serbian's is in Cyrillic, as its Wikipedia mostly is).
PAIRS=$SRC/pairs
mkdir -p "$PAIRS"
for l in $FREQ_LANGS $WIKI_LANGS $GLIDE_LANGS; do
  [ -s "$PAIRS/$l.txt" ] && continue
  wiki=$l; [ "$l" = nb ] && wiki=no
  curl -sfL "https://dumps.wikimedia.org/${wiki}wiki/latest/${wiki}wiki-latest-pages-articles.xml.bz2" \
    | head -c "${PAIRS_BYTES:-120000000}" | bzcat 2>/dev/null \
    | python3 -I "$ROOT/scripts/count_pairs.py" "$PACKS/words-$l/words.txt" > "$PAIRS/$l.tmp" && mv "$PAIRS/$l.tmp" "$PAIRS/$l.txt"
done

# The app looks pairs up by binary search: sort by the first word's bytes, keeping each
# word's followers commonest first.
for l in $FREQ_LANGS $WIKI_LANGS $GLIDE_LANGS; do
  if [ -s "$PAIRS/$l.txt" ]; then
    LC_ALL=C sort -s -k1,1 "$PAIRS/$l.txt" > "$PACKS/words-$l/pairs.txt"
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
  case $1 in be) echo Belarusian;; bs) echo Bosnian;; ca) echo Catalan;; cy) echo Welsh;; et) echo Estonian;;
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
  entry ja-mozc ja "Japanese (kana to kanji)"; printf ','
  entry zh-hans zh-Hans "Simplified Chinese (pinyin)"; printf ','
  entry zh-hant zh-Hant "Traditional Chinese (pinyin, Zhuyin)"
  for l in $FREQ_LANGS $WIKI_LANGS $GLIDE_LANGS; do
    printf ','
    entry "words-$l" "$l" "$(name "$l") words" wordList
  done
  printf ']}\n'
} > "$OUT/catalog.json"
ls -la "$OUT"
