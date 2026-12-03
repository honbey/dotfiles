#!/usr/bin/env bash
set -euo pipefail

# ============================================================
# Rime config preparation script
#
#   ./install.sh                # update all dicts + generate custom_phrase.txt
#   ./install.sh dicts [cn|en]  # update dicts only (cn or en only)
#   ./install.sh custom_phrase  # generate custom_phrase.txt only
#   ./install.sh fcitx5         # set up fcitx5 + rime (Debian/Ubuntu, GUI only)
#   ./install.sh export         # pack configs into rime-<timestamp>.tar.gz
#   ./install.sh -h             # show help
#
# Env vars:
#   RIME_ICE_BASE  Dict source URL prefix (default: GitHub raw of rime-ice main)
# ============================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "${SCRIPT_DIR}"

RIME_ICE_BASE="${RIME_ICE_BASE:-https://raw.githubusercontent.com/iDvel/rime-ice/refs/heads/main}"
RIME_ICE_ARCHIVE="${RIME_ICE_ARCHIVE:-https://codeload.github.com/iDvel/rime-ice/tar.gz/refs/heads/main}"

# Colors for output (matching the style of the root install.sh)
RED='\033[0;31m'
GREEN='\033[0;32m'
CYAN='\033[0;36m'
YELLOW='\033[0;33m'
NC='\033[0m'

function info() { echo -e "${GREEN}[INFO]${NC}  $*"; }
function err() { echo -e "${RED}[ERROR]${NC} $*"; }
function warn() { echo -e "${YELLOW}[WARN]${NC}  $*"; }
function step() { echo -e "${CYAN}[STEP]${NC}  $*"; }

function usage() {
  cat <<EOF
Usage: $(basename "$0") [COMMAND]

Commands:
  dicts [cn|en]    Download/update dicts from rime-ice
  configs          Sync upstream configs (schema/default/lua/opencc), local tweaks stay in *.custom.yaml
  custom_phrase    Generate custom_phrase.txt (not tracked by git)
  all              Run dicts, configs then custom_phrase (default)
  fcitx5           Set up fcitx5 + rime, includes all (Debian/Ubuntu with GUI only)
  export           Pack configs into rime-<timestamp>.tar.gz (no build dir)
  -h, --help       Show this help

Env:
  RIME_ICE_BASE     Dict source URL prefix (default: GitHub raw of rime-ice main)
  RIME_ICE_ARCHIVE  Repo archive URL for configs (default: codeload tar.gz of main)

Examples:
  $(basename "$0")             # update dicts + configs
  $(basename "$0") dicts cn    # update Chinese dicts only
  $(basename "$0") configs     # sync upstream yaml/lua/opencc only
  $(basename "$0") fcitx5      # set up fcitx5 + rime
EOF
}

# ---------- dict download ----------

# File list: only files maintained upstream by rime-ice; local custom/ext are untouched
CN_DICTS=(8105.dict.yaml base.dict.yaml others.dict.yaml)
EN_DICTS=(cn_en.txt en.dict.yaml en_ext.dict.yaml)

# Config files maintained upstream: overwritten on sync. Never edit them locally,
# put local tweaks in <name>.custom.yaml patches instead (see README).
UPSTREAM_CONFIGS=(
  default.yaml
  rime_ice.schema.yaml
  melt_eng.schema.yaml
  radical_pinyin.schema.yaml
  radical_pinyin.dict.yaml
  t9.schema.yaml
  symbols_caps_v.yaml
)
# Directories synced wholesale from upstream (nothing local lives inside)
UPSTREAM_DIRS=(lua opencc)
# Upstream files carrying local edits: never overwritten. On sync the upstream copy
# is put in sync/ and drift is reported, so upstream changes can be merged by hand.
LOCAL_MERGE_FILES=(
  symbols_v.yaml
  rime_ice.dict.yaml
  melt_eng.dict.yaml
)

# Download a single file: fetch <subdir> <filename>
function fetch() {
  local dir="$1" file="$2"
  local url="${RIME_ICE_BASE}/${dir}/${file}"
  if curl -fsSL --connect-timeout 10 --max-time 300 --retry 3 --retry-delay 1 \
      -o "${dir}/${file}" "${url}" 2>/dev/null; then
    info "downloaded ${dir}/${file}"
  else
    err "failed: ${dir}/${file} (${url})"
    return 1
  fi
}

