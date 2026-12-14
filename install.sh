#!/usr/bin/env bash
# Set up this computer from ~/dotfiles (Ubuntu/Debian). Safe to run again.
#
#   ./install.sh              packages + config links + Git identity + zsh as login shell
#   ./install.sh --link-only  only (re)link the configs: no sudo, no downloads
#
# Every file it replaces is first moved to ~/.dotfiles-backup/<date>/. Nothing is deleted.
set -euo pipefail

DOTFILES=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
LINK_ONLY=0
case ${1:-} in
  --link-only) LINK_ONLY=1 ;;
  "") ;;
  *) sed -n '2,7p' "$0"; exit 1 ;;
esac

have() { command -v "$1" >/dev/null 2>&1; }
step() { printf '\n\e[1;32m==>\e[0m \e[1m%s\e[0m\n' "$*"; }
clone() { [[ -d $2 ]] || git clone -q --depth 1 "$1" "$2"; }

install_packages() {
  step "apt packages (asks for your sudo password)"
  sudo apt-get update -qq
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq \
    zsh git curl tmux bat fzf ripgrep fd-find zoxide safe-rm xclip
  mkdir -p "$HOME/.local/bin"
  # Ubuntu names these batcat and fdfind
  if ! have bat && have batcat; then ln -sfn "$(command -v batcat)" "$HOME/.local/bin/bat"; fi
  if ! have fd && have fdfind; then ln -sfn "$(command -v fdfind)" "$HOME/.local/bin/fd"; fi

  # apt's Neovim is too old for LazyVim, so use the latest release
  if ! have nvim; then
    step "Neovim"
    local arch; arch=$(uname -m)
    [[ $arch == aarch64 ]] && arch=arm64
    curl -fsSL "https://github.com/neovim/neovim/releases/latest/download/nvim-linux-$arch.tar.gz" \
      | tar -xz -C "$HOME/.local"
    ln -sfn "$HOME/.local/nvim-linux-$arch/bin/nvim" "$HOME/.local/bin/nvim"
  fi

  step "oh-my-zsh, Powerlevel10k, zsh plugins"
  local omz="$HOME/.oh-my-zsh"
  clone https://github.com/ohmyzsh/ohmyzsh "$omz"
  clone https://github.com/romkatv/powerlevel10k "$omz/custom/themes/powerlevel10k"
  clone https://github.com/zsh-users/zsh-autosuggestions "$omz/custom/plugins/zsh-autosuggestions"
  clone https://github.com/zsh-users/zsh-syntax-highlighting "$omz/custom/plugins/zsh-syntax-highlighting"
}

link_configs() {
  step "Linking configs into $HOME"
  # Git writes `git config --global` to ~/.config/git/config (our tracked file) when ~/.gitconfig
  # is missing. An empty ~/.gitconfig keeps your name, email and tokens out of this repo.
  touch "$HOME/.gitconfig"
  local rel src dst backed_up=0
  # Every tracked file, except the ones that only belong to the repo (list at the `done` line)
  while IFS= read -r rel; do
    src="$DOTFILES/$rel" dst="$HOME/$rel"
    [[ -L $dst && $(readlink "$dst") == "$src" ]] && continue
    if [[ -e $dst || -L $dst ]]; then
      mkdir -p "$BACKUP/$(dirname "$rel")"
      mv "$dst" "$BACKUP/$rel"
      echo "    backed up ~/$rel"
      backed_up=1
    fi
    mkdir -p "$(dirname "$dst")"
    ln -s "$src" "$dst"
    echo "    linked    ~/$rel"
  done < <(git -C "$DOTFILES" ls-files | grep -vE '^(README\.md|install\.sh|\.gitignore|\.githooks/.*|.*\.example)$')
  if ((backed_up)); then echo "    your old files are in $BACKUP"; fi

  git -C "$DOTFILES" config core.hooksPath .githooks  # secret scan before each commit
  if [[ ! -f $HOME/.zshrc.local ]]; then
    install -m 600 "$DOTFILES/.zshrc.local.example" "$HOME/.zshrc.local"
    echo "    created ~/.zshrc.local: put your secrets there"
  fi
}

git_identity() {
  step "Git identity (saved in ~/.gitconfig, not in this repo)"
  local name email
  name=$(git config --global user.name || true)
  email=$(git config --global user.email || true)
  [[ -n $name ]] || read -rp "    Name for Git commits: " name
  [[ -n $email ]] || read -rp "    Email for Git commits: " email
  [[ -z $name ]] || git config --global user.name "$name"
  [[ -z $email ]] || git config --global user.email "$email"
  echo "    ${name:-(no name)} <${email:-no email}>"
}

login_shell() {
  if [[ $(getent passwd "$(id -un)" | cut -d: -f7) != */zsh ]]; then
    step "Making zsh your login shell"
    sudo chsh -s "$(command -v zsh)" "$(id -un)"
  fi
}

((LINK_ONLY)) || install_packages
link_configs
((LINK_ONLY)) || { git_identity; login_shell; }
step "Done. Open a new terminal, or run: exec zsh"
