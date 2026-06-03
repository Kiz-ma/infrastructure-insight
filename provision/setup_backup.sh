#!/usr/bin/env bash
set -euo pipefail

source /vagrant/provision/common.sh

install_packages cron netdata

# SSH Setup: Setup devops SSH config to use the shared lb_key
mkdir -p /home/devops/.ssh
chmod 700 /home/devops/.ssh

wait_for_file /vagrant/keys/lb_key 30
cp /vagrant/keys/lb_key /home/devops/.ssh/id_ed25519
chown devops:devops /home/devops/.ssh/id_ed25519
chmod 600 /home/devops/.ssh/id_ed25519

# Create SSH config for devops user to avoid prompts and use the key
cat <<EOF > /home/devops/.ssh/config
Host 192.168.56.*
    IdentityFile /home/devops/.ssh/id_ed25519
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
EOF
chown devops:devops /home/devops/.ssh/config
chmod 600 /home/devops/.ssh/config

# Create backup directory
mkdir -p /var/backups/infrastructure
chown devops:devops /var/backups/infrastructure
chmod 750 /var/backups/infrastructure

# Copy backup and restore scripts to /usr/local/bin
cp /vagrant/scripts/backup_script.sh /usr/local/bin/backup_script.sh
chmod +x /usr/local/bin/backup_script.sh
chown devops:devops /usr/local/bin/backup_script.sh

cp /vagrant/scripts/restore_to_target.sh /usr/local/bin/restore_to_target.sh
chmod +x /usr/local/bin/restore_to_target.sh
chown devops:devops /usr/local/bin/restore_to_target.sh

# Schedule the weekly backup in cron (Sunday at midnight)
cat <<EOF > /etc/cron.d/backup
0 0 * * 0 devops /usr/local/bin/backup_script.sh > /var/log/backup.log 2>&1
EOF
chmod 644 /etc/cron.d/backup

# Reset identity to avoid Netdata collisions
systemctl stop netdata
rm -f /etc/machine-id /var/lib/dbus/machine-id
dbus-uuidgen --ensure=/etc/machine-id
find /var/lib/netdata -name "*unique.id*" -delete

log "Configuring Netdata child node"
configure_netdata_child /vagrant/configs/netdata-stream-child.conf

echo "Success: Backup Server setup is complete!"
