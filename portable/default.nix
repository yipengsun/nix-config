{ pkgs, inputs }:
let
  inherit (pkgs) lib;
  darwin = pkgs.stdenv.hostPlatform.isDarwin;
  fish = (import ../profiles/home/fish { inherit pkgs; }).programs.fish;
  editor = import ../profiles/home/neovim {
    inherit pkgs;
    portable = true;
  };
  gitProfile = import ../profiles/home/git { inherit pkgs; };
  home =
    (inputs.home-manager.lib.homeManagerConfiguration {
      inherit pkgs;
      modules = [
        ../profiles/home/hm-state-version
        ../profiles/home/bat
        ../profiles/home/fzf
        ../profiles/home/tmux
        ../profiles/home/term/wezterm.nix
        {
          home.file.".editorconfig" = editor.home.file.".editorconfig";
          home.username = "portable";
          home.homeDirectory = "/home/portable";
          home.sessionVariables =
            editor.home.sessionVariables
            // lib.optionalAttrs darwin {
              TERMINFO_DIRS = "${pkgs.ncurses}/share/terminfo:/usr/share/terminfo";
            };
          xdg.configFile."tig/config" = gitProfile.xdg.configFile."tig/config";
          programs.git = {
            enable = true;
            package = pkgs.gitMinimal;
            settings = removeAttrs gitProfile.programs.git.settings [ "user" ];
          };
          programs.neovim = editor.programs.neovim // {
            plugins = builtins.filter (
              p:
              !builtins.elem (p.plugin or p) [
                pkgs.vimPlugins.copilot-lua
                pkgs.vimPlugins.blink-cmp-copilot
              ]
            ) editor.programs.neovim.plugins;
          };
          programs.fish = fish // {
            package = pkgs.fish.override { usePython = false; };
            generateCompletions = false;
            shellAbbrs = removeAttrs fish.shellAbbrs [
              "ns"
              "nepl"
              "nsysgen"
              "nstrayroots"
            ];
            shellInit = lib.concatMapStringsSep "\n" (
              p: "source ${xdg "fish/conf.d/plugin-${p.name}.fish"}"
            ) fish.plugins;
          };
        }
      ];
    }).config;
  xdg = name: home.xdg.configFile.${name}.source;
  aerospace =
    (import ../profiles/darwin/aerospace {
      config.system.primaryUser = "portable";
      config.home-manager.users.portable.home.homeDirectory = "/home/portable";
    }).services.aerospace.settings;
  aeroConfig = (pkgs.formats.toml { }).generate "aerospace.toml" (
    lib.recursiveUpdate aerospace {
      mode.main.binding = {
        alt-f1 = "exec-and-forget open -na WezTerm";
        alt-f2 = "exec-and-forget open -na 'Google Chrome'";
      };
    }
  );
  # Use the system SDK on macOS. The Nix compiler wrapper pulls in Apple's SDK.
  clang =
    if darwin then
      pkgs.runCommand "portable-clang" { } ''
        mkdir -p $out/bin
        for tool in clangd clang-format; do
          cp ${pkgs.clang-tools}/bin/$tool-unwrapped $out/bin/$tool
        done
        ln -s ${pkgs.llvmPackages.libclang.lib}/lib $out/lib
      ''
    else
      pkgs.clang-tools;
  portableEnv = pkgs.buildEnv {
    name = "portable-env";
    paths =
      with pkgs;
      [
        home.programs.fish.package
        home.programs.neovim.finalPackage
      ]
      ++ lib.optional darwin home.programs.neovim.finalPackage.python3Env
      ++ [
        home.programs.fzf.package
        home.programs.bat.package
        home.programs.tmux.package
        home.programs.git.package
        (tig.override { git = home.programs.git.package; })
        clang
        pyright
        rust-analyzer
        ruff
        universal-ctags
        fd
        ripgrep
        tree
        bottom
        jq
        less
      ];
    pathsToLink = [ "/bin" ];
    postBuild = ''
      mkdir -p $out/config/colors
      ln -s ${xdg "fish/config.fish"} $out/config/portable.fish
      ln -s ${xdg "git/config"} $out/config/gitconfig
      ln -s ${xdg "tig/config"} $out/config/tigrc
      ln -s ${xdg "bat/config"} $out/config/bat.conf
      ln -s ${home.home.file.".editorconfig".source} $out/config/editorconfig
      ln -s ${xdg "nvim/init.lua"} $out/config/init.lua
      ln -s ${home.xdg.dataFile."nvim/site/pack/hm".source} $out/config/hm
      ln -s ${xdg "tmux/tmux.conf"} $out/config/tmux.conf
      ${lib.optionalString (!darwin) ''
        ln -s ${xdg "wezterm/wezterm.lua"} $out/config/wezterm.lua
      ''}
      ${lib.optionalString darwin ''
          mkdir -p $out/config/fonts
          tar -xJf ${pkgs.nerd-fonts.fira-code.src} -C $out/config/fonts \
            --wildcards 'FiraCodeNerdFontMono-*.ttf' LICENSE
          # The installer relocates this absolute path along with the rest of the closure.
          substitute ${xdg "wezterm/wezterm.lua"} $out/config/wezterm.lua \
            --replace-fail 'return config' "config.font_dirs = { '$out/config/fonts' }
        return config"
      ''}
      ln -s ${xdg "wezterm/colors/Dracula.toml"} $out/config/colors/Dracula.toml
      ln -s ${aeroConfig} $out/config/aerospace.toml
    '';
  };
in
{
  inherit portableEnv;
  portableBundle = import ./bundler {
    inherit pkgs;
    env = portableEnv;
  };
}
