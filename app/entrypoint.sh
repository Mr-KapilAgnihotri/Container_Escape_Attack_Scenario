#!/bin/bash
set -e

# Stage 2 flag (readable by appuser via command injection).
printf '%s\n' "${FLAG_2:-FLAG2_PLACEHOLDER}" > /home/appuser/flag2.txt
chown appuser:appuser /home/appuser/flag2.txt
chmod 400 /home/appuser/flag2.txt

# Stage 3 flag (readable only by container root).
printf '%s\n' "${FLAG_3:-FLAG3_PLACEHOLDER}" > /root/flag3.txt
chmod 400 /root/flag3.txt

# Clear Stage 2/3 flags so `env` in Stage 2 cannot leak FLAG_3.
unset FLAG_2 FLAG_3

exec gosu appuser gunicorn --bind 0.0.0.0:5000 server:app
