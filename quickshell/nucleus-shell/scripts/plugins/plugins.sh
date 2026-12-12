#!/usr/bin/env bash
# Plugin helper used by the shell's Plugins / Store pages.
#
#   plugins.sh list                 installed plugins (no network, no jq needed)
#   plugins.sh defaults  <id>       print the plugin's PluginConfigData.qml (empty if it has none)
#   plugins.sh catalog              plugins available in the plugin repo (needs git + jq)
#   plugins.sh install   <id>
#   plugins.sh update    <id>
#   plugins.sh uninstall <id>
#
# Output of `list` / `catalog` is tab separated, one plugin per line (see the functions below).
# Exit code is non-zero when an action failed; the message is printed to stdout.
#
# Env overrides:
#   NUCLEUS_PLUGIN_REPO   git url of the plugin repo (default: the official one)
#   NUCLEUS_PLUGIN_DIR    install dir  (default: $XDG_CONFIG_HOME/nucleus-shell/plugins)
#   NUCLEUS_PLUGIN_CACHE  cache dir    (default: $XDG_CACHE_HOME/nucleus-shell/plugin-repo)

set -uo pipefail

REPO_URL="${NUCLEUS_PLUGIN_REPO:-https://github.com/xZepyx/nucleus-plugins.git}"
INSTALL_DIR="${NUCLEUS_PLUGIN_DIR:-${XDG_CONFIG_HOME:-$HOME/.config}/nucleus-shell/plugins}"
CACHE_DIR="${NUCLEUS_PLUGIN_CACHE:-${XDG_CACHE_HOME:-$HOME/.cache}/nucleus-shell/plugin-repo}"

export GIT_TERMINAL_PROMPT=0   # never hang waiting for credentials

die() { echo "$*"; exit 1; }

# Plugin ids become directory names, so only allow boring ones (no "", ".", "..", slashes, ...).
valid_id() {
  [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]*$ ]] && [[ "$1" != *..* ]]
}

require_id() {
  local id="${1:-}"
  [[ -n "$id" ]] || die "No plugin id given"
  valid_id "$id" || die "Invalid plugin id: $id"
}

# Read the "version" of a manifest without needing jq.
manifest_version() {
  sed -n 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' "$1" 2>/dev/null | head -n1
}

run_git() {
  if command -v timeout >/dev/null 2>&1; then
    timeout 90 git "$@"
  else
    git "$@"
  fi
}

sync_repo() {
  command -v git >/dev/null 2>&1 || die "git is not installed"
  mkdir -p "$(dirname "$CACHE_DIR")"

  if [[ -d "$CACHE_DIR/.git" ]]; then
    if run_git -C "$CACHE_DIR" pull --ff-only --quiet >/dev/null 2>&1; then
      return 0
    fi
    rm -rf "$CACHE_DIR"   # diverged / corrupted cache -> start over
  else
    rm -rf "$CACHE_DIR"
  fi

  run_git clone --depth 1 --quiet "$REPO_URL" "$CACHE_DIR" >/dev/null 2>&1 \
    || die "Could not fetch the plugin repo (offline?)"
}

find_in_repo() {
  local id="$1"
  [[ -f "$CACHE_DIR/$id/manifest.json" ]] || return 1
  echo "$CACHE_DIR/$id"
}

# Copy a plugin to <dst> atomically (never leaves a half installed plugin behind).
copy_plugin() {
  local src="$1" dst="$2"
  local tmp
  mkdir -p "$INSTALL_DIR"
  tmp="$(mktemp -d "$INSTALL_DIR/.tmp.XXXXXX")" || return 1
  if ! cp -r "$src/." "$tmp/"; then
    rm -rf "$tmp"
    return 1
  fi
  rm -rf "$tmp/.git"
  rm -rf "$dst"
  mv "$tmp" "$dst" || { rm -rf "$tmp"; return 1; }
}

# ---- commands --------------------------------------------------------------------------------

