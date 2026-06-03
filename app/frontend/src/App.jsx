import { useState, useEffect } from "react";

function App() {
  const [metrics, setMetrics] = useState({
    hostname: "",
    os_type: "",
    responding_server_ip: "",
    uptime: 0,
    cpu_usage_percent: 0,
    cpu_count: 0,
    memory: {
      used_percent: 0,
      used_gb: 0,
      total_gb: 0,
    },
  });
  const [respondingServer, setRespondingServer] = useState("Unknown");
  const [loading, setLoading] = useState(true);
  const [errorCount, setErrorCount] = useState(0);
  const [clusterStatus, setClusterStatus] = useState([]);

  const fetchMetrics = () => {
    fetch("/api/metrics")
      .then((res) => {
        const serverHeader = res.headers.get("X-Responding-Web-Server");
        if (serverHeader) setRespondingServer(serverHeader);
        return res.json();
      })
      .then((data) => {
        setMetrics(data);
        setLoading(false);
        setErrorCount(0);
      })
      .catch((err) => {
        console.error("Error fetching metrics:", err);
        setLoading(false);
        setErrorCount((prev) => prev + 1);
      });
  };

  const fetchClusterStatus = () => {
    fetch("/api/cluster-status")
      .then((res) => res.json())
      .then((data) => {
        setClusterStatus(data);
      })
      .catch((err) => {
        console.error("Error fetching cluster status:", err);
      });
  };

  useEffect(() => {
    fetchMetrics();
    fetchClusterStatus();
    // Poll every 3 seconds for live metrics updating
    const interval = setInterval(() => {
      fetchMetrics();
      fetchClusterStatus();
    }, 3000);
    return () => clearInterval(interval);
  }, []);

  if (loading) {
    return (
      <div className="loader-container">
        <div className="spinner"></div>
        <div className="loading-text">Scanning Infrastructure Insight...</div>
        {errorCount > 0 && (
          <p style={{ color: "var(--accent-rose)", fontSize: "0.9rem" }}>
            Retrying connection... (Attempt {errorCount})
          </p>
        )}
      </div>
    );
  }

  return (
    <div>
      <header>
        <div className="title-area">
          <h1>Infrastructure Insight</h1>
          <p>
            Real-Time Multi-VM Cluster Diagnostics & Round-Robin Load Balancer
          </p>
        </div>
        <div className="status-tag">
          <div className="status-dot"></div>
          Live Connection
        </div>
      </header>

      <main className="dashboard-grid">
        {/* Load Balancer Traffic Info */}
        <section className="card col-8">
          <h3>Load Balancer Status</h3>
          <p
            style={{
              color: "var(--text-muted)",
              fontSize: "0.95rem",
              marginBottom: "1.5rem",
            }}
          >
            Requests are load balanced across the active web servers using a
            standard <strong>Round-Robin</strong> strategy. The indicator below
            shows the server that handled the most recent API call in real time.
          </p>
          <div
            className="traffic-indicator"
            style={{ padding: "1rem 1.25rem" }}
          >
            <div>
              Active Strategy:{" "}
              <strong style={{ color: "var(--accent-purple)" }}>
                ROUND-ROBIN
              </strong>
            </div>
            <div>
              Responding Web Server:{" "}
              <span className={`server-badge ${respondingServer}`}>
                {respondingServer.toUpperCase()}
              </span>
            </div>
          </div>
        </section>

        {/* Server Identity */}
        <section className="card col-4">
          <h3>Target VM Identity</h3>
          <div className="server-info-grid">
            <div className="info-item">
              <span className="info-label">Host Name</span>
              {metrics && metrics.hostname && (
                <span className="info-value highlight">{metrics.hostname}</span>
              )}
            </div>
            <div className="info-item">
              <span className="info-label">OS Type</span>
              {metrics && metrics.os_type && (
                <span className="info-value">{metrics.os_type}</span>
              )}
            </div>
            <div className="info-item">
              <span className="info-label">Backend IP</span>
              {metrics && metrics.responding_server_ip && (
                <span className="info-value">
                  {metrics.responding_server_ip}
                </span>
              )}
            </div>
            <div className="info-item">
              <span className="info-label">Uptime</span>
              {metrics && metrics.uptime !== undefined && (
                <span className="info-value">{metrics.uptime} hours</span>
              )}
            </div>
          </div>
        </section>

        {/* Cluster VM Status */}
        <section className="card col-12">
          <h3>Cluster VM Status</h3>
          {clusterStatus.length === 0 ? (
            <p style={{ color: "var(--text-muted)", marginTop: "1rem" }}>
              Gathering VM status information…
            </p>
          ) : (
            <div className="vm-status-grid" style={{ marginTop: "1rem" }}>
              {clusterStatus.map((vm) => (
                <div
                  key={vm.name}
                  className="vm-status-card"
                  style={{
                    padding: "1rem",
                    borderRadius: "1rem",
                    border: "1px solid rgba(255,255,255,0.08)",
                    marginBottom: "1rem",
                  }}
                >
                  <div
                    style={{
                      display: "flex",
                      justifyContent: "space-between",
                      alignItems: "center",
                      marginBottom: "0.75rem",
                    }}
                  >
                    <div>
                      <strong>{vm.name}</strong>{" "}
                      <span style={{ color: "var(--text-muted)" }}>
                        ({vm.role})
                      </span>
                    </div>
                    <span
                      style={{
                        color:
                          vm.status === "online"
                            ? "var(--accent-green)"
                            : "var(--accent-rose)",
                      }}
                    >
                      {vm.status.toUpperCase()}
                    </span>
                  </div>
                  <div
                    style={{
                      display: "grid",
                      gridTemplateColumns: "1fr 1fr",
                      gap: "0.75rem",
                    }}
                  >
                    <div>
                      <span className="info-label">IP</span>
                      <div className="info-value">{vm.ip}</div>
                    </div>
                    <div>
                      <span className="info-label">Checked</span>
                      <div className="info-value">{vm.checked_at}</div>
                    </div>
                  </div>
                  {vm.note && (
                    <p
                      style={{
                        marginTop: "0.75rem",
                        color: "var(--text-muted)",
                        fontSize: "0.95rem",
                      }}
                    >
                      {vm.note}
                    </p>
                  )}
                </div>
              ))}
            </div>
          )}
        </section>

        {/* CPU Stats */}
        <section className="card col-6">
          <h3>CPU Workload</h3>
          <div className="metric-large">
            {metrics && metrics.cpu_usage_percent !== undefined && (
              <span>Usage: {metrics.cpu_usage_percent}%</span>
            )}
          </div>
          <div className="progress-container">
            <div
              className="progress-bar blue"
              style={{ width: `${metrics.cpu_usage_percent}%` }}
            ></div>
          </div>
          <div className="metric-meta">
            {metrics && metrics.cpu_count !== undefined && (
              <span>Cores: {metrics.cpu_count} CPU(s)</span>
            )}
            {metrics && metrics.uptime !== undefined && (
              <span>Uptime: {metrics.uptime}h</span>
            )}
          </div>
        </section>

        {/* Memory Stats */}
        <section className="card col-6">
          <h3>System Memory</h3>
          <div className="metric-large">
            {metrics &&
              metrics.memory &&
              metrics.memory.used_percent !== undefined && (
                <span>{metrics.memory.used_percent}</span>
              )}
          </div>
          <div className="progress-container">
            <div
              className="progress-bar purple"
              style={{ width: `${metrics.memory.used_percent}%` }}
            ></div>
          </div>
          <div className="metric-meta">
            {metrics && metrics.memory && (
              <>
                <span>{metrics.memory.used_gb} GiB Used</span>
                <span>{metrics.memory.total_gb} GiB Total</span>
              </>
            )}
          </div>
        </section>
      </main>
    </div>
  );
}

export default App;
