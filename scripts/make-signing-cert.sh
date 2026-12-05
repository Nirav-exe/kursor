#!/usr/bin/env bash
# Optional, for developers: creates a self-signed code-signing certificate named
# "Kursor Local Signing" in your login keychain. scripts/bundle.sh then signs your
# own builds with it, so macOS keeps Kursor's Input Monitoring permission across
# rebuilds (ad-hoc builds get a new identity each time, and macOS forgets the grant).
#
# It only signs Kursor builds made on this Mac. Remove it any time in Keychain Access
# (login keychain > My Certificates > Kursor Local Signing).
# macOS may ask for your login password to trust the certificate for code signing.
set -euo pipefail

NAME="Kursor Local Signing"
KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"

if security find-identity -p codesigning "$KEYCHAIN" 2>/dev/null | grep -q "\"$NAME\""; then
    echo "\"$NAME\" already exists. Nothing to do."
    exit 0
fi

WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT

cat > "$WORK/cert.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $NAME
[ext]
basicConstraints = critical, CA:false
keyUsage = critical, digitalSignature
extendedKeyUsage = critical, codeSigning
CNF

echo "==> Creating the certificate (valid 10 years)"
openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
    -config "$WORK/cert.cnf" -keyout "$WORK/key.pem" -out "$WORK/cert.pem" 2>/dev/null
# A random one-time password protects the bundle only while it is imported.
PASS=$(openssl rand -hex 16)
openssl pkcs12 -export -legacy -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
    -name "$NAME" -passout "pass:$PASS" -out "$WORK/identity.p12" 2>/dev/null \
  || openssl pkcs12 -export -inkey "$WORK/key.pem" -in "$WORK/cert.pem" \
    -name "$NAME" -passout "pass:$PASS" -out "$WORK/identity.p12"

echo "==> Importing into the login keychain (codesign may use the key)"
security import "$WORK/identity.p12" -k "$KEYCHAIN" -P "$PASS" -T /usr/bin/codesign

echo "==> Trusting it for code signing (macOS may ask for your password)"
security add-trusted-cert -r trustRoot -p codeSign -k "$KEYCHAIN" "$WORK/cert.pem"

security find-identity -v -p codesigning | grep "$NAME"
echo "==> Done. Run scripts/bundle.sh (or make app) to sign with \"$NAME\"."
