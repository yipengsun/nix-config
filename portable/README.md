# Portable CLI

Build on a machine with Nix. Only the generated script needs to travel.
The target needs Bash, Perl with File::Find and autodie, tar, gzip, standard
Unix utilities and either sha256sum or shasum. macOS also uses the system
codesign tool. Installation runs as the current user, offline.

## Build and test

```sh
nix build .#portableBundle
bash result/bin/portable.sh --verify
bash portable/smoke.sh result/bin/portable.sh
```

The smoke test installs into a temporary home on the target platform.
For debugging, `nix build .#portableEnv` produces the unrelocated tools and
generated config. The bundle is a separate package so ordinary flake checks
can skip compressing the closure.

For CI, use a matching builder for each package and copy the resulting script
to a distinct artifact name.

```sh
nix build .#packages.aarch64-darwin.portableBundle
cp result/bin/portable.sh portable-aarch64-darwin.sh

nix build .#packages.x86_64-linux.portableBundle
cp result/bin/portable.sh portable-x86_64-linux.sh
```

## macOS prerequisites

Target Apple Silicon and macOS 14 or later for the current build. The
installer runs `/usr/bin/codesign -f -s -` on each modified arm64 executable
or library after path replacement. You do not need a signing identity.
These local ad-hoc signatures provide no Developer ID or notarization.
Check whether your organization's [Mac security settings](https://support.apple.com/en-us/102445)
permit this software before installing.

For C and C++ development, install Apple's
[Command Line Tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools/)
with `xcode-select --install` if you lack an SDK. Full Xcode is optional.
Install WezTerm and AeroSpace separately using Homebrew. The Alt-F2
shortcut also requires Google Chrome.

Start or restart AeroSpace after installation. If F1 and F2 control
brightness, hold Fn (Globe) with Option-F1 for WezTerm or Option-F2 for
Google Chrome. To skip Fn, enable [standard function keys](https://support.apple.com/en-us/102439)
in System Settings → Keyboard → Keyboard Shortcuts → Function Keys.

If Option-F1 still does nothing, check the active binding with
`aerospace config --get mode.main.binding.alt-f1`. It should run
`open -na WezTerm`. Run that command in Terminal to test app discovery
independently of the shortcut.

## Install

```sh
# Apple Silicon, equivalent to --full or --macos
bash portable-aarch64-darwin.sh

# x86-64 Linux, leave both desktop applications alone
bash portable-x86_64-linux.sh --linux

# Optional custom installation directories
bash portable-aarch64-darwin.sh -d "$HOME/dev"
bash portable-x86_64-linux.sh --linux --dir /opt/dev
```

The flag selects which configs to install. Each archive contains native
binaries for one platform. A SHA-256 check verifies the payload before
extraction. Use a trusted copy of the installer.

The installer appends one block to each of `~/.bashrc` and `~/.zshrc`.
Open a new interactive shell to start Fish. To stay in the original shell,
run `DO_NOT_EXEC_FISH= bash` or `DO_NOT_EXEC_FISH= zsh`. The bundled tools
stay on PATH. A Bash login shell needs its login profile to source ~/.bashrc.

The default installation directory is `~/.cli`. Use `-d DIR`, `--dir DIR`
or `--dir=DIR` before or after the platform flag. The installer creates
the directory if needed. Relative paths start at your working directory.
Choose a writable location and run as your normal user.

Each installation creates a fresh subdirectory such as `~/dev/aB3xY9`.
The link `~/.cli/current` always points to the active environment, even
when you change directories. This keeps existing shell and Git settings
working. Reinstalling preserves older versions. Do not move the active directory.
Existing files at managed config paths are moved to `~/.cli/backup.*`
before linking replacements. The installer respects XDG_CONFIG_HOME and
XDG_DATA_HOME. Existing Git config and ~/.editorconfig are preserved.
If an XDG Git config already exists, the bundled settings are available at
`~/.cli/current/config/gitconfig` for manual inclusion.

## Profiles

- Fish uses the Home Manager abbreviations, key bindings, Pure, z, fzf.fish
  and async-prompt. Nix abbreviations and generated manual completions are
  omitted. The bundle includes Git, Tig, less, fd, ripgrep, tree, fzf, bat, bottom,
  jq, tmux and the corresponding profile settings where configured.
- Neovim uses the shared init.vim, plugins, Tree-sitter grammars and LSP
  settings with clangd, Pyright and rust-analyzer. Formatting uses Ruff and
  clang-format. Only macOS adds `python3` to PATH. On Linux, the installer
  leaves the shell's Python selection unchanged. Both bundles pin Neovim's
  `g:python3_host_prog` to its own Python environment with `pynvim` and
  Pylint. The provider works without a system Python or virtual environment.
  Copilot, nixd, personal Git identity,
  credentials and VS Code are excluded. Project toolchains and SDKs are
  external.
- On macOS the installer links the WezTerm Lua config and Dracula colors, plus AeroSpace
  settings under ~/.config. Conflicting legacy dotfiles are backed up.
  Alt-F1 and Alt-F2 open WezTerm and Google Chrome by app name. WezTerm loads
  FiraCode Nerd Font Mono directly from the bundle. No separate font
  installation is needed, and system defaults are unchanged.

## Relocation

The in-tree bundler adapts the equal-length replacement approach from
[relocatable-dev-env](https://github.com/roasw/relocatable-dev-env) and
[relocatable.nix](https://github.com/Ninlives/relocatable.nix).
It archives the runtime closure with relative member names. After extraction
it shortens the leading package hashes, rewrites absolute symlinks and patches
embedded store references without changing their byte lengths. On macOS it
ad-hoc signs changed arm64 Mach-O files. This works with BSD tar and GNU tar.

The resolved absolute installation directory must fit in 31 bytes, including
the `/.cli` suffix when using the default. Use ASCII letters, digits and
`/ . _ @ + -` without spaces. Symlinks count toward the limit according to
their resolved paths. If your home path is too long, choose a shorter
directory with `-d`. This leaves space for a random subdirectory and at
least four characters of each package hash.

## Releases

The Portable CLI workflow builds and tests both platforms on pushes and
pull requests. After both platforms pass on the intended commit, push an
annotated tag in `MAJOR.MINOR.PATCH` format without a leading `v`.
The tag run tests fresh builds and publishes the two tested installers
and `SHA256SUMS` together as a GitHub release. If a release or draft already
exists for the tag, the workflow leaves it untouched. A maintainer who
stages a draft must finish uploading and publishing it manually.
