#! /usr/bin/env bash

# Installs the Catppuccin Macchiato theme for the herdr-app desktop app and
# selects it in its settings.json.
# filepath: install/setup_herdr_app_theme.sh
#
# Not part of config/herdr-app/: install_config would symlink the whole
# themes/ folder, and herdr-app writes its own shipped themes into it. So only
# this one file is linked. settings.json is app-owned (the Settings UI
# rewrites it), so it is edited in place rather than tracked.

set -euo pipefail

source_path="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/herdr_app_catppuccin-macchiato.json"
app_dir="$HOME/.config/herdr-app"
theme_path="$app_dir/themes/catppuccin-macchiato.json"
settings="$app_dir/settings.json"

mkdir -p "$app_dir/themes"
ln -sfn "$source_path" "$theme_path"

if [ ! -s "$settings" ]; then
  printf '{}\n' > "$settings"
fi
if [ "$(jq -r '.theme // empty' "$settings")" != catppuccin-macchiato ]; then
  tmp="$(mktemp "$settings.XXXXXX")"
  jq '.theme = "catppuccin-macchiato"' "$settings" > "$tmp"
  mv "$tmp" "$settings"
fi
