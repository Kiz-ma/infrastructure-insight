# Thought process for this task

## Initial thoughts and planning

Given that in the Server Sorcery 101 task, we already set up the same required infrastructure for this task, I'll reuse the setup scripts from that and adjust as necessary.

For the app itself, I'll make a front end with React and a backend that can serve VM diagnostics, current CPU/RAM usage and other metrics. The backend will be made with Python FastAPI and containerized with Docker since Python has librariest that can easily serve VM diagnostics in JSON.

## Planned UFW Changes

Originally, the UFW rules were configured to deny all incoming connections by default, with only SSH on port 22 allowed. For this task, since the app will be running on non-standard ports (3000 for React and 8000 for FastAPI), I have to update the UFW rules to allow incoming traffic on these ports as well.

## Building the python backend

For the backend, I'm using FastAPI since it allows for a simple CRUD API setup, and to get system data I'll use psutil cause it has a lot of built in functions to get what I need.

Right now I've got a setup to return the hostname, os type, CPU usage percent, CPU count, memory info, uptime, and responding server ip. If anything else is missing then it would be easy to add as long as it's in psutil https://psutil.readthedocs.io/stable/#

Right now I've got this set up in the ./app/backend/main.py file.

## Backend dockerfile

For the dockerfile I'll have it pull a python slim image and install all the requirements, copy the app files into the image, and then set the entrypoint to expose port 8000 and run uvicorn which lets it listen for HTTP requests on port 8000.

## Nginx changes

I already have nginx set up to serve some static content in text files on app01, I'll make changes to have it serve the react front end and reroute any /api/ calls to the FastAPI backend I set up on app01. Also made ufw changes to allow port 8000 requests from web servers to the backend.

## Frontend setup

Before I try to even run vagrant, I'll set up a package.json to initialize a react app, an index.html to test it out, then an app.jsx and main.jsx to set up the dashboard with the API calling logic.

## Base Bug Fixes and Context Adjustments

While going through the setup scripts, I noticed a couple of configuration errors that would block deployment:

1. In setup_web.sh, the firewall rule had a typo: 192.168.56.100 instead of 192.168.56.10. That would block the load balancer from talking to the web servers. I corrected that.
2. In the Nginx config files, the backend proxy IP was pointing to 192.168.56.10:8000 (the load balancer) instead of 192.168.56.13:8000 (the app server). Nginx needs to route API requests directly to the app server IP.
3. In app/frontend/Dockerfile, I tried to use the COPY command to copy a file from outside the build context, which Docker doesn't allow. So I updated setup_web.sh to copy the config file into the frontend directory right before building, and updated the Dockerfile to copy it from the local directory.

## Backend Dependencies & Sudo Configuration

Next, I needed to make sure the backend dependencies were set up correctly. The FastAPI backend imports fastapi, psutil, and uvicorn, but there was no requirements.txt file in app/backend/. Since the Docker build copies and runs pip install -r requirements.txt, I created a new requirements.txt in the backend folder.

Also, for the backups, the backup server will need to connect to other servers and run tar as root using sudo. Since the devops user requires a password by default, it would block the automated script. Rather than granting full passwordless sudo (which is a massive security hazard), I added a rule to setup_devops_user.sh that allows the devops user to run tar as sudo without a password, keeping everything else locked down. I also added backup01 with IP 192.168.56.14 to /etc/hosts on all servers so they can resolve it.

## Vagrant VM & SSH Setup

With the backup plan in mind, I defined the new backup01 VM in the Vagrantfile. I assigned it the IP 192.168.56.14, and set it up to run setup_backup.sh and then the general lockdown.sh for security hardening.

Next, I needed a clean way to handle SSH authentication. Since setup_lb.sh already generates an SSH key for the devops user on the load balancer, I updated it to copy the private key id_ed25519 to /vagrant/lb_key. This way, the backup server can fetch it during its provisioning and use it to log into the other VMs. I also made sure the load balancer appends its own key to authorized_keys so the backup server can SSH into the load balancer too.

## Backup & Restore Implementation

With SSH keys distributed, I filled in setup_backup.sh to configure the backup server. The script installs cron and netdata, copies the private key from /vagrant/lb_key to /home/devops/.ssh/id_ed25519 with correct permissions, and configures SSH client rules so the backup scripts can run non-interactively without user prompts.

I also copied backup_script.sh and a new restore_script.sh to /usr/local/bin/ on the backup server, and added a cron job in /etc/cron.d/backup to execute weekly full backups every Sunday at midnight. I modified configs/backup_script.sh to include 192.168.56.13 (the app server) in the backup targets since that's where the actual backend application and metrics run.

The restore script (restore_script.sh) takes a backup archive and a target IP, copies the archive to the target VM's /tmp folder, extracts it using our passwordless tar sudo rule, and cleans up the temporary files.

Finally, I added the Netdata child streaming setup to setup_backup.sh so the backup server automatically streams its performance metrics to the parent hub on lb01, just like the web and app servers do. This makes the entire cluster unified and monitorable from one place.

## Advanced Load Balancing Algorithms

To implement and compare different load balancing strategies, I'm implementing a simple round-robin strategy, by configuring the load balancer to distribute incoming traffic evenly between the two web servers in haproxy.cfg.


## Premium UI/UX Frontend Enhancement

Finally, it was time to make the front end look good. The data in the website is simple to serve from the get request, so I asked AI to help with the UI Design to make it a bit more visually appealing.

In the React app (App.jsx), I set up regular 3-second polling to fetch system details like hostnames, memory, CPU percentages, and boot details dynamically. The user can switch the active load balancing algorithm dynamically from the UI, which sets the browser cookie and request headers, and demonstrates the load balancer actively switching between servers and strategies right before their eyes. All in all, the app went from a simple text display to an advanced DevOps console.

---
