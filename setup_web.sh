#!/bin/bash

export DEBIAN_FRONTEND=noninteractive

apt-get update -y
apt-get install -y netdata docker.io

# Start and enable Docker daemon
systemctl enable --now docker
# Allow your devops user to run docker commands without sudo
usermod -aG docker devops

# SSH setup
sudo -u devops bash <<EOF
mkdir -p /home/devops/.ssh
chmod 700 /home/devops/.ssh
# Wait for the LB to drop the key
for i in {1..10}; do
    if [ -f /vagrant/lb_key.pub ]; then
        cat /vagrant/lb_key.pub >> /home/devops/.ssh/authorized_keys
        break
    fi
    sleep 1
done
sort -u /home/devops/.ssh/authorized_keys -o /home/devops/.ssh/authorized_keys
chmod 600 /home/devops/.ssh/authorized_keys
EOF

# Firewall setup
ufw allow from 192.168.56.10 to any port 80
ufw --force enable

# Netdata setup
while [ -z "$NETDATA_API_KEY" ]; do
    if [ -f /vagrant/netdata_api_key.txt ]; then
        NETDATA_API_KEY=$(cat /vagrant/netdata_api_key.txt | tr -d '\r\n')
    else
        NETDATA_API_KEY=$(ssh -o StrictHostKeyChecking=no devops@192.168.56.10 "cat /etc/netdata/netdata_api_key.txt" 2>/dev/null | tr -d '\r\n')
    fi
    [ -z "$NETDATA_API_KEY" ] && sleep 5
done

# Reset identity to avoid Netdata collisions
systemctl stop netdata
rm -f /etc/machine-id /var/lib/dbus/machine-id
dbus-uuidgen --ensure=/etc/machine-id
find /var/lib/netdata -name "*unique.id*" -delete

# Apply configs
cp /vagrant/configs/netdata-stream-child.conf /etc/netdata/stream.conf
sed -i "s/API_KEY_PLACEHOLDER/${NETDATA_API_KEY}/g" /etc/netdata/stream.conf
chown netdata:netdata /etc/netdata/stream.conf
chmod 644 /etc/netdata/stream.conf

systemctl start netdata

# Verify connection
MAX_RETRIES=15
COUNT=0
while ! ss -ant | grep "192.168.56.10:19999" | grep "ESTAB" >/dev/null; do
    if [ $COUNT -ge $MAX_RETRIES ]; then
        echo "Stream handshake failed. Logs:"
        tail -n 20 /var/log/netdata/error.log
        exit 1
    fi
    [ $COUNT -eq 5 ] && systemctl restart netdata
    sleep 2
    ((COUNT++))
done
echo "Success: Streaming to Parent!"

# Docker setup
cp /vagrant/configs/nginx-container.conf /vagrant/app/frontend/nginx-container.conf
cd /vagrant/app/frontend

# Clean up any existing stale containers if running a reprovision
docker rm -f frontend-app 2>/dev/null || true

# Build and run the React container
docker build -t infra-frontend .
rm -f nginx-container.conf

docker run -d --name frontend-app \
  --hostname $(hostname) \
  -e SERVER_NAME=$(hostname) \
  -p 80:80 infra-frontend