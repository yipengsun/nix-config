# Equal-length closure relocation, based on the approach in
# roasw/relocatable-dev-env (Ninlives/relocatable.nix).
{ pkgs, env }:
let
  paths = pkgs.closureInfo { rootPaths = [ env ]; };
  archive = pkgs.runCommand "portable.tar.gz" { } ''
    set -o pipefail
    ln -s ${env} root
    sed 's|^${builtins.storeDir}/||' ${paths}/store-paths > paths
    tar --owner=0 --group=0 --mode=a+rx,u+w --hard-dereference \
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
