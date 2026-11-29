#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
umask 077
mkdir -p certs

if [ -e certs/local-ca.key ] || [ -e certs/localhost.key ]; then
  echo 'Certificates already exist in certs/. Move them aside before generating a new CA.' >&2
  exit 1
fi

openssl req -x509 -newkey rsa:3072 -noenc -sha256 -days 3650 \
  -subj '/CN=Portainer Local CA' \
  -addext 'basicConstraints=critical,CA:TRUE,pathlen:0' \
  -addext 'keyUsage=critical,keyCertSign,cRLSign' \
  -keyout certs/local-ca.key -out certs/local-ca.crt

openssl req -new -newkey rsa:3072 -noenc -sha256 \
  -subj '/CN=localhost' \
  -keyout certs/localhost.key -out certs/localhost.csr

cat > certs/localhost.ext <<'EOF'
basicConstraints=critical,CA:FALSE
keyUsage=critical,digitalSignature,keyEncipherment
extendedKeyUsage=serverAuth
subjectAltName=DNS:localhost,IP:127.0.0.1
EOF

openssl x509 -req -in certs/localhost.csr \
  -CA certs/local-ca.crt -CAkey certs/local-ca.key -CAcreateserial \
  -out certs/localhost.crt -days 825 -sha256 \
  -extfile certs/localhost.ext

echo 'Created localhost certificate and local CA in certs/.'
