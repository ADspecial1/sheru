#!/bin/bash
# One-time Sheru Control Panel setup for Firebase project sheru-d1f30 (run after `firebase login`).
# Creates the web app + Firestore (Mumbai), writes the web config into admin/index.html and the
# logged-in account as admin into firestore.rules, then deploys rules + panel (Firebase Hosting).
set -e
cd "$(dirname "$0")/.."
P=sheru-d1f30
EMAIL=$(firebase login:list 2>/dev/null | grep -oE '[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+' | head -1)
[ -z "$EMAIL" ] && { echo "Not logged in: run firebase login"; exit 1; }
echo "Admin account: $EMAIL"
APP=$(firebase apps:list WEB --project $P --json | python3 -c "import json,sys; a=json.load(sys.stdin).get('result',[]); print(a[0]['appId'] if a else '')")
if [ -z "$APP" ]; then
  firebase apps:create WEB "Sheru Control Panel" --project $P
  APP=$(firebase apps:list WEB --project $P --json | python3 -c "import json,sys; print(json.load(sys.stdin)['result'][0]['appId'])")
fi
CFG=$(firebase apps:sdkconfig WEB "$APP" --project $P --json | python3 -c "import json,sys; d=json.load(sys.stdin)['result']; print(json.dumps(d.get('sdkConfig', d)))")
python3 - "$CFG" "$EMAIL" <<'PY'
import re, sys
cfg, email = sys.argv[1], sys.argv[2]
p = "site/admin/index.html"; s = open(p).read()
s = re.sub(r"/\*CONFIG\*/.*?/\*END\*/", "/*CONFIG*/" + cfg + "/*END*/", s, flags=re.S)
open(p, "w").write(s)
p = "firestore.rules"; s = open(p).read()
s = re.sub(r"in \[[^\]]*\]", "in ['%s']" % email, s)
open(p, "w").write(s)
PY
firebase firestore:databases:create "(default)" --location asia-south1 --project $P || echo "(Firestore already exists: fine)"
firebase deploy --only firestore:rules,hosting --project $P
echo "Panel: https://$P.web.app   (enable Google sign-in: Console → Authentication → Sign-in method → Google)"
