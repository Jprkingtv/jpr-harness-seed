#!/bin/bash
# UPDATE ALL — one tap, all legs, in order (owner Jan 1, 2027:
# "I want to update tab to be all").
# Run ON THE BOX as root, owner/Princess J tap only:
#   bash deploy/update-all.sh
# Legs, never reordered, fail loud, rerun resumes (idempotent):
#   1 SEAT J rows, keys last by owner tap (ship PAT hidden prompt
#     only if row absent; values never printed)
#   2 DEPLOY roll GHCR public image pinned 9ab6e5f + proof
#   3 SELF-FIX OWN: exact King's Door order printed, script polls
#     code_fix_log for a NEW shipped receipt in her name
#   4 HARNESS EXTRA: public seed clone -> apply -> alpha.1 dump proof
#   5 OWNER EYE-TEST checklist (closes it; script never claims it)
# No holds/caps on 4B. No executor/API/SSH/paste/backdoor.
# Dry run: UPDATE_ALL_DRY_RUN=1 bash deploy/update-all.sh
set -euo pipefail

IMAGE="ghcr.io/jprkingtv/jpr-control:9ab6e5f1f6758c2d6dadf389eaa34c95a5cbf36b"
SEED_REPO="https://github.com/Jprkingtv/jpr-harness-seed.git"
SEED_DIR="/opt/jpr/jpr-harness-seed"
MARKER="/opt/jpr/update-all-start.txt"
DRY="${UPDATE_ALL_DRY_RUN:-0}"

leg() { echo ""; echo "=== LEG $1 ==="; }
if [ "$DRY" = "1" ]; then
  leg "1 SEAT J (dry)"; echo "upsert house_seat/jay_api_url/jay_api_key(file)/princess_j_github_token(prompt if absent)"
  leg "2 DEPLOY (dry)"; echo "docker pull $IMAGE -> tag jpr-control:restore -> restart jpr-control -> control 200 + window md5 c833c36f..."
  leg "3 SELF-FIX OWN (dry)"; echo "print King's Door order -> poll code_fix_log shipped after marker"
  leg "4 HARNESS EXTRA (dry)"; echo "clone/pull $SEED_REPO -> apply-harness-seed.sh -> alpha.1 dump proof"
  leg "5 EYE-TEST (dry)"; echo "checklist printed, owner closes"
  echo "DRY RUN OK — nothing changed"; exit 0
fi
[ "$(id -u)" = "0" ] || { echo "FAIL: run as root on the box (owner tap)"; exit 1; }
[ -s /opt/jpr/secrets/jay_api_key.txt ] || { echo "FAIL: box key file missing"; exit 1; }
[ -s /etc/jpr/control-runtime.env ] || { echo "FAIL: control-runtime.env missing"; exit 1; }
[ -s "$MARKER" ] || date -u +%Y-%m-%dT%H:%M:%SZ > "$MARKER"
START="$(cat "$MARKER")"; echo "update-all start marker $START (rerun resumes)"

# ---------- LEG 1: SEAT J, keys last by owner tap ----------
leg "1/5 SEAT J — rows keys last, values never printed"
python3 - <<'PY'
import json, os, sys, urllib.request, getpass, datetime
env = {}
for line in open("/etc/jpr/control-runtime.env"):
    line = line.strip()
    if line and not line.startswith("#") and "=" in line:
        k, v = line.split("=", 1); env[k.strip()] = v.strip().strip('"').strip("'")
url, svc = env.get("SUPABASE_URL",""), env.get("SUPABASE_SERVICE_ROLE_KEY","")
if not url or not svc: sys.exit("FAIL: Supabase seat env missing on box")
H = {"apikey": svc, "Authorization": f"Bearer {svc}",
     "Accept-Profile": "commit_system", "Content-Profile": "commit_system",
     "Content-Type": "application/json"}
def req(method, path, body=None, extra=None):
    r = urllib.request.Request(url + path, method=method,
        data=json.dumps(body).encode() if body is not None else None,
        headers={**H, **(extra or {})})
    with urllib.request.urlopen(r, timeout=30) as resp:
        raw = resp.read().decode(); return json.loads(raw) if raw else None
def get_row(key):
    rows = req("GET", f"/rest/v1/app_settings?key=eq.{key}&select=value")
    return rows[0]["value"] if rows else ""
def put_row(key, value):
    req("POST", "/rest/v1/app_settings",
        {"key": key, "value": value,
         "updated_at": datetime.datetime.now(datetime.timezone.utc).isoformat()},
        {"Prefer": "resolution=merge-duplicates"})
    back = get_row(key)
    if back != value: sys.exit(f"FAIL: row {key} read-back mismatch")
    print(f"seated {key} (len {len(value)})")