function update_dicts() {
  local scope="${1:-all}"
  command -v curl >/dev/null || { err "curl is required but not found."; exit 1; }
  mkdir -p cn_dicts en_dicts

  step "Downloading dicts from ${RIME_ICE_BASE}"
  local pids=() failed=0
  case "${scope}" in
    cn)
      for f in "${CN_DICTS[@]}"; do fetch cn_dicts "$f" & pids+=("$!"); done
      ;;
    en)
      for f in "${EN_DICTS[@]}"; do fetch en_dicts "$f" & pids+=("$!"); done
      ;;
    all)
      for f in "${CN_DICTS[@]}"; do fetch cn_dicts "$f" & pids+=("$!"); done
      for f in "${EN_DICTS[@]}"; do fetch en_dicts "$f" & pids+=("$!"); done
      ;;
    *)
      usage
      exit 1
      ;;
  esac

  # Wait for all downloads and aggregate failures; one failure does not abort the rest
  for p in "${pids[@]}"; do
    wait "$p" || failed=1
  done

  if ((failed)); then
    err "Some dicts failed to download. Please check network and retry."
    exit 1
  fi
  info "All dicts are up to date."
}

# ---------- upstream config sync ----------

# Overwrite upstream-maintained configs with the latest rime-ice archive.
# Local tweaks live in *.custom.yaml patches, so this is safe to run repeatedly.
function update_configs() {
  command -v curl >/dev/null || { err "curl is required but not found."; exit 1; }
  command -v tar >/dev/null || { err "tar is required but not found."; exit 1; }

  local tmp members=() f d n missing=0
  tmp="$(mktemp -d)"

  step "Downloading configs from ${RIME_ICE_ARCHIVE}"
  if ! curl -fsSL --connect-timeout 15 --max-time 300 --retry 3 --retry-delay 1 \
      -o "${tmp}/src.tar.gz" "${RIME_ICE_ARCHIVE}"; then
    err "failed to download ${RIME_ICE_ARCHIVE}"
    rm -rf "${tmp}"
    return 1
  fi

  # Extract only what we manage; a directory pattern also pulls in its contents
  for f in "${UPSTREAM_CONFIGS[@]}" "${LOCAL_MERGE_FILES[@]}"; do
    members+=("*/${f}")
  done
  for d in "${UPSTREAM_DIRS[@]}"; do
    members+=("*/${d}")
  done
  if ! tar -xzf "${tmp}/src.tar.gz" -C "${tmp}" --strip-components=1 \
      --wildcards "${members[@]}"; then
    err "failed to extract ${RIME_ICE_ARCHIVE}"
    rm -rf "${tmp}"
    return 1
  fi

  for f in "${UPSTREAM_CONFIGS[@]}"; do
    if [[ -f "${tmp}/${f}" ]]; then
      \cp -f "${tmp}/${f}" "${f}"
      info "synced ${f}"
    else
      err "missing in upstream archive: ${f}"
      missing=1
    fi
  done

  # Directories are replaced wholesale
  for d in "${UPSTREAM_DIRS[@]}"; do
    if [[ -d "${tmp}/${d}" ]]; then
      rm -rf "${d}"
      \cp -a "${tmp}/${d}" "${d}"
      info "synced ${d}/"
    else
      err "missing in upstream archive: ${d}/"
      missing=1
    fi
  done

  # Keep LF endings: core.autocrlf=input + safecrlf would refuse to stage CRLF files
  sed -i 's/\r$//' "${UPSTREAM_CONFIGS[@]}"
  find lua -name '*.lua' -type f -exec sed -i 's/\r$//' {} +

  # Local-owned files with local edits: keep the upstream copy for a manual merge
  for f in "${LOCAL_MERGE_FILES[@]}"; do
    if [[ ! -f "${tmp}/${f}" ]]; then
      err "missing in upstream archive: ${f}"
      missing=1
      continue
    fi
    mkdir -p sync
    \cp -f "${tmp}/${f}" "sync/${f}"
    n="$(diff -u "sync/${f}" "${f}" | grep -c '^[+-][^+-]' || true)"
    if ((n > 0)); then
      warn "${f}: 本地与上游有 ${n} 行差异（含自定义），未覆盖；diff -u sync/${f} ${f} 查看"
    else
      info "${f}: 与上游一致"
    fi
  done

  rm -rf "${tmp}"

  if ((missing)); then
    err "Some upstream configs are missing, check the archive layout."
    return 1
  fi
  info "Upstream configs synced. Local tweaks are in *.custom.yaml."
}

