#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive

log() {
  echo "[provision] $*"
}

install_packages() {
  if [ "$#" -eq 0 ]; then
    return
  fi
  log "Installing packages: $*"
  apt-get update -y
  apt-get install -y "$@"
}

enable_docker() {
  log "Enabling Docker and giving devops access"
  systemctl enable --now docker
  if id -u devops >/dev/null 2>&1; then
    usermod -aG docker devops || true
  fi
}

ensure_user_in_group() {
  local group="$1"
  local user="$2"
  if id -nG "$user" | grep -qw "$group"; then
    log "User '$user' is already in group '$group'"
  else
    log "Adding user '$user' to group '$group'"
    usermod -aG "$group" "$user"
  fi
}

ensure_ssh_authorized_key() {
  local user="$1"
  local key_file="$2"

  log "Ensuring SSH authorized key for user '$user' from '$key_file'"
  mkdir -p "/home/$user/.ssh"
  chmod 700 "/home/$user/.ssh"

  if [ -f "$key_file" ]; then
    cat "$key_file" >> "/home/$user/.ssh/authorized_keys"
    sort -u "/home/$user/.ssh/authorized_keys" -o "/home/$user/.ssh/authorized_keys" || true
    chmod 600 "/home/$user/.ssh/authorized_keys"
    chown -R "$user:$user" "/home/$user/.ssh"
  else
    log "Warning: SSH key file '$key_file' does not exist yet"
  fi
}

wait_for_file() {
  local path="$1"
  local retries=${2:-30}
  local count=0

  while [ ! -f "$path" ]; do
    if [ "$count" -ge "$retries" ]; then
      log "Timed out waiting for $path"
      return 1
    fi
    sleep 1
    count=$((count + 1))
  done
  return 0
}

ufw_allow_rules() {
  ufw default deny incoming
  ufw default allow outgoing
  for rule in "$@"; do
    log "Adding UFW rule: $rule"
    ufw allow $rule
  done
  ufw --force enable
}

get_netdata_api_key() {
  local local_key="/vagrant/keys/netdata_api_key.txt"
  if [ -f "$local_key" ]; then
    cat "$local_key" | tr -d '\r\n'
    return 0
  fi

  if command -v ssh >/dev/null 2>&1; then
    ssh -o StrictHostKeyChecking=no devops@192.168.56.10 "cat /etc/netdata/netdata_api_key.txt" 2>/dev/null | tr -d '\r\n'
    return 0
  fi

  return 1
}

configure_netdata_child() {
  local config_source="$1"
  local api_key

  api_key=$(get_netdata_api_key)
  if [ -z "$api_key" ]; then
    log "Failed to read Netdata API key"
    return 1
  fi

  cp "$config_source" /etc/netdata/stream.conf
  sed -i "s/API_KEY_PLACEHOLDER/${api_key}/g" /etc/netdata/stream.conf
  chown netdata:netdata /etc/netdata/stream.conf
  chmod 644 /etc/netdata/stream.conf
  systemctl restart netdata
}

configure_netdata_parent() {
  cp /vagrant/configs/netdata-stream-parent.conf /etc/netdata/stream.conf
  chown netdata:netdata /etc/netdata/stream.conf
  chmod 644 /etc/netdata/stream.conf
  systemctl restart netdata
}
