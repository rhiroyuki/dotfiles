#!/usr/bin/env bash
# Exercise the herdr-app theme install against a throwaway HOME.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_root="$(cd "$here/../../.." && pwd)"
home="$(mktemp -d)"
trap 'rm -rf "$home"' EXIT

app_dir="$home/.config/herdr-app"
theme_link="$app_dir/themes/catppuccin-macchiato.json"
settings="$app_dir/settings.json"

run_setup() {
  HOME="$home" DOTFILES_DIR="$repo_root" \
    bash "$repo_root/install/setup_herdr_app_theme.sh" >/dev/null
}

# The shipped theme parses and carries a full 16-colour palette.
jq -e '(.ansi | length) == 16 and .background and .foreground and .selection' \
  "$repo_root/install/herdr_app_catppuccin-macchiato.json" >/dev/null

# Fresh machine (app never launched): link the theme and create settings.
run_setup
[[ "$(readlink "$theme_link")" == "$repo_root/install/herdr_app_catppuccin-macchiato.json" ]]
[[ "$(jq -r .theme "$settings")" == catppuccin-macchiato ]]

# Existing settings keep their other keys; Herdr's shipped themes stay put.
printf '{"zoom": 1.4, "theme": "graphite"}\n' > "$settings"
printf '{}\n' > "$app_dir/themes/atom-one-dark.json"
run_setup
[[ "$(jq -r .theme "$settings")" == catppuccin-macchiato ]]
[[ "$(jq -r .zoom "$settings")" == 1.4 ]]
[[ ! -L "$app_dir/themes/atom-one-dark.json" ]]

# Rerunning changes nothing.
before="$(cat "$settings")"
run_setup
[[ "$(cat "$settings")" == "$before" ]]
[[ "$(readlink "$theme_link")" == "$repo_root/install/herdr_app_catppuccin-macchiato.json" ]]

echo "herdr-app theme checks: OK"
