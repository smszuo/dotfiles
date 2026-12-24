# ~/.zshrc (tracked in ~/dotfiles)
# Secrets and machine-only settings go in ~/.zshrc.local, which is NOT in git.

# Powerlevel10k instant prompt. Keep it near the top; anything that asks for input goes above it.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# ---------------------------------------------------------------- oh-my-zsh
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="powerlevel10k/powerlevel10k"
plugins=(git zsh-autosuggestions zsh-syntax-highlighting kubectl kubectx terraform)
[[ -f $ZSH/oh-my-zsh.sh ]] && source $ZSH/oh-my-zsh.sh
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

# ---------------------------------------------------------------- PATH
# Add each folder only if it exists on this machine. typeset -U drops duplicates.
typeset -U path
for dir in \
  /usr/share/safe-rm/bin \
  $HOME/.dotnet/tools \
  $HOME/.dotnetup \
  $HOME/go/bin \
  $HOME/.local/go/bin \
  $HOME/bin \
  $HOME/.local/bin \
  $HOME/.atuin/bin
do
  [[ -d $dir ]] && path=($dir $path)
done
unset dir

# ---------------------------------------------------------------- tools (each loads only if installed)
# Set before dotnetup runs below, or it prints a telemetry notice on every new shell
export DOTNET_CLI_TELEMETRY_OPTOUT=1
export DISABLE_TELEMETRY=1

export NVM_DIR="$HOME/.nvm"
[[ -s $NVM_DIR/nvm.sh ]] && source $NVM_DIR/nvm.sh
[[ -s $NVM_DIR/bash_completion ]] && source $NVM_DIR/bash_completion

export PNPM_HOME="$HOME/.local/share/pnpm"
[[ -d $PNPM_HOME ]] && path=($PNPM_HOME $path)

export PYENV_ROOT="$HOME/.pyenv"
[[ -d $PYENV_ROOT/bin ]] && path=($PYENV_ROOT/bin $path)
(( $+commands[pyenv] )) && eval "$(pyenv init - zsh)"

export BUN_INSTALL="$HOME/.bun"
[[ -d $BUN_INSTALL/bin ]] && path=($BUN_INSTALL/bin $path)
[[ -s $BUN_INSTALL/_bun ]] && source $BUN_INSTALL/_bun

[[ -f $HOME/.local/bin/env ]] && source $HOME/.local/bin/env  # uv
[[ -f $HOME/.cargo/env ]] && source $HOME/.cargo/env          # rust

if [[ -x $HOME/.dotnetup/dotnetup ]]; then
  eval "$($HOME/.dotnetup/dotnetup env script --shell zsh --dotnet --dotnetup)"
fi

[[ -f /opt/google-cloud-sdk/path.zsh.inc ]] && source /opt/google-cloud-sdk/path.zsh.inc
[[ -f /opt/google-cloud-sdk/completion.zsh.inc ]] && source /opt/google-cloud-sdk/completion.zsh.inc

# ---------------------------------------------------------------- completions
autoload -U +X bashcompinit && bashcompinit
(( $+commands[terraform] )) && complete -o nospace -C "$commands[terraform]" terraform

# dotnet CLI: https://learn.microsoft.com/dotnet/core/tools/enable-tab-autocomplete#zsh
_dotnet_zsh_complete() {
  local completions=("$(dotnet complete "$words")")
  # If the completion list is empty, just continue with filename selection
  if [ -z "$completions" ]; then
    _arguments '*::arguments: _normal'
    return
  fi
  # This is not a variable assignment, don't remove spaces!
  _values = "${(ps:\n:)completions}"
}
compdef _dotnet_zsh_complete dotnet

# ---------------------------------------------------------------- aliases and settings
(( $+commands[safe-rm] )) && alias rm='safe-rm'
(( $+commands[bat] )) && alias cat=bat
alias pssh=parallel-ssh
alias xcopy='xclip -selection clipboard'
alias xpaste='xclip -o -selection clipboard'
alias c=claude

if [[ $- == *i* ]] && (( $+commands[zoxide] )); then
  eval "$(zoxide init zsh)"
  alias cd=z
fi

# Shell history search (Ctrl-R, Up). Keep it after oh-my-zsh, which binds the same keys.
[[ $- == *i* ]] && (( $+commands[atuin] )) && eval "$(atuin init zsh)"

# Bitwarden desktop SSH agent
[[ -S $HOME/.bitwarden-ssh-agent.sock ]] && export SSH_AUTH_SOCK="$HOME/.bitwarden-ssh-agent.sock"

# ---------------------------------------------------------------- local (not in git)
# Secrets and machine-only settings. Template: ~/dotfiles/.zshrc.local.example
[[ ! -f ~/.zshrc.local ]] || source ~/.zshrc.local

export HF_ENDPOINT=https://hf-mirror.com
