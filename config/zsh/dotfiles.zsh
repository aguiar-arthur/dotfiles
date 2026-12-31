if (( ! $+commands[brew] )); then
  for brew_bin in /opt/homebrew/bin/brew /usr/local/bin/brew; do
    [[ -x $brew_bin ]] && eval "$($brew_bin shellenv zsh)" && break
  done
  unset brew_bin
fi
[[ -n $LANG && $LANG != (C|POSIX) && ! -d /usr/share/locale/$LANG ]] && export LANG=en_US.UTF-8
typeset -U path PATH fpath

if [[ -z ${JAVA_HOME:-} && -x ${HOMEBREW_PREFIX:-/opt/homebrew}/opt/openjdk/bin/java ]]; then
  export JAVA_HOME="${HOMEBREW_PREFIX:-/opt/homebrew}/opt/openjdk/libexec/openjdk.jdk/Contents/Home"
  path=("${HOMEBREW_PREFIX:-/opt/homebrew}/opt/openjdk/bin" $path)
fi

if (( $+commands[rbenv] )); then
  eval "$(rbenv init - --no-rehash zsh)"
fi

export EDITOR=nvim VISUAL=nvim

HISTSIZE=50000
SAVEHIST=50000
setopt share_history hist_ignore_all_dups hist_ignore_space

# why: zsh picks vi keys when EDITOR already holds vi, so a nested shell would differ from the first
bindkey -e

if [[ -o interactive ]] && (( $+commands[fzf] )); then
  export FZF_DEFAULT_OPTS="--color=fg:#f8f8f2,bg:#282a36,hl:#bd93f9,fg+:#f8f8f2,bg+:#44475a,hl+:#bd93f9,info:#ffb86c,prompt:#50fa7b,pointer:#ff79c6,marker:#ff79c6,spinner:#ffb86c,header:#6272a4"
  source <(fzf --zsh)
fi

if [[ -o interactive ]]; then
  # why: macOS's zsh files never run compinit, and -i keeps a group-writable Homebrew folder from asking
  autoload -Uz compinit
  compinit -i
  zstyle ':completion:*' menu select
  zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'
fi

if [[ -o interactive ]] && (( $+commands[eza] )); then
  alias ls='eza --icons=auto --group-directories-first'
  alias ll='ls --long --all --git'
  # why: eza's -t takes a field, so ls -lt fails; lt is the same listing
  alias lt='ls --long --sort=modified'
fi

if [[ -o interactive ]] && (( $+commands[zoxide] )); then
  eval "$(zoxide init zsh)"
fi

# why: Ghostty has no profiles; a second window with one more config file on top is the nearest thing
present() {
  open -na Ghostty --args --config-file="$HOME/.config/ghostty/presentation.ghostty" "$@"
}

path_report() {
  local directory brew_prefix="${HOMEBREW_PREFIX:-}" source
  for directory in "${path[@]}"; do
    if [[ -n "$brew_prefix" && "$directory" == "$brew_prefix"/* ]]; then
      source="Homebrew"
    else
      source="system/user"
    fi
    printf '%-12s %s\n' "$source" "$directory"
  done
}

command_origin() {
  local command_name executable brew_prefix="${HOMEBREW_PREFIX:-}"
  for command_name in "$@"; do
    executable="$(whence -p "$command_name")"
    if [[ -z "$executable" ]]; then
      printf '%-12s %s (not found)\n' "missing" "$command_name"
    elif [[ -n "$brew_prefix" && "$executable" == "$brew_prefix"/* ]]; then
      printf '%-12s %s -> %s\n' "Homebrew" "$command_name" "$executable"
    else
      printf '%-12s %s -> %s\n' "system/user" "$command_name" "$executable"
    fi
  done
}

if command -v starship >/dev/null 2>&1; then
  eval "$(starship init zsh)"

  prompt_gap() {
    [[ -n ${prompt_gap_due:-} ]] && print
    prompt_gap_due=1
  }

  clear() {
    command clear
    unset prompt_gap_due
  }

  autoload -Uz add-zsh-hook
  add-zsh-hook precmd prompt_gap
fi

if [[ -o interactive ]]; then
  ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=#6272a4"
  # why: syntax highlighting only sees the widgets that exist when it loads, so it stays last
  for plugin in zsh-autosuggestions zsh-syntax-highlighting; do
    plugin="${HOMEBREW_PREFIX:-/opt/homebrew}/share/$plugin/$plugin.zsh"
    [[ -r $plugin ]] && source "$plugin"
  done
  unset plugin
fi