# ---------- custom_phrase generation ----------

# custom_phrase.txt is not tracked by git, so it does not exist after
# cloning; it is generated by this script.
# Note: entry lines must be Tab-separated (real Tabs in the heredoc)
# with LF line endings; do not mix in CR.
function gen_custom_phrase() {
  cat > custom_phrase.txt <<'EOF'
# Rime table
# coding: utf-8
#@/db_name	custom_phrase.txt
#@/db_type	tabledb
#
# version: "2026-08-03"
#
# no comment

Rime	rime	4
鼠须管	rime	3
https://rime.im/	rime	2
Squirrel	rime	1
EOF
  info "generated custom_phrase.txt"
}

# ---------- config export ----------

# Pack rime configs into rime-<timestamp>.tar.gz
# Exclude the build dir, .git and old archives
# Pack to a temp file first then move back, so tar never reads the
# archive itself (file changed as we read it)
function export_config() {
  local ts archive tmp_archive
  ts="$(date +%s)"
  archive="rime-${ts}.tar.gz"
  tmp_archive="$(mktemp)"
  tar -czf "${tmp_archive}" \
      --exclude='build' \
      --exclude='.git' \
      --exclude='sync' \
      --exclude='*.tar.gz' \
      --exclude='cn_dicts/41448.dict.yaml' \
      --exclude='cn_dicts/tencent.dict.yaml' \
      -C "${SCRIPT_DIR}" .
  mv "${tmp_archive}" "${SCRIPT_DIR}/${archive}"
  info "exported ${archive} ($(du -h "${archive}" | cut -f1))"
}

# ---------- fcitx5 setup (Linux) ----------

# fcitx5 rime user data dir
FCITX5_RIME_DIR="${HOME}/.local/share/fcitx5/rime"
# tracked fcitx5 config/theme dir in this repo
FCITX5_REPO_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)/fcitx5"

function apt_install() {
  local sudo_cmd=""
  if [[ "$(id -u)" -ne 0 ]] && command -v sudo >/dev/null; then sudo_cmd=sudo; fi
  if [[ -z "$sudo_cmd" ]] && [[ "$(id -u)" -ne 0 ]]; then
    err "apt-get requires root; run as root or install sudo."
    exit 1
  fi
  $sudo_cmd apt-get update -y
  $sudo_cmd env DEBIAN_FRONTEND=noninteractive apt-get install -y "$@"
}

# Precheck: Debian/Ubuntu only, and a GUI session is required
function check_fcitx5_env() {
  command -v apt-get >/dev/null || { err "apt-get not found, Debian/Ubuntu only."; exit 1; }
  if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then
    err "No GUI environment detected (DISPLAY/WAYLAND_DISPLAY unset)."
    exit 1
  fi
}

# Install packages, write IM env vars into ~/.profile (idempotent),
# and set fcitx5 as the default IM framework
function install_fcitx5() {
  step "Installing fcitx5 packages"
  apt_install fcitx5 fcitx5-rime fcitx5-configtool im-config
  info "packages installed"

  local profile="$HOME/.profile" marker="# rime-im-env"
  if ! grep -q "$marker" "$profile" 2>/dev/null; then
    {
      echo "$marker"
      echo 'export GTK_IM_MODULE=fcitx'
      echo 'export QT_IM_MODULE=fcitx'
      echo 'export XMODIFIERS=@im=fcitx'
      echo 'export INPUT_METHOD=fcitx'
      echo 'export SDL_IM_MODULE=fcitx'
      echo 'export GLFW_IM_MODULE=ibus'
    } >>"$profile"
    info "IM env vars written to $profile (re-login to take effect)"
  fi
  export GTK_IM_MODULE=fcitx QT_IM_MODULE=fcitx XMODIFIERS=@im=fcitx

  if command -v im-config >/dev/null; then
    im-config -n fcitx5 >/dev/null 2>&1 || true
    info "im-config set fcitx5 as default IM framework"
  fi
}

# Add rime into the fcitx5 input method list (idempotent)
function set_rime_profile() {
  local profile="$HOME/.config/fcitx5/profile"
  mkdir -p "$(dirname "$profile")"
  if ! grep -q '^Name=rime' "$profile" 2>/dev/null; then
    cat >"$profile" <<'EOF'
[Groups/0]
Name=Default
Default Layout=us
DefaultIM=rime

[Groups/0/Items/0]
Name=keyboard-us
Layout=

[Groups/0/Items/1]
Name=rime
Layout=

[GroupOrder]
0=Default
EOF
    info "rime added to $profile"
  fi
}

