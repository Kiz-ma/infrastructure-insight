# TODO: UPDATE ALL OF THIS ONE BY ONE VVVV


This documentation file specifies the requirements and how they are being met by the scripts and configurations in this repository.

# Vagrant file

- **Node Provisioning:** Provisioned 4 Ubuntu 24.04 nodes via Vagrant: `lb01`, `web01`, `web02`, and `app01`.
- **SSH Configuration:** Automatically inserts a new private SSH key into each VM and sets a boot timeout of 600 seconds.
- **Resource Allocation:** Default allocation of 512MB RAM and 1 CPU per VM, with `lb01` bumped to 1024MB RAM to handle load balancing and monitoring aggregation.
- **Provisioning Workflow:**
    - Runs `setup_devops_user.sh` on all VMs (Base setup).
    - Runs role-specific scripts: `setup_lb.sh`, `setup_web.sh`, or `setup_app.sh`.
    - Runs `lockdown_lb.sh` (for the Load Balancer) or `lockdown.sh` (for other nodes) to finalize security.

# setup_devops_user.sh
- **Base Tools:** Installs `ufw`, `unattended-upgrades`, and `fail2ban`.
- **Identity:** Creates the `devops` user with sudo privileges and enforces a strict global UMASK (`027`).
- **Networking:** Disables IPv6 and sets up local DNS resolution via `/etc/hosts`.
- **SSH Hardening:** Deploys a restricted `sshd_config` and redirects default `vagrant` logins to the `devops` user.
- **Auto-Updates:** Enables `unattended-upgrades` for daily security patches.
- **IPS:** Configures Fail2Ban to protect against SSH brute-force.

# setup_lb.sh
- **Services:** Installs HAProxy, OpenVPN, Netdata, and Google Authenticator.
- **Load Balancing:** Configures HAProxy to distribute traffic across `web01` and `web02`.
- **Jump-box Prep:** Generates an SSH keypair for the `devops` user to allow internal cluster management.
- **MFA Setup:** Generates the Google Authenticator secret for the `devops` user.
- **VPN:** Establishes an OpenVPN server (PKI, certificates, and NAT routing) and exports `client1.ovpn`.
- **Monitoring:** Configures Netdata as the **Parent** node to aggregate metrics from the cluster.

# setup_web.sh & setup_app.sh
- **Web Roles:** `setup_web.sh` installs Nginx; `setup_app.sh` installs Python3 and a systemd service (`myapp.service`).
- **Access Control:** Authorizes `lb01`'s public key for passwordless internal SSH access.
- **Firewall:** Restricts ingress traffic (Port 80 for Web from LB; Port 5000 for App from Web).
- **Monitoring:** Configures Netdata as **Child** nodes to stream metrics to `lb01` using a shared API key.

# lockdown_lb.sh & lockdown.sh
- **Final Hardening:** These scripts run last to enforce strict firewall rules and disable the `vagrant` user.
- **MFA Enforcement:** `lockdown_lb.sh` specifically mandates **2FA (SSH Key + OTP)** for the `devops` user on the Load Balancer.
- **Firewall Policy:** Enforces "Deny All" incoming by default.
- **Routing:** `lockdown_lb.sh` configures IP forwarding and MASQUERADE for the VPN subnet.
- **Isolation:** Restricts Netdata (19999) and Management traffic to internal/VPN interfaces only.

# Requirements & Implementation

* **Requirement:** Student has created 4 VMs with descriptive names.
    * **Implementation:** `lb01`, `web01`, `web02`, and `app01` are provisioned as defined in the `Vagrantfile`.
* **Requirement:** VMs have appropriate resources allocated.
    * **Implementation:** Resources are balanced (1GB for LB, 512MB for others) to ensure stability without exhausting host resources.
* **Requirement:** Hostnames are correctly set and resolvable.
    * **Implementation:** Configured `/etc/hosts` across the cluster for internal resolution.
* **Requirement:** Static IP addresses are assigned to each VM.
    * **Implementation:** Assigned `192.168.56.10-13` via Vagrant's private network.
* **Requirement:** All VMs can communicate with each other.
    * **Implementation:** Verified via full mesh ping tests across the internal network.
* **Requirement:** Only Load Balancer VM is accessible via browser.
    * **Implementation:** Only `lb01` has public-facing ports (80/443 via VPN/NAT). The HAProxy service is the only entry point for web traffic.
* **Requirement:** A user named `devops` is created on each VM.
    * **Implementation:** Automated via `setup_devops_user.sh`.
* **Requirement:** Password login is disabled.
    * **Implementation:** `PasswordAuthentication no` is enforced in `sshd_config`.
* **Requirement:** The `devops` user is added to the sudo group.
    * **Implementation:** Added during provisioning. Verified via `groups devops`.
* **Requirement:** The `devops` sudo commands are password protected.
    * **Implementation:** Custom `sudoers` file requires the `devops` password.
* **Requirement:** Root login is disabled for added security.
    * **Implementation:** `PermitRootLogin no` and `DenyUsers root` enforced in SSH config.
* **Requirement:** Only user `devops` can login into all VMs.
    * **Implementation:** SSH access restricted to the `devops` user via `AllowUsers`.
* **Requirement:** VMs are up-to-date with latest security patches.
    * **Implementation:** `apt upgrade` run during setup and `unattended-upgrades` enabled for persistence.
* **Requirement:** Unused network interfaces are disabled.
    * **Implementation:** IPv6 is disabled system-wide via sysctl.
* **Requirement:** UFW (Uncomplicated Firewall) is activated and configured.
    * **Implementation:** Default deny policy with granular allow rules for SSH, HTTP, OpenVPN (1194), and Netdata (internal only).
* **Requirement:** Secure umask (022/027/077) is set for all users.
    * **Implementation:** Global UMASK `027` set in `/etc/login.defs` and `/etc/profile`.
* **Requirement:** Automatic security updates are enabled and configured.
    * **Implementation:** `20auto-upgrades` configured for daily runs.
* **Requirement:** Student has implemented additional technologies/security enhancements.
    * **Implementation:** **Two-Factor Authentication (2FA) + VPN.**
    * **Details:** The Load Balancer acts as a secure jump-box. Accessing the cluster requires first connecting to the **OpenVPN** tunnel, then SSHing into `lb01` using both an **SSH Key and a TOTP code**.
* **Requirement:** Student has set up basic Monitoring.
    * **Implementation:** **Netdata Parent/Child Streaming.**
    * **Details:** Metrics are streamed from all nodes to `lb01`. The dashboard is only accessible via the VPN at `http://10.8.0.1:19999`.
* **Requirement:** Student has implemented IPS (Intrusion Prevention Software).
    * **Implementation:** **Fail2Ban.**
    * **Details:** Actively monitors logs and bans malicious IPs via UFW.