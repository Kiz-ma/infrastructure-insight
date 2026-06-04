#!/usr/bin/env bash
set -euo pipefail

source /vagrant/provision/common.sh

# Apply SSH Hardening
rm -rf /etc/ssh/sshd_config.d/*
cp /vagrant/configs/sshd_config /etc/ssh/sshd_config

systemctl restart ssh

# UFW Firewall
log "Configuring UFW Firewall for Load Balancer"

ufw_allow_rules \
  '22/tcp' \
  '80/tcp' \
  'from 192.168.56.11 to any port 19999' \
  'from 192.168.56.12 to any port 19999' \
  'from 192.168.56.13 to any port 19999' \
  'from 192.168.56.10 to any port 19999' \
  'from 192.168.56.14 to any port 19999' \
  'from 192.168.56.1 to any port 19999'

# Clean up
rm -f /tmp/vagrant-shell

## KILL VAGRANT USER
# usermod -L vagrant
# usermod -s /usr/sbin/nologin vagrant