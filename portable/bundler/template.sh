#!/bin/bash
set -euo pipefail
export LC_ALL=C

payload() { dd if="$0" bs=16384 skip=1 2>/dev/null; }
verify() {
    if command -v sha256sum >/dev/null; then
        sum=$(payload | sha256sum)
    else
        sum=$(payload | shasum -a 256)
    fi
    [[ ${sum%% *} == '@sha256@' ]] || { echo "Damaged bundle" >&2; exit 1; }
}

mode=${1:---macos}
case "$mode" in
    --linux|--macos|--full) ;;
    -v|--verify) verify; exit 0 ;;
    -h|--help) echo "Usage: $0 [--macos | --full | --linux | --verify]"; exit 0 ;;
    *) echo "Unknown option: $mode" >&2; exit 2 ;;
esac
[[ $# -le 1 ]] || exit 2
system='@system@'
case "$system:$(uname -s):$(uname -m)" in
    aarch64-darwin:Darwin:arm64|x86_64-linux:Linux:x86_64) ;;
    *) echo "This bundle requires $system" >&2; exit 1 ;;
esac
[[ $HOME == /* && $HOME != *[[:space:]:]* && ${#HOME} -le 26 ]] || {
    echo "HOME must be absolute, at most 26 bytes, without spaces or colons" >&2
    exit 1
}
verify
mkdir -p "$HOME/.cli"
dest=$(mktemp -d "$HOME/.cli/XXXXXX")
trap 'rm -rf "$dest"' EXIT
echo "Extracting into $dest"
payload | tar -xpzf - -C "$dest"
# Keep codesign's per-library status messages out of the terminal.
if ! perl - "$dest" 2>"$dest/.relocation.log" <<'PERL'
# RELOCATE
PERL
then
    cat "$dest/.relocation.log" >&2
    exit 1
fi
rm "$dest/.relocation.log"
root=$dest/root
"$root/bin/fish" --version
trap - EXIT
set -- "$root" "$mode"
# INIT
echo "Installed in $dest. Open a new terminal to start Fish."
exit 0
