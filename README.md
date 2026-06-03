# Infrastructure Insight

A 5-node cluster with load balancing, system monitoring, automated backups, and a live dashboard showing the health status of all VMs (`lb01`, `web01`, `web02`, `app01`, `backup01`).

## Architecture Overview

The infrastructure consists of 5 virtual machines provisioned via Vagrant and VirtualBox:

> Provisioning scripts are organized under `provision/` with reusable helpers in `provision/common.sh`. Generated keys and secrets are stored in `keys/`.

1. **Load Balancer (`lb01` - 192.168.56.10):**
   - Runs HAProxy to load balance traffic across web servers (`web01` and `web02`).
   - Collects system metrics from all VMs using Netdata.
   - Includes OpenVPN server for optional remote access.
2. **Web Server 1 (`web01` - 192.168.56.11):**
   - Serves a React dashboard via Nginx on port 80.
   - Proxies API requests to the backend server on port 8000.
   - Runs Netdata Child to stream system health stats to `lb01`.
3. **Web Server 2 (`web02` - 192.168.56.12):**
   - Mirror of `web01` for load balancing and redundancy.
4. **Application Server (`app01` - 192.168.56.13):**
   - Runs the FastAPI backend service on port 8000, providing VM stats and system metrics.
   - Streams health data to the load balancer.
5. **Backup Server (`backup01` - 192.168.56.14):**
   - Runs automated backups every Sunday at midnight.
   - Can restore backups to any node on demand.
   - Sends health data to the load balancer.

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

- **Live Metrics:** Updates CPU, memory, uptime, and other system details every 3 seconds.
- **Cluster Status:** Shows which VMs are online and which are offline.
- **Server Info:** Displays which web server handled each request and the load balancing algorithm in use.

### 3. Automated Weekly Backups

- Backs up all VMs every Sunday at midnight using `cron`.
- Backs up application data and system configuration files.
- Uses SSH keys and restricted sudo permissions for security.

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

_Note: VMs provision automatically in order. SSH keys, firewall rules, and containers are configured during setup._

### 2. Accessing the Application

Once provisioning completes, open your browser and access the dashboard

1. Access the dashboard:
   ```
   http://192.168.56.10/
   ```
2. Access the Netdata analytics dashboard:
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
sudo -u devops /usr/local/bin/restore_to_target.sh <backup_file_path> <target_server_ip>
```

_Example:_

```bash
sudo -u devops /usr/local/bin/restore_to_target.sh /var/backups/infrastructure/192.168.56.13_backup_20260527_210226.tar.gz 192.168.56.13
```

To preview the backup contents before restoring, add `--dry-run`:

```bash
sudo -u devops /usr/local/bin/restore_to_target.sh /var/backups/infrastructure/192.168.56.13_backup_20260527_210226.tar.gz 192.168.56.13 --dry-run
```
