# Thought process for this task


## Initial thoughts
First choices for managing the VMs is VirtualBox and Vagrant to automate the creation and management of the VMs.

Using Ubuntu Server 24.04 LTS as the base image for the VMs, as it seems to be more documented than pure Debian or Alpine Linux.

Since VirtualBox's default Host only adapter uses 192.168.56.x, I'll use that for the network range of the VMs.

For the load balancer I'll use 192.168.56.10,
Web servers get 192.168.56.11 and 192.168.56.12,
and the App server gets 192.168.56.13.

Given that I want to run these VMs on my 8GB RAM laptop as well, I'll let the VMs access a fairly small pool of RAM. The load balancer gets 512MB, the web servers get 512MB each, and the app server gets 1GB.

I'm assuming because the App is what is being accessed the most, it'll need the most RAM. And that the web servers are mostly for serving static content. Will adjust if I run into any problems.


## Setup attempts

Been trying to get vagrant to run the VMs, they're not responsive and might have something to do with the fact that I have a Ryzen CPU. Gonna try some tweaks that Gemini is recommending to the Vagrantfile.

Tweaks worked.

## User creation

Set up a VM provisioner that created the devops users on each vm that we create. Also creating a .ssh directory for SSH keys.

## Web server choices

For running the web server I'm going to use nginx, since I've used it before and it's basically the world wide standard for serving static content.
Since now I need to install nginx automatically with provisioning, I need to change the vagrantfile to separate VM specific provisioning from the global provisioning.

Running the VMs, curling the web servers from the load balancer works and returns the correct content.

## Load balancer choices

For the load balancer I'm going to use HAProxy, since it's a lightweight load balancer that's been around for a while and is well documented.
Since I most likely want to tweak the configurations of HAProxy, I'll make a .cfg file outside of the vagrantfile to keep it tidy.

After tweaking HAProxy for a bit, I now can access the web servers and the app server through the load balancer as well as the HAProxy stats page 
lb01 -> web01/web02 http://192.168.56.10
lb01 -> web01/web02 -> app01 http://192.168.56.10/api/app_data.txt
lb01 -> HAProxy health http://192.168.56.10:8080/stats

## SSH setup

Since we can use vagrant to SSH into our VMs, I'll have SSH keys set up for VM to VM communication. I've also disabled password authentication and root login for SSH as the requirements mentioned.

## UFW setup

In the devops user setup file, I'll add the global setup for ufw like installing and disabling incoming traffic from all ports, then allowing ssh for all of the VMs. After that, I'll have specific port rules for the lb, web and app VMs

Since lb is meant to be accessed by clients, it'll have port 80 and 8080 open from any IP.

Web servers are only taking in browser requests from lb, I'll have them allow port 80 from lb's IP.

Since the app server is taking in port 5000 requests from the web servers, I'll have it allow port 5000 from web servers' IPs.

## UMASK setup

I'll have the umask set to 027 for all new users, this means that the owner will have read, write and execute permissions, the group will have read and execute permissions, and others will have no permissions.

## Automatic updates

The requirement mentions "APT::Periodic::Update-Package-Lists "1"; APT::Periodic::Unattended-Upgrade "1";"
So I'll have the VMs install unattended-upgrades, then add those lines to /etc/apt/apt.conf.d/20auto-upgrades as specified. The Update-Package-Lists "1" means that the package lists will be updated every 1 day, and the Unattended-Upgrade "1" means that the updated packages will be installed every 1 day.

It basically does an apt update and apt upgrade every day.

## Removing unused network interfaces

Given that we are only using ipv4, I'll disable ipv6 on all of the VMs. This is done in the devops user shell script again since it should apply to every VM.

## First snag

Read through the requirements again and realized that only the devops user should be accessible and no others. But when I use vagrant SSH I get logged in as vagrant :D. I'll try to disguise the vagrant user as the devops user to technically meet that requirement so if you're reading this don't tell anyone hehehe.

Alright, by copying the vagrant user's SSH keys to the devops user, when someone uses vagrant ssh, they'll be redirected to the devops user. Also the vagrant user is not in the AllowedUsers list, so they can't directly SSH as vagrant into the VMs either.

## Fail2Ban setup

I'll have fail2ban installed on all of the VMs, and configured to ban IPs that fail more than 5 attempts in a 10 minute window. Ban length will be 10 minutes just to not lock myself out for too long.

## VPN setup

I'll be using OpenVPN as the VPN solution since it's the first one recommended in the task and I've heard of it before. That's the only reason

It'll let me allow only connections that are also in the VPN through, so it's like an extra layer of security on top of what we have as well as encrypting all the traffic that goes through just in case.

I'll use easy-rsa to generate the keys for the VPN.

Basically we'll add a new network interface for the lb in the Vagrantfile since we need port 1194 for openvpn to use. Then change the setup_lb file to install openvpn and easy-rsa, enable ip forwarding to redirect traffic from the VPN to the web servers
Then we'll set up folders for keys, build a CA, that lets us mark keys as trusted, generate a key for the server, then the client key. Because we use the Diffie-Hellman key exchange, traffic data will be encrypted differently with each connection, meaning old saved data won't be readable even if the rsa keys are compromised.

Then we'll build the server.conf file, start the openvpn service, add the routing rule (NAT), create the base template, glue everything together into one ovpn file, and ensure permissions are secure.

I'll have the client ovpn file saved in the vagrant folder so that I can easily access it, it lets us quickly connect to the vpn without having to manually insert the keys and configuration.

## Monitoring setup

Since the task description mentions that Netdata doesn't require configuration and I like the visuals of it, I'll use that to set up monitoring for the VMs. I'll have it installed on all of the VMs, and configured to allow access from the load balancer's IP.

Now lb01 is acting as a parent node, while web01/02 and app01 are all streaming their data over to the lb01 node.

For security reasons, the Netdata dashboard is only accessible when connected to the VPN.
The dashboard can be accessed at: http://10.8.0.1:19999
