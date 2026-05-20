import { useState, useEffect } from 'react';

function App() {
    const [metrics, setMetrics] = useState(null);
    const [loading, setLoading] = useState(true);

    useEffect(() => {
        fetch('/api/metrics')
            .then(res => res.json())
            .then(data => {
                setMetrics(data);
                setLoading(false);
            })
            .catch(err => console.error("Error fetching metrics:", err));
    }, []);

    if (loading) return <div>Scanning Infrastructure...</div>;

    return (
        <div style={{ padding: '20px', fontFamily: 'sans-serif' }}>
            <h1>Infrastructure Insight</h1>
            <hr />
            <div>
                <h3>Response Logic</h3>
                <p><strong>Responding Web Server:</strong> {window.location.hostname}</p>
                <p><strong>Backend OS:</strong> {metrics.os_type}</p>
            </div>
            <div style={{ display: 'flex', gap: '20px' }}>
                <div style={{ border: '1px solid #ccc', padding: '10px' }}>
                    <h3>CPU Usage</h3>
                    <p style={{ fontSize: '24px' }}>{metrics.cpu_usage_percent}%</p>
                </div>
                <div style={{ border: '1px solid #ccc', padding: '10px' }}>
                    <h3>Memory</h3>
                    <p>{metrics.memory.used_percent}% of {metrics.memory.total_gb} GiB used</p>
                </div>
            </div>
        </div>
    );
}

export default App;