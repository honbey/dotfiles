# Count the disk space occupied by the recycling bin directory `graveyard`
# by `rip(rm-improved)` and notify when space more than 3GB automatically.
#    * return null
function _count_graveyard() {
  local kib size
  [[ -d "${HOME}/.graveyard" ]] || return 0
  # du -sk: POSIX; --summarize --bytes is GNU-only.
  kib=$(du -sk "${HOME}/.graveyard" | awk '{print $1}')
  size=$((${kib:-0} * 1024))
  if [[ ${size} -gt 3221225472 ]]; then
    echo -e "\nThe graveyard space has exceeded 3GiB.\nPlease clean it up!"
  elif [[ $1 == "run" ]]; then
    echo -e "Graveyard size: $((${size} * 1.0 / (2 ** 20)))MiB."
  fi
}

# Add extra completions which not installed by `brew` on macOS.
#    * return null
function _extra_complement() {
  [[ -d "/opt/homebrew" ]] || return
  local BREW_MACOS
  BREW_MACOS="/opt/homebrew"
  # curl's complement not load on macOS.
  if [[ -d "${BREW_MACOS}/opt/curl/share/zsh/site-functions" ]]; then
    [[ -f "${BREW_MACOS}/share/zsh/site-functions/_curl" ]] ||
      ln -s "${BREW_MACOS}/opt/curl/share/zsh/site-functions/_curl" \
        "${BREW_MACOS}/share/zsh/site-functions/_curl"
  fi
}

# Auto-sync dotfiles with origin/main in a background job.
# Tunables (set before this file is sourced):
#   DOTFILES_AUTO_SYNC=0           disable auto-sync
#   DOTFILES_AUTO_SYNC_INTERVAL    seconds between checks (default 600)
#   DOTFILES_AUTO_SYNC_BRANCH      branch to sync (default main)
function _dotfiles_auto_sync_worker() {
  emulate -L zsh
  local dotfiles="${1:-${__DOTFILES__:-${HOME}/dotfiles}}"
  local branch="${2:-main}"
  local cache_dir="${3:-${XDG_CACHE_HOME:-${HOME}/.cache}/dotfiles-auto-sync}"
  local log_file="${cache_dir}/sync.log"
  local status_file="${cache_dir}/status"
  local lock_file="${cache_dir}/sync.lock"
  local old new count message zsh_changed=false
  local git_dir current_branch

  _log() { print -r -- "[$(date '+%F %T')] $*" >>"${log_file}" }
  _log_status() { print -r -- "$*" >|"${status_file}" }

  (( $+commands[git] )) || return 0
  command mkdir -p -- "${cache_dir}" || return 0
  : >>"${lock_file}" 2>/dev/null || return 0
  zmodload zsh/system 2>/dev/null
  zsystem flock -t 0 "${lock_file}" 2>/dev/null || return 0
  : >"${log_file}"

  [[ -e "${dotfiles}/.git" ]] || {
    _log "skip: ${dotfiles} is not a git repository"
    return 0
  }
  git -C "${dotfiles}" rev-parse --is-inside-work-tree >/dev/null 2>&1 || {
    _log "skip: ${dotfiles} is not a git work tree"
    return 0
  }
  current_branch=$(git -C "${dotfiles}" symbolic-ref --quiet --short HEAD 2>/dev/null) || {
    _log "skip: detached HEAD"
    return 0
  }
  [[ "${current_branch}" == "${branch}" ]] || {
    _log "skip: on branch ${current_branch}, expected ${branch}"
    return 0
  }
  git_dir=$(git -C "${dotfiles}" rev-parse --absolute-git-dir 2>/dev/null) || return 0
  if [[ -e "${git_dir}/MERGE_HEAD" || -e "${git_dir}/CHERRY_PICK_HEAD" ||
    -e "${git_dir}/REVERT_HEAD" || -d "${git_dir}/rebase-merge" ||
    -d "${git_dir}/rebase-apply" ]]; then
    _log "skip: git operation in progress"
    return 0
  fi
  if [[ -n "$(git -C "${dotfiles}" status --porcelain --untracked-files=no 2>/dev/null)" ]]; then
    _log "skip: working tree has uncommitted changes"
    return 0
  fi

  if ! GIT_TERMINAL_PROMPT=0 git -C "${dotfiles}" \
    -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=20 \
    fetch --quiet --prune origin "+refs/heads/${branch}:refs/remotes/origin/${branch}" \
    >>"${log_file}" 2>&1; then
    _log "fetch failed"
    return 0
  fi

  old=$(git -C "${dotfiles}" rev-parse --verify "refs/heads/${branch}" 2>/dev/null) || return 0
  new=$(git -C "${dotfiles}" rev-parse --verify "refs/remotes/origin/${branch}" 2>/dev/null) || {
    _log "skip: remote branch ${branch} not found"
    return 0
  }
  if [[ "${old}" == "${new}" ]]; then
    _log "up to date (${old[1,7]})"
    return 0
  fi
  if ! git -C "${dotfiles}" merge-base --is-ancestor "${old}" "${new}" 2>/dev/null; then
    if git -C "${dotfiles}" merge-base --is-ancestor "${new}" "${old}" 2>/dev/null; then
      _log "local branch is ahead of origin/${branch}; skip"
    else
      _log "diverged from origin/${branch}; skip"
      _log_status "[dotfiles] local ${branch} diverged from origin/${branch}; auto-sync skipped."
    fi
    return 0
  fi

  count=$(git -C "${dotfiles}" rev-list --count "${old}..${new}" 2>/dev/null)
  [[ -n "$(git -C "${dotfiles}" diff --name-only "${old}" "${new}" -- zsh/.zsh 2>/dev/null)" ]] &&
    zsh_changed=true
  if ! git -C "${dotfiles}" merge --ff-only --quiet "${new}" >>"${log_file}" 2>&1; then
    _log "fast-forward failed"
    return 0
  fi
  if [[ "${zsh_changed}" == true ]]; then
    if (( ${+functions[update_local_snippets]} )); then
      # zinit update may return non-zero even after refreshing local snippets.
      update_local_snippets >>"${log_file}" 2>&1
    else
      _log "update_local_snippets not available"
    fi
  fi

  message="[dotfiles] updated ${branch} ${old[1,7]}..${new[1,7]} (${count} commits)"
  [[ "${zsh_changed}" == true ]] && message+="; zsh snippets refreshed, open a new shell"
  _log_status "${message}"
  _log "updated ${branch} ${old[1,7]}..${new[1,7]} (${count} commits)"
}

