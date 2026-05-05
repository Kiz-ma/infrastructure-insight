#!/bin/bash
export DEBIAN_FRONTEND=noninteractive

# Apply SSH Hardening
rm -rf /etc/ssh/sshd_config.d/*
cp /vagrant/configs/sshd_config /etc/ssh/sshd_config

# Add MFA requirement for lb01
cat <<EOF >> /etc/ssh/sshd_config
Match User devops
    AuthenticationMethods publickey,keyboard-interactive
    KbdInteractiveAuthentication yes
EOF

cp /vagrant/configs/sshd_PAM /etc/pam.d/sshd
systemctl restart ssh

# UFW Firewall & NAT
echo "Configuring UFW Firewall for Load Balancer..."
# Essential for VPN and SSH routing
sysctl -w net.ipv4.ip_forward=1
echo "net.ipv4.ip_forward=1" >> /etc/sysctl.conf

INT_IFACE=$(ip -o addr show to 192.168.56.0/24 | awk '{print $2}')
sed -i '/\*nat/,/COMMIT/d' /etc/ufw/before.rules
cat <<EOF >> /etc/ufw/before.rules
*nat
:POSTROUTING ACCEPT [0:0]
-A POSTROUTING -s 10.8.0.0/24 -o $INT_IFACE -j MASQUERADE
COMMIT
EOF

ufw default deny incoming
ufw default allow outgoing
ufw allow 22/tcp
ufw allow 80/tcp
ufw allow 1194/udp
ufw allow from 192.168.56.10 to any port 19999
ufw allow from 192.168.56.11 to any port 19999
ufw allow from 192.168.56.12 to any port 19999
ufw allow from 192.168.56.13 to any port 19999
ufw allow from 10.8.0.0/24 to any port 22
ufw allow from 10.8.0.0/24 to any port 80
ufw allow from 10.8.0.0/24 to any port 19999
ufw allow from 10.0.2.2

ufw --force enable

# Clean up
rm -f /tmp/vagrant-shell

## KILL VAGRANT USER
usermod -L vagrant
usermod -s /usr/sbin/nologin vagrant