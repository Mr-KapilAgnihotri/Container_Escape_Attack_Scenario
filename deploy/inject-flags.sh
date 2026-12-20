#!/bin/bash
set -euo pipefail

if [ "$#" -lt 3 ]; then
    echo "Usage: $0 <base-qcow2> <matrikel> <secret-key-file> [output-dir]" >&2
    exit 1
fi

BASE_IMAGE=$(realpath "$1")
MATRIKEL="$2"
SECRET_FILE="$3"
OUT_DIR="${4:-deploy/student-${MATRIKEL}}"

SCRIPT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
REPO_ROOT=$(cd "$SCRIPT_DIR/.." && pwd)

mkdir -p "$OUT_DIR"
OVERLAY="$OUT_DIR/debian_target_${MATRIKEL}.qcow2"
FLAGS_ENV="$OUT_DIR/flags.env"
FLAGS_TXT="$OUT_DIR/flags.txt"

python3 "$REPO_ROOT/flags/generate_flags.py" student \
    --matrikel "$MATRIKEL" \
    --secret-file "$SECRET_FILE" \
    --out "$FLAGS_ENV" \
    --flags-txt "$FLAGS_TXT"

chmod 600 "$FLAGS_ENV" "$FLAGS_TXT"

# Create thin overlay copy for each student VM, based on the base image.
qemu-img create -f qcow2 -F qcow2 -b "$BASE_IMAGE" "$OVERLAY"

# Injects only the computed flag values into the student's vm.
virt-copy-in -a "$OVERLAY" "$FLAGS_ENV" /opt/scenario/
rm -f "$FLAGS_ENV"

echo "Ready: $OVERLAY"
echo "SUASecLab host flag list: $FLAGS_TXT"
