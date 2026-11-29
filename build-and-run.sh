#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKER_DIR="$SCRIPT_DIR/packer"
OUT_DIR="$PACKER_DIR/output-debian-target"
BASE_IMG="$OUT_DIR/debian_target.qcow2"
OVERLAY_IMG="$OUT_DIR/debian_target.disk.qcow2"
PID_FILE="$OUT_DIR/test-vm.pid"

MEMORY="${MEMORY:-1024}"
SSH_PORT="${SSH_PORT:-2222}"
MODE="${1:-all}"

stop_vm() {
  if [ -f "$PID_FILE" ]; then
    PID="$(cat "$PID_FILE")"
    if kill -0 "$PID" 2>/dev/null; then
      echo "Stopping running VM (PID $PID)..."
      kill "$PID"
      sleep 2
    fi
    rm -f "$PID_FILE"
  fi
}

build_image() {
  echo "Building Debian 13 target image (${MEMORY} MB RAM)..."
  cd "$PACKER_DIR"
  packer init .
  packer validate -var="memory=$MEMORY" .
  packer build -force -var="memory=$MEMORY" .
}

start_vm() {
  if [ ! -f "$BASE_IMG" ]; then
    echo "Base image not found at $BASE_IMG. Run without 'run' first to build it." >&2
    exit 1
  fi

  stop_vm

  # Create a fresh copy-on-write overlay so the base image stays clean
  cd "$OUT_DIR"
  rm -f "$OVERLAY_IMG"
  qemu-img create -f qcow2 -F qcow2 -b "$(basename "$BASE_IMG")" "$(basename "$OVERLAY_IMG")"

  echo "Booting VM overlay on 127.0.0.1:${SSH_PORT}..."
  qemu-system-x86_64 \
    -enable-kvm \
    -m "$MEMORY" \
    -smp 1 \
    -drive "file=$OVERLAY_IMG,if=virtio,format=qcow2" \
    -netdev "user,id=net0,hostfwd=tcp::${SSH_PORT}-:22" \
    -device virtio-net-pci,netdev=net0 \
    -display none \
    -daemonize \
    -pidfile "$PID_FILE"

  echo "Waiting for SSH on port ${SSH_PORT}..."
  for _ in $(seq 1 60); do
    if bash -c "exec 3<>/dev/tcp/127.0.0.1/${SSH_PORT}" 2>/dev/null; then
      echo "VM is ready. Connect with:"
      echo "  ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o PubkeyAuthentication=no -p ${SSH_PORT} vagrant@127.0.0.1"
      return 0
    fi
    sleep 2
  done

  echo "Timed out waiting for SSH on port ${SSH_PORT}." >&2
  exit 1
}

case "$MODE" in
  all)
    stop_vm
    build_image
    start_vm
    ;;
  build)
    stop_vm
    build_image
    ;;
  run)
    start_vm
    ;;
  stop)
    stop_vm
    echo "VM stopped."
    ;;
  *)
    echo "Usage: $0 [all|build|run|stop]" >&2
    exit 1
    ;;
esac
