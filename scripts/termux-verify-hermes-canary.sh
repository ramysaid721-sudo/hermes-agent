#!/data/data/com.termux/files/usr/bin/bash
# Verify the current official Hermes canary repository metadata without installing anything.
# Downloads only temporary metadata; does not add APT sources, change keyrings, or install packages.
set -euo pipefail

REPO="https://hermes-assets.nousresearch.com/releases/termux/canary"
SUITE="hermes-canary"
EXPECTED_FINGERPRINT="C572B5FDD1A29CCFA9A912B6840B0848E139156D"
INDEX_PATH="main/binary-aarch64/Packages.gz"

fail() { printf '[FAIL] %s\n' "$*" >&2; exit 1; }
for cmd in curl gpg python3 sha256sum awk grep; do
  command -v "$cmd" >/dev/null 2>&1 || fail "Missing required command: $cmd"
done

TMP="$(mktemp -d)" || fail "Could not create a temporary directory"
trap 'rm -rf "$TMP"' EXIT HUP INT TERM
mkdir -m 700 "$TMP/gnupg"

printf '%s\n' '=== Hermes Termux canary repository verification (no install) ==='
curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 \
  "$REPO/key.asc" -o "$TMP/key.asc"
curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 \
  "$REPO/dists/$SUITE/InRelease" -o "$TMP/InRelease"

FINGERPRINT="$(gpg --batch --with-colons --show-keys "$TMP/key.asc" 2>/dev/null |
  awk -F: '$1 == "fpr" { print toupper($10); exit }')"
[ "$FINGERPRINT" = "$EXPECTED_FINGERPRINT" ] ||
  fail "Signing-key fingerprint mismatch: expected $EXPECTED_FINGERPRINT, got ${FINGERPRINT:-none}"
printf '[PASS] Signing-key fingerprint matches: %s\n' "$FINGERPRINT"

gpg --homedir "$TMP/gnupg" --batch --import "$TMP/key.asc" >/dev/null 2>&1
gpg --homedir "$TMP/gnupg" --batch --verify "$TMP/InRelease" >"$TMP/signature.log" 2>&1 ||
  { cat "$TMP/signature.log" >&2; fail "InRelease signature verification failed"; }
grep -q 'Good signature' "$TMP/signature.log" ||
  fail "GPG did not report a good signature"
printf '[PASS] InRelease signature is valid under the pinned key\n'

EXPECTED_INDEX_SHA="$(awk '
  $0 == "SHA256:" { in_sha=1; next }
  in_sha && /^[A-Z][A-Za-z0-9-]*:/ { exit }
  in_sha && $3 == "main/binary-aarch64/Packages.gz" { print $1; exit }
' "$TMP/InRelease")"
[ "${#EXPECTED_INDEX_SHA}" -eq 64 ] ||
  fail "Signed InRelease did not contain the expected Packages.gz SHA256 entry"

curl --fail --silent --show-error --location --proto '=https' --tlsv1.2 \
  "$REPO/dists/$SUITE/$INDEX_PATH" -o "$TMP/Packages.gz"
ACTUAL_INDEX_SHA="$(sha256sum "$TMP/Packages.gz" | awk '{print tolower($1)}')"
[ "$ACTUAL_INDEX_SHA" = "$EXPECTED_INDEX_SHA" ] ||
  fail "Packages.gz hash mismatch: expected $EXPECTED_INDEX_SHA, got $ACTUAL_INDEX_SHA"
printf '[PASS] ARM64 package index matches signed SHA256 metadata\n'

python3 - "$TMP/Packages.gz" <<'PY'
import gzip
import re
import sys

with gzip.open(sys.argv[1], "rt", encoding="utf-8", errors="strict") as stream:
    records = stream.read().split("\n\n")

record = next((item for item in records if item.startswith("Package: hermes-agent\n")), None)
if record is None:
    raise SystemExit("[FAIL] hermes-agent package record not found in signed ARM64 index")

fields = {}
for line in record.splitlines():
    if line and not line[0].isspace() and ": " in line:
        key, value = line.split(": ", 1)
        fields[key] = value

required = ("Version", "Architecture", "Size", "Installed-Size", "Filename", "SHA256")
missing = [key for key in required if not fields.get(key)]
if missing:
    raise SystemExit("[FAIL] Package record missing fields: " + ", ".join(missing))
if fields["Architecture"] != "aarch64":
    raise SystemExit("[FAIL] Unexpected package architecture: " + fields["Architecture"])
if not re.fullmatch(r"[0-9a-fA-F]{64}", fields["SHA256"]):
    raise SystemExit("[FAIL] Package SHA256 is malformed")
if not fields["Filename"].startswith("pool/") or ".." in fields["Filename"].split("/"):
    raise SystemExit("[FAIL] Package filename is not a safe repository-relative path")

print("[PASS] hermes-agent package record found in authenticated ARM64 index")
for key in required:
    print(f"{key}: {fields[key]}")
print()
print("This verifies repository metadata and the package hash advertised by that metadata.")
print("It does NOT download or verify the .deb payload, install Hermes, or prove runtime compatibility.")
PY

printf '%s\n' '=== Verification complete; no APT configuration or packages were changed ==='
