-- A machine's app keys for test/config-golden.lua, made up so the golden shows how this machine's
-- keys and ids reach the keymap and the app catalog. Not a real machine.
return {
  keys = {
    ["hyper+S"] = "apptoggler.Safari",
    ["hyper+`"] = "apptoggler.Ghostty",
    ["hyper+,"] = "systemsettings.General",
    ["hyper+\\"] = "apptoggler.ActivityMonitor",
    ["hyper+W"] = "apptoggler.WebApp",
  },
  apps = {
    WebApp = "com.google.Chrome.app.abcdefghijklmnop",
    Safari = "com.apple.Safari",
  },
}
