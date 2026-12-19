{lib}: let
  keyPath = path: lib.concatStringsSep "." (["programs" "steam" "localConfig"] ++ path);
  scalar = path: value:
    if builtins.isBool value
    then
      (
        if value
        then "1"
        else "0"
      )
    else if builtins.isString value || builtins.isInt value
    then toString value
    else throw "Expected a string, integer, boolean or section at ${keyPath path}.";

  # Steam matches keys without regard to case. Preserve the declared spelling.
  section = path: sets: let
    entries = lib.concatMap (lib.mapAttrsToList lib.nameValuePair) sets;
    groups = lib.groupBy (entry: lib.toLower entry.name) entries;
    combine = group: let
      inherit (builtins.head group) name;
      values = map (entry: entry.value) group;
      next = path ++ [name];
      value =
        if lib.all builtins.isAttrs values
        then section next values
        else if builtins.length values > 1
        then throw "Multiple definitions of ${keyPath next}. Use either localConfig or the matching preference."
        else scalar next (builtins.head values);
    in
      lib.nameValuePair name value;
  in
    builtins.listToAttrs (map combine (builtins.attrValues groups));
in
  preferences: raw:
    if lib.any (name: lib.toLower name == "userlocalconfigstore") (builtins.attrNames raw)
    then throw "programs.steam.localConfig already targets UserLocalConfigStore. Omit the root key."
    else section [] [raw preferences]
