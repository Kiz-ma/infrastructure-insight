from fastapi import FastAPI
import psutil
import platform
import os
import socket
from datetime import datetime

app = FastAPI()

VM_CLUSTER = [
    {"name": "lb01", "ip": "192.168.56.10", "role": "Load Balancer", "check_port": 22},
    {"name": "web01", "ip": "192.168.56.11", "role": "Web Server 1", "check_port": 80},
    {"name": "web02", "ip": "192.168.56.12", "role": "Web Server 2", "check_port": 80},
    {"name": "app01", "ip": "192.168.56.13", "role": "Application Server", "check_port": 8000},
    {"name": "backup01", "ip": "192.168.56.14", "role": "Backup Server", "check_port": 22},
]


def is_port_open(ip: str, port: int, timeout: float = 1.0) -> bool:
    try:
        with socket.create_connection((ip, port), timeout=timeout):
            return True
    except OSError:
        return False

@app.get("/")
def read_root():
    return {"message": "VM Diagnostics Backend", "timestamp": datetime.now()}

@app.get("/metrics")
def get_metrics():
    return {
        "hostname": platform.node(),
        "os_type": f"{platform.system()} {platform.release()}",
        "cpu_usage_percent": psutil.cpu_percent(interval=1),
        "cpu_count": psutil.cpu_count(),
        "memory": {
            "total_gb": round(psutil.virtual_memory().total / (1024 ** 3), 2),
            "available_gb": round(psutil.virtual_memory().available / (1024 ** 3), 2),
            "used_gb": round(psutil.virtual_memory().used / (1024 ** 3), 2),
            "used_percent": psutil.virtual_memory().percent,
        },
        "uptime": round((datetime.now() - datetime.fromtimestamp(psutil.boot_time())).total_seconds() / 3600, 2),
        "responding_server_ip": os.getenv("SERVER_IP", "Unknown")
    }

@app.get("/cluster-status")
def get_cluster_status():
    # Determine if this process is running on the same host as any VM entries.
    server_ip_env = os.getenv("SERVER_IP", "")
    server_ips = server_ip_env.split() if server_ip_env else []

    # Collect local interface addresses (best-effort)
    local_ips = set()
    try:
        for res in socket.getaddrinfo(socket.gethostname(), None):
            local_ips.add(res[4][0])
    except Exception:
        pass
    local_ips.add("127.0.0.1")

    checked_at = datetime.utcnow().isoformat() + 'Z'
    cluster = []
    for vm in VM_CLUSTER:
        port = vm["check_port"]

        # If the VM IP appears in SERVER_IP or local interfaces, prefer checking localhost first
        is_local_vm = (vm.get("ip") in server_ips) or (vm.get("ip") in local_ips)
        targets = ["127.0.0.1", vm["ip"]] if is_local_vm else [vm["ip"]]

        status = "offline"
        note = ""
        for target in targets:
            try:
                online = is_port_open(target, port, timeout=0.7)
                if online:
                    status = "online"
                    note = f"Port {port} reachable via {target}"
                    break
                else:
                    note = f"Port {port} unreachable via {target}"
            except Exception as e:
                status = "unknown"
                note = f"Error checking port {port} on {target}: {str(e)[:120]}"
                break

        cluster.append({
            "name": vm["name"],
            "ip": vm["ip"],
            "role": vm["role"],
            "status": status,
            "checked_at": checked_at,
            "note": note
        })
    return cluster