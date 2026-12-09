#!/usr/bin/env bash
# Extract SC2's own button icons from the local install into ~/.cache/sc2/icons
# (read-only on the game; never commit them: Blizzard art, the dotfiles repo is public).
# icons.txt: "<panel name> <texture stem>"; find stems with: cascx "$D" list "*btn*name*.dds"
set -euo pipefail
H=$(cd "$(dirname "$0")" && pwd); V="$H/../../venv/bin/python"   # the research venv (README)
D="$HOME/.local/share/Steam/steamapps/compatdata/3932096620/pfx/drive_c/Program Files (x86)/StarCraft II"
raw=$(mktemp -d)
while read -r name stem; do
  "$H/cascx" "$D" get "*$stem.dds" "$raw" 2>/dev/null || echo "not found: $stem"
done < "$H/icons.txt"
"$V" -I "$H/convert.py" "$raw" "$HOME/.cache/sc2/icons" "$H/icons.txt"
rm -rf "$raw"
