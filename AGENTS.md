# Agent Instructions

## What this repo is

Personal dotfiles for a Linux development environment. The canonical source of truth lives in `~/dotfiles/`; everything is installed via symlinks into the home directory and `~/.config/`.

## Installation

```bash
# Any distro
bash -c "$(curl -fsSL https://raw.githubusercontent.com/rhiroyuki/dotfiles/master/install.sh)"

# Arch Linux packages (run before install.sh — installs pacman/yay packages,
# not config)
bash arch_package_install.sh
```

`install.sh` is the single entry point for configuration. On Arch (detected via
`/etc/arch-release`) or when passed `--arch`, it also sources
`arch_config_install.sh` for the handful of steps that are genuinely
Arch-specific (fcitx5, NetworkManager/iwd, tty1 auto-sway, Hyprland keyboard
variant) — everything else (nvim/sway/rofi configs, tmux.conf, aliases,
XCompose, zshrc) is handled once by `install.sh`'s own `config/*` loop and
`dotfiles` array, so both code paths install the same set of files.
`arch_config_install.sh` can still be run standalone if only the Arch-specific
steps are needed.

There is no build step. `bin/check` is the lightweight validation entry point:
it checks shell/Lua syntax, parses JSONC, runs ShellCheck when installed, and
executes fixture-based regression checks for gamma, temperature scheduling,
keybindings, installer ownership, float-window rules, keyd, FZF integration,
the Waybar CPU module, and NVIDIA initramfs setup. Run it after changes.

## How installation works

`install.sh` calls helpers from `install/helper.sh`:

- **`ln_file_to_home_directory <file>`** — symlinks `~/dotfiles/<file>` → `~/.<file>`. Backs up any existing file with a timestamp suffix before linking.
- **`install_config <appname>`** — creates `~/.config/<appname>/`, drops a `.dotfile` marker there, then symlinks the contents of `config/<appname>/` into it. The `.dotfile` marker indicates the directory is managed by this repo (safe to replace on reinstall). Managed directories preserve runtime-created and unrelated files; stale symlinks previously owned by this repo are removed when their source entry no longer exists.
- **`append_command_to_file`** — idempotent append; checks for exact line before adding.

Both `install.sh` and `arch_config_install.sh` run under `set -euo pipefail` and
resolve every repo-internal path from `$DOTFILES_DIR`, which is derived from the
script's own location — so they can be run from any working directory. When
`install.sh` is piped into bash (the `curl` bootstrap above) there is no script
file to resolve from, so it clones the repo to `~/dotfiles` and re-execs itself
from the clone. `$DOTFILES_DIR` is exported for the sourced `install/*` scripts;
`install/helper.sh` defaults it to `~/dotfiles` when sourced standalone.

`zshrc_dotfile` is **not** symlinked — every installer appends the canonical
`source ~/dotfiles/zshrc_dotfile` line (`$ZSHRC_SOURCE_LINE` in `install/helper.sh`)
to `~/.zshrc` via `append_command_to_file`, instead.

`install/setup_zsh_dependencies.sh` is run by `install.sh` and installs the
interactive shell dependencies outside shell startup. It is safe to rerun;
asdf remains optional and is used when installed separately.

Run `bin/check` after changes. It checks shell and (when available) Lua syntax,
parses JSONC, runs optional ShellCheck, then runs the fixture checks listed
above.

## Package and modification tracking

Whenever a package installation or system modification is requested:

- **Arch Linux packages** — add the package to the appropriate section in `arch_package_install.sh` (pacman) or `arch_config_install.sh` (AUR/config steps).
- **New dotfile or config** — follow the conventions below and update the "Configured tools & their files" table.
- **Install-time setup** (services, symlinks, one-time commands) — add a script under `install/` and wire it into `install.sh` or document it in this file so the setup is reproducible.
- **If a change cannot be scripted** (e.g. manual GUI step, hardware-specific tweak) — document it explicitly in this file under the relevant tool section.
- **Behaviour change to an existing script or config** — whenever you add, change, or remove behaviour (not just files), update the relevant tool section and "Configured tools & their files" row so this doc always reflects current behaviour.

