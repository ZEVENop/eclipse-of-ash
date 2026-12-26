#!/usr/bin/env bash
# Private release preparation; run only after final asset freeze and QA approval.
# Never run against an in-progress directory. No embedded signing credentials.
set -euo pipefail
ROOT="${WORKSPACE_ROOT:?Workspace root containing toolchain}"
PROJECT="${1:?Frozen project path}"
VERSION="${2:?Version string}"
CODE="${3:?Version code > 22}"
OUT="${4:?Output directory}"
BASELINE="${5:?Prior signed APK}"
BASESOURCE="${6:?Prior source}"
GODOT="$ROOT/toolchain/Godot_v4.3-stable_linux.x86_64"
SDK="$ROOT/toolchain/sdk/android-14"
HELPERS="$PROJECT/art/qa_capture"
mkdir -p "$OUT"
export HOME="$ROOT/toolchain/home" JAVA_HOME="/usr/lib/jvm/java-21-openjdk-amd64"
export XDG_DATA_HOME="$HOME/.local/share" XDG_CONFIG_HOME="$HOME/.config" XDG_CACHE_HOME="$HOME/.cache"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME"
export PATH="$JAVA_HOME/bin:$PATH"
test "$CODE" -gt 22
test -f "$KEYSTORE"
test -n "${KEY_ALIAS:?}"
test -n "${KEY_PASS:?}"
python "$HELPERS/restore_unchanged_android_imports.py" "$PROJECT" "$BASESOURCE" "$BASELINE" > "$OUT/import-parity.log"
PRESET="$PROJECT/export_presets.cfg"
cp "$PRESET" "$OUT/export_presets.prebuild.cfg"
trap 'cp "$OUT/export_presets.prebuild.cfg" "$PRESET"' EXIT
python - "$PRESET" "$VERSION" "$CODE" <<'PY'
import sys,re
from pathlib import Path
p=Path(sys.argv[1]);s=p.read_text()
a,b=s.split("[preset.1]",1)
assert 'name="Android"' in a and 'custom_features=""' in a and 'package/unique_name="com.eclipseblade.game.v7"' in a
a=re.sub(r'version/code=\d+',lambda m:'version/code='+sys.argv[3],a)
a=re.sub(r'version/name="[^"]+"',lambda m:'version/name="'+sys.argv[2]+'"',a)
a=a.replace('package/signed=true','package/signed=false')
p.write_text(a+"[preset.1]"+b)
PY
UNSIGNED="$OUT/unsigned.apk"
ALIGNED="$OUT/aligned.apk"
SIGNED="$OUT/Eclipse-Blade-v$VERSION-Player.apk"
"$GODOT" --headless --path "$PROJECT" --export-release Android "$UNSIGNED" > "$OUT/export.log" 2>&1
test -s "$UNSIGNED"
"$SDK/zipalign" -f 4 "$UNSIGNED" "$ALIGNED"
"$SDK/apksigner" sign --ks "$KEYSTORE" --ks-key-alias "$KEY_ALIAS" --ks-pass env:KEY_PASS --key-pass env:KEY_PASS --out "$SIGNED" "$ALIGNED"
"$SDK/apksigner" verify --verbose --print-certs "$SIGNED" > "$OUT/verification.txt"
grep -q '1974c8448ee0cd5db79662213e56ab336526c6ef27ba3300ee44c6164d38eefe' "$OUT/verification.txt"
"$SDK/zipalign" -c 4 "$SIGNED"
"$SDK/aapt" dump badging "$SIGNED" > "$OUT/badging.txt"
grep -q "package: name='com.eclipseblade.game.v7' versionCode='$CODE'" "$OUT/badging.txt"
python "$HELPERS/check_android_asset_parity.py" "$BASELINE" "$SIGNED" "$PROJECT" "$BASESOURCE" > "$OUT/apk-parity.log"
sha256sum "$SIGNED" > "$OUT/SHA256.txt"
echo "Signed Player APK and exact unchanged asset parity verified; packed runtime tests still required."