put_row("house_seat", "contabo")
put_row("jay_api_url", "http://127.0.0.1:8324")
put_row("jay_api_key", open("/opt/jpr/secrets/jay_api_key.txt").read().strip())
if get_row("princess_j_github_token").strip():
    print("seated princess_j_github_token (already present, kept)")
else:
    print("Ship key row absent — owner tap: paste fine-grained PAT")
    print("(the-commit-system only, Contents read/write). Hidden, never printed.")
    pat = getpass.getpass("princess_j_github_token: ").strip()
    if not pat: sys.exit("FAIL: no ship PAT entered — seat it, rerun resumes")
    put_row("princess_j_github_token", pat)
PY
# J answers on her seat (key from box file, never printed)
curl -fsS -H "Authorization: Bearer $(cat /opt/jpr/secrets/jay_api_key.txt)" \
  http://127.0.0.1:8324/v1/models >/dev/null \
  || { echo "FAIL: Princess J seat 8324 not answering"; exit 1; }
echo "Princess J seat answering 127.0.0.1:8324"

# ---------- LEG 2: DEPLOY roll pinned public image ----------
leg "2/5 DEPLOY — GHCR public $IMAGE"
docker pull "$IMAGE"
docker tag "$IMAGE" jpr-control:restore
systemctl restart jpr-control.service
code=000
for i in $(seq 1 30); do
  code=$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:8080/control || true)
  [ "$code" = "200" ] && break; sleep 2
done
[ "$code" = "200" ] || { echo "FAIL: control not 200 after roll (got $code)"; exit 1; }
MD5="$(curl -fsS http://127.0.0.1:8080/window.js | md5sum | awk '{print $1}')"
[ "$MD5" = "c833c36f31def9b8bed2cf0d61b3943b" ] || { echo "FAIL: live window md5 $MD5"; exit 1; }
echo "control 200, live window md5 $MD5, image 9ab6e5f rolled"

# ---------- LEG 3: SELF-FIX OWN shipped receipt ----------
leg "3/5 SELF-FIX OWN — her hands, GitHub road, no harness gate"
cat <<'ORDER'
Place this exact order at the King's Door (control room), then
this script waits for her shipped receipt — nothing faked:

Princess J, self-fix proof on your own: make one small safe
code fix of your choosing through GitHub, ship it, and return
the shipped receipt in your name. Harness untouched.
ORDER
python3 - "$START" <<'PY'
import json, sys, time, urllib.request
start = sys.argv[1]
env = {}
for line in open("/etc/jpr/control-runtime.env"):
    line = line.strip()
    if line and not line.startswith("#") and "=" in line:
        k, v = line.split("=", 1); env[k.strip()] = v.strip().strip('"').strip("'")
H = {"apikey": env["SUPABASE_SERVICE_ROLE_KEY"],
     "Authorization": f"Bearer {env['SUPABASE_SERVICE_ROLE_KEY']}",
     "Accept-Profile": "commit_system"}
print(f"polling code_fix_log for shipped after {start} (Ctrl-C safe, rerun resumes)")
while True:
    r = urllib.request.Request(
        f"{env['SUPABASE_URL']}/rest/v1/code_fix_log?select=status,created_at"
        f"&status=eq.shipped&created_at=gt.{start}&limit=1", headers=H)
    try:
        with urllib.request.urlopen(r, timeout=30) as resp:
            rows = json.loads(resp.read().decode() or "[]")
    except Exception as e:
        print(f"poll read failed ({e.__class__.__name__}), retrying"); rows = []
    if rows:
        print(f"SHIPPED receipt in her name at {rows[0].get('created_at')}"); break
    time.sleep(30)
PY

# ---------- LEG 4: HARNESS EXTRA seed + dump proof ----------
leg "4/5 HARNESS EXTRA — public seed, danger alpha.1, dump proof"
if [ -d "$SEED_DIR/.git" ]; then git -C "$SEED_DIR" pull --ff-only
else git clone "$SEED_REPO" "$SEED_DIR"; fi
bash "$SEED_DIR/apply-harness-seed.sh" "$SEED_DIR"

# ---------- LEG 5: OWNER EYE-TEST closes ----------
leg "5/5 OWNER EYE-TEST — yours closes it, not this script"
cat <<'EYE'
[ ] Control room up, machines A-X (24/25, command center later)
[ ] Princess J seated, answers in her name, af_heart voice
[ ] Self-fix shipped receipt seen in her name
[ ] Harness seeded: all plugins/tools/computer/internet/screen, alpha.1
[ ] Window/checkout/show-product right on your phone
DONE update-all legs 1-4 — owner eye-test still owed, not owner-ready
EYE
rm -f "$MARKER"
