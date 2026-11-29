# Load QEMU plugin
# https://github.com/hashicorp/packer-plugin-qemu

packer {
  required_plugins {
    qemu = {
      version = ">= 1.0.10"
      source  = "github.com/hashicorp/qemu"
    }
  }
}
