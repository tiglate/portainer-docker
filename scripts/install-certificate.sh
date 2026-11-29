#!/bin/sh
set -eu

cd "$(dirname "$0")/.."

for file in certs/local-ca.key certs/local-ca.crt certs/localhost.key certs/localhost.crt; do
  if [ ! -f "$file" ]; then
    if [ -d certs ] && [ -n "$(find certs -type f -print -quit)" ]; then
      echo 'Certificate files are incomplete. Inspect certs/ before retrying.' >&2
      exit 1
    fi
    sh scripts/generate-local-cert.sh
    break
  fi
done

openssl verify -CAfile certs/local-ca.crt certs/localhost.crt >/dev/null
openssl x509 -in certs/localhost.crt -checkend 0 -noout >/dev/null
cert_public_key=$(openssl x509 -in certs/localhost.crt -pubkey -noout | openssl pkey -pubin -outform DER | openssl dgst -sha256)
key_public_key=$(openssl pkey -in certs/localhost.key -pubout -outform DER | openssl dgst -sha256)
if [ "$cert_public_key" != "$key_public_key" ]; then
  echo 'The localhost certificate and private key do not match.' >&2
  exit 1
fi

certutil_bin=${CERTUTIL:-$(command -v certutil || true)}
if [ -z "$certutil_bin" ]; then
  echo 'Installing NSS certificate tools (administrator password may be required).'
  if command -v apt-get >/dev/null 2>&1; then
    sudo apt-get install -y libnss3-tools
  elif command -v dnf >/dev/null 2>&1; then
    sudo dnf install -y nss-tools
  elif command -v pacman >/dev/null 2>&1; then
    sudo pacman -S --needed --noconfirm nss
  else
    echo 'Install the NSS certutil utility, then rerun make install-certificate.' >&2
    exit 1
  fi
  certutil_bin=$(command -v certutil)
fi

ca_fingerprint=$(openssl x509 -in certs/local-ca.crt -noout -fingerprint -sha256)
nickname='Portainer Local CA'

install_in_database() {
  db_dir=$1
  label=$2
  if [ ! -f "$db_dir/cert9.db" ]; then
    mkdir -p "$db_dir"
    "$certutil_bin" -N --empty-password -d "sql:$db_dir"
  fi

  if existing_pem=$("$certutil_bin" -L -d "sql:$db_dir" -n "$nickname" -a 2>/dev/null); then
    existing_fingerprint=$(printf '%s\n' "$existing_pem" | openssl x509 -noout -fingerprint -sha256)
    if [ "$existing_fingerprint" != "$ca_fingerprint" ]; then
      echo "$label has a different certificate named '$nickname'; resolve it manually." >&2
      exit 1
    fi
    "$certutil_bin" -M -d "sql:$db_dir" -n "$nickname" -t 'C,,'
    echo "$label: certificate already installed."
  else
    "$certutil_bin" -A -d "sql:$db_dir" -n "$nickname" -t 'C,,' -i certs/local-ca.crt
    echo "$label: certificate installed."
  fi
}

if [ -d "$HOME/.pki/nssdb" ]; then
  chrome_db=$HOME/.pki/nssdb
else
  chrome_db=$HOME/.local/share/pki/nssdb
fi
install_in_database "$chrome_db" 'Chrome/Chromium'

firefox_profiles=0
for profile_root in \
  "$HOME/.mozilla/firefox" \
  "$HOME/snap/firefox/common/.mozilla/firefox" \
  "$HOME/.var/app/org.mozilla.firefox/config/mozilla/firefox" \
  "$HOME/.var/app/org.mozilla.firefox/.mozilla/firefox"; do
  [ -d "$profile_root" ] || continue
  for db_file in "$profile_root"/*/cert9.db; do
    [ -f "$db_file" ] || continue
    install_in_database "${db_file%/cert9.db}" 'Firefox'
    firefox_profiles=$((firefox_profiles + 1))
  done
done

if [ "$firefox_profiles" -eq 0 ]; then
  echo 'No initialized Firefox profile found. Open Firefox once, then rerun make install-certificate.'
fi
echo 'Restart open browsers to pick up the certificate trust change.'
