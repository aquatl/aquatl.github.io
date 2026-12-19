#!/usr/bin/env bash
# Mirror the game data this site reads into ./data, so the site (and a plain
# `git pull`) never depends on raw.githubusercontent.com at runtime.
#
#   LANGS="en jp kr cn" ./scripts/sync_data.sh     # upstream folder names
#   FORCE=1 ./scripts/sync_data.sh                  # ignore the up-to-date check
set -euo pipefail

UPSTREAM="https://github.com/ArknightsAssets/ArknightsGamedata.git"
BRANCH="master"
LANGS="${LANGS:-en}"
DEST="data"
# Every gamedata/excel table the site's JS fetches (grep "gamedata/excel" js/*.js).
EXCEL_FILES="character_table char_patch_table uniequip_table story_table \
story_review_table story_review_meta_table roguelike_topic_table zone_table \
skill_table gacha_table stage_table crisis_table activity_table"

cd "$(git rev-parse --show-toplevel)"
sha="$(git ls-remote "$UPSTREAM" "refs/heads/$BRANCH" | cut -f1)"
[ -n "$sha" ] || { echo "could not resolve upstream HEAD" >&2; exit 1; }
stamp="$sha $LANGS"
if [ -z "${FORCE:-}" ] && [ -f "$DEST/.upstream" ] && [ "$(cat "$DEST/.upstream")" = "$stamp" ]; then
  echo "already at upstream $sha for [$LANGS]"; exit 0
fi

tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
git -C "$tmp" init -q
git -C "$tmp" remote add origin "$UPSTREAM"
patterns=()
for l in $LANGS; do
  patterns+=("/$l/gamedata/story/")
  for f in $EXCEL_FILES; do patterns+=("/$l/gamedata/excel/$f.json"); done
done
git -C "$tmp" sparse-checkout set --no-cone "${patterns[@]}"
git -C "$tmp" fetch -q --depth 1 --filter=blob:none origin "$sha"
git -C "$tmp" checkout -q FETCH_HEAD

mkdir -p "$DEST"
for l in $LANGS; do
  rm -rf "$DEST/$l"                      # drops files deleted upstream
  mkdir -p "$DEST/$l/gamedata"
  cp -a "$tmp/$l/gamedata/story" "$DEST/$l/gamedata/story"
  mkdir -p "$DEST/$l/gamedata/excel"
  for f in $EXCEL_FILES; do
    [ -f "$tmp/$l/gamedata/excel/$f.json" ] && cp -a "$tmp/$l/gamedata/excel/$f.json" "$DEST/$l/gamedata/excel/"
  done
done
echo "$stamp" > "$DEST/.upstream"
echo "synced [$LANGS] @ $sha"