The goal is that a fresh install from this repo reproduces the full environment without any undocumented manual steps.

## Key conventions

### Adding a new dotfile
- Place the file at the repo root (no leading dot).
- Add its name to the `dotfiles=( ... )` array in `install.sh`.
- It will be symlinked as `~/.<filename>`.

### Adding a new `~/.config/` app
- Create `config/<appname>/` with the app's config files.
- `install.sh` automatically iterates `config/*/` and calls `install_config` for each — no manual registration needed.

### Backups
Existing files/dirs are renamed with a Unix-timestamp suffix (`_backup_1234567890`) rather than deleted.

## Configured tools & their files

| Tool | File(s) |
|------|---------|
| Zsh | `zshrc_dotfile`, `aliases`, `install/setup_zsh_dependencies.sh` |
| Tmux | `tmux.conf`, `tmux.colorscheme.conf` |
| Neovim | `config/nvim/`; LSP activates per instance with `:LspStart` or `<leader>la`, and Copilot with `<leader>cp` |
| Ghostty | `config/ghostty/config` |
| herdr | `config/herdr/config.toml` (only the config is tracked; sockets, logs and `session.json` in `~/.config/herdr/` are runtime state) |
| herdr-app (desktop) | `config/herdr-app/keys.json` — the TUI keymap ported to herdr-app: `ctrl-a` prefix as GPUI chords (`"ctrl-a v"`), and `ctrl-left/right` resize panes instead of jumping words. Only keys.json is tracked; `settings.json` is rewritten by the Settings UI, and the rest of `~/.config/herdr-app/` is app-written state. The TUI's resize mode, copy mode, last-pane and `tab_bar_right` status items have no herdr-app equivalent yet. Theme: `install/herdr_app_catppuccin-macchiato.json` (Ghostty's palette plus panel colours), installed by `install/setup_herdr_app_theme.sh`, which symlinks only that file into `~/.config/herdr-app/themes/` (the folder also holds herdr-app's shipped themes, so it can't live under `config/herdr-app/`) and sets `"theme"` in the untracked `settings.json` with `jq`, keeping its other keys. Picking another theme in the app overrides it per layout |
| Hyprland (Wayland WM) | `config/hypr/hyprland.lua` is the config — Lua, not hyprlang, see "Hyprland config format" below. Helper `config/hypr/bin/float-window`; also `hypridle.conf`, `hyprlock.conf`, `hyprpaper.conf`. App launcher, power menu, keybindings cheatsheet and Waybar launcher are the shared `bin/session-launcher`, `bin/session-powermenu`, `bin/session-keybindings` and `bin/launch_waybar`, see "WM adapter registry" below |
| hyprsunset | `config/hypr/hyprsunset.conf` (generated by `bin/lib/generate-hyprsunset-conf.sh` from `bin/lib/temperature-profile.sh` — see "Brightness on Sway" below) |
| Sway (Wayland WM) | `config/sway/` (helpers under `bin/`: `select_display_mode`/`apply_display_modes`; `temperature-schedule` drives the day/night colour schedule — see "Brightness on Sway" below for how brightness itself is owned by `bin/gamma`; app launcher, power menu, keybindings cheatsheet and Waybar launcher are the shared `bin/session-launcher`, `bin/session-powermenu`, `bin/session-keybindings` and `bin/launch_waybar`, see "WM adapter registry" below) |
| i3 (X11 WM) | `config/i3/` (helpers: `bin/polybar`; app launcher, power menu and keybindings cheatsheet are the shared `bin/session-launcher`, `bin/session-powermenu` and `bin/session-keybindings`, see "WM adapter registry" below) |
| Waybar | `config/waybar/` — `config.jsonc` holds every WM-agnostic module (custom modules: `lib.sh` (shared `sparkline`/`emit`/`noop`/`state_file` primitives), `cpu.sh`, `gpu.sh`, `mem.sh`, `disk.sh`, `temp.sh`, `net.sh`, `brightness.sh`, `bluetooth.sh`; `custom/power` opens the session menu via the shared `bin/session-powermenu` (lock/suspend/reboot/shutdown/log out); `custom/keybindings` opens the keybindings cheatsheet via the shared `bin/session-keybindings` (also bound to `ALT SHIFT, slash`); `startup-gate.sh` blanks JSON modules for the first 15s of a session so heavy scripts don't stall the bar, gated by a session-start marker in `/tmp/waybar_start_ts`) and has no `hyprland/*` or `sway/*` references (issue 0017). `hyprland.jsonc` and `sway.jsonc` each `"include"` `config.jsonc` and restate `modules-left` with their WM's workspace/window module (`hyprland/workspaces`+`hyprland/window`, or `sway/workspaces`+`sway/window` — waybar's include merge takes the includING file's value for any key both files define, and arrays are whole values, not merged, so the overlay must restate the full array). Launched by the unified `bin/launch_waybar` (issue 0016), used by both Hyprland and Sway (i3 has no Waybar — it uses Polybar). It reads its WM-specific bits (bounded compositor-ready wait, startup marker path, and now which overlay to pass via `waybar -c`) from the adapter table (`bin/lib/wm.sh`, field `waybar_config`) and supervises the bar: reload on config change; relaunch on crash with capped backoff; an NVIDIA warm-up probe before first launch that's skipped outright (no stall) when `nvidia-smi` isn't on PATH; and, **Hyprland only**, a render health check + height watchdog that polls `hyprctl layers` for waybar's layer surface to restart a hung-but-alive bar that never drew, or one stuck at a degenerate height. CPU counters are retained between polls and GPU process tooltip queries are cached briefly to avoid repeated expensive sampling. Sway has no IPC equivalent to `hyprctl layers` for layer-shell client geometry (`get_tree` covers windows/workspaces, not layer-shell surfaces; `get_bar_config` only describes swaybar's own built-in bar), so under Sway that check is a logged no-op — Sway still gets crash-restart-on-exit, just not the "alive but never painted" detection. Installed from **`waybar-git`** (AUR), not `extra/waybar`: releases up to 0.15.0 hardcode the legacy `dispatch workspace <id>` IPC string in `hyprland/workspaces`' click handler, which a Lua Hyprland config rejects (`hl.dispatch(workspace 2)` is a syntax error), so clicking a workspace in the bar did nothing. Waybar master probes `systeminfo` for `configProvider: lua` and emits `hl.dsp.focus({ workspace = "2" })` instead (upstream issues 5008/5035). Move back to `extra/waybar` once a release carries that fix |
| Polybar (X11 status bar) | `config/polybar/` (calendar popup script under `polybar-scripts/`) |
| Git | `gitignore`, `gitattributes` |
| Ruby | `default-gems` (the asdf-ruby default gem list; symlinked as `~/.default-gems`) |
| Keyboard | `XCompose` (compose-key sequences), `Xmodmap` (X11-only remaps) |
| Dunst (notifications) | `config/dunst/dunstrc` |
| Rofi (menu/launcher UI) | `config/rofi/config.rasi`, `config/rofi/catppuccin-macchiato-custom.rasi`. Every menu in this repo is a rofi front end — `bin/session-launcher`, `bin/session-powermenu`, `bin/session-keybindings` |
| Wallpapers | `wallpapers/` — `cloudy.png` is referenced by the Sway and i3 `lock_cmd` entries in `bin/lib/wm.sh`, so it is not decoration-only |
| keyd | `install/keyd_default_conf`, `install/install_keyd_service.sh` |
| fcitx5 | `install/setup_fcitx5_intl.sh` |
| NVIDIA (Wayland) | `install/nvidia_modeset.conf`, `install/install_nvidia_modeset.sh` (pins `nvidia_drm.modeset=1`); `install/install_nvidia_persistenced.sh` (keeps driver warm from boot — fixes slow first GPU launch); `install/install_nvidia_early_modules.sh`, `install/nvidia_modules.conf`, `install/nvidia_mkinitcpio.hook` (load modules in initramfs) |
| fontconfig | `config/fontconfig/fonts.conf` |
| WM adapter registry | `bin/lib/wm.sh` (`wm_detect`/`wm_get`; see "WM adapter registry" below) |
| App launcher | `bin/session-launcher` (rofi with dmenu fallback; unifies the formerly byte-identical `config/{hypr,sway,i3}/bin/launcher`). Each WM config invokes it via `$HOME/dotfiles/bin/session-launcher` directly — top-level `bin/` is not symlinked anywhere by `install.sh`, so callers reference the canonical repo path, same as `bin/lib/wm.sh` |

