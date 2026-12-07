### Git
# aliases
alias g='git'
alias ga='git add'
alias gc='git commit'
alias gca='git commit --amend'
alias gcs='git commit -S'
alias gcsa='git commit -S --amend'
alias gp='git push'
alias gl='git pull'
alias gpm='git push origin main'
alias glm='git pull origin main'
alias gst='git status'
alias glog='git log'
alias glogc='git logc'
alias gck='git checkout'
alias gb='git branch'
alias gt='git tag'
alias gd='git diff'

### Vim/NeoVim
if (($+commands[nvim])); then
  alias vi='nvim' vim='nvim'
  export EDITOR=nvim
  [[ -d "${HOME}/.local/share/nvim/mason/bin" ]] && add_path "${HOME}/.local/share/nvim/mason/bin"
elif (($+commands[vim])); then
  alias vi='vim' vim='vim'
  export EDITOR=vim
fi

### rm-improved
# Safe rm
if (($+commands[rip])); then
  alias del="rip -i --graveyard ${HOME}/.graveyard" trash="rip -i --graveyard ${HOME}/.graveyard"
  alias rm="echo Use 'del', or the full path i.e. '/bin/rm'."
else
  alias rm="echo Use /bin/rm, or install rm-improved(rip)"
fi

### FZF
(($+commands[fzf])) && _cached_eval fzf fzf --zsh

### Zoxide
if (($+commands[zoxide])); then
  # Patterns are separated by colons (zoxide 0.10 parses them with
  # env::split_paths; space-separated values silently disable exclusion).
  export _ZO_EXCLUDE_DIRS="\
/tmp:/var:/proc:/sys:\
${HOME}/.cache:${HOME}/.npm:${HOME}/.cargo:${HOME}/.rustup:\
${HOME}/**/target:${HOME}/**/node_modules:${HOME}/**/dist:${HOME}/**/build:"
  _cached_eval zoxide zoxide init zsh
fi

### Yazi
# Provide the ability to change the current working directory when exiting Yazi.
# Reference: [yazi - quick-start](https://yazi-rs.github.io/docs/quick-start).
#   *return null
# function y() {
#   local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
#   yazi "$@" --cwd-file="${tmp}"
#   IFS= read -r -d '' cwd <"${tmp}"
#   [ -n "${cwd}" ] && [ "${cwd}" != "${PWD}" ] && builtin cd -- "${cwd}"
#   rm -f -- "${tmp}"
# }

# Use yazi to browser directory and file.
#   *return null
function y() {
  yazi "$@"
}

### dl: du/dust
if (($+commands[dust])); then
  alias dl='dust -d 1'
else
  alias dl='du -h --max-depth=1'
fi

### calculator: bc front-end with input normalization
#   c 2**10        # ** as power          -> 1024
#   c 3x4          # x as multiply        -> 12
#   c 3(4x5)       # implicit multiply    -> 60
#   c '(5x4)3'     # implicit multiply    -> 60
#   c 1,000.5      # thousands comma      -> 1000.5
#   c 1.5e-9       # scientific notation  -> 0.0000000015
#   c 2pi          # pi                   -> 2*(4*a(1))
#   c 'r=5; r^2'   # bc vars / multi statements
# Whitespace and junk chars are dropped; bc -l functions (sqrt, s/c/l/e/a/j) usable.
# Interactive unquoted ** and ( work via the `c` alias (noglob). BC_SCALE tunes precision.
function _calculator() {
  emulate -L zsh
  setopt extendedglob
  local -a match mbegin mend
  local scale="${BC_SCALE:-10}"
  local expr="${*}"

  expr="${expr//[[:space:]]/}" # join args, drop whitespace
  expr="${expr//,/}"           # thousands separators
  expr="${expr//\*\*/^}"       # ** -> ^
  expr="${expr//[xX]/*}"       # x/X -> *
  expr="${expr//pi/(4*a(1))}"  # pi -> 4*atan(1)
  expr="${expr//PI/(4*a(1))}"
  expr="${expr//(#b)(<->)[eE]+(<->)/${match[1]}e${match[2]}}"                    # 1e+5 -> 1e5
  expr="${expr//(#b)(<->)[eE](-)#(<->)/${match[1]}*10^(${match[2]}${match[3]})}" # 1.5e-9 -> 1.5*10^(-9)
  expr="${expr//(#b)\)[eE](-)#(<->)/)*10^(${match[1]}${match[2]})}"              # )e3 -> )*10^(3)
  expr="${expr//(#b)(<->)([a-z]##)\(/${match[1]}*${match[2]}(}"                  # 2sqrt( -> 2*sqrt(
  expr="${expr//(#b)(<->)\(/${match[1]}*(}"                                      # 3( -> 3*(
  expr="${expr//\)\(/)*(}"                                                       # )( -> )*(
  expr="${expr//(#b)\)(<->)/)*${match[1]}}"                                      # )3 -> )*3
  expr="${expr//[!0-9.+*\/%^()a-z;=-]/}"                                         # drop illegal chars ('/' escaped)

  if [[ -z $expr ]]; then
    print -u2 'usage: c <expression>   e.g. c 2**10'
    return 1
  fi

  local out
  out=$(bc -l <<<"scale=$scale; $expr" 2>&1) # bc exits 0 even on syntax errors -> inspect text
  local -l lc="$out"
  if [[ $lc == *error* || $lc == *warning* || $lc == *illegal* || $lc == *divide* ]]; then
    print -u2 "c: bc failed, converted expr: $expr"
    print -u2 -- "$out"
    return 1
  fi
  print -r -- "$out"
}
function c() { _calculator "$@"; } # script-safe entry point
alias c='noglob _calculator'       # interactive: unquoted ** and ( survive globbing
