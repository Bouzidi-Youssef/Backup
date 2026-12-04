#!/bin/bash
# Caelestia mode — pre-deactivate: minimal (let Omarchy post-activate handle takeover with overlap)
set -e
echo "[caelestia] Pre-deactivate: preparing handover to Omarchy…"
# Do not kill here — Omarchy post-activate launches first then kills Caelestia for no black flash
sleep 0.05
