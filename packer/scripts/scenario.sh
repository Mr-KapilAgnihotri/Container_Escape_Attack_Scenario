#!/bin/bash
set -euo pipefail

mkdir -p /srv/scenario
rm -rf /srv/scenario/app /srv/scenario/docker
mv /tmp/app /srv/scenario/app
mv /tmp/docker /srv/scenario/docker
chown -R root:root /srv/scenario

# Generate five bare 8-char tokens (disable pipefail in subshell so SIGPIPE from head does not abort).
gen() { (set +o pipefail; tr -dc 'A-Za-z0-9' </dev/urandom | head -c 8); }
FLAG_1=$(gen)
FLAG_2=$(gen)
FLAG_3=$(gen)
FLAG_4=$(gen)
FLAG_5=$(gen)

# Container flags (Stages 1-3) passed to the entrypoint via Compose .env.
cat > /srv/scenario/docker/.env <<EOF
FLAG_1=$FLAG_1
FLAG_2=$FLAG_2
FLAG_3=$FLAG_3
EOF
chmod 600 /srv/scenario/docker/.env

# Host flags (Stages 4-5 placeholder locations until host stages are finalized).
printf '%s\n' "$FLAG_4" > /root/flag4.txt && chmod 400 /root/flag4.txt
printf '%s\n' "$FLAG_5" > /root/flag5.txt && chmod 400 /root/flag5.txt

# Export flags and metadata for Packer download (owned by vagrant so Packer can download and wipe).
printf '%s\n%s\n%s\n%s\n%s\n' \
    "$FLAG_1" "$FLAG_2" "$FLAG_3" "$FLAG_4" "$FLAG_5" > /tmp/flags.txt

cat > /tmp/configuration.json <<EOF
{
  "scenario": "container-escape",
  "portal_credentials": {
    "username": "admin",
    "password": "admin123"
  },
  "flags": {
    "stage1_web_login": "$FLAG_1",
    "stage2_rce_appuser": "$FLAG_2",
    "stage3_container_root": "$FLAG_3",
    "stage4_host_escape": "$FLAG_4",
    "stage5_host_root": "$FLAG_5"
  }
}
EOF

chown vagrant:vagrant /tmp/flags.txt /tmp/configuration.json
chmod 600 /tmp/flags.txt /tmp/configuration.json

sed -i 's/restart: unless-stopped/restart: always/' /srv/scenario/docker/docker-compose.yml

systemctl start docker
cd /srv/scenario/docker
docker compose build
docker compose up -d

# Cache alpine locally so Stage 4 Docker socket escape works completely offline.
docker pull alpine:latest

docker ps --format '{{.Names}} {{.Status}} {{.Ports}}'
