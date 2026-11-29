#!/bin/bash
set -euo pipefail

# Must run last: removes passwordless sudo after provisioning finishes
if id "vagrant" >/dev/null 2>&1; then
  chown -R vagrant:vagrant /home/vagrant/
  rm -f /etc/sudoers.d/vagrant
fi
