#!/usr/bin/env bash
# Re-télécharge un personnage PixelLab dans assets/characters/<dossier>/
# (garde le fichier <dossier>.json qui décrit les animations).
# Usage : tools/sync_pixellab.sh <character_id> <dossier>
#   ex.  tools/sync_pixellab.sh 325ed105-1bd3-4ae4-a5c5-2a69a3a2606f santa
set -euo pipefail
ID="${1:?character_id manquant}"
NAME="${2:?nom de dossier manquant}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/assets/characters/$NAME"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

curl -fsSL "https://api.pixellab.ai/mcp/characters/$ID/download" -o "$TMP/char.zip"
unzip -q "$TMP/char.zip" -d "$TMP/x"
STATE="$(dirname "$(find "$TMP/x" -type d -name rotations | head -1)")"

mkdir -p "$DEST"
rm -rf "$DEST/rotations" "$DEST/animations"
cp -R "$STATE/rotations" "$STATE/animations" "$DEST/"
echo "OK -> $DEST"
ls "$DEST/animations"
