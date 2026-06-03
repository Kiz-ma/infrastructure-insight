# Infrastructure Insight

An automated, containerized, and secure multi-VM DevOps diagnostics cluster with dynamic load-balancing, central telemetry aggregation, automated scheduled backups, and a live dashboard that shows the health status of all five VMs (`lb01`, `web01`, `web02`, `app01`, `backup01`).

## Architecture Overview

The infrastructure consists of 5 virtual machines provisioned via Vagrant and VirtualBox:

1. **Load Balancer (`lb01` - 192.168.56.10):**
   - Configured as a secure Jump-Box (VPN-only access with Mandatory 2FA/TOTP).
   - Runs HAProxy to load balance traffic across web servers (`web01` and `web02`).
   - Acts as the Parent Netdata Hub to aggregate cluster monitoring.
2. **Web Server 1 (`web01` - 192.168.56.11):**
   - Runs a containerized React SPA (`infra-frontend`) served by Nginx on port 80.
   - Nginx proxies `/api/*` traffic directly to the backend application server on port 8000.
   - Runs Netdata Child to stream system health stats to `lb01`.
3. **Web Server 2 (`web02` - 192.168.56.12):**
   - Configured identically to `web01` to provide high availability and load balancing demonstration.
4. **Application Server (`app01` - 192.168.56.13):**
   - Hosts the containerized FastAPI backend (`infra-backend`) exposing VM stats and real-time telemetry on port 8000.
   - Runs Netdata Child streaming to `lb01`.
5. **Backup Server (`backup01` - 192.168.56.14):**
   - Dedicated backup runner executing weekly automated tar archives.
   - Restores backups to any node in the cluster on command.
   - Streams telemetry to `lb01`.

```mermaid
graph TD
    Client[Client Browser / VPN] -->|Port 80/443| LB[Load Balancer 01]

    subgraph Web Nodes
        LB -->|Round-Robin| Web1[Web 01: Nginx + React]
        LB -->|Round-Robin| Web2[Web 02: Nginx + React]
    end

    subgraph App Node
        Web1 -->|API Proxy Port 8000| App[App 01: FastAPI Backend]
        Web2 -->|API Proxy Port 8000| App[App 01: FastAPI Backend]
    end

    subgraph Backup Node
        Backup[Backup 01: Cron / Restores] -->|Automated SSH Backup/Restore| LB
        Backup -->|Automated SSH Backup/Restore| Web1
        Backup -->|Automated SSH Backup/Restore| Web2
        Backup -->|Automated SSH Backup/Restore| App
    end
```

---

## Features

### 1. Round Robin Load Balancing

HAProxy will swap between web01 and web02 for each request made by the client, lowering the load for any one VM

### 2. Diagnostic Dashboard (React + FastAPI)

- **Automatic Polling:** Automatically refreshes system metrics (CPU load, memory allocation, OS specifications, hostname, uptime) every 3 seconds.
- **Full Cluster Health:** Displays live status for all VMs in the cluster, including `lb01`, `web01`, `web02`, `app01`, and `backup01`.
- **Dynamic Headers Verification:** Directly displays which web server responded (`X-Responding-Web-Server`) and which load balancing algorithm HAProxy executed (`X-Lb-Algorithm-Used`).
- **Interactive Controls:** Toggle between algorithms directly on the dashboard.

### 3. Automated Weekly Backups

- Schedules full backups of application data, `/home/devops`, and `/etc` directories on all target VMs.
- Runs every Sunday at midnight using `cron` on the `backup01` server.
- Uses strict key-based SSH authentication with constrained passwordless `tar` sudo rules to ensure high security.

---

## Setup & Deployment Instructions

### Prerequisites

- [Vagrant](https://www.vagrantup.com/)
- [VirtualBox](https://www.virtualbox.org/)

### 1. Launch the Cluster

Run the following command from the repository root:

```bash
vagrant up
```

_Note: The VMs will provision in order (`lb01`, `web01`, `web02`, `app01`, `backup01`). All SSH keys, firewall rules, and container orchestration tasks will configure automatically._

### 2. Accessing the Application

Since the load balancer is locked down to require a secure connection:

1. Fetch the OpenVPN client profile from the repository root (`client1.ovpn`).
2. Connect to the VPN using your preferred client (e.g., OpenVPN Connect).
3. Access the dashboard:
   ```
   http://192.168.56.10/
   ```
4. Access the Netdata analytics dashboard:
   ```
   http://10.8.0.1:19999/
   ```

---

## Operations Guide

### Manual Backup Run

To force a backup immediately, SSH into the backup server and run:

```bash
vagrant ssh backup01
sudo -u devops /usr/local/bin/backup_script.sh
```

### Restore from Backup

To restore data to any target node, run:

```bash
vagrant ssh backup01
sudo -u devops /usr/local/bin/restore_script.sh <backup_file_path> <target_server_ip>
```

_Example:_

```bash
sudo -u devops /usr/local/bin/restore_script.sh /var/backups/infrastructure/192.168.56.13_backup_20260527_210226.tar.gz 192.168.56.13
```
