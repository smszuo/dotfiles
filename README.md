# dotfiles

My Ubuntu setup: zsh (oh-my-zsh + Powerlevel10k), Herdr, Neovim, Ghostty, Yazi, Git, Claude Code and pi agent.

## New computer

```bash
git clone <this-repo-url> ~/dotfiles
~/dotfiles/install.sh
```

Then put your secrets in `~/.zshrc.local` and open a new terminal.

`install.sh` is safe to run again. It asks all its questions first, then runs on its own:

1. shows a checklist of tools (all selected): Space selects or unselects, Enter starts
2. asks for your Git name and email if they are not set, then your sudo password once
3. installs the core tools, always: zsh, oh-my-zsh, Powerlevel10k with MesloLGS NF fonts, zsh plugins, bat, fzf, ripgrep, fd, zoxide, safe-rm, xclip
4. installs the tools you picked:
   - **terminal:** Ghostty (with JetBrains Mono), Herdr, Neovim, lazygit (with delta for diffs), Atuin
   - **dev:** VS Code, Docker, AWS CLI, gh, glab, git-lfs, mitmproxy, DBeaver, Insomnia, Go (+ gopls, staticcheck), pnpm, nvm, .NET SDK + your dotnet global tools
   - **net:** nmap, httping, traceroute, net-tools, tshark, sshfs, websocat, ngrok, devtunnel, mihomo
   - **ai:** Claude Code, CodeGraph, rtk, pi agent, agent-browser (with its Chrome), CC Switch
   - **input:** fcitx5 + Rime with rime-ice 2026.06.30, plus your patch
   - **apps:** Google Chrome, Bitwarden (desktop app), `bws`, Flameshot, Copiq, ClockAlarmApp, FSearch, LANDrop, chsrc, ncdu, ffmpeg
5. moves every config it replaces to `~/.dotfiles-backup/<date>/` (nothing is deleted), then links every tracked file into `$HOME`, for example `~/.zshrc` → `~/dotfiles/.zshrc`
6. makes zsh your login shell

When it finishes, log out and back in once. That makes zsh your shell and lets you run `docker` without sudo.

Other ways to run it (`./install.sh --help` lists the tool names):

```bash
./install.sh --all            # every tool, no checklist
./install.sh docker gh        # only these tools
./install.sh --link-only      # only relink configs: no sudo, no downloads
```

If a tool fails (usually a slow GitHub download), the others still install. At the end, `install.sh` lists the failed tools and the command that retries only them. If GitHub is blocked, start your proxy and `export https_proxy=http://127.0.0.1:7890` first.

## Secrets stay out of this repo

| What | Where | In git? |
|---|---|---|
| API keys, passwords, machine-only shell settings | `~/.zshrc.local` (template: `.zshrc.local.example`) | no |
| Git name, email, credential helpers, `safe.directory` | `~/.gitconfig` | no |
| Shared Git settings | `.config/git/config` | yes |

A pre-commit hook runs [gitleaks](https://github.com/gitleaks/gitleaks) on staged changes and stops the commit if it finds a secret.

## Daily use

The files in `~` are links into this repo, so when you edit `~/.zshrc`, the change shows up in `git status` here.

One exception: fcitx5 replaces `~/.config/fcitx5/profile` when it saves, so that file is copied, not linked. After you change your input methods, copy it back: `cp ~/.config/fcitx5/profile ~/dotfiles/.config/fcitx5/`

```bash
cd ~/dotfiles && git commit -am "Update zsh aliases" && git push   # this computer
cd ~/dotfiles && git pull                                          # other computers
```

## Add a new config

```bash
mkdir -p ~/dotfiles/.config/foo
mv ~/.config/foo/foo.toml ~/dotfiles/.config/foo/
cd ~/dotfiles && git add .config/foo/foo.toml && ./install.sh --link-only
```

## Not included

- `~/.ssh/config`: it has internal hostnames
- VS Code settings: use the built-in Settings Sync
- Claude Code `settings.json`: Claude rewrites it often, and it has work-specific rules
- `~/.aws`: it has your AWS credentials and account settings. Run `aws configure sso` (or `aws configure`) on the new computer
- `~/.local/share/DBeaverData`: it has your saved database connections and passwords
- `~/.mitmproxy`: it has your mitmproxy CA private key. mitmproxy makes a new one on first run
- `~/.config/mihomo`: it has your proxy subscription. Copy it over by hand
- Copiq data: a new computer gets a new, empty database and its own API key. Put `OPENAI_API_KEY=...` in `~/.config/copiq.env` (mode 600)
- `~/.atuin/data`: it has your shell history, agent threads and sync key. Run `atuin setup` once on the new computer to import its history and connect your AI agents
- ngrok and devtunnel logins: run `ngrok config add-authtoken <token>` and `devtunnel user login` on the new computer
- Language runtimes (pyenv, rust, bun, uv): `.zshrc` loads each one only if it is installed. Go, pnpm, nvm and .NET are in `install.sh`
