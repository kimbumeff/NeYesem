use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use tokio::process::Command as TokioCommand;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NetworkAdapter {
    pub name: String,
    pub description: String,
    pub interface_index: u32,
    pub mac_address: String,
    pub ipv4_addresses: Vec<IpAddress>,
    pub ipv6_addresses: Vec<IpAddress>,
    pub dns_servers: Vec<String>,
    pub dhcp_enabled: bool,
    pub dhcp_server: Option<String>,
    pub status: AdapterStatus,
    pub speed: Option<u64>, // bps
    pub mtu: Option<u32>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct IpAddress {
    pub address: String,
    pub prefix_length: u8,
    pub prefix_origin: String,
    pub suffix_origin: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AdapterStatus {
    Up,
    Down,
    Testing,
    Unknown,
    Dormant,
    NotPresent,
    LowerLayerDown,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FirewallRule {
    pub name: String,
    pub display_name: String,
    pub description: String,
    pub enabled: bool,
    pub direction: FirewallDirection,
    pub action: FirewallAction,
    pub protocol: String,
    pub local_ports: Vec<String>,
    pub remote_ports: Vec<String>,
    pub local_addresses: Vec<String>,
    pub remote_addresses: Vec<String>,
    pub profiles: Vec<String>,
    pub interface_types: Vec<String>,
    pub edge_traversal: bool,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FirewallDirection {
    Inbound,
    Outbound,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum FirewallAction {
    Allow,
    Block,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DnsConfig {
    pub adapter_name: String,
    pub dns_servers: Vec<String>,
    pub is_dynamic: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NetworkStats {
    pub adapter_name: String,
    pub bytes_sent: u64,
    pub bytes_received: u64,
    pub packets_sent: u64,
    pub packets_received: u64,
    pub errors_out: u64,
    pub errors_in: u64,
}

pub struct NetworkManager {}

impl NetworkManager {
    pub fn new() -> Self {
        Self {}
    }

    pub async fn get_adapters(&self) -> Result<Vec<NetworkAdapter>> {
        let script = r#"
            Get-NetAdapter | Where-Object { $_.Status -ne 'Disconnected' } | Select-Object Name, InterfaceDescription, ifIndex, MacAddress, Status, LinkSpeed, MTU | ConvertTo-Json -Depth 3
        "#;

        let output = self.run_powershell(script).await?;
        let mut adapters = self.parse_adapters(&output)?;

        // Get IP configuration for each adapter
        for adapter in &mut adapters {
            adapter.ipv4_addresses = self.get_ip_addresses(&adapter.name, "IPv4").await?;
            adapter.ipv6_addresses = self.get_ip_addresses(&adapter.name, "IPv6").await?;
            adapter.dns_servers = self.get_dns_servers(&adapter.name).await?;
            adapter.dhcp_enabled = self.get_dhcp_status(&adapter.name).await?;
            adapter.dhcp_server = self.get_dhcp_server(&adapter.name).await?;
        }

        Ok(adapters)
    }

    async fn get_ip_addresses(&self, adapter_name: &str, family: &str) -> Result<Vec<IpAddress>> {
        let script = format!(r#"
            Get-NetIPAddress -InterfaceAlias "{}" -AddressFamily {} | Select-Object IPAddress, PrefixLength, PrefixOrigin, SuffixOrigin | ConvertTo-Json -Depth 3
        "#, adapter_name, family);

        let output = self.run_powershell(&script).await?;
        self.parse_ip_addresses(&output)
    }

    async fn get_dns_servers(&self, adapter_name: &str) -> Result<Vec<String>> {
        let script = format!(r#"
            Get-DnsClientServerAddress -InterfaceAlias "{}" | Select-Object -ExpandProperty ServerAddresses | ConvertTo-Json
        "#, adapter_name);

        let output = self.run_powershell(&script).await?;
        if output.trim().is_empty() || output.trim() == "null" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(&output)?;
        if value.is_array() {
            Ok(value.as_array().unwrap().iter().filter_map(|v| v.as_str().map(|s| s.to_string())).collect())
        } else if let Some(s) = value.as_str() {
            Ok(vec![s.to_string()])
        } else {
            Ok(vec![])
        }
    }

    async fn get_dhcp_status(&self, adapter_name: &str) -> Result<bool> {
        let script = format!(r#"
            (Get-NetIPInterface -InterfaceAlias "{}" -AddressFamily IPv4).Dhcp -eq "Enabled"
        "#, adapter_name);

        let output = self.run_powershell(&script).await?;
        Ok(output.trim().to_lowercase() == "true")
    }

    async fn get_dhcp_server(&self, adapter_name: &str) -> Result<Option<String>> {
        let script = format!(r#"
            Get-DhcpClientv4Option -InterfaceAlias "{}" -OptionID 54 2>$null | Select-Object -ExpandProperty Data
        "#, adapter_name);

        let output = self.run_powershell(&script).await?;
        let trimmed = output.trim();
        if trimmed.is_empty() || trimmed == "" {
            Ok(None)
        } else {
            Ok(Some(trimmed.to_string()))
        }
    }

    pub async fn get_firewall_rules(&self, enabled_only: bool) -> Result<Vec<FirewallRule>> {
        let filter = if enabled_only { " | Where-Object { $_.Enabled -eq $true }" } else { "" };
        let script = format!(r#"
            Get-NetFirewallRule{} | Select-Object Name, DisplayName, Description, Enabled, Direction, Action, Protocol, LocalPort, RemotePort, LocalAddress, RemoteAddress, Profile, InterfaceType, EdgeTraversalPolicy | ConvertTo-Json -Depth 5
        "#, filter);

        let output = self.run_powershell(&script).await?;
        self.parse_firewall_rules(&output)
    }

    pub async fn add_firewall_rule(&self, rule: FirewallRule) -> Result<()> {
        let script = format!(r#"
            New-NetFirewallRule -Name "{}" -DisplayName "{}" -Description "{}" -Enabled {} -Direction {} -Action {} -Protocol {} -LocalPort {} -RemotePort {} -LocalAddress {} -RemoteAddress {} -Profile {} -InterfaceType {} -EdgeTraversalPolicy {} -ErrorAction Stop
        "#,
            rule.name,
            rule.display_name,
            rule.description,
            rule.enabled.to_string().to_lowercase(),
            format!("{:?}", rule.direction),
            format!("{:?}", rule.action),
            rule.protocol,
            rule.local_ports.join(","),
            rule.remote_ports.join(","),
            rule.local_addresses.join(","),
            rule.remote_addresses.join(","),
            rule.profiles.join(","),
            rule.interface_types.join(","),
            if rule.edge_traversal { "Allow" } else { "Block" }
        );

        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn remove_firewall_rule(&self, name: &str) -> Result<()> {
        let script = format!(r#"Remove-NetFirewallRule -Name "{}" -ErrorAction Stop"#, name);
        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn set_dns_servers(&self, adapter_name: &str, servers: Vec<String>) -> Result<()> {
        let servers_str = servers.join(",");
        let script = format!(r#"
            Set-DnsClientServerAddress -InterfaceAlias "{}" -ServerAddresses {} -ErrorAction Stop
        "#, adapter_name, servers_str);

        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn flush_dns(&self) -> Result<()> {
        let script = r#"Clear-DnsClientCache -ErrorAction Stop"#;
        self.run_powershell(script).await?;
        Ok(())
    }

    pub async fn renew_dhcp(&self, adapter_name: &str) -> Result<()> {
        let script = format!(r#"
            Disable-NetAdapter -Name "{}" -Confirm:$false -ErrorAction Stop
            Start-Sleep -Seconds 2
            Enable-NetAdapter -Name "{}" -Confirm:$false -ErrorAction Stop
        "#, adapter_name, adapter_name);

        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn get_network_stats(&self) -> Result<Vec<NetworkStats>> {
        let script = r#"
            Get-NetAdapterStatistics | Select-Object Name, BytesSent, BytesReceived, PacketsSent, PacketsReceived, OutboundErrors, InboundErrors | ConvertTo-Json -Depth 3
        "#;

        let output = self.run_powershell(script).await?;
        self.parse_network_stats(&output)
    }

    pub async fn test_connectivity(&self, target: &str, port: Option<u16>) -> Result<ConnectivityResult> {
        let start = std::time::Instant::now();

        let result = if let Some(port) = port {
            // TCP port test
            let script = format!(r#"
                $socket = New-Object System.Net.Sockets.TcpClient
                $result = $socket.BeginConnect("{}", {}, $null, $null)
                $success = $result.AsyncWaitHandle.WaitOne(5000)
                if ($success -and $socket.Connected) {{
                    $socket.Close()
                    @{{ Success = $true; LatencyMs = [int]([DateTime]::Now - (Get-Date)).TotalMilliseconds }} | ConvertTo-Json
                }} else {{
                    @{{ Success = $false; Error = "Timeout or connection refused" }} | ConvertTo-Json
                }}
            "#, target, port);
            self.run_powershell(&script).await?
        } else {
            // ICMP ping
            let script = format!(r#"
                Test-Connection -ComputerName "{}" -Count 1 -Quiet -ErrorAction SilentlyContinue
            "#, target);
            let output = self.run_powershell(&script).await?;
            format!(r#"{{"Success":{}}}"#, output.trim().to_lowercase() == "true")
        };

        let latency = start.elapsed().as_millis() as u64;

        let value: serde_json::Value = serde_json::from_str(&result)?;
        Ok(ConnectivityResult {
            target: target.to_string(),
            port,
            success: value.get("Success").and_then(|v| v.as_bool()).unwrap_or(false),
            latency_ms: value.get("LatencyMs").and_then(|v| v.as_u64()).unwrap_or(latency),
            error: value.get("Error").and_then(|v| v.as_str()).map(|s| s.to_string()),
        })
    }

    async fn run_powershell(&self, script: &str) -> Result<String> {
        let output = TokioCommand::new("powershell.exe")
            .args([
                "-NoProfile",
                "-NonInteractive",
                "-ExecutionPolicy", "Bypass",
                "-Command", script,
            ])
            .output()
            .await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            // Don't fail on stderr
        }

        Ok(String::from_utf8_lossy(&output.stdout).trim().to_string())
    }

    fn parse_adapters(&self, json: &str) -> Result<Vec<NetworkAdapter>> {
        if json.trim().is_empty() || json.trim() == "null" || json.trim() == "[]" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(json)?;
        let adapters = if value.is_array() { value.as_array().unwrap() } else { &vec![value] };

        let mut result = Vec::new();
        for a in adapters {
            result.push(NetworkAdapter {
                name: a.get("Name").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                description: a.get("InterfaceDescription").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                interface_index: a.get("ifIndex").and_then(|v| v.as_u64()).unwrap_or(0) as u32,
                mac_address: a.get("MacAddress").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                ipv4_addresses: vec![],
                ipv6_addresses: vec![],
                dns_servers: vec![],
                dhcp_enabled: false,
                dhcp_server: None,
                status: match a.get("Status").and_then(|v| v.as_str()).unwrap_or("") {
                    "Up" => AdapterStatus::Up,
                    "Down" => AdapterStatus::Down,
                    "Testing" => AdapterStatus::Testing,
                    "Unknown" => AdapterStatus::Unknown,
                    "Dormant" => AdapterStatus::Dormant,
                    "NotPresent" => AdapterStatus::NotPresent,
                    "LowerLayerDown" => AdapterStatus::LowerLayerDown,
                    _ => AdapterStatus::Unknown,
                },
                speed: a.get("LinkSpeed").and_then(|v| v.as_u64()),
                mtu: a.get("MTU").and_then(|v| v.as_u64()).map(|v| v as u32),
            });
        }

        Ok(result)
    }

    fn parse_ip_addresses(&self, json: &str) -> Result<Vec<IpAddress>> {
        if json.trim().is_empty() || json.trim() == "null" || json.trim() == "[]" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(json)?;
        let addresses = if value.is_array() { value.as_array().unwrap() } else { &vec![value] };

        let mut result = Vec::new();
        for a in addresses {
            result.push(IpAddress {
                address: a.get("IPAddress").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                prefix_length: a.get("PrefixLength").and_then(|v| v.as_u64()).unwrap_or(0) as u8,
                prefix_origin: a.get("PrefixOrigin").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                suffix_origin: a.get("SuffixOrigin").and_then(|v| v.as_str()).unwrap_or("").to_string(),
            });
        }
        Ok(result)
    }

    fn parse_firewall_rules(&self, json: &str) -> Result<Vec<FirewallRule>> {
        if json.trim().is_empty() || json.trim() == "null" || json.trim() == "[]" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(json)?;
        let rules = if value.is_array() { value.as_array().unwrap() } else { &vec![value] };

        let mut result = Vec::new();
        for r in rules {
            result.push(FirewallRule {
                name: r.get("Name").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                display_name: r.get("DisplayName").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                description: r.get("Description").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                enabled: r.get("Enabled").and_then(|v| v.as_bool()).unwrap_or(false),
                direction: match r.get("Direction").and_then(|v| v.as_str()).unwrap_or("") {
                    "Inbound" => FirewallDirection::Inbound,
                    "Outbound" => FirewallDirection::Outbound,
                    _ => FirewallDirection::Inbound,
                },
                action: match r.get("Action").and_then(|v| v.as_str()).unwrap_or("") {
                    "Allow" => FirewallAction::Allow,
                    "Block" => FirewallAction::Block,
                    _ => FirewallAction::Block,
                },
                protocol: r.get("Protocol").and_then(|v| v.as_str()).unwrap_or("TCP").to_string(),
                local_ports: r.get("LocalPort").and_then(|v| v.as_str()).map(|s| s.split(',').map(|s| s.trim().to_string()).collect()).unwrap_or_default(),
                remote_ports: r.get("RemotePort").and_then(|v| v.as_str()).map(|s| s.split(',').map(|s| s.trim().to_string()).collect()).unwrap_or_default(),
                local_addresses: r.get("LocalAddress").and_then(|v| v.as_str()).map(|s| s.split(',').map(|s| s.trim().to_string()).collect()).unwrap_or_default(),
                remote_addresses: r.get("RemoteAddress").and_then(|v| v.as_str()).map(|s| s.split(',').map(|s| s.trim().to_string()).collect()).unwrap_or_default(),
                profiles: r.get("Profile").and_then(|v| v.as_str()).map(|s| s.split(',').map(|s| s.trim().to_string()).collect()).unwrap_or_default(),
                interface_types: r.get("InterfaceType").and_then(|v| v.as_str()).map(|s| s.split(',').map(|s| s.trim().to_string()).collect()).unwrap_or_default(),
                edge_traversal: r.get("EdgeTraversalPolicy").and_then(|v| v.as_str()).unwrap_or("Block") == "Allow",
            });
        }
        Ok(result)
    }

    fn parse_network_stats(&self, json: &str) -> Result<Vec<NetworkStats>> {
        if json.trim().is_empty() || json.trim() == "null" || json.trim() == "[]" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(json)?;
        let stats = if value.is_array() { value.as_array().unwrap() } else { &vec![value] };

        let mut result = Vec::new();
        for s in stats {
            result.push(NetworkStats {
                adapter_name: s.get("Name").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                bytes_sent: s.get("BytesSent").and_then(|v| v.as_u64()).unwrap_or(0),
                bytes_received: s.get("BytesReceived").and_then(|v| v.as_u64()).unwrap_or(0),
                packets_sent: s.get("PacketsSent").and_then(|v| v.as_u64()).unwrap_or(0),
                packets_received: s.get("PacketsReceived").and_then(|v| v.as_u64()).unwrap_or(0),
                errors_out: s.get("OutboundErrors").and_then(|v| v.as_u64()).unwrap_or(0),
                errors_in: s.get("InboundErrors").and_then(|v| v.as_u64()).unwrap_or(0),
            });
        }
        Ok(result)
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ConnectivityResult {
    pub target: String,
    pub port: Option<u16>,
    pub success: bool,
    pub latency_ms: u64,
    pub error: Option<String>,
}

impl Default for NetworkManager {
    fn default() -> Self {
        Self::new()
    }
}