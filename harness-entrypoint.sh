#!/bin/bash
# Princess J FULL harness entrypoint — proven clean-push/harness/entrypoint.sh
# seeding copied whole (Dec 30 2026), adapted only: DSH_HOME/SEED/APP are box
# paths, Caddy fronts 8090 (no ACA health-proxy), signed entry link captured
# to DSH_HOME/web-entry-url.txt for the control panel. Nothing stripped:
# profile package.json refreshed every start, cordis.yml + cordis.patch.yml
# seeded when absent, overlay + skills + plugin mirror refreshed every start,
# data dirs created every start. Full tools/plugins ride the overlay inserts
# (computer-use, browser-use, princess-computer, princess-web-search, all 9).
set -u
DSH_HOME=/opt/jpr/harness-home
SEED=/opt/jpr/harness-seed
APP_DIR=/opt/jpr/harness-app
WORKSPACE=/opt/jpr/harness-workspace
export DSH_HOME
export DSH_PERMISSION_MODE=danger-full-access
export DISPLAY=:99
export PRINCESS_J_SEAT_KEY="$(cat /opt/jpr/secrets/jay_api_key.txt)"
mkdir -p "$DSH_HOME/profiles"
ln -sfn "$APP_DIR/node_modules" "$DSH_HOME/profiles/node_modules"
mkdir -p "$DSH_HOME/profiles/headless" "$DSH_HOME/profiles/web" "$DSH_HOME/skills" "$DSH_HOME/plugins" \
  "$DSH_HOME/brain" "$DSH_HOME/shelf" "$DSH_HOME/machines" \
  "$DSH_HOME/approval" "$DSH_HOME/evidence" "$DSH_HOME/feedback" \
  "$DSH_HOME/schoolmaster" "$WORKSPACE"
for prof in headless web; do
  mkdir -p "$DSH_HOME/profiles/$prof"
  cp "$SEED/profile/$prof/package.json" "$DSH_HOME/profiles/$prof/package.json"
  for f in cordis.yml cordis.patch.yml; do
    [ -e "$DSH_HOME/profiles/$prof/$f" ] || cp "$SEED/profile/$prof/$f" "$DSH_HOME/profiles/$prof/$f"
  done
done
cp "$SEED/princess.patch.yml" "$DSH_HOME/princess.patch.yml"
cp "$SEED/princess-ptc.patch.yml" "$DSH_HOME/princess-ptc.patch.yml" 2>/dev/null || true
cp "$SEED/princess-proof.patch.yml" "$DSH_HOME/princess-proof.patch.yml" 2>/dev/null || true
cp "$SEED/skills/"*.md "$DSH_HOME/skills/"
cp "$APP_DIR/plugins/"*.mjs "$DSH_HOME/plugins/"
echo "entrypoint: seeded profiles+cordis+overlay+skills+plugins full harness" >&2
cd "$WORKSPACE" || exit 70
rm -f /tmp/.X99-lock
Xvfb :99 -screen 0 1280x800x24 >/tmp/xvfb.log 2>&1 &
DSH_WEB_LOG=/tmp/dsh-web.log
: > "$DSH_WEB_LOG"
/usr/bin/node "$APP_DIR/node_modules/@deepseek-ai/dsh/lib/bin.js" --profile web --patch "$DSH_HOME/princess.patch.yml" --host 127.0.0.1 --port 8090 --no-open --trusted-host harness.jprkingtv.store >>"$DSH_WEB_LOG" 2>&1 &
DSH_PID=$!
( tail -n +1 -F "$DSH_WEB_LOG" 2>/dev/null | sed -E 's/(token=)[^&[:space:]]+/\1REDACTED/g' >&2 ) &
( LAST_ENTRY=""
  while kill -0 "$DSH_PID" 2>/dev/null; do
    ENTRY_URL="$(grep -oE 'https://[^[:space:]]+\?token=[^&[:space:]]+' "$DSH_WEB_LOG" 2>/dev/null | tail -n 1)"
    if [ -n "$ENTRY_URL" ] && [ "$ENTRY_URL" != "$LAST_ENTRY" ]; then
      if printf '%s\n' "$ENTRY_URL" > "$DSH_HOME/.web-entry-url.tmp.$$" 2>/dev/null && mv "$DSH_HOME/.web-entry-url.tmp.$$" "$DSH_HOME/web-entry-url.txt" 2>/dev/null; then
        LAST_ENTRY="$ENTRY_URL"
        echo "entrypoint: signed web entry link written (token not logged)" >&2
      fi
    fi
    printf '{"writtenAt":"%s","pid":%s}\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$$" > "$DSH_HOME/.web-entry-url.meta.tmp.$$" 2>/dev/null && mv "$DSH_HOME/.web-entry-url.meta.tmp.$$" "$DSH_HOME/web-entry-url.meta" 2>/dev/null
    sleep 15
  done ) &
trap 'kill "$DSH_PID" 2>/dev/null' TERM INT
wait "$DSH_PID"
exit $?
