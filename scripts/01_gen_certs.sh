#!/usr/bin/env bash
# Generates a MOCK public key infrastructure for C2PA:
#   Root CA  ->  Intermediate CA  ->  signing certificate (end-entity).
#
# C2PA 2.x requirements for the signing certificate ("Certificate Profile" section):
#   * X.509 v3, signed with an algorithm from the C2PA list (here ecdsa-with-SHA256),
#   * basicConstraints: CA:FALSE,
#   * keyUsage (critical): digitalSignature,
#   * extendedKeyUsage: non-empty, no anyExtendedKeyUsage; allowed values include
#     id-kp-emailProtection (1.3.6.1.5.5.7.3.4) and id-kp-documentSigning (1.3.6.1.5.5.7.3.36),
#   * subjectKeyIdentifier and authorityKeyIdentifier present,
#   * not self-signed (must be issued by a CA).
# CA certificates: basicConstraints CA:TRUE (critical), keyUsage keyCertSign,cRLSign (critical).
source "$(dirname "${BASH_SOURCE[0]}")/common.sh"
OPENSSL="$(find_openssl)"
log "OpenSSL: $("$OPENSSL" version)"

FORCE="${1:-}"
if [[ -f "$CERT_DIR/signer.pem" && -f "$CERT_DIR/signer.key" && "$FORCE" != "--force" ]]; then
  log "Certificates already exist in $CERT_DIR (use --force to regenerate)"
  exit 0
fi
rm -rf "$CERT_DIR"; mkdir -p "$CERT_DIR"; cd "$CERT_DIR"

DAYS_CA=3650
DAYS_EE=825

cat > ext.cnf <<'CNF'
[ v3_root ]
basicConstraints       = critical, CA:TRUE
keyUsage               = critical, keyCertSign, cRLSign
subjectKeyIdentifier   = hash

[ v3_intermediate ]
basicConstraints       = critical, CA:TRUE, pathlen:0
keyUsage               = critical, keyCertSign, cRLSign
subjectKeyIdentifier   = hash
authorityKeyIdentifier = keyid:always

[ v3_signer ]
basicConstraints       = critical, CA:FALSE
keyUsage               = critical, digitalSignature
extendedKeyUsage       = emailProtection, 1.3.6.1.5.5.7.3.36
subjectKeyIdentifier   = hash
authorityKeyIdentifier = keyid:always
CNF

log "1/3 Root CA"
"$OPENSSL" ecparam -name prime256v1 -genkey -noout -out root-ca.key
"$OPENSSL" req -new -x509 -sha256 -days "$DAYS_CA" -key root-ca.key -out root-ca.pem \
  -subj "/C=PL/O=C2PA Project (TEST)/OU=Multimedia Security/CN=C2PA Test Root CA" \
  -config /dev/null -extensions v3_root -extfile ext.cnf 2>/dev/null \
  || "$OPENSSL" req -new -x509 -sha256 -days "$DAYS_CA" -key root-ca.key -out root-ca.pem \
       -subj "/C=PL/O=C2PA Project (TEST)/OU=Multimedia Security/CN=C2PA Test Root CA" \
       -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign" \
       -addext "subjectKeyIdentifier=hash"

log "2/3 Intermediate CA"
"$OPENSSL" ecparam -name prime256v1 -genkey -noout -out intermediate-ca.key
"$OPENSSL" req -new -sha256 -key intermediate-ca.key -out intermediate-ca.csr \
  -subj "/C=PL/O=C2PA Project (TEST)/OU=Multimedia Security/CN=C2PA Test Intermediate CA"
"$OPENSSL" x509 -req -sha256 -days "$DAYS_CA" -in intermediate-ca.csr \
  -CA root-ca.pem -CAkey root-ca.key -CAcreateserial \
  -extfile ext.cnf -extensions v3_intermediate -out intermediate-ca.pem

log "3/3 Signing certificate (end-entity)"
# Private key in PKCS#8 format (what c2patool expects).
"$OPENSSL" genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 -out signer.key
"$OPENSSL" req -new -sha256 -key signer.key -out signer.csr \
  -subj "/C=PL/O=C2PA Project (TEST)/OU=Signing Chain/CN=C2PA Test Signer"
"$OPENSSL" x509 -req -sha256 -days "$DAYS_EE" -in signer.csr \
  -CA intermediate-ca.pem -CAkey intermediate-ca.key -CAcreateserial \
  -extfile ext.cnf -extensions v3_signer -out signer.pem

# Chain passed to c2patool: end-entity + intermediate.
cat signer.pem intermediate-ca.pem > signer-chain.pem
# Trust anchor used for verification.
cp root-ca.pem trust-anchors.pem

log "Verifying the chain with OpenSSL"
"$OPENSSL" verify -CAfile root-ca.pem -untrusted intermediate-ca.pem signer.pem

log "Signing certificate extensions"
"$OPENSSL" x509 -in signer.pem -noout -subject -issuer -dates -ext basicConstraints,keyUsage,extendedKeyUsage,subjectKeyIdentifier,authorityKeyIdentifier

rm -f ./*.csr ./*.srl
