#!/bin/bash

export DEBIAN_FRONTEND=noninteractive

# Update and install tools
apt-get update -y
apt-get install -y cron netdata

# SSH Setup: Setup devops SSH config to use the shared lb_key
mkdir -p /home/devops/.ssh
chmod 700 /home/devops/.ssh

# Wait for the LB private key to be available
for i in {1..30}; do
    if [ -f /vagrant/lb_key ]; then
        cp /vagrant/lb_key /home/devops/.ssh/id_ed25519
        chown devops:devops /home/devops/.ssh/id_ed25519
        chmod 600 /home/devops/.ssh/id_ed25519
        break
    fi
    sleep 2
done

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
cp /vagrant/configs/backup_script.sh /usr/local/bin/backup_script.sh
chmod +x /usr/local/bin/backup_script.sh
chown devops:devops /usr/local/bin/backup_script.sh

if [ -f /vagrant/configs/restore_script.sh ]; then
    cp /vagrant/configs/restore_script.sh /usr/local/bin/restore_script.sh
    chmod +x /usr/local/bin/restore_script.sh
    chown devops:devops /usr/local/bin/restore_script.sh
fi

# Schedule the weekly backup in cron (Sunday at midnight)
cat <<EOF > /etc/cron.d/backup
0 0 * * 0 devops /usr/local/bin/backup_script.sh > /var/log/backup.log 2>&1
EOF
chmod 644 /etc/cron.d/backup

# Netdata setup (Child node streaming to lb01 parent)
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

echo "Success: Backup Server setup is complete!"
