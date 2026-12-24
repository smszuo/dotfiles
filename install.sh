#!/usr/bin/env bash
# Set up this computer from ~/dotfiles (Ubuntu/Debian). Safe to run again.
#
#   ./install.sh                  pick the tools to install (all are selected), then link configs
#   ./install.sh --all            install every tool, no picker
#   ./install.sh nvim docker ...  install only the named tools (see the list: ./install.sh --help)
#   ./install.sh --link-only      only (re)link configs: no sudo, no downloads
#
# Core tools (zsh, oh-my-zsh, git, bat, fzf, fonts...) are always installed: the configs need them.
# Every file it replaces is first moved to ~/.dotfiles-backup/<date>/. Nothing is deleted.
set -euo pipefail
export PATH="$HOME/.local/bin:$PATH"  # tools installed below must be found right away

DOTFILES=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
BACKUP="$HOME/.dotfiles-backup/$(date +%Y%m%d-%H%M%S)"
# These apps save by replacing the whole file, which turns a link back into a plain file.
# So they are copied once (only when missing) instead of linked.
COPY_ONCE=" .config/fcitx5/profile "

# Optional tools by category: name|category|description. Each name has an install_<name> function below.
TOOLS=(
  "ghostty|terminal|Ghostty terminal + JetBrains Mono font"
  "herdr|terminal|Herdr, terminal workspace for AI agents"
  "nvim|terminal|Neovim, latest release"
  "lazygit|terminal|lazygit, Git in the terminal + delta diffs"
  "atuin|terminal|Atuin, searchable shell history (Ctrl-R)"
  "vscode|dev|VS Code"
  "docker|dev|Docker Engine"
  "aws|dev|AWS CLI v2"
  "gh|dev|GitHub CLI"
  "glab|dev|GitLab CLI"
  "git-lfs|dev|Git LFS, large files in Git"
  "mitmproxy|dev|mitmproxy"
  "dbeaver|dev|DBeaver database tool"
  "insomnia|dev|Insomnia API client"
  "go|dev|Go + gopls, staticcheck"
  "pnpm|dev|pnpm"
  "nvm|dev|nvm, Node.js version manager"
  "dotnet|dev|.NET SDK (LTS) + your dotnet global tools"
  "netutils|net|nmap httping traceroute net-tools tshark sshfs"
  "websocat|net|websocat, WebSocket client"
  "ngrok|net|ngrok tunnels"
  "devtunnel|net|Microsoft Dev Tunnels CLI"
  "mihomo|net|mihomo proxy core (config not included)"
  "claude|ai|Claude Code"
  "codegraph|ai|CodeGraph, code index for AI agents"
  "rtk|ai|rtk, shortens command output for AI agents"
  "pi|ai|pi coding agent"
  "agent-browser|ai|agent-browser + Chrome for Testing"
  "cc-switch|ai|CC Switch, provider switcher for Claude Code"
  "rime|input|fcitx5 + Rime input method (rime-ice)"
  "chrome|apps|Google Chrome"
  "bitwarden|apps|Bitwarden desktop (also the SSH agent)"
  "bws|apps|Bitwarden Secrets Manager CLI"
  "flameshot|apps|Flameshot screenshots"
  "copiq|apps|Copiq, your clipboard history app (server + daemon)"
  "clockalarm|apps|ClockAlarmApp, your alarm clock (starts at login)"
  "fsearch|apps|FSearch, fast file search"
  "landrop|apps|LANDrop, send files over the LAN"
  "chsrc|apps|chsrc, switch package mirrors"
  "ncdu|apps|ncdu, disk usage viewer"
  "ffmpeg|apps|ffmpeg"
)
ALL_NAMES=$(printf '%s ' "${TOOLS[@]%%|*}")

