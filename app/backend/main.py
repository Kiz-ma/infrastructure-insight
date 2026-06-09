from fastapi import FastAPI, Request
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

import urllib.request
import json

def fetch_netdata(url: str):
    try:
        req = urllib.request.Request(url)
        with urllib.request.urlopen(req, timeout=1.5) as response:
            return json.loads(response.read().decode())
    except Exception:
        return None

@app.get("/")
def read_root():
    return {"message": "VM Diagnostics Backend", "timestamp": datetime.now()}

@app.get("/metrics")
def get_metrics(request: Request):
    responding_web_server = request.headers.get("X-Responding-Web-Server", "Unknown")
    
    cluster_metrics = []
    for vm in VM_CLUSTER:
        name = vm["name"]
        ip = vm["ip"]
        role = vm["role"]
        
        # Default fallback values
        status = "offline"
        hostname = name
        os_type = "Unknown"
        cpu_usage_percent = 0.0
        cpu_count = 1
        memory_total_gb = 0.0
        memory_used_gb = 0.0
        memory_used_percent = 0.0
        uptime_hours = 0.0
        
        # Check if the VM is actually reachable/online
        is_online = is_port_open(ip, vm["check_port"])
        
        info = None
        if is_online:
            # Query netdata on lb01 (192.168.56.10:19999)
            info = fetch_netdata(f"http://192.168.56.10:19999/host/{name}/api/v1/info")
            base_url = f"http://192.168.56.10:19999/host/{name}"
            
            if not info and name == "app01":
                info = fetch_netdata("http://127.0.0.1:19999/api/v1/info")
                base_url = "http://127.0.0.1:19999"
            
        if is_online and info:
            status = "online"
            hostname = info.get("hostname", name)
            os_type = f"{info.get('os_name', 'Linux')} {info.get('os_version', '')}".strip()
            cpu_count = int(info.get("cores_total", 1))
            
            # Fetch CPU usage
            cpu_data = fetch_netdata(f"{base_url}/api/v1/data?chart=system.cpu&after=-2&points=1")
            if cpu_data and "data" in cpu_data and cpu_data["data"]:
                labels = cpu_data.get("labels", [])
                values = cpu_data["data"][0]
                active_sum = 0.0
                for label, val in zip(labels, values):
                    if label in ["user", "system", "nice", "softirq", "irq", "steal", "guest", "guest_nice"]:
                        if val is not None:
                            active_sum += float(val)
                cpu_usage_percent = round(active_sum, 1)
            
            # Fetch RAM usage
            ram_data = fetch_netdata(f"{base_url}/api/v1/data?chart=system.ram&after=-2&points=1")
            if ram_data and "data" in ram_data and ram_data["data"]:
                labels = ram_data.get("labels", [])
                values = ram_data["data"][0]
                ram_metrics = dict(zip(labels, values))
                
                free = float(ram_metrics.get("free", 0.0))
                used = float(ram_metrics.get("used", 0.0))
                cached = float(ram_metrics.get("cached", 0.0))
                buffers = float(ram_metrics.get("buffers", 0.0))
                
                total = free + used + cached + buffers
                if total > 0:
                    memory_total_gb = round(total / 1024, 2)
                    memory_used_gb = round(used / 1024, 2)
                    memory_used_percent = round((used / total) * 100, 1)
            
            # Fetch Uptime (from system.uptime)
            uptime_data = fetch_netdata(f"{base_url}/api/v1/data?chart=system.uptime&after=-2&points=1")
            if uptime_data and "data" in uptime_data and uptime_data["data"]:
                uptime_hours = round(float(uptime_data["data"][0][1]) / 3600, 1)
        
        cluster_metrics.append({
            "name": name,
            "ip": ip,
            "role": role,
            "status": status,
            "hostname": hostname,
            "os_type": os_type,
            "cpu_usage_percent": cpu_usage_percent,
            "cpu_count": cpu_count,
            "memory": {
                "total_gb": memory_total_gb,
                "used_gb": memory_used_gb,
                "used_percent": memory_used_percent
            },
            "uptime": uptime_hours
        })
        
    return {
        "responding_web_server": responding_web_server,
        "cluster": cluster_metrics
    }