#!/bin/bash
# Apply full harness seed from this repo checkout. Run on box as root
# (Princess J harness/computer hands or owner console). Idempotent.
# No reinstall, no paste, control room untouched, harness restart only.
set -euo pipefail
REPO="${1:-/opt/jpr/control-src}"
SEED_SRC="$REPO/harness-seed"
[ -d "$SEED_SRC/profile/web" ] || { echo "FAIL seed missing $SEED_SRC"; exit 1; }
install -d -o jpr -g jpr /opt/jpr/harness-seed/profile/web /opt/jpr/harness-seed/profile/headless /opt/jpr/harness-seed/plugins /opt/jpr/harness-seed/skills
cp -a "$SEED_SRC/." /opt/jpr/harness-seed/
cp "$REPO/harness/plugins/"*.mjs /opt/jpr/harness-seed/plugins/
cp "$REPO/harness/plugins/"*.mjs /opt/jpr/harness-app/plugins/
cp "$REPO/harness/skills/"*.md /opt/jpr/harness-seed/skills/
cp "$REPO/harness/profile/princess-ptc.patch.yml" /opt/jpr/harness-seed/ 2>/dev/null || true
cp "$REPO/harness/profile/princess-proof.patch.yml" /opt/jpr/harness-seed/ 2>/dev/null || true
python3 - <<'PY'
import pathlib
p=pathlib.Path("/opt/jpr/harness-seed/princess.patch.yml"); s=p.read_text()
if "princess-brain" not in s:
    lines=s.splitlines(keepends=True)
    idx=next(i for i,l in enumerate(lines) if l.strip()=="- id: computer-use-cua-native")
    ind=lines[idx][:len(lines[idx])-len(lines[idx].lstrip())]
    rows="".join(f"{ind}- id: {n}\n{ind}  name: '/opt/jpr/harness-app/plugins/{n}.mjs'\n" for n in ["princess-brain","princess-shelf","princess-self-fix","princess-schoolmaster","princess-machines","princess-approval","princess-trace-export","princess-web-search","princess-computer"])
    lines.insert(idx,rows); p.write_text("".join(lines)); print("plugins inserted")
PY
[ "$(find /opt/jpr/harness-seed/plugins -maxdepth 1 -name '*.mjs' | wc -l)" = 9 ]
[ "$(find /opt/jpr/harness-seed/skills -maxdepth 1 -name '*.md' | wc -l)" = 6 ]
install -o jpr -g jpr -m 755 "$REPO/harness-entrypoint.sh" /opt/jpr/harness-entrypoint.sh
bash -n /opt/jpr/harness-entrypoint.sh
# Point unit at entrypoint wrapper (seeds every start), keep all else.
sed -i 's#^ExecStart=.*#ExecStart=/opt/jpr/harness-entrypoint.sh#' /etc/systemd/system/jpr-harness.service
grep -q '^ExecStart=/opt/jpr/harness-entrypoint.sh' /etc/systemd/system/jpr-harness.service
chown -R jpr:jpr /opt/jpr/harness-seed /opt/jpr/harness-app/plugins
systemctl daemon-reload
systemctl restart jpr-harness
for i in $(seq 1 60); do curl -s -o /dev/null http://127.0.0.1:8090/ && break; sleep 5; done
# Dump-config activation proof (not 401 fence)
DSH_VERSION="$(/usr/bin/node /opt/jpr/harness-app/node_modules/@deepseek-ai/dsh/lib/bin.js --version)"
echo "dsh version $DSH_VERSION"
printf '%s' "$DSH_VERSION" | grep -q '0.4.1-alpha.1'
runuser -u jpr -- env DSH_HOME=/opt/jpr/harness-home DSH_PERMISSION_MODE=danger-full-access PRINCESS_J_SEAT_URL=http://127.0.0.1:8324/v1 HARNESS_TRUSTED_HOST=harness.jprkingtv.store PRINCESS_J_SEAT_KEY="$(cat /opt/jpr/secrets/jay_api_key.txt)" /usr/bin/node /opt/jpr/harness-app/node_modules/@deepseek-ai/dsh/lib/bin.js --profile web --patch /opt/jpr/harness-home/princess.patch.yml --dump-config > /tmp/jpr-dump-config.txt 2>&1
for n in princess-brain princess-shelf princess-self-fix princess-schoolmaster princess-machines princess-approval princess-trace-export princess-web-search princess-computer computer-use browser-use browser-use-playwright computer-use-cua-native plugin-manager tool-plugin-manager princess-j-seat; do
  grep -q "$n" /tmp/jpr-dump-config.txt || { echo "FAIL dump missing $n"; exit 1; }
done
if grep -qiE 'inactive|pending|failed to import|activation failed' /tmp/jpr-dump-config.txt; then echo "FAIL dump inactive rows"; grep -inE 'inactive|pending|failed to import|activation failed' /tmp/jpr-dump-config.txt | head; exit 1; fi
for f in profiles/web/package.json profiles/web/cordis.yml profiles/web/cordis.patch.yml profiles/headless/package.json profiles/headless/cordis.yml profiles/headless/cordis.patch.yml princess.patch.yml; do test -s "/opt/jpr/harness-home/$f"; done
for d in brain shelf machines approval evidence feedback schoolmaster skills plugins; do test -d "/opt/jpr/harness-home/$d"; done
echo "DONE harness seeded full, dump-config active, owner eye-test owed"