# ================================================================ helpers
have() { command -v "$1" >/dev/null 2>&1; }
step() { printf '\n\e[1;32m==>\e[0m \e[1m%s\e[0m\n' "$*"; }
die() { printf '\e[31mx\e[0m %s\n' "$*" >&2; exit 1; }
# True (and says so) when the command already exists, so its install is skipped
installed() { if have "$1" || [[ -x $HOME/.local/bin/$1 ]]; then echo "    already installed"; return 0; fi; return 1; }
apt_install() { sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$@"; }
clone() { [[ -d $2 ]] || git clone -q --depth 1 "$1" "$2"; }
# GitHub downloads can be slow or drop, so retry. Never pipe a large download: a retry can't undo bytes already sent.
fetch() { curl -fsSL --retry 5 --retry-delay 3 --retry-all-errors --connect-timeout 20 "$@"; }
# Download an executable to $2. A failed download leaves nothing behind.
fetch_exe() { mkdir -p "$(dirname "$2")" && fetch -o "$2.part" "$1" && chmod +x "$2.part" && mv "$2.part" "$2"; }
# Download a .tar.gz to a temp file, then extract it into $2
fetch_tgz() {
  local tgz; tgz=$(mktemp)
  fetch -o "$tgz" "$1" && tar -xzf "$tgz" -C "$2"
  local rc=$?; rm -f "$tgz"; return $rc
}
# Download a .deb and install it with apt
install_deb() {
  local deb; deb=$(mktemp --suffix=.deb)
  fetch -o "$deb" "$1" && apt_install "$deb"
  local rc=$?; rm -f "$deb"; return $rc
}
# Latest release tag of a GitHub repo, from the /releases/latest redirect (no API rate limit)
gh_tag() {
  local url
  url=$(curl -fsS --retry 5 --retry-all-errors --connect-timeout 20 -o /dev/null -w '%{redirect_url}' \
    "https://github.com/$1/releases/latest")
  [[ $url == */tag/* ]] && echo "${url##*/tag/}"
}
# Add a Launchpad PPA (so apt keeps the app updated), then install a package from it
ppa_install() {
  apt_install software-properties-common  # provides add-apt-repository
  sudo add-apt-repository -y "ppa:$1"
  apt_install "$2"
}

list_tools() {
  local t name group desc
  for t in "${TOOLS[@]}"; do
    IFS='|' read -r name group desc <<<"$t"
    printf '  %-14s %-9s %s\n' "$name" "$group" "$desc"
  done
}
usage() { sed -n '2,10p' "$0"; printf '\nTools:\n'; list_tools; }

# Ask which optional tools to install. Prints the chosen names.
pick_tools() {
  if have whiptail; then
    local t name group desc args=()
    for t in "${TOOLS[@]}"; do
      IFS='|' read -r name group desc <<<"$t"
      args+=("$name" "$(printf '%-9s %s' "$group" "$desc")" ON)
    done
    local h w  # fit the terminal; stdout is a pipe here, so ask /dev/tty
    read -r h w < <(stty size </dev/tty 2>/dev/null || echo 24 80)
    ((h > 45)) && h=45
    ((w > 100)) && w=100
    whiptail --title "dotfiles: what to install" --separate-output --checklist \
      "Space: select or unselect.  Enter: install.  Core tools are always installed." \
      "$h" "$w" "$((h - 8))" "${args[@]}" 3>&1 1>&2 2>&3 || die "cancelled"
  else
    { echo "Tools (core tools are always installed):"; list_tools; } >&2
    local reply
    read -rp "Press Enter to install all of them, or type the names you want: " reply
    echo "${reply:-$ALL_NAMES}"
  fi
}

check_names() {
  local n
  for n in $1; do [[ " $ALL_NAMES " == *" $n "* ]] || die "unknown tool: $n (choose from: $ALL_NAMES)"; done
}

# Install the chosen tools, in the order of TOOLS. A failed tool doesn't stop the others;
# FAILED lists them at the end.
FAILED=""
run_tools() {
  local t name group desc i=0 n rc
  n=$(wc -w <<<"$CHOSEN")
  for t in "${TOOLS[@]}"; do
    IFS='|' read -r name group desc <<<"$t"
    [[ " $CHOSEN " == *" $name "* ]] || continue
    i=$((i + 1))
    step "[$i/$n] $desc"
    # A plain subshell call, not `if (...)`: bash ignores set -e inside a condition
    set +e
    (set -e; "install_${name//-/_}")
    rc=$?
    set -e
    if ((rc)); then FAILED+="$name "; printf '    \e[31mfailed (exit %s), going on with the rest\e[0m\n' "$rc"; fi
  done
}

# ================================================================ core (always installed)
install_core() {
  step "Core packages (apt)"
  sudo apt-get update -qq
  apt_install zsh git curl unzip bat fzf ripgrep fd-find zoxide safe-rm xclip fontconfig
  # AppImages (Ghostty, Flameshot) need FUSE 2; Ubuntu 24.04 renamed the package to libfuse2t64
  apt_install libfuse2 2>/dev/null || apt_install libfuse2t64
  mkdir -p "$HOME/.local/bin"
  # Ubuntu names these batcat and fdfind
  if ! have bat && have batcat; then ln -sfn "$(command -v batcat)" "$HOME/.local/bin/bat"; fi
  if ! have fd && have fdfind; then ln -sfn "$(command -v fdfind)" "$HOME/.local/bin/fd"; fi

  step "oh-my-zsh, Powerlevel10k, zsh plugins"
  local omz="$HOME/.oh-my-zsh"
  clone https://github.com/ohmyzsh/ohmyzsh "$omz"
  clone https://github.com/romkatv/powerlevel10k "$omz/custom/themes/powerlevel10k"
  clone https://github.com/zsh-users/zsh-autosuggestions "$omz/custom/plugins/zsh-autosuggestions"
  clone https://github.com/zsh-users/zsh-syntax-highlighting "$omz/custom/plugins/zsh-syntax-highlighting"

  step "MesloLGS NF fonts (recommended by Powerlevel10k)"
  local fonts="$HOME/.local/share/fonts" style font
  mkdir -p "$fonts"
  for style in Regular Bold Italic "Bold Italic"; do
    font="$fonts/MesloLGS NF $style.ttf"
    [[ -f $font ]] && continue
    fetch -o "$font.part" "https://github.com/romkatv/powerlevel10k-media/raw/master/MesloLGS%20NF%20${style// /%20}.ttf"
    mv "$font.part" "$font"
  done
  fc-cache -f "$fonts" >/dev/null
}

# ================================================================ terminal
install_ghostty() {
  apt_install fonts-jetbrains-mono  # the font .config/ghostty/config uses
  installed ghostty && return 0
  local ver=1.3.1  # shortcut: pinned, x86_64 only (no apt package on 22.04); bump to upgrade
  local app="$HOME/.local/opt/Ghostty-$ver-x86_64.AppImage"
  fetch_exe "https://github.com/pkgforge-dev/ghostty-appimage/releases/download/v$ver/Ghostty-$ver-x86_64.AppImage" "$app"
  ln -sfn "$app" "$HOME/.local/bin/ghostty"
  mkdir -p "$HOME/.local/share/applications"  # app menu entry
  printf '[Desktop Entry]\nName=Ghostty\nExec=%s\nIcon=utilities-terminal\nTerminal=false\nType=Application\nStartupWMClass=Ghostty\n' \
    "$HOME/.local/bin/ghostty" > "$HOME/.local/share/applications/ghostty.desktop"
}

install_herdr() {
  installed herdr && return 0
  fetch https://herdr.dev/install.sh | sh  # official installer: https://herdr.dev/agent-guide.md
}

install_nvim() {
  installed nvim && return 0
  # apt has Neovim 0.6 on Ubuntu 22.04, so use the latest release
  local arch; arch=$(uname -m)
  [[ $arch == aarch64 ]] && arch=arm64
  fetch_tgz "https://github.com/neovim/neovim/releases/latest/download/nvim-linux-$arch.tar.gz" "$HOME/.local"
  ln -sfn "$HOME/.local/nvim-linux-$arch/bin/nvim" "$HOME/.local/bin/nvim"
}

install_lazygit() {
  if ! have delta; then  # .config/lazygit/config.yml shows diffs with it
    local ver; ver=$(gh_tag dandavison/delta)  # .deb from GitHub: Ubuntu 22.04 has no apt package
    install_deb "https://github.com/dandavison/delta/releases/download/$ver/git-delta_${ver}_amd64.deb"
  fi
  installed lazygit && return 0
  local tag tmp; tag=$(gh_tag jesseduffield/lazygit); tmp=$(mktemp -d)
  fetch_tgz "https://github.com/jesseduffield/lazygit/releases/download/$tag/lazygit_${tag#v}_linux_x86_64.tar.gz" "$tmp"
  install -m 755 "$tmp/lazygit" "$HOME/.local/bin/lazygit"
  rm -rf "$tmp"
}

install_atuin() {
  # it lives in ~/.atuin/bin, where `installed` doesn't look
  if [[ -x $HOME/.atuin/bin/atuin ]]; then echo "    already installed"; return 0; fi
  # Not the official installer: its download never retries, so a dropped connection fails the install
  local name tmp; name=atuin-$(uname -m)-unknown-linux-musl; tmp=$(mktemp -d)
  fetch_tgz "https://github.com/atuinsh/atuin/releases/latest/download/$name.tar.gz" "$tmp"
  install -D -m 755 "$tmp/$name/atuin" "$HOME/.atuin/bin/atuin"
  rm -rf "$tmp"
}

# ================================================================ dev
install_vscode() {
  installed code && return 0
  # official .deb; it also adds Microsoft's apt repo, so apt keeps VS Code updated
  install_deb "https://code.visualstudio.com/sha/download?build=stable&os=linux-deb-x64"
}

install_docker() {
  installed docker && return 0
  # official script, adds Docker's apt repo: https://docs.docker.com/engine/install/ubuntu/
  fetch https://get.docker.com | sudo sh
  sudo usermod -aG docker "$(id -un)"  # docker without sudo, after you log out and back in
}

install_aws() {
  installed aws && return 0
  # official installer: https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html
  local tmp; tmp=$(mktemp -d)
  fetch -o "$tmp/awscliv2.zip" "https://awscli.amazonaws.com/awscli-exe-linux-$(uname -m).zip"
  unzip -q "$tmp/awscliv2.zip" -d "$tmp"
  "$tmp/aws/install" -i "$HOME/.local/share/aws-cli" -b "$HOME/.local/bin"
  rm -rf "$tmp"
}

install_gh() {
  installed gh && return 0
  # official apt repo: https://github.com/cli/cli/blob/trunk/docs/install_linux.md
  local key=/etc/apt/keyrings/githubcli-archive-keyring.gpg
  sudo mkdir -p -m 755 /etc/apt/keyrings
  fetch https://cli.github.com/packages/githubcli-archive-keyring.gpg | sudo tee "$key" >/dev/null
  sudo chmod go+r "$key"
  echo "deb [arch=$(dpkg --print-architecture) signed-by=$key] https://cli.github.com/packages stable main" \
    | sudo tee /etc/apt/sources.list.d/github-cli.list >/dev/null
  sudo apt-get update -qq
  apt_install gh
}

install_glab() {
  installed glab && return 0
  # latest .deb from the official releases: https://gitlab.com/gitlab-org/cli/-/releases
  local ver
  ver=$(fetch https://gitlab.com/api/v4/projects/gitlab-org%2Fcli/releases/permalink/latest \
    | grep -o '"tag_name":"v[^"]*"' | cut -d'"' -f4)
  ver=${ver#v}
  install_deb "https://gitlab.com/gitlab-org/cli/-/releases/v$ver/downloads/glab_${ver}_linux_amd64.deb"
}

install_git_lfs() {
  apt_install git-lfs
  git lfs install  # adds the lfs filter to ~/.gitconfig (not to this repo)
}

install_mitmproxy() {
  installed mitmdump && return 0
  local ver=12.2.0  # shortcut: pinned, x86_64 only (apt has only 6.x); bump to upgrade
  local dir="$HOME/.local/opt/mitmproxy-$ver" b
  mkdir -p "$dir"
  fetch_tgz "https://downloads.mitmproxy.org/$ver/mitmproxy-$ver-linux-x86_64.tar.gz" "$dir"
  for b in mitmproxy mitmdump mitmweb; do ln -sfn "$dir/$b" "$HOME/.local/bin/$b"; done
}

install_dbeaver() {
  installed dbeaver && return 0
  ppa_install serge-rider/dbeaver-ce dbeaver-ce  # official PPA: https://dbeaver.io/download/
}

install_insomnia() {
  installed insomnia && return 0
  local tag; tag=$(gh_tag Kong/insomnia)  # tags look like core@13.5.0
  install_deb "https://github.com/Kong/insomnia/releases/download/core%40${tag#core@}/Insomnia.Core-${tag#core@}.deb"
}

install_go() {
  local go=$HOME/.local/go/bin/go  # .zshrc puts ~/.local/go/bin and ~/go/bin on PATH
  if have go; then go=$(command -v go); elif [[ ! -x $go ]]; then
    local ver; ver=$(fetch 'https://go.dev/VERSION?m=text'); ver=${ver%%$'\n'*}  # first line, like go1.27.5
    fetch_tgz "https://go.dev/dl/$ver.linux-amd64.tar.gz" "$HOME/.local"
  fi
  local tool
  for tool in golang.org/x/tools/gopls honnef.co/go/tools/cmd/staticcheck; do
    [[ -x $HOME/go/bin/${tool##*/} ]] || "$go" install "$tool@latest"
  done
}

install_pnpm() {
  installed pnpm && return 0
  # standalone build, no Node.js needed. .zshrc puts $PNPM_HOME (~/.local/share/pnpm) on PATH.
  # Since v12 the release asset is a .tar.gz that holds one `pnpm` binary.
  mkdir -p "$HOME/.local/share/pnpm"
  fetch_tgz https://github.com/pnpm/pnpm/releases/latest/download/pnpm-linux-x64.tar.gz "$HOME/.local/share/pnpm"
}

install_nvm() {
  # nvm is a shell function, not a command, so `installed` can't see it
  if [[ -s $HOME/.nvm/nvm.sh ]]; then echo "    already installed"; return 0; fi
  # official installer: https://github.com/nvm-sh/nvm. PROFILE=/dev/null: .zshrc already loads nvm.
  local tag; tag=$(gh_tag nvm-sh/nvm)
  fetch "https://raw.githubusercontent.com/nvm-sh/nvm/$tag/install.sh" | NVM_DIR="$HOME/.nvm" PROFILE=/dev/null bash
}

# Your global tools (package ids from `dotnet tool list -g`). Always the latest version.
DOTNET_TOOLS="csharp-ls csharp.codeanalysis.metrics dotnet-aspnet-codegenerator dotnet-counters dotnet-dump
  dotnet-ef dotnet-gcdump dotnet-ildasm2 dotnet-reportgenerator-globaltool dotnet-sonarscanner dotnet-sos
  dotnet-stack dotnet-suggest dotnet-trace microsoft.playwright.cli
  nugetpackageuploader roslynator.dotnet.cli"
install_dotnet() {
  export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1
  local dotnet=dotnet
  if ! have dotnet; then
    # official script, user-level install into ~/.dotnet (.zshenv puts it on PATH)
    local script; script=$(mktemp)
    fetch -o "$script" https://dot.net/v1/dotnet-install.sh
    bash "$script" --channel LTS --install-dir "$HOME/.dotnet"
    rm -f "$script"
    export DOTNET_ROOT=$HOME/.dotnet
    dotnet=$DOTNET_ROOT/dotnet
  fi
  # A tool built for an older .NET still runs on this one. The flag needs SDK 9 or later.
  local roll=--allow-roll-forward list id failed=""
  [[ $("$dotnet" --version) == [0-8].* ]] && roll=""
  list=$("$dotnet" tool list -g)
  for id in $DOTNET_TOOLS; do
    grep -qi "^$id " <<<"$list" && continue
    "$dotnet" tool install -g $roll "$id" || failed+="$id "
  done
  [[ -z $failed ]] || { echo "    these dotnet tools failed: $failed"; return 1; }
}

# ================================================================ network
install_netutils() { apt_install nmap httping traceroute net-tools tshark sshfs; }

install_websocat() {
  installed websocat && return 0
  fetch_exe https://github.com/vi/websocat/releases/latest/download/websocat.x86_64-unknown-linux-musl \
    "$HOME/.local/bin/websocat"
}

install_ngrok() {
  installed ngrok && return 0
  # official download. Then, once: ngrok config add-authtoken <your-token>
  fetch_tgz https://bin.equinox.io/c/bNyj1mQVY4c/ngrok-v3-stable-linux-amd64.tgz "$HOME/.local/bin"
}

install_devtunnel() {
  installed devtunnel && return 0
  # official direct download: https://learn.microsoft.com/azure/developer/dev-tunnels/get-started
  fetch_exe https://aka.ms/TunnelsCliDownload/linux-x64 "$HOME/.local/bin/devtunnel"
}

install_mihomo() {
  installed mihomo && return 0
  # Only the binary: ~/.config/mihomo/config.yaml has your subscription, so it is not in this repo.
  # shortcut: the plain amd64 build needs an x86-64-v3 CPU (about 2015+); older CPUs need the "compatible" build
  local tag gz bin=$HOME/.local/bin/mihomo
  tag=$(gh_tag MetaCubeX/mihomo); gz=$(mktemp)
  fetch -o "$gz" "https://github.com/MetaCubeX/mihomo/releases/download/$tag/mihomo-linux-amd64-$tag.gz" &&
    gunzip -c "$gz" >"$bin.part" && chmod +x "$bin.part" && mv "$bin.part" "$bin"
  local rc=$?; rm -f "$gz"; return $rc
}

# ================================================================ AI agents
# These three official installers put the binary in ~/.local/bin, without sudo.
install_claude() {
  installed claude && return 0
  fetch https://claude.ai/install.sh | bash  # https://code.claude.com/docs/en/setup
}

install_codegraph() {
  installed codegraph && return 0
  # bundles its own Node.js into ~/.codegraph, so Node.js is not needed
  fetch https://raw.githubusercontent.com/colbymchenry/codegraph/main/install.sh | sh
}

install_rtk() {
  installed rtk && return 0
  fetch https://raw.githubusercontent.com/rtk-ai/rtk/refs/heads/master/install.sh | sh
}

install_pi() {
  installed pi && return 0
  fetch https://pi.dev/install.sh | sh  # official installer; installs Node.js too if needed
}

install_agent_browser() {
  installed agent-browser && return 0
  # the native binary its npm package downloads, so Node.js is not needed
  fetch_exe https://github.com/vercel-labs/agent-browser/releases/latest/download/agent-browser-linux-x64 \
    "$HOME/.local/bin/agent-browser"
  "$HOME/.local/bin/agent-browser" install --with-deps  # Chrome for Testing + the libraries it needs
}

install_cc_switch() {
  installed cc-switch && return 0
  local tag; tag=$(gh_tag farion1231/cc-switch)
  install_deb "https://github.com/farion1231/cc-switch/releases/download/$tag/CC-Switch-$tag-Linux-x86_64.deb"
}

# ================================================================ input method
install_rime() {
  apt_install fcitx5 fcitx5-rime im-config
  im-config -n fcitx5
  # rime-ice schema. Your patch and dictionary (.local/share/fcitx5/rime in this repo) are linked on top.
  # shortcut: pinned tag, because rime_ice.custom.yaml lists that version's components.
  local tag=2026.06.30 rime="$HOME/.local/share/fcitx5/rime" tmp
  if [[ -f $rime/rime_ice.schema.yaml ]]; then echo "    rime-ice already installed"; return 0; fi
  tmp=$(mktemp -d)
  git clone -q --depth 1 --branch "$tag" https://github.com/iDvel/rime-ice "$tmp"
  rm -rf "$tmp/.git"
  mkdir -p "$rime"
  cp -rn "$tmp"/. "$rime"/
  rm -rf "$tmp"
}

# ================================================================ apps
install_chrome() {
  installed google-chrome && return 0
  # official .deb; it also adds Google's apt repo, so apt keeps Chrome updated
  install_deb https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb
}

install_bitwarden() {
  installed bitwarden && return 0
  install_deb "https://vault.bitwarden.com/download/?app=desktop&platform=linux&variant=deb"
}

install_bws() {
  installed bws && return 0
  fetch https://bws.bitwarden.com/install | sh  # official installer; puts bws in /usr/local/bin
}

install_flameshot() {
  if compgen -G "$HOME/.local/opt/flameshot/Flameshot-*.AppImage" >/dev/null; then echo "    already installed"; return 0; fi
  local ver=13.3.0  # shortcut: pinned, x86_64 only (apt has only 11.x); bump to upgrade
  fetch_exe "https://github.com/flameshot-org/flameshot/releases/download/v$ver/Flameshot-$ver.x86_64.AppImage" \
    "$HOME/.local/opt/flameshot/Flameshot-$ver.x86_64.AppImage"
}

install_chsrc() {
  installed chsrc && return 0
  fetch https://chsrc.run/posix | bash  # official installer; puts chsrc in ~/.local/bin
}

install_copiq() {
  installed copiq && return 0  # the last step below, so a half-done install runs again
  # Your app: https://github.com/smszuo/Copiq. Its systemd units run it from ~/.local/share/copiq.
  local dir=$HOME/.local/share/copiq cfg=$HOME/.config/copiq/config.json
  have uv || fetch https://astral.sh/uv/install.sh | UV_NO_MODIFY_PATH=1 sh  # official uv installer
  [[ -d $dir ]] || git clone -q https://github.com/smszuo/Copiq "$dir"  # full clone: you work on it
  (cd "$dir" && uv sync -q)
  if [[ ! -f $cfg ]]; then
    # New database + API key. The key is shown nowhere: it goes straight into config.json.
    local key; key=$(uv run -q --project "$dir" python "$dir/scripts/create_api_key.py" --name "$(hostname)")
    mkdir -p "$(dirname "$cfg")"
    (umask 077; printf '{"server": "http://127.0.0.1:5080", "apiKey": "%s"}\n' "$key" >"$cfg")
  fi
  mkdir -p "$HOME/.config/systemd/user"
  cp "$dir"/deploy/*.service "$HOME/.config/systemd/user/"
  systemctl --user daemon-reload
  systemctl --user enable copiq-server copiq-daemon  # they start at your next login
  uv tool install -q --editable "$dir"  # copiq, copiq-server, copiq-daemon commands
}

install_clockalarm() {
  installed ClockAlarmApp && return 0
  # Your app: https://github.com/smszuo/ClockAlarmApp
  local app=$HOME/.local/opt/ClockAlarmApp-linux-x64.AppImage
  fetch_exe https://github.com/smszuo/ClockAlarmApp/releases/latest/download/ClockAlarmApp-linux-x64.AppImage "$app"
  ln -sfn "$app" "$HOME/.local/bin/ClockAlarmApp"
  mkdir -p "$HOME/.config/autostart"  # start at login, as on this computer
  printf '[Desktop Entry]\nType=Application\nName=ClockAlarmApp\nExec=%s\nX-GNOME-Autostart-enabled=true\n' \
    "$HOME/.local/bin/ClockAlarmApp" >"$HOME/.config/autostart/ClockAlarmApp.desktop"
}

install_fsearch() {
  installed fsearch && return 0
  ppa_install christian-boxdoerfer/fsearch-stable fsearch  # official PPA
}

install_landrop() {
  installed landrop && return 0
  local base=https://releases.landrop.app/landrop-v2-electron ver
  ver=$(fetch "$base/latest-linux.yml" | sed -n 's/^version: *//p')  # the version the site offers
  install_deb "$base/LANDrop-$ver-linux-amd64.deb"
}

install_ncdu() { apt_install ncdu; }
install_ffmpeg() { apt_install ffmpeg; }

# ================================================================ configs, Git, shell
link_configs() {
  step "Linking configs into $HOME"
  local rel src dst backed_up=0
  # Every tracked file, except the ones that only belong to the repo (list at the `done` line)
  while IFS= read -r rel; do
    src="$DOTFILES/$rel" dst="$HOME/$rel"
    if [[ $COPY_ONCE == *" $rel "* ]]; then
      [[ -e $dst ]] || { mkdir -p "$(dirname "$dst")"; cp "$src" "$dst"; echo "    copied    ~/$rel"; }
      continue
    fi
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

# ================================================================ main
MODE=pick CHOSEN=""
case ${1:-} in
  --link-only) MODE=link ;;
  --all) MODE=all CHOSEN=$ALL_NAMES ;;
  -h|--help) usage; exit 0 ;;
  -*) usage; exit 1 ;;
  "") ;;
  *) MODE=names CHOSEN="$*" ;;
esac

# Git writes `git config --global` to ~/.config/git/config (our tracked file) when ~/.gitconfig
# is missing. An empty ~/.gitconfig keeps your name, email and tokens out of this repo.
touch "$HOME/.gitconfig"

if [[ $MODE != link ]]; then
  # Every question comes first, so the long part runs without you
  [[ $MODE == pick ]] && CHOSEN=$(pick_tools | tr '\n' ' ')
  check_names "$CHOSEN"
  [[ $MODE == names ]] || git_identity  # installing single tools doesn't need it
  step "sudo password (asked once, kept fresh until the end)"
  sudo -v
  while sleep 50; do sudo -n true; kill -0 $$ 2>/dev/null || exit; done 2>/dev/null &

  install_core
  run_tools
fi
link_configs
[[ $MODE == link ]] || login_shell
if [[ -n $FAILED ]]; then
  printf '\n\e[1;31mThese tools failed:\e[0m %s\n' "$FAILED"
  echo "Fix the network (or export https_proxy=...), then run: $0 $FAILED"
  exit 1
fi
step "Done. Open a new terminal, or run: exec zsh"