## Zsh

Plugins are installed idempotently by `install/setup_zsh_dependencies.sh` (no
plugin manager like oh-my-zsh); shell startup only sources already-installed
files and never downloads or uses `sudo`:
- **pure** — prompt theme
- **zsh-autosuggestions** — fish-like suggestions
- **zsh-completions** — extra completions
- **git-completion** — enhanced git tab completion

The installer clones them to `~/.zsh/` when missing. VI mode is enabled
(`bindkey -v`). The shell auto-attaches to a tmux session named `main` on
login.

## Neovim

Plugin manager: **lazy.nvim** (auto-installs on first launch).

Structure:
```
config/nvim/
├── init.lua                  # loads config.options, core.lazy, config.keymaps, config.autocmds
├── lua/
│   ├── config/               # options, keymaps, autocmds
│   ├── core/lazy.lua         # lazy.nvim bootstrap
│   └── plugins/              # one file per plugin or plugin group
└── ftplugin/                 # filetype-specific settings (elixir, eruby)
```

Notable plugins: GitHub Copilot, CodeCompanion, Telescope, nvim-lspconfig, blink-cmp, LuaSnip, nvim-treesitter, nvim-tmux-navigator.

LSP stays unloaded until `:LspStart` or `<leader>la` is invoked. Activation
loads Mason and enables every Mason-installed language server for the current
and future matching buffers in that Neovim instance; each new instance starts
with LSP disabled again. `gopls` keeps its completion and placeholder settings.

