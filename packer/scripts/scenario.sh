#!/bin/bash
set -euo pipefail

mkdir -p /srv/scenario
rm -rf /srv/scenario/app /srv/scenario/docker
mv /tmp/app /srv/scenario/app
mv /tmp/docker /srv/scenario/docker
chown -R root:root /srv/scenario

# Restart container automatically on offline VM boots
sed -i 's/restart: unless-stopped/restart: always/' /srv/scenario/docker/docker-compose.yml

systemctl start docker
cd /srv/scenario/docker
docker compose build
docker compose up -d

docker ps --format '{{.Names}} {{.Status}} {{.Ports}}'
