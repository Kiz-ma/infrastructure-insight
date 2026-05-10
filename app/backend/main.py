from fastapi import FastAPI
import psutil
import platform
import os
from datetime import datetime

app = FastAPI()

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