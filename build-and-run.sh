#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKER_DIR="$SCRIPT_DIR/packer"
OUT_DIR="$PACKER_DIR/output-debian-target"
BASE_IMG="$OUT_DIR/debian_target.qcow2"
OVERLAY_IMG="$OUT_DIR/debian_target.disk.qcow2"
PID_FILE="$OUT_DIR/test-vm.pid"

MEMORY="${MEMORY:-2048}"
SSH_PORT="${SSH_PORT:-2222}"
APP_PORT="${APP_PORT:-5000}"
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
  packer validate -var="memory=$MEMORY" -var="output_directory=/tmp/packer-validate-tmp" .
  packer build -force -var="memory=$MEMORY" .
}

prepare_overlay() {
  if [ ! -f "$BASE_IMG" ]; then
    echo "Base image not found at $BASE_IMG. Run './build-and-run.sh build' first." >&2
    exit 1
  fi

  stop_vm

  cd "$OUT_DIR"
  rm -f "$OVERLAY_IMG"
  qemu-img create -f qcow2 -F qcow2 -b "$(basename "$BASE_IMG")" "$(basename "$OVERLAY_IMG")"
}

connect_vm() {
  echo "Portal URL: http://127.0.0.1:${APP_PORT}"
  echo "Opening VM terminal (password: Group10)..."
  ssh -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o PubkeyAuthentication=no \
    -p "${SSH_PORT}" vagrant@127.0.0.1
}

start_vm() {
  prepare_overlay

  echo "Booting VM overlay (SSH: ${SSH_PORT}, Portal: ${APP_PORT})..."
  qemu-system-x86_64 \
    -enable-kvm \
    -m "$MEMORY" \
    -smp 1 \
    -drive "file=$OVERLAY_IMG,if=virtio,format=qcow2" \
    -netdev "user,id=net0,hostfwd=tcp::${SSH_PORT}-:22,hostfwd=tcp::${APP_PORT}-:5000" \
    -device virtio-net-pci,netdev=net0 \
    -display none \
    -daemonize \
    -pidfile "$PID_FILE"

  echo "Waiting for VM to boot..."
  for _ in $(seq 1 60); do
    if bash -c "exec 3<>/dev/tcp/127.0.0.1/${SSH_PORT}" 2>/dev/null; then
      connect_vm
      return 0
    fi
    sleep 2
  done

  echo "Timed out waiting for VM on port ${SSH_PORT}." >&2
  exit 1
}

start_vm_window() {
  prepare_overlay

  echo "Opening QEMU console window (Portal: http://127.0.0.1:${APP_PORT})..."
  qemu-system-x86_64 \
    -enable-kvm \
    -m "$MEMORY" \
    -smp 1 \
    -drive "file=$OVERLAY_IMG,if=virtio,format=qcow2" \
    -netdev "user,id=net0,hostfwd=tcp::${SSH_PORT}-:22,hostfwd=tcp::${APP_PORT}-:5000" \
    -device virtio-net-pci,netdev=net0 \
    -display default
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
  window)
    start_vm_window
    ;;
  ssh)
    connect_vm
    ;;
  stop)
    stop_vm
    echo "VM stopped."
    ;;
  *)
    echo "Usage: $0 [all|build|run|window|ssh|stop]" >&2
    exit 1
    ;;
esac
