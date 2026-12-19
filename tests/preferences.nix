{
  programs = {
    steam.localConfig = {
      Software.Valve.Steam.apps."730".LaunchOptions = "-novid -console";
      SYSTEM.CustomField = true;
      Apps."730".Number = 42;
      Custom.Text = "日本語";
      Custom.Disabled = false;
    };
    steam.preferences = {
      overlayShortcut = "Alt+O";
      screenshotShortcut = "Alt+S";
      performanceMonitorShortcut = "Alt+F";
      performanceMonitorDetail = 3;
      startupNews = false;
    };
    millennium = {
      theme = "abcdefghijklmnopqrst";
      settings = {
        misc.hasShownWelcomeModal = true;
        misc.optional = null;
        plugins.enabledPlugins = ["first" "second"];
        themes.conditions.Steam.Custom = "blue";
      };
      conditions."News button" = "yes";
    };
  };
}
