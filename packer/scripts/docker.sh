#!/bin/bash
set -euo pipefail

# Install Docker Engine from official Debian repository
# https://docs.docker.com/engine/install/debian/
apt-get update
apt-get install -y ca-certificates curl gnupg
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/debian/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
chmod a+r /etc/apt/keyrings/docker.gpg

echo \
  "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/debian \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | \
  tee /etc/apt/sources.list.d/docker.list > /dev/null

apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io \
  docker-buildx-plugin docker-compose-plugin

groupadd -f docker
if id "vagrant" >/dev/null 2>&1; then
  usermod -aG docker vagrant
fi

systemctl enable docker.service
systemctl enable containerd.service

docker --version
docker compose version

apt-get clean
rm -rf /var/lib/apt/lists/*
