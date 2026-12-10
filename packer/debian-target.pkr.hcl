variable "iso_url" {
  type    = string
  default = "https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/debian-13.8.0-amd64-netinst.iso"
}

variable "iso_checksum" {
  type    = string
  default = "file:https://cdimage.debian.org/debian-cd/current/amd64/iso-cd/SHA256SUMS"
}

variable "ssh_password" {
  type    = string
  default = "Group10"
}

variable "output_directory" {
  type    = string
  default = "output-debian-target"
}

variable "memory" {
  type    = number
  default = 2048
}

source "qemu" "debian-target" {
  iso_url          = var.iso_url
  iso_checksum     = var.iso_checksum
  output_directory = var.output_directory
  shutdown_command = "echo '${var.ssh_password}' | sudo -S /sbin/shutdown -hP now"
  disk_size        = "12000M"
  format           = "qcow2"
  cpus             = 1
  memory           = var.memory
  accelerator      = "kvm"
  http_directory   = "http"
  http_port_min    = 9000
  http_port_max    = 9010
  ssh_username     = "vagrant"
  ssh_password     = var.ssh_password
  ssh_timeout      = "40m"
  host_port_min    = 2000
  host_port_max    = 2010
  vm_name          = "debian_target.qcow2"
  net_device       = "virtio-net"
  disk_interface   = "virtio"
  boot_wait        = "5s"
  headless         = true
  boot_command = [
    "<esc><wait>",
    "install ",
    "auto=true ",
    "priority=critical ",
    "preseed/url=http://{{ .HTTPIP }}:{{ .HTTPPort }}/preseed.cfg ",
    "netcfg/get_hostname=debian-target ",
    "netcfg/get_domain=suaseclab.local ",
    "netcfg/dhcp_timeout=60 ",
    "fb=false ",
    "<enter>"
  ]
}

build {
  sources = ["source.qemu.debian-target"]

  provisioner "file" {
    source      = "../app"
    destination = "/tmp/app"
  }

  provisioner "file" {
    source      = "../docker"
    destination = "/tmp/docker"
  }

  provisioner "shell" {
    environment_vars = [
      "DEBIAN_FRONTEND=noninteractive",
      "SSH_PASSWORD=${var.ssh_password}"
    ]
    execute_command = "echo '${var.ssh_password}' | sudo -S env {{ .Vars }} {{ .Path }}"
    scripts = [
      "scripts/docker.sh",
      "scripts/scenario.sh",
      "scripts/permissions.sh"
    ]
  }

  # Download generated flags and scenario metadata into the output directory.
  provisioner "file" {
    sources = [
      "/tmp/configuration.json",
      "/tmp/flags.txt"
    ]
    destination = "${var.output_directory}/"
    direction   = "download"
  }

  # Remove exported files from the guest so students cannot read them on the host.
  provisioner "shell" {
    inline = ["rm -f /tmp/flags.txt /tmp/configuration.json"]
  }
}