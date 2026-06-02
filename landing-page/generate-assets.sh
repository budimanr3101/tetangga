#!/usr/bin/env bash
#
# generate-assets.sh
# Generates landing-page imagery with the nano-banana skill (Gemini image gen).
#
# Prereqs:
#   - nano-banana CLI installed & linked (see .kiro/steering/nano-banana/SKILL.md → /init)
#   - A VALID Gemini API key in ~/.nano-banana/.env  (key format starts with "AIza...")
#       echo "GEMINI_API_KEY=AIza..." > ~/.nano-banana/.env
#   - For transparent assets: brew install ffmpeg imagemagick
#
# Usage:
#   ./generate-assets.sh
#
# After it runs, the PNGs land in ./assets/. The placeholders in index.html
# are marked with data-asset="..." — swap them for <img src="./assets/NAME.png">.

set -euo pipefail

OUT_DIR="$(cd "$(dirname "$0")" && pwd)/assets"
mkdir -p "$OUT_DIR"

# Shared style anchor so every image feels like one brand system.
STYLE="clean modern flat illustration, teal #0D9488 and warm orange #F97316 accents, soft rounded shapes, friendly Indonesian neighborhood community vibe, plenty of white space, high quality, no text"

echo "→ 1/4 Hero app screenshot mockup"
nano-banana "smartphone app UI screenshot for an Indonesian neighborhood (RT/RW) community app named Tetangga, showing announcements card, dues/iuran payment progress, and a community board, ${STYLE}" \
  -s 2K -a 9:16 -o app-preview -d "$OUT_DIR"

echo "→ 2/4 Open Graph / share image"
nano-banana "hero banner for Tetangga, an Indonesian RT/RW community management app; phone mockup surrounded by friendly neighborhood icons (houses, people, chat bubbles), ${STYLE}" \
  -s 2K -a 16:9 -o og-image -d "$OUT_DIR"

echo "→ 3/4 Community illustration (how-it-works)"
nano-banana "illustration of Indonesian neighbors (Pak RT and warga) connected through a phone app, houses and chat bubbles, warm community feeling, ${STYLE}" \
  -s 1K -a 4:3 -o community -d "$OUT_DIR"

echo "→ 4/4 App mascot (transparent)"
nano-banana "cute friendly house mascot character with a smile, waving, mascot for neighborhood community app, ${STYLE}" \
  -t -o mascot -d "$OUT_DIR"

echo ""
echo "Done. Assets in: $OUT_DIR"
echo "Now swap the data-asset placeholders in index.html for <img> tags."
nano-banana --costs || true
