#!/usr/bin/env bash
set -euo pipefail

source /vagrant/provision/common.sh

install_packages netdata docker.io ufw
enable_docker

wait_for_file /vagrant/keys/lb_key.pub 30
ensure_ssh_authorized_key devops /vagrant/keys/lb_key.pub

ufw_allow_rules 'from 192.168.56.10 to any port 80'

log "Configuring Netdata child to stream to lb01"
configure_netdata_child /vagrant/configs/netdata-stream-child.conf

log "Building frontend container"
cd /vagrant/app/frontend
cp /vagrant/configs/nginx-container.conf ./nginx-container.conf

docker rm -f frontend-app 2>/dev/null || true

docker build -t infra-frontend .
rm -f ./nginx-container.conf

docker run -d --name frontend-app \
  --hostname "$(hostname)" \
  -e SERVER_NAME="$(hostname)" \
  -p 80:80 infra-frontend

log "Frontend container deployed"