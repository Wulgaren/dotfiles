# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
# p10k instant prompt. The name is derived per shell: on Windows the user name
# comes from `id -un`, which a GnuWin32 id on PATH reports with a trailing CR.
# Strip CR so the file p10k writes is the file this looks for.
if [[ "$OSTYPE" == msys* || "$OSTYPE" == cygwin* ]]; then
  _p10k_user=${${(%):-%n}%%$'\r'}
else
  _p10k_user=${(%):-%n}
fi
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${_p10k_user}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${_p10k_user}.zsh"
fi
unset _p10k_user

# Private per-machine config, sourced here so it can switch off the theme and
# plugins below. See .zshrc.local.example.
[[ -r "${${(%):-%x}:A:h}/.zshrc.local" ]] && source "${${(%):-%x}:A:h}/.zshrc.local"

# path (shared)
export PATH="$HOME/.local/bin:$PATH"

# OS-specific: theme and extra PATH
if [[ "$OSTYPE" == darwin* ]]; then
  source /opt/homebrew/share/powerlevel10k/powerlevel10k.zsh-theme
  export PATH=/Applications/MEGAcmd.app/Contents/MacOS:$PATH
elif [[ "$OSTYPE" == linux-gnu* ]]; then
  if [[ -r /usr/share/zsh-theme-powerlevel10k/powerlevel10k.zsh-theme ]]; then
    source /usr/share/zsh-theme-powerlevel10k/powerlevel10k.zsh-theme
  else
    source "${XDG_DATA_HOME:-$HOME/.local/share}/powerlevel10k/powerlevel10k.zsh-theme"
  fi
elif [[ "$OSTYPE" == msys* || "$OSTYPE" == cygwin* ]]; then
    # Windows (MSYS2 / Git Bash / WSL-zsh)
  [[ -z $ZSH_SKIP_P10K ]] && source ~/powerlevel10k/powerlevel10k.zsh-theme
  source "$HOME/.zsh/zsh-autosuggestions/zsh-autosuggestions.zsh"
  [[ -z $ZSH_SKIP_FZF ]] && source <(fzf --zsh)
fi

export EDITOR=nvim
export VISUAL=nvim

# Line editing: emacs keys (C-a/C-e, M-f/M-b, C-k, …). Vi-style: bindkey -v
bindkey -e

WORDCHARS=''

# Completion: run once, before plugins
autoload -Uz compinit 

