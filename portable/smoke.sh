#!/bin/bash
# Run against a built installer on the target OS.
set -euo pipefail
script=${1:?pass the path to portable.sh}
[[ $script == /* ]] || script=$PWD/$script
export TERM=xterm-256color
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_CACHE_HOME XDG_STATE_HOME DO_NOT_EXEC_FISH ZDOTDIR
HOME=$(mktemp -d /tmp/cli.XXXXXX)
export HOME
trap 'rm -rf "$HOME"' EXIT
mkdir -p "$HOME/.config/wezterm" "$HOME/.config/aerospace"
echo old > "$HOME/.config/wezterm/wezterm.lua"
ln -s missing "$HOME/.config/aerospace/aerospace.toml"
echo '# keep me' > "$HOME/.bashrc"
cd "$HOME"
for invalid in -d --dir --dir=; do
    if bash "$script" "$invalid" >/dev/null 2>&1; then
        echo "Accepted missing directory for $invalid" >&2
        exit 1
    fi
done
if [[ $(uname -s) == Linux ]]; then
    bash "$script" --linux
else
    bash "$script"
fi
first=$(readlink .cli/current)
[[ ${first%/*/*} -ef .cli && -x $first/bin/fish ]]

# Reinstall in a new directory, exercising both argument orders across the matrix.
if [[ $(uname -s) == Linux ]]; then
    bash "$script" --linux --dir "$HOME/tools"
    grep -qx old "$HOME/.config/wezterm/wezterm.lua"
    [[ $(readlink "$HOME/.config/aerospace/aerospace.toml") == missing ]]
else
    bash "$script" -d tools --full
    for name in wezterm/wezterm.lua wezterm/colors/Dracula.toml aerospace/aerospace.toml; do
        [[ -L $HOME/.config/$name && -s $HOME/.config/$name ]]
    done
    fonts=$(cd .cli/current/config/fonts && pwd -P)
    [[ -s $fonts/FiraCodeNerdFontMono-Regular.ttf && -s $fonts/FiraCodeNerdFontMono-Bold.ttf ]]
    grep -Fq "$fonts" "$HOME/.config/wezterm/wezterm.lua"
    if command -v wezterm >/dev/null; then
        # Ignore system fonts so an existing installation cannot mask missing files.
        wezterm --config-file "$HOME/.config/wezterm/wezterm.lua" \
            --config 'font_locator="ConfigDirsOnly"' ls-fonts > resolved-fonts
        grep -Fq "$fonts/FiraCodeNerdFontMono-Regular.ttf" resolved-fonts
    fi
    grep -q 'open -na WezTerm' "$HOME/.config/aerospace/aerospace.toml"
    grep -Fq "alt-f2 = \"exec-and-forget open -na 'Google Chrome'\"" "$HOME/.config/aerospace/aerospace.toml"
fi
root=$(readlink .cli/current)
[[ ${root%/*/*} -ef tools && -x $first/bin/fish ]]
[[ .config/nvim/init.lua -ef $root/config/init.lua ]]
[[ .editorconfig -ef $root/config/editorconfig ]]
[[ -z $(find tools -type f ! -perm -111 -print -quit) ]]
[[ -z $(find tools -type l -lname '/nix/store/*' -print -quit) ]]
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
[[ $(command -v tig) == "$HOME/.cli/current/bin/tig" ]]
[[ .config/tig/config -ef $root/config/tigrc ]]
tig --version
tmux -V
pyright --version
ruff --version
if [[ $(uname -s) == Linux ]]; then
    # Only the public bin directory goes on PATH. Neovim keeps its private host.
    [[ -z $(find "$root/bin" -name 'python*' -print -quit) ]]
else
    python3 -c 'import pynvim, pylint'
fi

# Put failing candidates first on PATH. The provider must use its pinned host.
mkdir decoys
for candidate in python python3 python3.{9..14} pynvim-python; do
    printf '#!%s\ntouch "%s/python-probed"\nexit 1\n' "$(command -v bash)" "$HOME" > "decoys/$candidate"
    chmod +x "decoys/$candidate"
done
PATH="$HOME/decoys:$PATH" nvim --headless \
    '+python3 import sys, pynvim, pylint; print(sys.executable); open("host-paths", "w").write("\n".join([sys.executable, pynvim.__file__, pylint.__file__, ""]))' \
    '+call writefile([g:python3_host_prog], "host-paths", "a")' +qa
[[ ! -e python-probed ]]
[[ $(grep -Fc "${root%/root}/" host-paths) == 4 ]]
nvim --headless '+lua if vim.v.errmsg ~= "" or vim.g.colors_name ~= "dracula" or vim.fn.exists(":Telescope") ~= 2 then vim.cmd("cquit") end' +qa
echo 'int main() { return 0; }' > hello.cpp
clangd --check="$HOME/hello.cpp" --log=error
