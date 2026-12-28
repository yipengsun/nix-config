# Equal-length closure relocation, based on the approach in
# roasw/relocatable-dev-env (Ninlives/relocatable.nix).
{ pkgs, env }:
let
  darwin = pkgs.stdenv.hostPlatform.isDarwin;
  paths =
    if darwin then
      pkgs.runCommand "portable-runtime-paths"
        {
          __structuredAttrs = true;
          exportReferencesGraph.closure = [ env ];
        }
        ''
          ${pkgs.python3.interpreter} ${./darwin-paths.py} "$NIX_ATTRS_JSON_FILE" ${env} ${pkgs.python3} > "''${outputs[out]}"
        ''
    else
      "${pkgs.closureInfo { rootPaths = [ env ]; }}/store-paths";
  archive = pkgs.runCommand "portable.tar.gz" { } ''
    set -o pipefail
    ln -s ${env} root
    sed 's|^${builtins.storeDir}/||' ${paths} > paths
    tar --owner=0 --group=0 --mode=a+rx,u+w --hard-dereference \
      ${pkgs.lib.optionalString darwin "--exclude='*/config-*-darwin/libpython*.a'"} \
      -cf - root -C ${builtins.storeDir} -T paths | gzip -1n > "$out"
  '';
in
pkgs.runCommand "portable-bundle" { } ''
  mkdir -p "$out/bin"
  script=$out/bin/portable.sh
  substitute ${./template.sh} "$script" \
    --replace-fail '@system@' '${pkgs.stdenv.hostPlatform.system}' \
    --replace-fail '@sha256@' "$(sha256sum ${archive} | cut -d' ' -f1)"
  sed -i -e '/^# RELOCATE$/r ${./relocate.pl}' -e '/^# INIT$/r ${../init.sh}' "$script"
  # Pad the header to one block so BSD and GNU dd can skip it efficiently.
  test "$(wc -c < "$script")" -lt 16384
  truncate -s 16384 "$script"
  cat ${archive} >> "$script"
  chmod +x "$script"
''
