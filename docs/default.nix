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
  classReference = ''
    <section id="class-map" aria-labelledby="class-title">
      <h3 id="class-title">Steam UI class map</h3>
      <p>Search by name or paste a class from Steam’s inspector. Use the
        selector on the left in <code>quickCss</code>, keeping its capitalization.
        For example, <code>.SteamButton:hover</code> keeps the hover condition.
        Attribute selectors like <code>[class~="SteamButton"]</code> stay literal.</p>
      <p>One name can match several classes. Millennium groups them with
        <code>:is()</code>. Add a parent selector to narrow the match.</p>
      <label class="search">
        <input id="class-query" type="search" aria-label="Search Steam UI classes"
          placeholder="Try SteamButton, PlayButton or a generated class…" autocomplete="off" />
      </label>
      <output for="class-query" id="class-count" aria-live="polite"></output>
      <dl id="class-results"></dl>
      <button id="class-more" type="button" hidden>Show more classes</button>
      <noscript>Enable JavaScript to search the class map.</noscript>
      <p>This reference uses <a href="https://github.com/SteamClientHomebrew/Millennium/tree/v${pkgs.millennium.version}/src/class_maps">Millennium ${pkgs.millennium.version}, map build @build@ ↗</a>.
        Your host’s nixpkgs may ship a different map. If a rule stops working
        after a Steam update, check Millennium’s log for <code>theme class remapper</code>
        and update the host package when a compatible map is available.</p>
    </section>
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
      ${lib.optionalString (o.path == "programs.millennium.quickCss") classReference}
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
      ''
        <script id="class-data" type="application/json">@classes@</script>
        <script>${builtins.readFile ./search.js}</script>
      ''
    ]
    (builtins.readFile ./index.html);
in
  pkgs.runCommand "steam-nix-docs" {
    inherit page;
    passAsFile = ["page"];
    nativeBuildInputs = [pkgs.python3];
  } ''
    mkdir -p "$out"
    python3 - "$pagePath" "$out/index.html" <<'PY'
    from pathlib import Path
    import json
    import sys

    source = Path("${pkgs.millennium.src}")
    # Match Millennium's generate_virtfs.cmake when several builds are present.
    maps = (source / "src/class_maps").glob("*.json")
    latest = max((p for p in maps if p.stem.isdigit()), key=lambda p: int(p.stem))
    table = json.loads(latest.read_text())
    names = table["names"]
    # theme_class_remapper.cc leaves these names and hash-shaped tokens alone.
    def expands(name):
        if name in {"gpfocus", "gpfocuswithin", "Focusable", "Panel"}:
            return False
        if 21 <= len(name) <= 23:
            if any(c.isdigit() or c in "_-" for c in name):
                return False
            if "CustomCSS" not in name and sum(c.isupper() for c in name) * 10 >= len(name) * 3:
                return False
        return True

    selectors = {k: v for k, v in names.items() if expands(k)}
    data = json.dumps(selectors, separators=(",", ":")).replace("<", r"\u003c")
    page = Path(sys.argv[1]).read_text().replace("@build@", str(int(table["build"])))
    license = (source / "LICENSE.md").read_text()
    Path(sys.argv[2]).write_text(page.replace("@classes@", data) + f"\n<!-- Class map\n{license}-->\n")
    PY
    cp ${./404.html} "$out/404.html"
    cp ${./sitemap.xml} "$out/sitemap.xml"
  ''