# Symlink tracked fcitx5 config and themes into the user dirs
function link_fcitx5_config() {
  local theme_root="$HOME/.local/share/fcitx5/themes"
  mkdir -p "$HOME/.config/fcitx5/conf" "$theme_root"
  ln -sfn "$FCITX5_REPO_DIR/.config/fcitx5/conf/classicui.conf" "$HOME/.config/fcitx5/conf/classicui.conf"
  for theme in "$FCITX5_REPO_DIR/.local/share/fcitx5/themes/"*/; do
    ln -sfn "$theme" "$theme_root/$(basename "$theme")"
  done
  info "fcitx5 config and themes linked"
}

# Deploy rime configs and build dicts with rime_deployer
# Whitelist copy; removes stale items in the data dir that no longer
# exist in the repo (e.g. deleted schemas/dicts)
function deploy_rime_config() {
  mkdir -p "$FCITX5_RIME_DIR"
  local item
  for item in *.yaml custom_phrase.txt cn_dicts en_dicts lua opencc; do
    [[ -e "$item" ]] || continue
    rm -rf "${FCITX5_RIME_DIR:?}/${item}"
    \cp -rf "$item" "$FCITX5_RIME_DIR"/
  done
  info "rime configs deployed to $FCITX5_RIME_DIR"

  if command -v rime_deployer >/dev/null; then
    if (cd "$FCITX5_RIME_DIR" && rime_deployer --build . . 2>&1 | grep -Eiq 'error|fail'); then
      err "rime_deployer build failed"
      exit 1
    fi
    info "rime_deployer build done"
  fi
}

# Restart fcitx5 and switch the current IM to rime
function restart_fcitx5() {
  local pid pids=()
  while IFS= read -r pid; do pids+=("$pid"); done < <(pgrep -x fcitx5 || true)
  for pid in "${pids[@]}"; do
    kill "$pid" 2>/dev/null || true
  done
  [[ ${#pids[@]} -gt 0 ]] && sleep 1
  fcitx5 -d >/dev/null 2>&1 || true
  sleep 2
  local dbus_addr
  dbus_addr="$(tr '\0' '\n' <"/proc/$(pgrep -x fcitx5 | head -1)/environ" 2>/dev/null | grep '^DBUS_SESSION_BUS_ADDRESS=' | cut -d= -f2-)"
  if [[ -n "$dbus_addr" ]]; then
    DBUS_SESSION_BUS_ADDRESS="$dbus_addr" fcitx5-remote -s rime >/dev/null 2>&1 || true
  fi
  info "fcitx5 restarted"
}

# fcitx5 command: full setup, only when explicitly requested
# Ensures dicts and custom_phrase.txt exist before deploying
function setup_fcitx5() {
  check_fcitx5_env

  step "Checking dicts"
  local f dict_missing=0
  for f in "${CN_DICTS[@]/#/cn_dicts/}" "${EN_DICTS[@]/#/en_dicts/}"; do
    [[ -f "$f" ]] || dict_missing=1
  done
  if ((dict_missing)); then
    update_dicts all
  else
    info "dicts already present, skip downloading (run 'dicts' to update manually)"
  fi

  # Config sync is best-effort here: an offline install still deploys local files
  update_configs || err "config sync failed, deploying local files as-is"

  if [[ ! -f custom_phrase.txt ]]; then
    gen_custom_phrase
  fi

  install_fcitx5
  set_rime_profile
  link_fcitx5_config
  deploy_rime_config
  restart_fcitx5
  info "fcitx5 + rime is ready."
}

# ---------- main ----------

function main() {
  local cmd="${1:-all}"
  case "${cmd}" in
    dicts) update_dicts "${2:-all}" ;;
    configs) update_configs ;;
    custom_phrase) gen_custom_phrase ;;
    export) export_config ;;
    fcitx5) setup_fcitx5 ;;
    all)
      update_dicts "${2:-all}"
      update_configs
      gen_custom_phrase
      ;;
    -h|--help|help) usage ;;
    *)
      err "Unknown command: ${cmd}"
      usage
      exit 1
      ;;
  esac
}

main "$@"
