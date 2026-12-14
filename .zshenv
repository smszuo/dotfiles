# ~/.zshenv (tracked in ~/dotfiles). Read by every zsh, scripts too. Keep it small.
[[ -d /usr/share/dotnet ]] && export DOTNET_ROOT=/usr/share/dotnet
# .NET from install.sh (dotnet-install.sh into ~/.dotnet). Skipped when dotnetup manages .NET (.zshrc).
[[ ! -x $HOME/.dotnetup/dotnetup && -x $HOME/.dotnet/dotnet ]] && export DOTNET_ROOT=$HOME/.dotnet && path=($HOME/.dotnet $path)
[[ -d $HOME/.dotnet/tools ]] && path+=($HOME/.dotnet/tools)
[[ ! -f $HOME/.cargo/env ]] || source $HOME/.cargo/env
