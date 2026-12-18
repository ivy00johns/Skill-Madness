#!/usr/bin/env bash
# Re-download the vendored upstream skills listed in sources.tsv.
#   fetch.sh            restore the pinned commits
#   fetch.sh --latest   take each repo's current default branch and rewrite the pins
# Review the diff (git diff --stat vendor/gaming-studio is empty because upstream/ is
# gitignored, so compare against the old copy this script keeps in upstream.prev/) before
# re-running link.sh.
set -eu
HERE="$(cd "$(dirname "$0")" && pwd -P)"
LATEST=0; [ "${1:-}" = "--latest" ] && LATEST=1
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
NEW="$HERE/upstream.new"; rm -rf "$NEW"; mkdir -p "$NEW"
out="$TMP/sources.tsv"; head -1 "$HERE/sources.tsv" > "$out"
tail -n +2 "$HERE/sources.tsv" | while IFS="$(printf '\t')" read -r repo commit paths; do
  [ -n "$repo" ] || continue
  key="$(printf '%s' "$repo" | sed 's#/#_#')"
  git clone -q --filter=blob:none --no-checkout "https://github.com/$repo" "$TMP/$key"
  if [ $LATEST = 0 ]; then git -C "$TMP/$key" checkout -q "$commit"; else git -C "$TMP/$key" checkout -q; fi
  sha="$(git -C "$TMP/$key" rev-parse HEAD)"
  mkdir -p "$NEW/$key"
  for p in $paths; do mkdir -p "$NEW/$key/$(dirname "$p")"; cp -a "$TMP/$key/$p" "$NEW/$key/$p"; done
  echo "$sha" > "$NEW/$key/.upstream-commit"
  printf '%s\t%s\t%s\n' "$repo" "$sha" "$paths" >> "$out"
  echo "[fetch] $repo @ ${sha:0:7}"
done
find "$NEW" -name node_modules -prune -exec rm -rf {} +
rm -rf "$HERE/upstream.prev"; [ -d "$HERE/upstream" ] && mv "$HERE/upstream" "$HERE/upstream.prev"
mv "$NEW" "$HERE/upstream"; cp "$out" "$HERE/sources.tsv"
echo "fetched; previous copy in upstream.prev/. Re-read changed SKILL.md files, then run link.sh."