function _dotfiles_auto_sync() {
  emulate -L zsh
  case "${DOTFILES_AUTO_SYNC:-1}" in
  0 | false | no | off) return 0 ;;
  esac

  local dotfiles="${__DOTFILES__:-${HOME}/dotfiles}"
  local branch="${DOTFILES_AUTO_SYNC_BRANCH:-main}"
  local interval="${DOTFILES_AUTO_SYNC_INTERVAL:-600}"
  local cache_dir="${XDG_CACHE_HOME:-${HOME}/.cache}/dotfiles-auto-sync"
  local stamp_file="${cache_dir}/last-check"
  local now last=0

  [[ -e "${dotfiles}/.git" ]] || return 0
  [[ "${interval}" == <-> ]] || interval=600
  zmodload zsh/datetime 2>/dev/null
  now=${EPOCHSECONDS:-$(date +%s)}
  [[ -r "${stamp_file}" ]] && read -r last <"${stamp_file}"
  [[ "${last}" == <-> ]] || last=0
  (( interval > 0 && now - last < interval )) && return 0
  command mkdir -p -- "${cache_dir}" || return 0
  print -r -- "${now}" >|"${stamp_file}" 2>/dev/null || return 0
  (_dotfiles_auto_sync_worker "${dotfiles}" "${branch}" "${cache_dir}") &!
}

function _dotfiles_auto_sync_notify() {
  emulate -L zsh
  local status_file="${XDG_CACHE_HOME:-${HOME}/.cache}/dotfiles-auto-sync/status"
  [[ -s "${status_file}" ]] || return 0
  local message
  message=$(<"${status_file}")
  command rm -f -- "${status_file}"
  [[ -n "${message}" ]] && print -r -- "${message}"
}

if ((${precmd_functions[(I)_dotfiles_auto_sync_notify]:-0} == 0)); then
  precmd_functions+=(_dotfiles_auto_sync_notify)
fi

# Those functions need be processed.
_count_graveyard
_extra_complement
_dotfiles_auto_sync
