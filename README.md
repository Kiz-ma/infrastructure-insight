# Server Sorcery 101

Quick setup guide for anyone that wants to deploy this on their own host

## Prerequisites

- Vagrant
- VirtualBox
- OpenVPN Client

## Setup

Boot up the VMs with Vagrant
```bash
vagrant up
```

Once lb01 has generated its client.ovpn file, import it into your OpenVPN client / Network manager if the host machine is running Linux.

During setup, you will see an output similar to this from lb01:

```
----------------------------------------------------------------
GOOGLE AUTHENTICATOR SETUP FOR DEVOPS USER:
Secret key: XXXXXXXXXX
Emergency codes are stored in /home/devops/.google_authenticator
----------------------------------------------------------------
```

This Secret key can be used in the Google Authenticator app to set up a 2FA token for the `devops` user on lb01.

Once app01 if finished deploying and you are connected to the VPN, you can access the services via the following URLs:

- http://10.8.0.1 (lb01 serving nginx from web01/02)
- http://10.8.0.1:19999 (lb01 netdata dashboard with info from all VMs)
- http://10.8.0.1:8080 (haproxy stats page from lb01)

## SSHing into machines
After setting the machines up, you can SSH into them with OpenSSH like so:
```bash
ssh -i .\.vagrant\machines\MACHINE_NAME\virtualbox\private_key devops@MACHINE_IP
```

For convenience I've also kept the vagrant user with a password of "vagrant" available for quicker access.

```bash
vagrant ssh MACHINE_NAME
```

# System Architecture

The cluster consists of 4 nodes running Ubuntu 24.04, providing a secure, load-balanced web service.

## VM Relationships

lb01 - Handles splitting web traffic between web01 and web02 using HAProxy, provides a single entry point into the network and also a parent netdata node.

web01/web02 - Serves the static website content using nginx, sends requests to /api/ to app01. Streams netdata metrics to lb01.

app01 - Runs a python HTTP server that exposes the contents of /home/devops/ through GET requests. Also streams netdata metrics to lb01.

## UFW setup

All nodes have a **Default Deny Incoming** policy. Below are the specific rules allowed for each machine:

### **Global Rules (All VMs)**
Applied via lockdown.sh to ensure cluster connectivity and management:
*   **SSH (22/TCP):** ALLOW from Anywhere (for management access).
*   **Vagrant Host (10.0.2.2):** ALLOW from the VirtualBox NAT gateway (ensures `vagrant ssh` and shared folders work).
*   **Netdata (19999):** ALLOW from all internal IPs (`192.168.56.10-13`) for metrics streaming.
### **Node-Specific Rules**
#### **lb01 (Load Balancer)**
*   **OpenVPN (1194/UDP):** ALLOW from Anywhere (External tunnel entry).
*   **Web Traffic (80/TCP):** ALLOW from `10.8.0.0/24`.
*   **HAProxy Stats (8080/TCP):** ALLOW from `10.8.0.0/24`.
*   **Netdata (19999/TCP):** ALLOW from `10.8.0.0/24`.
#### **web01 & web02 (Web Servers)**
*   **HTTP (80/TCP):** ALLOW from **`192.168.56.10`** (Requests from LB).
#### **app01 (API Server)**
*   **API (5000/TCP):** ALLOW from **`192.168.56.11`** and **`192.168.56.12`** (Requests from Web Servers).

## Network Map
| Node | Internal IP (Private) | VPN IP (lb01 only) | Primary Service |
| :--- | :--- | :--- | :--- |
| **lb01** | `192.168.56.10` | `10.8.0.1` | HAProxy / OpenVPN / Netdata (Parent) |
| **web01** | `192.168.56.11` | N/A | Nginx |
| **web02** | `192.168.56.12` | N/A | Nginx |
| **app01** | `192.168.56.13` | N/A | Python API (Port 5000) |