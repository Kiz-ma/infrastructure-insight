#!/bin/bash

# Install requirements
apt-get update -y
apt-get install -y python3 netdata docker.io

# App data setup
echo "I am the Application Server backend" > /home/devops/app_data.txt
chown devops:devops /home/devops/app_data.txt

# Service setup
cp /vagrant/configs/myapp.service /etc/systemd/system/myapp.service
systemctl daemon-reload
systemctl enable myapp
systemctl start myapp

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
# allow requests from web servers
ufw allow from 192.168.56.11 to any port 5000
ufw allow from 192.168.56.12 to any port 5000
sudo ufw allow from 192.168.56.11 to any port 8000
sudo ufw allow from 192.168.56.12 to any port 8000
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

sudo systemctl enable --now docker
sudo usermod -aG docker devops