Copilot does not start on `InsertEnter`. `<leader>cp` loads and enables it for
the current Neovim instance, then makes its completion source available to
blink-cmp. Before that, blink-cmp uses its normal LSP, path, snippet, and
buffer sources without loading Copilot. The plugin uses dynamic Node.js path
detection to work with asdf-managed Node versions (see `config/nvim/lua/plugins/`).

Treesitter uses the plugins' `main` branches, installs the Ruby parser up front,
auto-installs the parser for any other filetype the first time a matching buffer
opens (when nvim-treesitter supports that language), enables
highlighting for available parsers, and provides text-object selection and
navigation keymaps from `config/nvim/lua/plugins/nvim-treesitter.lua`. Vim's
legacy syntax highlighting is disabled so Treesitter owns highlighting.

## NVIDIA (Wayland)

On the NVIDIA-driven Wayland box, `install.sh --nvidia` runs the three
NVIDIA-specific setup steps via `install/install_nvidia.sh`, in order. This is
opt-in (not auto-detected) because it is hardware-specific and needs root; run
it explicitly on machines with the NVIDIA proprietary driver
(`bash install.sh --nvidia`, combinable with `--arch`). Each step is
idempotent and detects when it has already been applied, so re-running
`--nvidia` is always safe.

1. `install/install_nvidia_modeset.sh` drops `install/nvidia_modeset.conf` to
   `/etc/modprobe.d/nvidia-modeset.conf` to pin `nvidia_drm.modeset=1`. Takes
   effect on the next boot.
