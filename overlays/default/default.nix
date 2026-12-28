final: prev: {
  #########
  # fixes #
  #########

  tridactyl-native = prev.tridactyl-native.overrideAttrs (_: {
    version = "0.5.0";
    src = final.fetchFromGitHub {
      owner = "tridactyl";
      repo = "native_messenger";
      rev = "a5066041c50781e7aae077fac1dc3c600e33b692";
      hash = "sha256-lOBiWLQp28jIxrmYDYnNfxfFXmSgneKU4ZrHpoHZ9ik=";
    };
  });

  tridactyl-native-python = prev.callPackage ./tridactyl-native-python { };

  # LLDB 23 fails to find codesign on Darwin. Both debugpy and CodeLLDB use this package.
  lldb = if prev.stdenv.hostPlatform.isDarwin then prev.llvmPackages_22.lldb else prev.lldb;

  # cc-rs rejects supported Cairo flags when the Clang wrapper warns about
  # arm64-apple-macosx vs arm64-apple-darwin (NixOS/nixpkgs#395191).
  wezterm = prev.wezterm.overrideAttrs (
    old:
    prev.lib.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
      env = (old.env or { }) // {
        NIX_CC_WRAPPER_SUPPRESS_TARGET_WARNING = "1";
      };
    }
  );

  llm-agents =
    prev.llm-agents
    // prev.lib.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
      opencode = prev.llm-agents.opencode.overrideAttrs (_: {
        # FIXME: The Bun binary SIGTRAPs during versionCheckHook in Darwin's strict Nix sandbox.
        doInstallCheck = false;
      });
    };

  fishPlugins = prev.fishPlugins // {
    async-prompt = prev.fishPlugins.async-prompt.overrideAttrs (old: {
      pname = old.pname;
      version = "8a7f2b1";

      src = prev.fetchFromGitHub {
        owner = "acomagu";
        repo = "fish-async-prompt";
        rev = "8a7f2b19fffd64667db84b4aca6221b33f044fce";
        hash = "sha256-99eGL8o4yCE5zDJD5fRDhf6Va1Q6GMhsD+v5Jn3iJoc=";
      };
    });
  };

  ###########
  # general #
  ###########

  adate = prev.writeShellScriptBin "adate" ''
    for i in Asia/Shanghai US/{Eastern,Pacific} Europe/{London,Paris,Berlin}; do
      printf %-22s "$i:";TZ=$i date +"%m-%d %a %H:%M"
    done
  '';

  git-author-rewrite = prev.writeShellApplication {
    name = "git-author-rewrite";
    runtimeInputs = [
      prev.git
      prev.git-filter-repo
    ];
    text = builtins.readFile ./git-author-rewrite/git-author-rewrite;
  };

  colortest = prev.writeShellScriptBin "colortest" ''
    ${prev.gawk}/bin/awk -v term_cols="''${width:-''$(tput cols || echo 80)}" 'BEGIN{
        s="/\\";
        for (colnum = 0; colnum<term_cols; colnum++) {
            r = 255-(colnum*255/term_cols);
            g = (colnum*510/term_cols);
            b = (colnum*255/term_cols);
            if (g>255) g = 510-g;
            printf "\033[48;2;%d;%d;%dm", r,g,b;
            printf "\033[38;2;%d;%d;%dm", 255-r,255-g,255-b;
            printf "%s\033[0m", substr(s,colnum%2+1,1);
        }
        printf "\n";
    }'
  '';

  clangd = prev.runCommand "clangd-wrapper" { } ''
    mkdir -p $out/bin
    ln -s ${prev.llvmPackages.clang-tools}/bin/clangd $out/bin/clangd
  '';

  ##################
  # awesome wm aux #
  ##################

  awesomesearch = prev.callPackage ./awesomesearch { };
  awesome-volume-control = prev.callPackage ./awesome-volume-control { };
  receipt-archive = prev.callPackage ./receipt-archive { };

  lua5_3 = prev.lua5_3.override (old: {
    packageOverrides = prev.lib.composeExtensions (old.packageOverrides or (_: _: { })) (
      _: luaprev: {
        lain = prev.callPackage (
          { ... }:
          prev.stdenv.mkDerivation {
            pname = "lain";
            version = "unstable-20240925";

            src = prev.fetchFromGitHub {
              owner = "lcpz";
              repo = "lain";
              rev = "88f5a8a";
              sha256 = "sha256-MH/aiYfcO3lrcuNbnIu4QHqPq25LwzTprOhEJUJBJ7I=";
            };

            # lain requires lua 5.3+
            buildInputs = [ prev.lua5_3 ];

            installPhase = ''
              mkdir -p $out/lib/lua/${luaprev.lua.luaversion}/
              cp -r . $out/lib/lua/${luaprev.lua.luaversion}/lain/
              printf "package.path = '$out/lib/lua/${luaprev.lua.luaversion}/?/init.lua;' ..  package.path\nreturn require((...) .. '.init')\n" > $out/lib/lua/${luaprev.lua.luaversion}/lain.lua
            '';
          }
        ) { };
      }
    );
  });
  lua53Packages = final.lua5_3.pkgs;
}
