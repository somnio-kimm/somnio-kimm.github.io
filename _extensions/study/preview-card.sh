#!/bin/bash
# Live preview of one study card, without rendering the glossary or the site.
#
#   _extensions/study/preview-card.sh notes/study-notes/_cards/KEY.qmd   (or just KEY)
#
# It builds a one-page Quarto project on local disk that holds only this card
# (a link to the file, not a copy) and shows it as the glossary does, drafts
# included. Saving the card re-renders the page. Ctrl+C stops the preview.
# Extra arguments go to `quarto preview`, e.g. --no-browser or --port 4300.
set -euo pipefail

repo="$(cd "$(dirname "$0")/../.." && pwd)"
key="$(basename "${1:?Usage: preview-card.sh KEY or path/to/KEY.qmd}" .qmd)"
shift
card="$repo/notes/study-notes/_cards/$key.qmd"
[ -f "$card" ] || { echo "No card file: $card" >&2; exit 1; }

dir="${TMPDIR:-/tmp}/study-card-preview/$key"
mkdir -p "$dir/notes/study-notes/_cards"
ln -sfn "$repo/_extensions" "$dir/_extensions"
ln -sfn "$repo/styles.scss" "$dir/styles.scss"
ln -sfn "$card" "$dir/notes/study-notes/_cards/$key.qmd"
cat > "$dir/_quarto.yml" <<'EOF'
project:
  type: default
format:
  html:
    theme: [cosmo, styles.scss]
filters:
  - study
EOF
cat > "$dir/index.qmd" <<EOF
---
title: "Card preview: $key"
---

::: {.glossary-cards}
:::
EOF

# Quarto watches index.qmd, not the card: touch the page whenever the card changes.
modified() { stat -f %m "$card" 2>/dev/null || stat -c %Y "$card"; }
(
  last="$(modified)"
  while sleep 1; do
    now="$(modified)"
    if [ "$now" != "$last" ]; then touch "$dir/index.qmd"; last="$now"; fi
  done
) &
watcher=$!
trap 'kill "$watcher" 2>/dev/null' EXIT

cd "$dir"
STUDY_CARD_PREVIEW=1 quarto preview index.qmd "$@"
