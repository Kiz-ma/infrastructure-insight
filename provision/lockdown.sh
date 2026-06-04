#!/usr/bin/env bash
set -euo pipefail

source /vagrant/provision/common.sh

# Apply SSH Hardening
rm -rf /etc/ssh/sshd_config.d/*
cp /vagrant/configs/sshd_config /etc/ssh/sshd_config
# cp /vagrant/configs/sshd_PAM /etc/pam.d/sshd
systemctl restart ssh

log "Configuring UFW Firewall"
ufw_allow_rules \
  '22/tcp' \
  'from 192.168.56.10 to any port 19999'

# Clean up
rm -f /tmp/vagrant-shell

## KILL VAGRANT USER
# usermod -L vagrant
# usermod -s /usr/sbin/nologin vagrant