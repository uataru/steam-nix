{
  python3,
  procps,
  curl,
  writeShellApplication,
}: let
  python = python3.withPackages (ps: [ps.vdf]);
in
  writeShellApplication {
    name = "apply-steam-preferences";
    runtimeInputs = [procps curl];
    text = ''
      if pgrep -A -u "$UID" -x 'steam|steamwebhelper' >/dev/null; then
        exit 0
      else
        [[ $? == 1 ]] || exit 1
      fi
      exec ${python}/bin/python3 ${./.}/apply.py "$@"
    '';
  }
