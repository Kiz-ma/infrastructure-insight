#!/bin/bash

export DEBIAN_FRONTEND=noninteractive

# Install requirements
apt-get update -y
apt-get install -y netdata docker.io uuid-runtime

# Start and enable Docker daemon
systemctl enable --now docker
usermod -aG docker devops

if systemctl is-active --quiet myapp; then
    systemctl stop myapp
    systemctl disable myapp
fi
rm -f /etc/systemd/system/myapp.service
systemctl daemon-reload

# SSH setup
sudo -u devops bash <<EOF
mkdir -p /home/devops/.ssh
chmod 700 /home/devops/.ssh
# Wait for key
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
# Allow requests from web servers to FastAPI (Port 8000)
ufw allow from 192.168.56.11 to any port 8000
ufw allow from 192.168.56.12 to any port 8000
# Allow inbound Netdata metrics streaming from web nodes
ufw allow 19999/tcp
ufw --force enable

# Netdata parent setup
# Generate a unique API key for the cluster if it doesn't exist yet
if [ -f /vagrant/netdata_api_key.txt ]; then
    NETDATA_API_KEY=$(cat /vagrant/netdata_api_key.txt | tr -d '\r\n')
    echo "$NETDATA_API_KEY" > /etc/netdata/netdata_api_key.txt
elif [ ! -f /etc/netdata/netdata_api_key.txt ]; then
    NETDATA_API_KEY=$(uuidgen)
    echo "$NETDATA_API_KEY" > /etc/netdata/netdata_api_key.txt
    cp /etc/netdata/netdata_api_key.txt /vagrant/netdata_api_key.txt
fi

# Apply the Parent stream configuration
cp /vagrant/configs/netdata-stream-parent.conf /etc/netdata/stream.conf
chown netdata:netdata /etc/netdata/stream.conf
chmod 644 /etc/netdata/stream.conf

systemctl restart netdata
echo "Netdata Parent Hub Operational!"

# Docker Backend App Build and Run
cd /vagrant/app/backend

# Clean up stale containers from previous runs
docker rm -f backend-app 2>/dev/null || true

# Build and execute the containerized FastAPI application
docker build -t infra-backend .
# Prefer the primary private network address (eth1) for SERVER_IP; fall back to hostname -I
SERVER_IP="$(ip -4 addr show dev eth1 2>/dev/null | grep -oP '(?<=inet\s)\d+(?:\.\d+){3}' || hostname -I | awk '{print $1}')"
docker run -d --name backend-app \
    --network host \
    -e SERVER_IP="$SERVER_IP" \
    infra-backend

echo "Success: Containerized FastAPI Backend is deployed!"