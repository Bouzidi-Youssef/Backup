-- Migrated from bindings.conf during Omarchy 4 (quattro) upgrade.
-- See current bindings: omarchy menu keybindings --print

hl.unbind("SUPER + RETURN")
o.bind("SUPER + RETURN", "Terminal", "omarchy-launch-terminal")
hl.unbind("SUPER + ALT + RETURN")
o.bind("SUPER + ALT + RETURN", "Tmux", 'omarchy-launch-terminal --dir="$(omarchy-cmd-terminal-cwd)" -- bash -c "tmux attach || tmux new -s Work"')
hl.unbind("SUPER + SHIFT + F")
o.bind("SUPER + SHIFT + F", "File manager", "uwsm-app -- nautilus --new-window")
hl.unbind("SUPER + ALT + SHIFT + F")
o.bind("SUPER + ALT + SHIFT + F", "File manager (cwd)", 'uwsm-app -- nautilus --new-window "$(omarchy-cmd-terminal-cwd)"')
o.bind("SUPER + B", "Firefox", "uwsm-app -- firefox")
hl.unbind("SUPER + SHIFT + B")
o.bind("SUPER + SHIFT + B", "Browser", "omarchy-launch-browser")
o.bind("SUPER + E", "Gmail", 'omarchy-launch-webapp "https://mail.google.com"')
o.bind("SUPER + O", "Obsidian", "uwsm-app -- obsidian")
o.bind("SUPER + SHIFT + V", "VS Code", "uwsm-app -- code")
-- Unbind default bar-panel toggles that use the same keys (utilities.lua:109-114)
hl.unbind("SUPER + CTRL + code:10")
hl.unbind("SUPER + CTRL + code:11")
hl.unbind("SUPER + CTRL + code:12")
hl.unbind("SUPER + CTRL + code:13")
hl.unbind("SUPER + CTRL + code:14")
o.bind("SUPER + CTRL + code:10", "Deepseek", 'omarchy-launch-webapp "https://chat.deepseek.com"')
o.bind("SUPER + CTRL + code:11", "Claude", 'omarchy-launch-webapp "https://claude.ai"')
o.bind("SUPER + CTRL + code:12", "ChatGPT", 'omarchy-launch-webapp "https://chatgpt.com"')
o.bind("SUPER + CTRL + code:13", "Grok", 'omarchy-launch-webapp "https://grok.com"')
o.bind("SUPER + CTRL + code:14", "Gemini", 'omarchy-launch-webapp "https://gemini.google.com"')
hl.unbind("SUPER + SHIFT + S")
o.bind("SUPER + SHIFT + S", "Suspend", "systemctl suspend")

-- Mode toggle: Omarchy ↔ Caelestia ↔ end4 (full takeover)
o.bind("SUPER + CTRL + M", "Cycle shell mode", function()
  local home = os.getenv("HOME") or ""
  local f = io.open(home .. "/.local/state/omarchy/mode", "r")
  local cur = f and f:read("*a"):gsub("%s+", "") or "omarchy"
  if f then f:close() end
  local next = cur == "omarchy" and "caelestia" or cur == "caelestia" and "end4" or "omarchy"
  hl.dispatch(hl.dsp.exec_cmd("omarchy-mode-set " .. next))
end)

-- Direct mode: SUPER + ALT (AltGr) + code:10/11/12 (main row 1/2/3, layout-independent, no numpad)
local function mode_set(target)
  return function()
    local home = os.getenv("HOME") or ""
    local f = io.open(home .. "/.local/state/omarchy/mode", "r")
    local cur = f and f:read("*a"):gsub("%s+", "") or "omarchy"
    if f then f:close() end
    if cur ~= target then hl.dispatch(hl.dsp.exec_cmd("omarchy-mode-set " .. target)) end
  end
end
-- KP_1/2/3 as code:87/88/89 (wev key 87, works with NumLock Mod2 on/off, unlike KP_1 sym)
o.bind("SUPER + code:87", "Mode omarchy", mode_set("omarchy"))
o.bind("SUPER + code:88", "Mode caelestia", mode_set("caelestia"))
o.bind("SUPER + code:89", "Mode end4", mode_set("end4"))

-- Cycle wallpapers without opening picker
o.bind("SUPER + Up", "Next wallpaper", "omarchy-theme-bg-next")
o.bind("SUPER + Down", "Previous wallpaper", "omarchy-theme-bg-prev")

-- Fix SUPER+C/V/X with non-Latin layouts (e.g. Arabic) – https://github.com/basecamp/omarchy/issues/7371
-- send_key_state with keysym "C"/"V"/"X" fails when Arabic layout is active because Hyprland
-- resolves keysym against the active group only. Using XKB keycodes (evdev+8) bypasses that.
do
  local function send_shortcut_once(mods, key)
    return function()
      hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "down" }))
      hl.timer(function()
        hl.dispatch(hl.dsp.send_key_state({ mods = mods, key = key, state = "up" }))
      end, { timeout = 50, type = "oneshot" })
    end
  end

  local function active_window_is_terminal()
    local window = hl.get_active_window()
    if not window then
      return false
    end
    for _, tag in ipairs(window.tags or {}) do
      if tag:gsub("%*$", "") == "terminal" then
        return true
      end
    end
    return false
  end

  local function universal_clipboard_shortcut(default_mods, default_key, terminal_mods, terminal_key)
    return function()
      if active_window_is_terminal() then
        send_shortcut_once(terminal_mods, terminal_key)()
      else
        send_shortcut_once(default_mods, default_key)()
      end
    end
  end

  hl.unbind("SUPER + C")
  hl.unbind("SUPER + V")
  hl.unbind("SUPER + X")
  o.bind("SUPER + C", "Universal copy", universal_clipboard_shortcut("CTRL", "code:54", "CTRL", "code:118"))
  o.bind("SUPER + V", "Universal paste", universal_clipboard_shortcut("CTRL", "code:55", "SHIFT", "code:118"))
  o.bind("SUPER + X", "Universal cut", send_shortcut_once("CTRL", "code:53"))
end


