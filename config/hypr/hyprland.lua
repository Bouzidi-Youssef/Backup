-- Learn how to configure Hyprland: https://wiki.hypr.land/Configuring/Start/

-- Omarchy's bootstrap keeps path setup out of this user config.
dofile((os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/default/hypr/bootstrap.lua")

-- Disable all Omarchy default bindings. Add your own in hypr/bindings.lua.
-- omarchy_default_bindings = false
--
-- Or disable only bindings for Omarchy's preinstalled apps/web apps while
-- keeping core window-manager bindings:
-- omarchy_preinstalled_bindings = false

-- Load Omarchy defaults.
require("default.hypr.omarchy")

-- Put your personal overrides in these files. They're loaded after Omarchy's
-- defaults so package updates can improve the defaults without rewriting your
-- ~/.config/hypr files.
require("hypr.monitors")
require("hypr.input")
require("hypr.bindings")
require("hypr.looknfeel")
require("hypr.autostart")

-- Toggle config flags dynamically.
require("default.hypr.toggles")

-- Load mode overrides (zenities/omarchy) if present - managed by omarchy-mode-set
pcall(require, "hypr.mode")

-- Local wrappers (e.g. /usr/local/bin/omarchy-launch-files -> nautilus) must
-- win over the scripts in $OMARCHY_PATH/bin. Omarchy prepends that directory
-- to PATH in default/hypr/envs.lua, so put /usr/local/bin back in front.
-- Hyprland applies the last value set for an env var.
do
  local omarchy_bin = (os.getenv("OMARCHY_PATH") or "/usr/share/omarchy") .. "/bin"
  local kept = {}
  for entry in (os.getenv("PATH") or "/usr/local/bin:/usr/bin"):gmatch("[^:]+") do
    if entry ~= omarchy_bin and entry ~= "/usr/local/bin" then
      table.insert(kept, entry)
    end
  end
  table.insert(kept, 1, omarchy_bin)
  table.insert(kept, 1, "/usr/local/bin")
  hl.env("PATH", table.concat(kept, ":"))
end

-- Screenshots go to ~/Pictures/Screenshots (for omarchy-capture-screenshot)
hl.env("OMARCHY_SCREENSHOT_DIR", os.getenv("HOME") .. "/Pictures/Screenshots")

-- Gray borders to fit all backgrounds - active lighter, inactive darker
hl.config({
  general = {
    col = {
      active_border = "rgba(9e9e9eee)",
      inactive_border = "rgba(3f3f3faa)",
    },
  },
  group = {
    col = {
      border_active = "rgba(9e9e9eee)",
      border_inactive = "rgba(3f3f3faa)",
    },
  },
})

-- Add any other personal Hyprland configuration below.
-- o.window("qemu", { workspace = "5" })
