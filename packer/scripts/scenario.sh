#!/bin/bash
set -euo pipefail

mkdir -p /srv/scenario /opt/scenario
chmod 700 /opt/scenario
rm -rf /srv/scenario/app /srv/scenario/docker
mv /tmp/app /srv/scenario/app
mv /tmp/docker /srv/scenario/docker
chown -R root:root /srv/scenario

# Stage 4 password locked so SSH cannot bypass Stages 1-4
if ! id -u devops >/dev/null 2>&1; then
    useradd -m -s /bin/bash devops
fi
usermod -p '*' devops
mkdir -p /home/devops/.ssh
touch /home/devops/.ssh/authorized_keys
chown -R devops:devops /home/devops/.ssh
chmod 700 /home/devops/.ssh
chmod 600 /home/devops/.ssh/authorized_keys
mkdir -p /home/devops/.ssh
chown -R devops:devops /home/devops/.ssh
chmod 700 /home/devops/.ssh

# Stage 5 devops can run /usr/bin/find as root without password (GTFOBins)
cat > /etc/sudoers.d/devops <<'EOF'
devops ALL=(root) NOPASSWD: /usr/bin/find
EOF
chmod 0440 /etc/sudoers.d/devops
visudo -cf /etc/sudoers.d/devops

# Boot-time flag injector: reads /opt/scenario/flags.env
# temporary random flags once for standalone local testing
cat > /usr/local/bin/scenario-boot.sh <<'BOOT'
#!/bin/bash
set -euo pipefail

FLAGS_FILE="/opt/scenario/flags.env"
mkdir -p /opt/scenario
chmod 700 /opt/scenario

if [ -f "$FLAGS_FILE" ]; then
    chown root:root "$FLAGS_FILE"
    chmod 600 "$FLAGS_FILE"
    # shellcheck disable=SC1090
    . "$FLAGS_FILE"
else
    gen() { (set +o pipefail; tr -dc 'a-f0-9' </dev/urandom | head -c 16); }
    FLAG_STAGE1=$(gen)
    FLAG_STAGE2=$(gen)
    FLAG_STAGE3=$(gen)
    FLAG_STAGE4=$(gen)
    FLAG_STAGE5=$(gen)
    umask 177
    cat > "$FLAGS_FILE" <<EOF
FLAG_STAGE1=$FLAG_STAGE1
FLAG_STAGE2=$FLAG_STAGE2
FLAG_STAGE3=$FLAG_STAGE3
FLAG_STAGE4=$FLAG_STAGE4
FLAG_STAGE5=$FLAG_STAGE5
EOF
fi

# Container flags (Stages 1-3) injected via .env at launch, never baked into the image.
umask 177
cat > /srv/scenario/docker/.env <<EOF
FLAG_1=$FLAG_STAGE1
FLAG_2=$FLAG_STAGE2
FLAG_3=$FLAG_STAGE3
EOF
chown root:root /srv/scenario/docker/.env
chmod 600 /srv/scenario/docker/.env

# Host flags: Stage 4 (escape landing as devops) and Stage 5 (host root only).
printf '%s\n' "$FLAG_STAGE4" > /home/devops/flag4.txt
chown devops:devops /home/devops/flag4.txt
chmod 440 /home/devops/flag4.txt

printf '%s\n' "$FLAG_STAGE5" > /root/flag5.txt
chown root:root /root/flag5.txt
chmod 400 /root/flag5.txt

cd /srv/scenario/docker
docker compose up -d --no-build
BOOT
chown root:root /usr/local/bin/scenario-boot.sh
chmod 700 /usr/local/bin/scenario-boot.sh

# Run offline on boot as soon as Docker is ready
cat > /etc/systemd/system/scenario.service <<'UNIT'
[Unit]
Description=Container Escape Lab: inject per-student flags and start ops-portal
Requires=docker.service
After=docker.service

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=/usr/local/bin/scenario-boot.sh

[Install]
WantedBy=multi-user.target
UNIT

systemctl daemon-reload
systemctl enable scenario.service

sed -i 's/restart: unless-stopped/restart: always/' /srv/scenario/docker/docker-compose.yml

# Pre build portal image and cache alpine locally so first boot and Stage 4 work offline
systemctl start docker
cd /srv/scenario/docker
docker compose build
docker pull alpine:latest

echo "Scenario installed. Flags are injected at boot by scenario.service."
