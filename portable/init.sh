#!/bin/bash
# Included in the installer after extraction. Also usable as init.sh ROOT [--linux].
set -eu
root=${1:?missing bundle root}
mode=${2:---macos}
config=${XDG_CONFIG_HOME:-$HOME/.config}
data=${XDG_DATA_HOME:-$HOME/.local/share}
mkdir -p "$HOME/.tmp/vim" "$HOME/.cli"
backup=$(mktemp -d "$HOME/.cli/backup.XXXXXX")

save_existing() {
    if [[ -e $1 || -L $1 ]]; then
        mv "$1" "$backup/${1##*/}"
    fi
}

link_config() {
    mkdir -p "$(dirname "$2")"
    save_existing "$2"
    ln -s "$root/config/$1" "$2"
}

# A separate include keeps user identity and work-specific Git settings local.
mkdir -p "$config/git"
if [[ ! -e $config/git/config && ! -L $config/git/config ]]; then
    "$root/bin/git" config --file "$config/git/config" include.path "$HOME/.cli/current/config/gitconfig"
fi
if [[ ! -e $HOME/.editorconfig && ! -L $HOME/.editorconfig ]]; then
    ln -s "$HOME/.cli/current/config/editorconfig" "$HOME/.editorconfig"
fi
link_config tigrc "$config/tig/config"
link_config bat.conf "$config/bat/config"
link_config portable.fish "$config/fish/conf.d/portable.fish"
link_config init.lua "$config/nvim/init.lua"
link_config hm "$data/nvim/site/pack/hm"
link_config tmux.conf "$config/tmux/tmux.conf"

if [[ $mode != --linux ]]; then
    # Legacy config files take precedence or conflict with the XDG locations.
    save_existing "$HOME/.aerospace.toml"
    save_existing "$HOME/.wezterm.lua"
    link_config aerospace.toml "$config/aerospace/aerospace.toml"
    link_config wezterm.lua "$config/wezterm/wezterm.lua"
    link_config colors/Dracula.toml "$config/wezterm/colors/Dracula.toml"
fi

ln -sfn "$root" "$HOME/.cli/current"
for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    if ! grep -Fqx '# portable CLI (Fish)' "$rc" 2>/dev/null; then
        cat >> "$rc" <<'RC'

# portable CLI (Fish)
if [ -x "$HOME/.cli/current/bin/fish" ]; then
    export PATH="$HOME/.cli/current/bin:$PATH"
    case $- in
        *i*) if [ -z "${DO_NOT_EXEC_FISH+x}" ]; then
            exec "$HOME/.cli/current/bin/fish"
        fi ;;
    esac
fi
RC
    fi
done
rmdir "$backup" 2>/dev/null || echo "Previous configs saved in $backup"
