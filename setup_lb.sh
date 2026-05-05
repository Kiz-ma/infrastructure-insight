#!/bin/bash

export DEBIAN_FRONTEND=noninteractive

# Install HAProxy and monitoring tools
apt-get update -y
apt-get install -y haproxy netdata uuid-runtime openvpn easy-rsa libpam-google-authenticator
apt-get purge -y nginx nginx-common nginx-full
apt-get autoremove -y

# Setup HAProxy
echo "Deploying HAProxy configuration..."
cp /vagrant/configs/haproxy.cfg /etc/haproxy/haproxy.cfg
systemctl restart haproxy

# SSH setup
sudo -u devops bash <<EOF
if [ ! -f /home/devops/.ssh/id_ed25519 ]; then
    ssh-keygen -t ed25519 -N "" -f /home/devops/.ssh/id_ed25519
fi
cp /home/devops/.ssh/id_ed25519.pub /vagrant/lb_key.pub
EOF

cat <<EOF > /home/devops/.ssh/config
Host 192.168.56.*
    StrictHostKeyChecking no
    UserKnownHostsFile /dev/null
EOF
chown devops:devops /home/devops/.ssh/config

if [ ! -f /home/devops/.google_authenticator ]; then
    echo "Generating Google Authenticator secret for devops user..."
    if [ -f /usr/bin/google-authenticator ]; then
        echo "y" | sudo -u devops /usr/bin/google-authenticator -t -f -d -w 17 -q
        
        if [ -f /home/devops/.google_authenticator ]; then
            echo "----------------------------------------------------------------"
            echo "GOOGLE AUTHENTICATOR SETUP FOR DEVOPS USER:"
            echo "Secret key: $(head -n 1 /home/devops/.google_authenticator)"
            echo "Emergency scratch codes are:"
            sed -n '2,6p' /home/devops/.google_authenticator
            echo "----------------------------------------------------------------"
        else
            echo "ERROR: Failed to create .google_authenticator file"
        fi
    else
        echo "ERROR: google-authenticator binary not found!"
    fi
fi

# VPN Key Generation
if [ ! -f /etc/openvpn/server.key ]; then
    make-cadir /etc/openvpn/easy-rsa
    cd /etc/openvpn/easy-rsa
    export EASYRSA_BATCH=1
    ./easyrsa init-pki
    ./easyrsa build-ca nopass
    ./easyrsa gen-req server nopass
    ./easyrsa sign-req server server
    ./easyrsa gen-dh
    openvpn --genkey --secret ta.key
    ./easyrsa gen-req client1 nopass
    ./easyrsa sign-req client client1
    cp pki/ca.crt pki/issued/server.crt pki/private/server.key pki/dh.pem ta.key /etc/openvpn/
fi

# Build from configs
cp /vagrant/configs/openvpn-server.conf /etc/openvpn/server.conf
systemctl start openvpn@server
systemctl enable openvpn@server

# Create client OVPN file
{
    cat /vagrant/configs/openvpn-client-template.txt
    echo "<ca>"
    cat /etc/openvpn/ca.crt
    echo "</ca>"
    echo "<cert>"
    cat /etc/openvpn/easy-rsa/pki/issued/client1.crt
    echo "</cert>"
    echo "<key>"
    cat /etc/openvpn/easy-rsa/pki/private/client1.key
    echo "</key>"
    echo "<tls-auth>"
    cat /etc/openvpn/ta.key
    echo "</tls-auth>"
} > /vagrant/client1.ovpn
chmod 600 /vagrant/client1.ovpn

# Netdata setup
mkdir -p /etc/netdata

# Handle API Key
if [ ! -f /vagrant/netdata_api_key.txt ]; then
    uuidgen > /vagrant/netdata_api_key.txt
    chmod 600 /vagrant/netdata_api_key.txt
fi
NETDATA_API_KEY=$(cat /vagrant/netdata_api_key.txt | tr -d '\r\n')

# Netdata configs
cp /vagrant/configs/netdata.conf /etc/netdata/netdata.conf
cp /vagrant/configs/netdata-stream-parent.conf /etc/netdata/stream.conf
sed -i "s/API_KEY_PLACEHOLDER/${NETDATA_API_KEY}/g" /etc/netdata/stream.conf

chown netdata:netdata /etc/netdata/stream.conf
chmod 640 /etc/netdata/stream.conf
systemctl restart netdata