if [[ -n ~/.zcompdump(#qNmh-24) ]]; then
  compinit -C
else
  compinit
fi

zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'

# Plugins (after compinit). syntax-highlighting must be last.
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=244'
if [[ "$OSTYPE" == darwin* ]]; then
  source "$(brew --prefix)/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
  [[ -z $ZSH_SKIP_FZF ]] && source <(fzf --zsh)
elif [[ "$OSTYPE" == linux-gnu* ]]; then
  if [[ -r /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
    source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
  else
    source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh
  fi
  [[ -z $ZSH_SKIP_FZF ]] && source <(fzf --zsh)
fi

(( ${+ZSH_HIGHLIGHT_STYLES} )) || typeset -A ZSH_HIGHLIGHT_STYLES
ZSH_HIGHLIGHT_STYLES[path]=none
ZSH_HIGHLIGHT_STYLES[path_prefix]=none

if [[ "$OSTYPE" == darwin* ]]; then
  source "$(brew --prefix)/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
elif [[ "$OSTYPE" == linux-gnu* ]]; then
  if [[ -r /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
    source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
  else
    source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
  fi
fi

#history stuff and not having to type in cd
export HISTSIZE=1000000000
export SAVEHIST=$HISTSIZE
HISTFILE=~/.zsh_history
setopt EXTENDED_HISTORY
setopt autocd

setopt HIST_FIND_NO_DUPS
setopt HIST_IGNORE_DUPS
setopt HIST_REDUCE_BLANKS
setopt INC_APPEND_HISTORY
setopt SHARE_HISTORY

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ -z $ZSH_SKIP_P10K ]] && { [[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh }

# Private per-machine config (IPs, SSH hosts, work paths). See .zshrc.local.example.
[[ -r "${${(%):-%x}:A:h}/.zshrc.local" ]] && source "${${(%):-%x}:A:h}/.zshrc.local"

# aliases
alias daudio='bash ~/Coding/scripts/download/download\ audio.sh'
alias dvideo='bash ~/Coding/scripts/download/download\ vid.sh'
alias dphoto='bash ~/Coding/scripts/download/download\ photos.sh'
alias dthumbnail='bash ~/Coding/scripts/download/download\ thumbnail.sh'
alias bluetooth_silence='bash ~/Coding/scripts/misc/bluetoothsilence.sh'
alias pick='~/Coding/scripts/pick.sh'

alias ai='~/Coding/scripts/ai/instant-ai.sh -g'

alias discordo="$HOME/Coding/discordo-repo/discordo/discordo"
alias music="~/Coding/Apple-Music-CLI-Player/src/am.sh np -t"
alias am="~/Coding/Apple-Music-CLI-Player/src/am.sh"
alias mega-cmd="/Applications/MEGAcmd.app/Contents/MacOS/MEGAcmdShell"
alias mega-upload='_mega_upload_func'

alias iina="/Applications/IINA.app/Contents/MacOS/iina-cli --mpv-af='lavfi=[dynaudnorm=f=250:g=15:p=0.95:r=0.25:m=12]'"

alias clear="clear && printf '\e[3J'"

# Terminal tab/window title = running command (OSC 0; Neovim uses this for :b names)
autoload -Uz add-zsh-hook
add-zsh-hook preexec '_term_title_preexec'
_term_title_preexec() { print -nr -- $'\e]0;'"$1"$'\a' }

autoload -Uz edit-command-line
zle -N edit-command-line
bindkey '^F' edit-command-line

alias dt='cd ~/Coding/.dotfiles'
alias coding='cd ~/Coding'
alias researcher='cd ~/Coding/researcher && haiku'

alias music-backup='~/Coding/scripts/mega/mega-sync-missing.sh'
alias mega-search='~/Coding/scripts/mega/mega-search.sh'

alias insta-dl="~/Coding/insta-downloader/scripts/insta-dl-windows.sh"

alias newrepo='bash ~/Coding/scripts/git/newrepo.sh'
alias aiusage="$HOME/Coding/ai-usage/ai-usage"
alias transfer='~/Coding/transferit/.venv/bin/python ~/Coding/transferit/share.py'

# alias grep='rg -i'

alias grouplinks='python3 ~/Coding/scripts/misc/group_links.py ~/Desktop/Archive && trash ~/Desktop/Archive'

alias tree="ls -R"

alias nano='nvim'
alias vi='nvim'
alias vim='nvim'

_mega_upload_func() {
  source ~/Coding/scripts/mega/mega-upload.zsh
  megaupload "$@"
}

permute() {
  "$HOME/Coding/permute/.venv/bin/python" "$HOME/Coding/permute/permute.py" "$@"
}
alias musiclibrary='python3 ~/Coding/Music\ Library\ Script/python/main.py'

gallery-dl() { "/Users/natios/Coding/gallerydl/.venv/bin/python" -m gallery_dl "$@"; }

twitter-curator() {
  ~/Coding/PhotoScanner/venv/bin/python3 ~/Coding/PhotoScanner/src/twitter_curator.py --no-listen --hours "${1:-28}"
}

alias photoscanner='~/Coding/PhotoScanner/photoscanner.sh'
alias music-catchifier='~/Coding/music-catchifier/music-catchifier.sh'

alias recent-wallpapers='photowall show'

# fzf → vim: current directory
fzv() {
  local file
  file=$(find . -type f \
    ! -path "*/.git/*" \
    ! -path "*/node_modules/*" \
    ! -path "*/dist/*" \
    ! -path "*/build/*" \
    ! -path "*/.cache/*" \
    ! -path "*/obj/*" \
    ! -path "*/bin/*" \
    | fzf) && vim "$file"
}

# fzf → vim: ~/Coding
fzve() {
  local file
  file=$(find "$HOME/Coding" -type f \
    ! -path "*/.git/*" \
    ! -path "*/node_modules/*" \
    ! -path "*/dist/*" \
    ! -path "*/build/*" \
    ! -path "*/.cache/*" \
    ! -path "*/obj/*" \
    ! -path "*/bin/*" \
    | fzf) && vim "$file"
}

# git status inside nvim
alias gs='nvim -c "Gedit :"'
alias botany='python3 ~/Coding/botany/botany.py'

mega-drive() {
        RCLONE_MEGA_2FA="$1" rclone mount mega: ~/MEGA --vfs-cache-mode full --daemon
}

alias mega-drive-unmount='umount ~/MEGA'


# instant-ai (apfel)
alias oneliner='~/Coding/scripts/ai/instant-ai.sh oneliner'
alias summarize='~/Coding/scripts/ai/instant-ai.sh summarize'
alias internet_listeners='~/Coding/scripts/ai/instant-ai.sh listeners'
alias most_cpu_usage='~/Coding/scripts/ai/instant-ai.sh cpu'

alias concord='~/Coding/concord/target/release/concord'
export PATH="/opt/homebrew/opt/libpq/bin:$PATH"
export PATH="$HOME/.rustup/toolchains/stable-aarch64-apple-darwin/bin:$PATH"

alias music-tags='~/Coding/music-tags/music_tags.py'
alias dp='dphoto'
alias chat='/Users/natios/Coding/test/ollama-chat/run.sh'
# alias cmd='deepseek'
# alias cmdc='deepseek'
# Full-screen opencode has no --model flag, so create the session on the shared
# service with the alias's model and attach the TUI to that session.
# An optional first argument sets the thinking level: `opus high`, `cmd max`.
# The last level wins, so it overrides an alias's own default.
__opencode_with_model() {
  local provider="${1%%/*}" id="${1#*/}" variant session
  shift
  while [[ "$1" == (low|medium|high|xhigh|max) ]]; do
    variant="$1"
    shift
  done
  session=$("$HOME/Coding/opencode/packages/cli-rs/target/release/opencode-native" api POST /api/session \
    -d "$(jq -nc --arg p "$provider" --arg m "$id" --arg v "$variant" --arg d "$PWD" \
      '{model:({providerID:$p,id:$m} + if $v == "" then {} else {variant:$v} end),location:{directory:$d}}')" |
    jq -r '.data.id // empty')
  if [[ -z "$session" ]]; then
    print -u2 'opencode: could not create session'
    return 1
  fi
  "$HOME/Coding/opencode/packages/cli-rs/target/release/opencode-native" --session "$session" "$@"
}
cmd() { __opencode_with_model commandcode/deepseek/deepseek-v4.1-flash "$@"; }
cmdc() { __opencode_with_model commandcode/deepseek/deepseek-v4.1-flash "$@"; }
claude() { __opencode_with_model claude-agent/opus high "$@"; }
opus() { __opencode_with_model anthropic/claude-opus-5-6 high "$@"; }
haiku() { __opencode_with_model claude-agent/haiku "$@"; }
alias oc='~/Coding/opencode/packages/cli-rs/target/release/opencode-native'

# bun completions
[ -s "/Users/natios/.bun/_bun" ] && source "/Users/natios/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

# npm/node via bun
alias npm='bun'
alias npx='bunx'
alias node='bun'
