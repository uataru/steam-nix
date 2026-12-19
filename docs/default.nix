{
  pkgs,
  modules,
  steamEnable,
}: let
  inherit (pkgs) lib;
  inherit (lib) escapeXML concatMapStringsSep;
  pretty = lib.generators.toPretty {};
  assignment = path: value:
    if builtins.isAttrs value && builtins.length (builtins.attrNames value) == 1
    then let
      key = builtins.head (builtins.attrNames value);
    in
      assignment "${path}.${lib.strings.escapeNixIdentifier key}" value.${key}
    else "${path} = ${pretty value};";
  collect = scope: module: let
    evaluated = lib.evalModules {
      specialArgs = {inherit pkgs;};
      modules = [module {_module.check = false;}];
    };
    public =
      lib.optional (scope == "NixOS") (steamEnable
        // {
          description = "Enable the standard Steam client on NixOS. Import the steam-nix NixOS module to apply Home Manager preferences before launch. The host must allow the unfree Steam package.";
        })
      ++ lib.collect lib.isOption (removeAttrs evaluated.options ["_module"]);
    describe = option: let
      path = lib.showOption option.loc;
    in
      assert lib.assertMsg (option ? example && option.type.check option.example) "Missing or invalid example for ${path}"; {
        inherit scope path;
        name = lib.last option.loc;
        prefix = lib.showOption (lib.init option.loc);
        inherit (option) description;
        type = option.type.description;
        default = option.defaultText.text or (pretty option.default);
        snippet = assignment path option.example;
      };
  in
    map describe (builtins.filter (o: (o.visible or true) == true && !(o.internal or false)) public);
  options = collect "NixOS" modules.nixos ++ collect "Home Manager" modules.home;
  group = scope: prefix: {
    inherit scope prefix;
    items = builtins.filter (o: o.scope == scope && o.prefix == prefix) options;
  };
  groups = lib.unique (map (o: group o.scope o.prefix) options);
  nav = g: ''
    <div class="group">
      <p>${escapeXML g.prefix}</p>
      ${concatMapStringsSep "\n" (o: ''<a href="#${escapeXML o.path}">${escapeXML o.name}</a>'') g.items}
    </div>
  '';
  navigation = scope: ''
    <div class="module">
      <h2>${escapeXML scope}</h2>
      ${concatMapStringsSep "\n" nav (builtins.filter (g: g.scope == scope) groups)}
    </div>
  '';
  article = o: ''
    <article id="${escapeXML o.path}">
      <div class="scope">${o.scope}</div>
      <h2><a href="#${escapeXML o.path}"><span>${escapeXML o.prefix}.</span>${escapeXML o.name}</a></h2>
      <p>${escapeXML o.description}</p>
      <dl>
        <dt>Type</dt><dd>${escapeXML o.type}</dd>
        <dt>Default</dt><dd><code>${escapeXML o.default}</code></dd>
      </dl>
      <div class="example">
        <pre><code>${escapeXML o.snippet}</code></pre>
        <button type="button" aria-label="Copy example for ${escapeXML o.path}">Copy</button>
      </div>
    </article>
  '';
  page =
    builtins.replaceStrings
    ["@count@" "<!-- navigation -->" "<!-- articles -->" "<!-- styles -->" "<!-- script -->"]
    [
      (toString (builtins.length options))
      (concatMapStringsSep "\n" navigation ["NixOS" "Home Manager"])
      (concatMapStringsSep "\n" article options)
      "<style>${builtins.readFile ./style.css}</style>"
      "<script>${builtins.readFile ./search.js}</script>"
    ]
    (builtins.readFile ./index.html);
in
  pkgs.runCommand "steam-nix-docs" {
    inherit page;
    passAsFile = ["page"];
  } ''
    mkdir -p "$out"
    cp "$pagePath" "$out/index.html"
    cp ${./404.html} "$out/404.html"
    cp ${./sitemap.xml} "$out/sitemap.xml"
  ''
