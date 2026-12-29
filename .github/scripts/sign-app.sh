#!/bin/bash
set -euo pipefail

INPUT="${1:?pass the zipped app}"
OUTPUT="${2:?pass where to write the signed zip}"

missing=0
for name in SIGNING_CERTIFICATE_P12 SIGNING_CERTIFICATE_PASSWORD TG_API_ID TG_API_HASH; do
    if [ -z "${!name:-}" ]; then
        echo "::error::The Actions secret $name is missing"
        missing=1
    fi
done
[ "$missing" -eq 0 ]

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
IDENTITY="$WORK/identity.pem"
APP="$WORK/app/iGram.app"

printf '%s' "$SIGNING_CERTIFICATE_P12" | base64 -d > "$WORK/identity.p12"
openssl pkcs12 -legacy -in "$WORK/identity.p12" -passin env:SIGNING_CERTIFICATE_PASSWORD -nocerts -nodes -out "$WORK/key.pem"
openssl pkcs12 -legacy -in "$WORK/identity.p12" -passin env:SIGNING_CERTIFICATE_PASSWORD -nokeys -out "$WORK/certificates.pem"
if ! public_key="$(openssl pkey -in "$WORK/key.pem" -pubout 2> /dev/null)"; then
    echo "::error::SIGNING_CERTIFICATE_P12 has no private key. Export the certificate together with its key"
    exit 1
fi
awk -v prefix="$WORK/certificate-" '/BEGIN CERTIFICATE/ { count++ } count { print > (prefix count ".pem") }' "$WORK/certificates.pem"
for certificate in "$WORK"/certificate-*.pem; do
    if [ -f "$certificate" ] && [ "$(openssl x509 -in "$certificate" -noout -pubkey)" = "$public_key" ]; then
        cat "$WORK/key.pem" "$certificate" > "$IDENTITY"
    fi
done
if [ ! -f "$IDENTITY" ]; then
    echo "::error::SIGNING_CERTIFICATE_P12 has a private key but not its certificate. Export both together"
    exit 1
fi
openssl x509 -in "$IDENTITY" -noout -fingerprint -sha1 -enddate
if ! openssl x509 -in "$IDENTITY" -noout -checkend 0 > /dev/null; then
    echo "::error::The signing certificate has expired"
    exit 1
fi

mkdir "$WORK/app"
unzip -q "$INPUT" -d "$WORK/app"
find "$WORK/app" \( -name '._*' -o -name __MACOSX \) -prune -exec rm -rf {} +

python3 -I - "$APP" <<'PYTHON'
import os
import plistlib
import re
import sys
from pathlib import Path

app = Path(sys.argv[1])
api_id = os.environ["TG_API_ID"].strip()
api_hash = os.environ["TG_API_HASH"].strip()
if not re.fullmatch(r"[1-9][0-9]{0,9}", api_id) or int(api_id) > 2**31 - 1:
    sys.exit("::error::TG_API_ID is not a valid number")
if not re.fullmatch(r"[0-9a-fA-F]{32}", api_hash):
    sys.exit("::error::TG_API_HASH is not 32 hexadecimal digits")
for bundle in (app, app / "Contents/PlugIns/TelegramShare.appex"):
    path = bundle / "Contents/Info.plist"
    data = path.read_bytes()
    info = plistlib.loads(data)
    if "TGApiId" not in info or "TGApiHash" not in info:
        sys.exit(f"::error::{bundle.name} has no API credential keys")
    info["TGApiId"] = api_id
    info["TGApiHash"] = api_hash
    binary = data.startswith(b"bplist")
    path.write_bytes(plistlib.dumps(info, fmt=plistlib.FMT_BINARY if binary else plistlib.FMT_XML))
PYTHON

rcodesign sign --pem-file "$IDENTITY" --timestamp-url none "$APP" > "$WORK/sign.log" 2>&1 || {
    tail -40 "$WORK/sign.log"
    exit 1
}

rcodesign print-signature-info "$APP" > "$WORK/signatures.txt"
binaries="$(grep -c '^    mach_o:' "$WORK/signatures.txt" || true)"
signed="$(grep -cE 'designated\(3\): .*anchor apple generic.*certificate leaf\[subject\.CN\] = "Apple Development: ' "$WORK/signatures.txt" || true)"
echo "$signed of $binaries binaries are signed with the Apple Development certificate"
if [ "$binaries" -eq 0 ] || [ "$signed" -ne "$binaries" ]; then
    grep 'designated(3): ' "$WORK/signatures.txt" | sort | uniq -c
    echo "::error::The app is not signed the way a local build is"
    exit 1
fi

mkdir -p "$(dirname "$OUTPUT")"
OUTPUT="$(cd "$(dirname "$OUTPUT")" && pwd)/$(basename "$OUTPUT")"
rm -f "$OUTPUT"
(cd "$WORK/app" && zip -qryX "$OUTPUT" iGram.app)
ls -lh "$OUTPUT"
