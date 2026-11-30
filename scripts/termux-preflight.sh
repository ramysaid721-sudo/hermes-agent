#!/data/data/com.termux/files/usr/bin/bash
# Read-only FlyBrain/Hermes Android preflight. Does not install, update, or modify files.
set -u

pass=0
warn=0
fail=0

ok()   { printf '[PASS] %s\n' "$1"; pass=$((pass+1)); }
note() { printf '[INFO] %s\n' "$1"; }
warning() { printf '[WARN] %s\n' "$1"; warn=$((warn+1)); }
bad()  { printf '[FAIL] %s\n' "$1"; fail=$((fail+1)); }

printf '%s\n' '=== Hermes / FlyBrain Android preflight (read-only) ==='

case "$(uname -m 2>/dev/null || true)" in
  aarch64|arm64) ok "CPU architecture is ARM64" ;;
  *) bad "CPU architecture is not aarch64/arm64" ;;
esac

if [ -n "${PREFIX:-}" ] && [ "$PREFIX" = "/data/data/com.termux/files/usr" ]; then
  ok "Standard Termux PREFIX detected"
else
  warning "PREFIX is missing or differs from the standard Termux prefix"
  note "PREFIX=${PREFIX:-<unset>}"
fi

if [ -d /data/data/com.termux/files/usr ]; then
  ok "Standard Termux installation path exists"
else
  bad "Standard Termux path not found"
fi

if command -v pkg >/dev/null 2>&1; then ok "Termux pkg command available"; else bad "pkg command unavailable"; fi
if command -v python >/dev/null 2>&1; then
  note "Python: $(python --version 2>&1)"
else
  warning "Python command unavailable"
fi
if command -v git >/dev/null 2>&1; then note "Git: $(git --version 2>&1)"; else warning "Git unavailable"; fi
if command -v curl >/dev/null 2>&1; then ok "curl available"; else warning "curl unavailable"; fi
if command -v gpg >/dev/null 2>&1; then ok "gpg available"; else warning "gpg unavailable (needed for documented key verification)"; fi

if command -v chromium >/dev/null 2>&1; then
  ok "Chromium executable found: $(command -v chromium)"
elif command -v chromium-browser >/dev/null 2>&1; then
  ok "Chromium executable found: $(command -v chromium-browser)"
else
  warning "No chromium executable found on PATH; Hermes local browser automation will not be available yet"
fi

if command -v termux-wake-lock >/dev/null 2>&1; then
  ok "termux-wake-lock available"
else
  warning "termux-wake-lock unavailable; Android may suspend background work"
fi

if [ -d "$HOME/flybrain" ]; then
  ok "FlyBrain workspace exists"
  for f in core.py worker.py worker_v04.py flybrain_bridge.py flybrain.db; do
    [ -e "$HOME/flybrain/$f" ] && note "Found ~/flybrain/$f" || note "Not found: ~/flybrain/$f"
  done
else
  warning "FlyBrain workspace not found at ~/flybrain"
fi

df -h "$HOME" 2>/dev/null | tail -n 1 | while IFS= read -r line; do note "Home filesystem: $line"; done

printf '\nSummary: %s passed, %s warnings, %s failures\n' "$pass" "$warn" "$fail"
printf '%s\n' 'This script made no changes. A passing preflight does not prove Hermes package availability or runtime compatibility.'
[ "$fail" -eq 0 ]
