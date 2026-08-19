use anyhow::Result;
use serde::{Deserialize, Serialize};
use sysinfo::{CpuRefreshKind, MemoryRefreshKind, ProcessRefreshKind, RefreshKind, System};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SystemInfo {
    pub hostname: String,
    pub os_name: Option<String>,
    pub os_version: Option<String>,
    pub kernel_version: Option<String>,
    pub uptime: u64,
    pub boot_time: u64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CpuInfo {
    pub name: String,
    pub vendor_id: String,
    pub brand: String,
    pub frequency: u64,
    pub core_count: usize,
    pub thread_count: usize,
    pub usage_percent: f32,
    pub temperature: Option<f32>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MemoryInfo {
    pub total: u64,
    pub used: u64,
    pub available: u64,
    pub swap_total: u64,
    pub swap_used: u64,
    pub usage_percent: f32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DiskInfo {
    pub name: String,
    pub mount_point: String,
    pub file_system: String,
    pub total_space: u64,
    pub available_space: u64,
    pub used_space: u64,
    pub usage_percent: f32,
    pub is_removable: bool,
    pub is_ssd: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NetworkInfo {
    pub interface: String,
    pub ip_addresses: Vec<String>,
    pub mac_address: Option<String>,
    pub rx_bytes: u64,
    pub tx_bytes: u64,
    pub rx_packets: u64,
    pub tx_packets: u64,
    pub speed: Option<u64>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct GpuInfo {
    pub name: String,
    pub vendor: String,
    pub memory_total: u64,
    pub memory_used: u64,
    pub memory_free: u64,
    pub gpu_usage: f32,
    pub memory_usage: f32,
    pub temperature: Option<f32>,
    pub fan_speed: Option<f32>,
    pub power_draw: Option<f32>,
    pub power_limit: Option<f32>,
    pub driver_version: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BatteryInfo {
    pub present: bool,
    pub charge_percent: f32,
    pub capacity_wh: Option<f32>,
    pub design_capacity_wh: Option<f32>,
    pub voltage: Option<f32>,
    pub status: BatteryStatus,
    pub time_remaining: Option<u64>, // seconds
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum BatteryStatus {
    Unknown,
    Charging,
    Discharging,
    Full,
    NotCharging,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct HardwareSnapshot {
    pub timestamp: chrono::DateTime<chrono::Utc>,
    pub system: SystemInfo,
    pub cpus: Vec<CpuInfo>,
    pub memory: MemoryInfo,
    pub disks: Vec<DiskInfo>,
    pub networks: Vec<NetworkInfo>,
    pub gpus: Vec<GpuInfo>,
    pub battery: Option<BatteryInfo>,
}

pub struct HardwareMonitor {
    system: System,
    last_snapshot: Option<HardwareSnapshot>,
    history: Vec<HardwareSnapshot>,
    max_history: usize,
}

impl HardwareMonitor {
    pub fn new() -> Self {
        let refresh_kind = RefreshKind::new()
            .with_cpu(CpuRefreshKind::everything())
            .with_memory(MemoryRefreshKind::everything())
            .with_processes(ProcessRefreshKind::everything());

        let mut system = System::new_with_specifics(refresh_kind);
        system.refresh_all();

        Self {
            system,
            last_snapshot: None,
            history: Vec::new(),
            max_history: 3600, // 1 hour at 1 second intervals
        }
    }

    pub fn refresh(&mut self) {
        self.system.refresh_all();
    }

    pub fn get_snapshot(&mut self) -> HardwareSnapshot {
        self.refresh();

        let cpus = self.system.cpus().iter().map(|cpu| CpuInfo {
            name: cpu.name().to_string(),
            vendor_id: cpu.vendor_id().to_string(),
            brand: cpu.brand().to_string(),
            frequency: cpu.frequency(),
            core_count: 1,
            thread_count: 1,
            usage_percent: cpu.cpu_usage(),
            temperature: None, // sysinfo doesn't provide CPU temp on Windows easily
        }).collect();

        let mem = self.system.memory();
        let memory = MemoryInfo {
            total: mem.total(),
            used: mem.total() - mem.available(),
            available: mem.available(),
            swap_total: mem.total_swap(),
            swap_used: mem.total_swap() - mem.free_swap(),
            usage_percent: if mem.total() > 0 {
                ((mem.total() - mem.available()) as f32 / mem.total() as f32) * 100.0
            } else { 0.0 },
        };

        let disks = self.system.disks().iter().map(|disk| DiskInfo {
            name: disk.name().to_string_lossy().to_string(),
            mount_point: disk.mount_point().to_string_lossy().to_string(),
            file_system: String::from_utf8_lossy(disk.file_system()).to_string(),
            total_space: disk.total_space(),
            available_space: disk.available_space(),
            used_space: disk.total_space() - disk.available_space(),
            usage_percent: if disk.total_space() > 0 {
                ((disk.total_space() - disk.available_space()) as f32 / disk.total_space() as f32) * 100.0
            } else { 0.0 },
            is_removable: disk.is_removable(),
            is_ssd: disk.kind() == sysinfo::DiskKind::SSD,
        }).collect();

        let networks = self.system.networks().iter().map(|(name, net)| NetworkInfo {
            interface: name.clone(),
            ip_addresses: vec![], // Would need additional crate for IP addresses
            mac_address: None, // Not directly available
            rx_bytes: net.received(),
            tx_bytes: net.transmitted(),
            rx_packets: net.packets_received(),
            tx_packets: net.packets_transmitted(),
            speed: None,
        }).collect();

        // GPU info would need NVML or WMI - placeholder for now
        let gpus = vec![];

        let system_info = SystemInfo {
            hostname: System::host_name().unwrap_or_default(),
            os_name: System::name(),
            os_version: System::os_version(),
            kernel_version: System::kernel_version(),
            uptime: System::uptime(),
            boot_time: System::boot_time(),
        };

        let snapshot = HardwareSnapshot {
            timestamp: chrono::Utc::now(),
            system: system_info,
            cpus,
            memory,
            disks,
            networks,
            gpus,
            battery: self.get_battery_info(),
        };

        self.last_snapshot = Some(snapshot.clone());
        self.history.push(snapshot.clone());
        if self.history.len() > self.max_history {
            self.history.remove(0);
        }

        snapshot
    }

    fn get_battery_info(&self) -> Option<BatteryInfo> {
        // Battery info would need platform-specific code
        // sysinfo has limited battery support
        None
    }

    pub fn get_last_snapshot(&self) -> Option<&HardwareSnapshot> {
        self.last_snapshot.as_ref()
    }

    pub fn get_history(&self, duration_secs: u64) -> Vec<&HardwareSnapshot> {
        let cutoff = chrono::Utc::now() - chrono::Duration::seconds(duration_secs as i64);
        self.history.iter()
            .rev()
            .take_while(|s| s.timestamp > cutoff)
            .collect()
    }

    pub fn get_cpu_history(&self, duration_secs: u64) -> Vec<(chrono::DateTime<chrono::Utc>, f32)> {
        self.get_history(duration_secs)
            .into_iter()
            .map(|s| (s.timestamp, s.cpus.iter().map(|c| c.usage_percent).sum::<f32>() / s.cpus.len().max(1) as f32))
            .collect()
    }

    pub fn get_memory_history(&self, duration_secs: u64) -> Vec<(chrono::DateTime<chrono::Utc>, f32)> {
        self.get_history(duration_secs)
            .into_iter()
            .map(|s| (s.timestamp, s.memory.usage_percent))
            .collect()
    }
}

impl Default for HardwareMonitor {
    fn default() -> Self {
        Self::new()
    }
}