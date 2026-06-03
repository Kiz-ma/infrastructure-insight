#!/bin/bash

export DEBIAN_FRONTEND=noninteractive

# Install chrony for better time sync in VMs
apt-get update -y
apt-get install -y software-properties-common at ufw unattended-upgrades fail2ban chrony
add-apt-repository -y universe

# Force a sync immediately
chronyc -a makestep

cat <<EOF | sudo tee -a /etc/hosts
192.168.56.11 web01
192.168.56.12 web02
192.168.56.13 app01
192.168.56.14 backup01
EOF

# Ensure vagrant has passwordless sudo for automation
echo "vagrant ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/vagrant
chmod 0440 /etc/sudoers.d/vagrant

# Create devops user
if ! id -u devops >/dev/null 2>&1; then
    useradd -m -s /bin/bash devops
    usermod -aG sudo devops
    # Add devops to vagrant group for shared folder access
    usermod -aG vagrant devops
    # Ensure devops is ready
    echo "Infrastructure complete: User 'devops' is ready for action."
fi

# Set default password for devops (applied on every provision to ensure it's set)
echo "devops:devops" | chpasswd

# SSH policy: devops needs a password for sudo, vagrant remains passwordless for automation
# Deploy clean base sudoers file
cp /vagrant/configs/sudoers /etc/sudoers
chmod 0440 /etc/sudoers

# Nuclear cleanup of custom rules, then recreate only what we need
rm -f /etc/sudoers.d/*
echo "vagrant ALL=(ALL) NOPASSWD:ALL" > /etc/sudoers.d/vagrant
echo "devops ALL=(ALL) ALL" > /etc/sudoers.d/devops
echo "devops ALL=(ALL) NOPASSWD: /usr/bin/tar, /bin/tar" >> /etc/sudoers.d/devops

chmod 0440 /etc/sudoers.d/vagrant /etc/sudoers.d/devops

# Copy the ssh keys from the vagrant user to the devops user to redirect vagrant login to devops
mkdir -p /home/devops/.ssh
chmod 700 /home/devops/.ssh
cp /home/vagrant/.ssh/authorized_keys /home/devops/.ssh/authorized_keys
chown -R devops:devops /home/devops/.ssh
chmod 600 /home/devops/.ssh/authorized_keys

# Global firewall setup
ufw default deny incoming
ufw allow 22/tcp
ufw --force enable

# UMASK setup
sed -i 's/^UMASK.*/UMASK 027/' /etc/login.defs
if grep -q "umask" /etc/profile; then
    sed -i 's/^umask.*/umask 027/' /etc/profile
else
    echo "umask 027" >> /etc/profile
fi

## Security updates setup
cp /vagrant/configs/20auto-upgrades /etc/apt/apt.conf.d/20auto-upgrades

# Disable ipv6
sysctl -p /etc/sysctl.d/99-disable-ipv6.conf 2>/dev/null || true
cp /vagrant/configs/99-disable-ipv6.conf /etc/sysctl.d/99-disable-ipv6.conf
sysctl -p /etc/sysctl.d/99-disable-ipv6.conf

# Fail2Ban setup
cp /vagrant/configs/fail2ban-jail.local /etc/fail2ban/jail.local
systemctl restart fail2ban