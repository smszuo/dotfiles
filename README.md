# dotfiles

My Ubuntu setup: zsh (oh-my-zsh + Powerlevel10k), tmux, Neovim (LazyVim), Ghostty, Yazi, Git and Claude Code.

## New computer

```bash
git clone <this-repo-url> ~/dotfiles
~/dotfiles/install.sh
```

Then put your secrets in `~/.zshrc.local` and open a new terminal.

`install.sh` is safe to run again. It:

1. installs packages with apt (zsh, tmux, bat, fzf, ripgrep, fd, zoxide, safe-rm, xclip), plus Neovim, oh-my-zsh, Powerlevel10k and the zsh plugins
2. moves every config it replaces to `~/.dotfiles-backup/<date>/` (nothing is deleted)
3. links every tracked file into `$HOME`, for example `~/.zshrc` → `~/dotfiles/.zshrc`
4. asks for your Git name and email if they are not set
5. makes zsh your login shell

Only relink, with no sudo and no downloads: `./install.sh --link-only`

## Secrets stay out of this repo

| What | Where | In git? |
|---|---|---|
| API keys, passwords, machine-only shell settings | `~/.zshrc.local` (template: `.zshrc.local.example`) | no |
| Git name, email, credential helpers, `safe.directory` | `~/.gitconfig` | no |
| Shared Git settings | `.config/git/config` | yes |

A pre-commit hook runs [gitleaks](https://github.com/gitleaks/gitleaks) on staged changes and stops the commit if it finds a secret.

## Daily use

The files in `~` are links into this repo, so when you edit `~/.zshrc`, the change shows up in `git status` here.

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
- Language runtimes (nvm, pyenv, rust, bun, uv, dotnet): `.zshrc` loads each one only if it is installed