2. `install/install_nvidia_persistenced.sh` enables
   `nvidia-persistenced.service`. Without persistence mode the driver
   de-initializes when the last GPU client exits, so the first client after
   boot (e.g. the first Firefox launch) pays a multi-second cold-init cost on
   Wayland. The daemon keeps the driver warm from systemd early boot. This is
   the fix for "first app to use the GPU is slow".
3. `install/install_nvidia_early_modules.sh` installs the compared,
   repo-owned `install/nvidia_modules.conf` as
   `/etc/mkinitcpio.conf.d/10-nvidia.conf`. The drop-in appends all four
   NVIDIA modules after the administrator's existing configuration, so valid
   inline-comment, multiline, and quoted `MODULES` arrays in
   `/etc/mkinitcpio.conf` are preserved byte-for-byte. It also installs a
   pacman hook (`install/nvidia_mkinitcpio.hook` → `/etc/pacman.d/hooks/`) that
   rebuilds the initramfs on driver/kernel updates, and runs `mkinitcpio -P`
   only when either managed file changes. This loads the modules in early boot
   for a cleaner KMS/Wayland start; it does **not** keep the GPU warm (that's
   the persistence daemon above).

## Brightness on Sway

This box drives an external monitor and has **no `/sys/class/backlight` device**,
so `brightnessctl` cannot change brightness. Sway therefore dims in software via
**`wl-gammarelay-rs`** (AUR, in the `yay` block of `arch_package_install.sh`),
which holds the `wlr-gamma-control` and exposes `Brightness`/`Temperature` over
D-Bus (`busctl`).

- `bin/gamma` (`get`/`set <percent>`/`nudge <up|down>`/`temp <kelvin>`) is the
  **single owner** of brightness and colour temperature, and the only file
  that reads or writes
  `/tmp/hyprsunset_gamma`. It probes for a backend directly — `busctl`/
  `wl-gammarelay-rs` under Sway, `hyprctl hyprsunset` under Hyprland — rather
  than going through `bin/lib/wm.sh`, since "which WM" and "which gamma
  backend" are independent facts. Unit is integer percent 0-100, step 5, min
  10, max 100; state stays at `/tmp/hyprsunset_gamma` as an integer percent
  so Waybar's `custom/brightness.sh` display module can keep polling it
  cheaply; `gamma get` re-probes the live backend rather than trusting that
  file. When no backend probes successfully, all verbs degrade to behaving
  as if brightness were pinned at 100 and still exit 0. Set/nudge serialize
  state and backend writes with a two-second bounded `flock`; a held lock or
  selected-backend failure returns non-zero without updating state. `gamma
  temp` also propagates selected-backend failures. The scheduler sets
  `GAMMA_REQUIRE_BACKEND=1` so a degraded startup is retried rather than
  recorded as applied. Pure logic
  (clamping, argument parsing, degraded-mode decisions) is checked without a
  real backend by `bin/lib/fixtures/check-gamma-logic.sh`.
- Every caller now goes through `bin/gamma` — the Sway and Hyprland
  `XF86MonBrightness*` keybindings call `bin/gamma nudge up/down` directly,
  and Waybar's scroll actions (`config/waybar/config.jsonc`) call
  `bin/gamma nudge up/down` instead of a bar script. `config/sway/bin/brightness`
  (the old Sway-only implementation) is deleted.
- `config/waybar/custom/brightness.sh` is display-only: it calls
  `bin/gamma get` and renders the icon/percent text; it never writes state.
