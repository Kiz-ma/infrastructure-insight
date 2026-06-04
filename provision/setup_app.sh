#!/usr/bin/env bash
set -euo pipefail

source /vagrant/provision/common.sh

install_packages netdata docker.io uuid-runtime ufw
enable_docker

if systemctl is-active --quiet myapp; then
    systemctl stop myapp
    systemctl disable myapp
fi
rm -f /etc/systemd/system/myapp.service
systemctl daemon-reload

wait_for_file /vagrant/keys/lb_key.pub 30
ensure_ssh_authorized_key devops /vagrant/keys/lb_key.pub

ufw_allow_rules 'from 192.168.56.11 to any port 8000' 'from 192.168.56.12 to any port 8000' 'from 192.168.56.10 to any port 19999'

if [ -f /vagrant/keys/netdata_api_key.txt ]; then
  NETDATA_API_KEY=$(cat /vagrant/keys/netdata_api_key.txt | tr -d '\r\n')
  echo "$NETDATA_API_KEY" > /etc/netdata/netdata_api_key.txt
elif [ ! -f /etc/netdata/netdata_api_key.txt ]; then
  NETDATA_API_KEY=$(uuidgen)
  echo "$NETDATA_API_KEY" > /etc/netdata/netdata_api_key.txt
  cp /etc/netdata/netdata_api_key.txt /vagrant/keys/netdata_api_key.txt
fi

log "Configuring Netdata parent hub"
configure_netdata_parent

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