# id <TAB> compact manifest json (may be empty) <TAB> hasMain <TAB> hasSettings <TAB> hasConfigData
cmd_list() {
  [[ -d "$INSTALL_DIR" ]] || return 0
  local dir id manifest has_main has_settings has_config
  for dir in "$INSTALL_DIR"/*/; do
    [[ -d "$dir" ]] || continue
    id="$(basename "$dir")"
    valid_id "$id" || continue
    manifest=""
    if [[ -f "$dir/manifest.json" ]]; then
      manifest="$(tr -d '\n\r\t' < "$dir/manifest.json" 2>/dev/null)"
    fi
    has_main=0;     [[ -f "$dir/Main.qml" ]] && has_main=1
    has_settings=0; [[ -f "$dir/Settings.qml" ]] && has_settings=1
    has_config=0;   [[ -f "$dir/PluginConfigData.qml" ]] && has_config=1
    printf '%s\t%s\t%s\t%s\t%s\n' "$id" "$manifest" "$has_main" "$has_settings" "$has_config"
  done
}

# id name version author description requires_nucleus   (tab separated)
cmd_catalog() {
  command -v jq >/dev/null 2>&1 || die "jq is not installed"
  sync_repo
  local dir
  for dir in "$CACHE_DIR"/*/; do
    [[ -f "$dir/manifest.json" ]] || continue
    jq -r '
      def clean: tostring | gsub("[\t\r\n]"; " ");
      [ (.id // "" | clean), (.name // .id // "" | clean), (.version // "?" | clean),
        (.author // "unknown" | clean), (.description // "" | clean),
        (.requires_nucleus // "none" | clean) ] | @tsv
    ' "$dir/manifest.json" 2>/dev/null
  done
}

cmd_defaults() {
  require_id "${1:-}"
  local f="$INSTALL_DIR/$1/PluginConfigData.qml"
  [[ -f "$f" ]] && cat "$f"
  return 0
}

cmd_install() {
  require_id "${1:-}"
  local id="$1" dst="$INSTALL_DIR/$1" src
  [[ -e "$dst" ]] && { echo "Plugin '$id' is already installed"; return 0; }
  sync_repo
  src="$(find_in_repo "$id")" || die "Plugin '$id' not found in the plugin repo"
  copy_plugin "$src" "$dst" || die "Failed to install '$id'"
  echo "Installed plugin '$id'"
}

cmd_update() {
  require_id "${1:-}"
  local id="$1" dst="$INSTALL_DIR/$1" src old new
  [[ -d "$dst" ]] || die "Plugin '$id' is not installed"
  sync_repo
  src="$(find_in_repo "$id")" || die "Plugin '$id' not found in the plugin repo"
  old="$(manifest_version "$dst/manifest.json")"
  new="$(manifest_version "$src/manifest.json")"
  if [[ -n "$old" && "$old" == "$new" ]]; then
    echo "Plugin '$id' is already up to date ($old)"
    return 0
  fi
  copy_plugin "$src" "$dst" || die "Failed to update '$id'"
  echo "Updated '$id' ${old:-?} -> ${new:-?}"
}

cmd_uninstall() {
  require_id "${1:-}"
  local id="$1" dst="$INSTALL_DIR/$1"
  [[ -d "$dst" ]] || { echo "Plugin '$id' is not installed"; return 0; }
  rm -rf "$dst" || die "Failed to remove '$id'"
  echo "Uninstalled plugin '$id'"
}

case "${1:-}" in
  list)      cmd_list ;;
  defaults)  cmd_defaults "${2:-}" ;;
  catalog)   cmd_catalog ;;
  install)   cmd_install "${2:-}" ;;
  update)    cmd_update "${2:-}" ;;
  uninstall) cmd_uninstall "${2:-}" ;;
  *)
    echo "Usage: plugins.sh {list|defaults <id>|catalog|install <id>|update <id>|uninstall <id>}"
    exit 2
    ;;
esac