- `bin/lib/temperature-profile.sh` is the **single source of the hour →
  temperature (and hyprsunset gamma) schedule** (issue 0013). It previously
  existed twice and had drifted — `config/hypr/hyprsunset.conf` had 20:00 →
  4200K while `config/sway/bin/temperature-schedule` had 20:00 → 3300K under
  a comment falsely claiming it mirrored the Hyprland file. The Hyprland
  values (4200K at night) were kept as canonical, per commit 0049973 ("raise
  night temperature to 4200K") — the Sway script was the stale copy. Every
  entry has since been set to neutral (6500K, gamma 1.0): blue-light glasses
  do the filtering, and the stacked filter plus 0.85 night gamma crushed
  contrast. The hour boundaries remain so a filter can be restored by
  editing kelvin/gamma only. The
  hour used for lookups is injectable via `PROFILE_HOUR` for testing.
- `config/sway/bin/temperature-schedule` sources that table and applies the
  current hour's temperature via `bin/gamma temp` (no longer calling
  `busctl` directly).
- `config/hypr/hyprsunset.conf` is **generated** from the same table by
  `bin/lib/generate-hyprsunset-conf.sh` (run manually after editing
  `TEMPERATURE_PROFILE`) rather than read live by the daemon: hyprsunset
  is a daemon that reads its conf once at startup, so regenerating the file
  is lower-risk than replacing its scheduling or restarting it. The
  generated header says as much; don't hand-edit temperatures in that file.
- `config/sway/bin/temperature-schedule --daemon` is launched from the Sway
  config and applies the schedule by the hour with a 60-second cadence;
  failed or unavailable backends are retried on the next cadence.
  It resolves its physical repository path when invoked through its installed
  symlink. wl-gammarelay-rs holds a fixed temperature and does not transition
  on its own; this replaces the old `wlsunset` scheduling. Both consumers are
  checked together by
  `bin/lib/fixtures/check-temperature-profile.sh`.

Only one `wlr-gamma-control` client may run at a time, so `wl-gammarelay-rs`
**replaces** `wlsunset`. On Hyprland the equivalent job is done by `hyprsunset`
(`config/waybar/custom/brightness.sh` → `hyprctl hyprsunset gamma`); hyprsunset
uses Hyprland's `hyprland-ctm-control-v1` protocol and does **not** work under
Sway, which is why Sway needs its own tool.

## Hyprland config format (hyprlang → Lua)

Since Hyprland 0.55, hyprlang is deprecated in favour of Lua
(https://wiki.hypr.land/Configuring/Start/). `config/hypr/hyprland.lua` is the
only Hyprland config in this repo. The old `config/hypr/hyprland.conf` was kept
briefly as a syntax reference after the migration and has since been deleted —
Hyprland loads **exactly one** config per startup and `hyprland.lua` won
whenever both existed, so the `.conf` was inert, was never a fallback, and
would only have drifted. Recover it from git history if the old syntax is ever
needed; do not restore it to the working tree.

Switching formats needs `hyprctl reload full-reset` (plain `hyprctl reload`
does not rebuild the config context); a normal edit to the `.lua` is picked up
by a plain reload, or on save.

Consequences of the move, all already applied:

- **`hyprctl dispatch` takes a Lua expression**, not a dispatcher name — it is
  shorthand for `eval 'hl.dispatch(...)'`. `hyprctl dispatch killactive` now
  fails with exit 7; the equivalent is
  `hyprctl dispatch 'hl.dsp.window.close()'`. Anything shelling out to
  `hyprctl dispatch` had to be rewritten.
- **`config/hypr/bin/float-window`** appends/removes
  `hl.window_rule({ match = { class = "X" }, float = true })` lines in
  `hyprland.lua` (previously `windowrule = ...` lines in `hyprland.conf`), and
  dispatches `hl.dsp.window.float({ action = "on"/"off", window = "address:…" })`.
  It still rewrites through the symlink with `cat >` so the repo file stays
  linked.
- **`bin/session-keybindings` no longer parses the Hyprland config.** Binds are
  Lua closures now, so finding them by text-parsing would mean evaluating Lua.
  It reads `hyprctl binds -j` instead, which is the live compositor state and
  therefore cannot drift, and already carries `description` and `submap` per
  bind. This is why every bind in `hyprland.lua` sets a `description` flag —
  that string *is* the cheatsheet entry. Modmask decoding (SUPER 64, ALT 8,
  CTRL 4, SHIFT 1) happens in the jq program there.
- **The cheatsheet is display-only under Hyprland.** Sway and i3 still run the
  selected bind via `dispatch_cmd`, but Hyprland reports Lua binds as
  `{"dispatcher": "__lua", "arg": "<registry index>"}` — an opaque handle — and
  `HL.Keybind` (see the stubs at `/usr/share/hypr/stubs/hl.meta.lua`) exposes
  only `is_enabled`/`set_enabled`/`remove`/`unbind`, with no way to fire a
  bind. So there is no way to reconstruct a runnable action, and
  `parse_keybindings` emits an empty dispatch column for Hyprland.
- **`bin/lib/wm.sh`** `hyprland:config_file` points at `hyprland.lua` and
  `hyprland:bind_grammar` describes the Lua form.

Lua stubs for LSP autocompletion ship at `/usr/share/hypr/stubs`; point a
`.luarc.json` at that directory to get completion in `hyprland.lua`.

## Hyprland input.conf (Omarchy-owned)

`arch_config_install.sh`'s `set_hypr_kb_variant_intl` sed-patches
`~/.config/hypr/input.conf` to set `kb_variant = intl`. This file is **not**
owned by this repo — it's generated/managed by Omarchy, so it lives outside
`config/hypr/` and is never symlinked. The script only edits it in place (and
only if it already exists), matching a single `kb_variant =` line so Omarchy
updates to the rest of the file are undisturbed. If Omarchy ever changes that
line's format, this patch silently no-ops (guarded by the `[ -f "$input_conf" ]`
check) rather than corrupting the file.

