#!/bin/bash
export DEBIAN_FRONTEND=noninteractive

# Apply SSH Hardening
rm -rf /etc/ssh/sshd_config.d/*
cp /vagrant/configs/sshd_config /etc/ssh/sshd_config
# cp /vagrant/configs/sshd_PAM /etc/pam.d/sshd
systemctl restart ssh

# UFW Firewall
echo "Configuring UFW Firewall..."
ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow from 192.168.56.10 to any port 19999
ufw allow from 192.168.56.11 to any port 19999
ufw allow from 192.168.56.12 to any port 19999
ufw allow from 192.168.56.13 to any port 19999
ufw allow from 10.8.0.0/24 to any port 22
ufw allow from 10.0.2.2
ufw allow from 192.168.56.10 to any port 80
ufw allow from 10.8.0.0/24 to any port 80
ufw allow from 192.168.56.11 to any port 8000
ufw allow from 192.168.56.12 to any port 8000
ufw --force enable

# Clean up
rm -f /tmp/vagrant-shell

## KILL VAGRANT USER
# usermod -L vagrant
# usermod -s /usr/sbin/nologin vagrant