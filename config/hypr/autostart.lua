-- Extra autostart processes (empty, mode restore handled by default/hypr/autostart.lua)

hl.on("hyprland.start", function()
  -- localsearch-3.service (Tracker indexer) only starts when the user manager
  -- environment has XDG_SESSION_CLASS=user (ConditionEnvironment). uwsm/PAM
  -- never import it here, so the indexer was silently skipped on every
  -- activation and Nautilus search had no session-wide index behind it.
  hl.exec_cmd("XDG_SESSION_CLASS=user systemctl --user import-environment XDG_SESSION_CLASS")
end)
