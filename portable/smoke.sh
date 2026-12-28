#!/bin/bash
# Run against a built installer on the target OS.
set -euo pipefail
script=${1:?pass the path to portable.sh}
init=$(cd "$(dirname "$0")" && pwd)/init.sh
export TERM=xterm-256color
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME DO_NOT_EXEC_FISH ZDOTDIR
HOME=$(mktemp -d /tmp/cli.XXXXXX)
export HOME
trap 'rm -rf "$HOME"' EXIT
mkdir -p "$HOME/.config/wezterm" "$HOME/.config/aerospace"
echo old > "$HOME/.config/wezterm/wezterm.lua"
ln -s missing "$HOME/.config/aerospace/aerospace.toml"
echo '# keep me' > "$HOME/.bashrc"
if [[ $(uname -s) == Linux ]]; then
    bash "$script" --linux
    grep -qx old "$HOME/.config/wezterm/wezterm.lua"
    [[ $(readlink "$HOME/.config/aerospace/aerospace.toml") == missing ]]
else
    bash "$script"
    for name in wezterm/wezterm.lua wezterm/colors/Dracula.toml aerospace/aerospace.toml; do
        [[ -L $HOME/.config/$name && -s $HOME/.config/$name ]]
    done
    grep -q 'open -na WezTerm' "$HOME/.config/aerospace/aerospace.toml"
fi
cd "$HOME"
root=$(readlink .cli/current)
[[ -z $(find .cli -type f ! -perm -111 -print -quit) ]]
[[ -z $(find .cli -type l -lname '/nix/store/*' -print -quit) ]]
bash "$init" "$root" --linux
grep -qx '# keep me' .bashrc
for rc in .bashrc .zshrc; do
    [[ $(grep -c '^# portable CLI' "$rc") == 1 ]]
done
# shellcheck disable=SC1091
source .bashrc
[[ $(command -v fish) == "$HOME/.cli/current/bin/fish" ]]
DO_NOT_EXEC_FISH='' bash --noprofile -ic 'echo kept' </dev/null | grep -qx kept
echo 'fish --version' | bash --noprofile -ic 'exit 1' | grep '^fish, version'
if command -v zsh >/dev/null; then
    DO_NOT_EXEC_FISH='' zsh -ic 'echo kept' </dev/null | grep -qx kept
    echo 'fish --version' | zsh -ic 'exit 1' | grep '^fish, version'
fi
# shellcheck disable=SC2016
fish -ic 'abbr -q g; and functions -q z; and test "$EDITOR" = vi'
[[ $(git config alias.st) == 'status -sb' ]]
tmux -V
pyright --version
ruff --version
nvim --headless '+lua if vim.v.errmsg ~= "" or vim.g.colors_name ~= "dracula" or vim.fn.exists(":Telescope") ~= 2 then vim.cmd("cquit") end' +qa
echo 'int main() { return 0; }' > hello.cpp
clangd --check="$HOME/hello.cpp" --log=error
