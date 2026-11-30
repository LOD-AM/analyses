#!/usr/bin/env bash
# Check run records with LOD-AM/knowledge-graph's own tools: terms (PROV-O, MaRDI ids in
# tools/mardi.tsv, prefixes) and the SHACL shapes, together with the release each record names and
# the knowledge-graph vocabularies (as the triplestore serves them), so every analysed record must
# exist (and be typed) in that release.
# Each release in release.yml pins the knowledge-graph commit whose rules apply to it
# (`knowledge_graph`): a run is checked against the rules of its own release, not today's, so a
# published run stays valid when the rules move on (LOD-AM/planning#53: the w3id switch).
# Usage: scripts/check_runs.sh <knowledge-graph checkout> [run.ttl ...]   (default: runs/*.ttl)
# The checkout needs `make install` and `make fetch`; other commits are checked out next to it
# (git worktree, fetched from origin if missing) and share its .cache/.
set -euo pipefail
kg=$(cd "${1:?usage: scripts/check_runs.sh <knowledge-graph checkout> [run.ttl ...]}" && pwd); shift
cd "$(dirname "$0")/.."
if [ $# -eq 0 ]; then
  shopt -s nullglob; set -- runs/*.ttl; shopt -u nullglob
  if [ $# -eq 0 ]; then echo "no run records in runs/; nothing to check"; exit 0; fi
fi
[ -d "$kg/.cache" ] || { echo "FAIL: $kg/.cache is missing (make fetch there first)"; exit 1; }

tmp=$(mktemp -d)
cleanup() {
  for w in "$tmp"/kg-*; do [ -d "$w" ] && git -C "$kg" worktree remove --force "$w" >/dev/null 2>&1; done
  rm -rf "$tmp"
}
trap cleanup EXIT

# The knowledge-graph tools at one commit: the checkout itself if it is there, else a worktree.
kg_at() {
  local c=$1 w=$tmp/kg-$1
  if [ "$(git -C "$kg" rev-parse HEAD)" = "$c" ]; then echo "$kg"; return; fi
  if [ ! -d "$w" ]; then
    git -C "$kg" cat-file -e "$c^{commit}" 2>/dev/null || git -C "$kg" fetch -q --depth 1 origin "$c"
    git -C "$kg" worktree add -q --detach "$w" "$c"
    ln -s "$kg/.cache" "$w/.cache"
  fi
  echo "$w"
}

Rscript scripts/check_plan.R "$@" > "$tmp/plan" || { echo "FAIL: could not group the run records by release or fetch a release"; exit 1; }
[ -s "$tmp/plan" ] || { echo "FAIL: no release to check"; exit 1; }

check() {  # <version> <commit> <records file> <data file>
  local at; at=$(kg_at "$2")
  mapfile -t recs < "$3"; mapfile -t data < "$4"
  echo "== release $1: ${#recs[@]} file(s), knowledge-graph ${2:0:7}"
  python3 "$at/tools/check_terms.py" "${recs[@]}"
  python3 "$at/tools/validate.py" "${recs[@]}" "${data[@]}" "$at/data"   # data/: the vocabularies the release uses
}
version=""
while read -r kind a b; do
  case "$kind" in
    release)
      [ -n "$version" ] && check "$version" "$commit" "$tmp/recs" "$tmp/data"
      version=$a; commit=$b; : > "$tmp/recs"; : > "$tmp/data" ;;
    record) echo "$a" >> "$tmp/recs" ;;
    data) echo "$a" >> "$tmp/data" ;;
  esac
done < "$tmp/plan"
check "$version" "$commit" "$tmp/recs" "$tmp/data"
