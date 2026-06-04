#!/usr/bin/env bash
set -euo pipefail

source /vagrant/provision/common.sh

install_packages haproxy netdata uuid-runtime
apt-get purge -y nginx nginx-common nginx-full
apt-get autoremove -y

log "Deploying HAProxy configuration"
echo "Deploying HAProxy configuration..."
cp /vagrant/configs/haproxy.cfg /etc/haproxy/haproxy.cfg
systemctl restart haproxy

# SSH setup
sudo -u devops bash <<EOF
if [ ! -f /home/devops/.ssh/id_ed25519 ]; then
    ssh-keygen -t ed25519 -N "" -f /home/devops/.ssh/id_ed25519
fi
cp /home/devops/.ssh/id_ed25519.pub /vagrant/keys/lb_key.pub
cp /home/devops/.ssh/id_ed25519 /vagrant/keys/lb_key
cat /home/devops/.ssh/id_ed25519.pub >> /home/devops/.ssh/authorized_keys
sort -u /home/devops/.ssh/authorized_keys -o /home/devops/.ssh/authorized_keys
chmod 600 /home/devops/.ssh/authorized_keys
EOF

cat <<EOF > /home/devops/.ssh/config
Host 192.168.56.*
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
EOF
chown devops:devops /home/devops/.ssh/config

# OpenVPN removed: no VPN setup in this deployment

# Netdata setup
mkdir -p /etc/netdata

# Handle API Key
if [ ! -f /vagrant/keys/netdata_api_key.txt ]; then
    uuidgen > /vagrant/keys/netdata_api_key.txt
    chmod 600 /vagrant/keys/netdata_api_key.txt
fi
NETDATA_API_KEY=$(cat /vagrant/keys/netdata_api_key.txt | tr -d '\r\n')

# Netdata configs
cp /vagrant/configs/netdata.conf /etc/netdata/netdata.conf
cp /vagrant/configs/netdata-stream-parent.conf /etc/netdata/stream.conf
sed -i "s/API_KEY_PLACEHOLDER/${NETDATA_API_KEY}/g" /etc/netdata/stream.conf

chown netdata:netdata /etc/netdata/stream.conf
chmod 640 /etc/netdata/stream.conf
systemctl restart netdata