## WM adapter registry

`bin/lib/wm.sh` is the single source of truth for "which WM am I in, and
what are its verbs?". Callers `source` it, call `wm_detect` (resolves
`$XDG_CURRENT_DESKTOP`, matched case-insensitively, into `WM_ID`), then read
fields with `wm_get <field>` instead of hardcoding per-WM paths/commands.
Covers hyprland, sway, and i3 with: `config_file`, `bind_grammar`,
`dispatch_cmd`, `lock_cmd`, `exit_cmd`, `workspace_module`,
`startup_marker`. An unset/unrecognised `XDG_CURRENT_DESKTOP` resolves to
`WM_ID=unknown`, which is non-fatal — `wm_get` warns on stderr and returns 1
rather than erroring out.

`config/hypr/bin/powermenu` was the first caller (a tracer proving the seam
works end-to-end); it read `lock_cmd`/`exit_cmd` from the table and used
bash (`#!/usr/bin/env bash`), not `#!/bin/sh`, because `wm.sh` uses bash-only
syntax. It has since been unified into `bin/session-powermenu` (issue 0008),
alongside `bin/session-launcher` (issue 0007) and `bin/session-keybindings`
(issue 0009), which read the same table. `bin/session-keybindings` reads
`config_file` (Sway/i3 only — under Hyprland it reads `hyprctl binds -j`
instead, see "Hyprland config format" above) and `dispatch_cmd` (Sway/i3 only,
since the Hyprland list is display-only). Both readers live in a standalone
`parse_keybindings` function — the Hyprland `hyprctl binds -j` decoder vs.
Sway/i3's `bindsym KEY ACTION`/`mode` grammar — exercised without rofi by
`bin/lib/fixtures/check-keybindings-parser.sh`, against
`bin/lib/fixtures/hyprland-binds.json` and `bin/lib/fixtures/sway.config`.
The former launch_waybar duplicate across `config/{hypr,sway}/` has since
been unified into `bin/launch_waybar` (issue 0016), which reads
`startup_marker` from the table and branches its compositor-ready wait and
render health check on `WM_ID`.

## Theme

Catppuccin Macchiato is used consistently across Neovim, Ghostty, herdr-app, Rofi, Dunst,
Polybar, and all three WMs (Hyprland — including hyprlock — Sway, and i3).
