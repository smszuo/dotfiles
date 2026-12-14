# ~/.zshenv (tracked in ~/dotfiles). Read by every zsh, scripts too. Keep it small.
[[ -d /usr/share/dotnet ]] && export DOTNET_ROOT=/usr/share/dotnet
[[ -d $HOME/.dotnet/tools ]] && path+=($HOME/.dotnet/tools)
[[ ! -f $HOME/.cargo/env ]] || source $HOME/.cargo/env
