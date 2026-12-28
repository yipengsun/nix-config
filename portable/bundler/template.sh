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

usage() {
    echo "Usage: $0 [--macos | --full | --linux] [-d DIR | --dir DIR]"
    echo "       $0 --verify"
    echo "  DIR is the install directory (default: ~/.cli)."
}

mode=
base=
while [[ $# -gt 0 ]]; do
    case "$1" in
        --linux|--macos|--full)
            [[ -z $mode ]] || { usage >&2; exit 2; }
            mode=$1
            ;;
        -d|--dir|--dir=*)
            [[ -z $base ]] || { usage >&2; exit 2; }
            if [[ $1 == --dir=* ]]; then
                base=${1#*=}
            else
                shift
                base=${1:-}
            fi
            if [[ -z $base || $base == -* ]]; then
                echo "Expected a directory after -d or --dir" >&2
                exit 2
            fi
            ;;
        -v|--verify) verify; exit 0 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
    shift
done
mode=${mode:---macos}
base=${base:-$HOME/.cli}
system='@system@'
case "$system:$(uname -s):$(uname -m)" in
    aarch64-darwin:Darwin:arm64|x86_64-linux:Linux:x86_64) ;;
    *) echo "This bundle requires $system" >&2; exit 1 ;;
esac
verify
mkdir -p "$base"
base=$(CDPATH='' cd -P -- "$base" && pwd)
# Leave at least four hash bytes after replacing /nix/store/ and adding /XXXXXX/.
if [[ ${#base} -gt 31 || $base == *[!a-zA-Z0-9_./@+-]* ]]; then
    echo "Install path must be at most 31 bytes using letters, digits, /, ., _, @, + or -: $base" >&2
    exit 1
fi
# Even a very short destination needs a prefix longer than /nix/store/.
template=XXXXXX
if [[ ${#base} -le 3 ]]; then
    template=cli.XXXXXX
fi
dest=$(mktemp -d "${base%/}/$template")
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
