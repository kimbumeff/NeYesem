use anyhow::{anyhow, Result};
use nvml_wrapper::{Nvml, Device, enum_wrappers::device::TemperatureSensor};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use winreg::{RegKey, enums};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NvidiaGpu {
    pub index: u32,
    pub name: String,
    pub uuid: String,
    pub driver_version: String,
    pub vBIOS_version: String,
    pub pci_bus_id: String,
    pub memory_total_mb: u64,
    pub memory_used_mb: u64,
    pub memory_free_mb: u64,
    pub gpu_utilization: f32,
    pub memory_utilization: f32,
    pub temperature_c: f32,
    pub fan_speed_percent: f32,
    pub power_draw_w: f32,
    pub power_limit_w: f32,
    pub performance_state: String,
    pub compute_mode: String,
    pub persistence_mode: bool,
    pub ecc_mode: String,
    pub clock_graphics_mhz: u32,
    pub clock_memory_mhz: u32,
    pub clock_sm_mhz: u32,
    pub clock_video_mhz: u32,
    pub max_clock_graphics_mhz: u32,
    pub max_clock_memory_mhz: u32,
    pub max_clock_sm_mhz: u32,
    pub max_clock_video_mhz: u32,
    pub application_clocks_graphics: u32,
    pub application_clocks_memory: u32,
    pub default_app_clocks_graphics: u32,
    pub default_app_clocks_memory: u32,
    pub supported_clock_graphics: Vec<u32>,
    pub supported_clock_memory: Vec<u32>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NvidiaSettings {
    pub gpu_index: u32,
    pub power_limit_w: Option<f32>,
    pub gpu_clock_offset_mhz: Option<i32>,
    pub memory_clock_offset_mhz: Option<i32>,
    pub fan_speed_percent: Option<u32>,
    pub fan_curve: Option<Vec<FanCurvePoint>>,
    pub target_temperature_c: Option<u32>,
    pub gpu_voltage_mv: Option<u32>,
    pub performance_mode: Option<PerformanceMode>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PerformanceMode {
    Adaptive,
    PreferMaximumPerformance,
    PreferConsistentPerformance,
    MinimumPower,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FanCurvePoint {
    pub temperature_c: u32,
    pub fan_speed_percent: u32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct NvidiaProcess {
    pub pid: u32,
    pub name: String,
    pub gpu_memory_mb: u64,
    pub gpu_utilization: f32,
}

pub struct NvidiaController {
    nvml: Nvml,
    driver_version: String,
}

impl NvidiaController {
    pub fn new() -> Result<Self> {
        let nvml = Nvml::init()?;
        let driver_version = nvml.sys_driver_version()?;
        Ok(Self { nvml, driver_version })
    }

    pub fn get_gpu_count(&self) -> Result<u32> {
        Ok(self.nvml.device_count()?)
    }

    pub fn get_all_gpus(&self) -> Result<Vec<NvidiaGpu>> {
        let count = self.get_gpu_count()?;
        let mut gpus = Vec::with_capacity(count as usize);

        for i in 0..count {
            if let Ok(gpu) = self.get_gpu(i) {
                gpus.push(gpu);
            }
        }

        Ok(gpus)
    }

    pub fn get_gpu(&self, index: u32) -> Result<NvidiaGpu> {
        let device = self.nvml.device_by_index(index)?;

        let name = device.name()?;
        let uuid = device.uuid()?;
        let vBIOS_version = device.vbios_version()?;
        let pci_info = device.pci_info()?;
        let pci_bus_id = format!("{:04X}:{:02X}:{:02X}.{:X}",
            pci_info.domain, pci_info.bus, pci_info.device, pci_info.function);

        let memory = device.memory_info()?;
        let utilization = device.utilization_rates()?;
        let temperature = device.temperature(TemperatureSensor::Gpu)?;
        let fan_speed = device.fan_speed(0).unwrap_or(0); // First fan
        let power_draw = device.power_usage().unwrap_or(0) as f32 / 1000.0; // mW to W
        let power_limit = device.power_management_limit().unwrap_or(0) as f32 / 1000.0;
        let pstate = device.performance_state().unwrap_or_default();
        let compute_mode = device.compute_mode().unwrap_or_default();
        let persistence_mode = device.persistence_mode().unwrap_or(false);
        let ecc_mode = device.ecc_mode().unwrap_or_default();

        // Clocks
        let clock_graphics = device.clock(nvml_wrapper::enum_wrappers::device::Clock::Graphics).unwrap_or(0);
        let clock_memory = device.clock(nvml_wrapper::enum_wrappers::device::Clock::Memory).unwrap_or(0);
        let clock_sm = device.clock(nvml_wrapper::enum_wrappers::device::Clock::SM).unwrap_or(0);
        let clock_video = device.clock(nvml_wrapper::enum_wrappers::device::Clock::Video).unwrap_or(0);

        let max_clock_graphics = device.max_clock_info(nvml_wrapper::enum_wrappers::device::Clock::Graphics).unwrap_or(0);
        let max_clock_memory = device.max_clock_info(nvml_wrapper::enum_wrappers::device::Clock::Memory).unwrap_or(0);
        let max_clock_sm = device.max_clock_info(nvml_wrapper::enum_wrappers::device::Clock::SM).unwrap_or(0);
        let max_clock_video = device.max_clock_info(nvml_wrapper::enum_wrappers::device::Clock::Video).unwrap_or(0);

        let app_clock_graphics = device.applications_clock(nvml_wrapper::enum_wrappers::device::Clock::Graphics).unwrap_or(0);
        let app_clock_memory = device.applications_clock(nvml_wrapper::enum_wrappers::device::Clock::Memory).unwrap_or(0);
        let default_app_clock_graphics = device.default_applications_clock(nvml_wrapper::enum_wrappers::device::Clock::Graphics).unwrap_or(0);
        let default_app_clock_memory = device.default_applications_clock(nvml_wrapper::enum_wrappers::device::Clock::Memory).unwrap_or(0);

        let supported_graphics = device.supported_graphics_clocks().unwrap_or_default();
        let supported_memory = device.supported_memory_clocks().unwrap_or_default();

        // Process info
        let processes = device.running_compute_processes().unwrap_or_default();

        Ok(NvidiaGpu {
            index,
            name,
            uuid,
            driver_version: self.driver_version.clone(),
            vBIOS_version,
            pci_bus_id,
            memory_total_mb: memory.total / (1024 * 1024),
            memory_used_mb: memory.used / (1024 * 1024),
            memory_free_mb: memory.free / (1024 * 1024),
            gpu_utilization: utilization.gpu as f32,
            memory_utilization: utilization.memory as f32,
            temperature_c: temperature as f32,
            fan_speed_percent: fan_speed as f32,
            power_draw_w: power_draw,
            power_limit_w: power_limit,
            performance_state: format!("{:?}", pstate),
            compute_mode: format!("{:?}", compute_mode),
            persistence_mode,
            ecc_mode: format!("{:?}", ecc_mode),
            clock_graphics_mhz: clock_graphics,
            clock_memory_mhz: clock_memory,
            clock_sm_mhz: clock_sm,
            clock_video_mhz: clock_video,
            max_clock_graphics_mhz: max_clock_graphics,
            max_clock_memory_mhz: max_clock_memory,
            max_clock_sm_mhz: max_clock_sm,
            max_clock_video_mhz: max_clock_video,
            application_clocks_graphics: app_clock_graphics,
            application_clocks_memory: app_clock_memory,
            default_app_clocks_graphics: default_app_clock_graphics,
            default_app_clocks_memory: default_app_clock_memory,
            supported_clock_graphics: supported_graphics,
            supported_clock_memory: supported_memory,
        })
    }

    pub fn get_processes(&self, index: u32) -> Result<Vec<NvidiaProcess>> {
        let device = self.nvml.device_by_index(index)?;
        let processes = device.running_compute_processes()?;

        let mut result = Vec::new();
        for proc in processes {
            result.push(NvidiaProcess {
                pid: proc.pid,
                name: proc.name.unwrap_or_else(|| "Unknown".to_string()),
                gpu_memory_mb: proc.used_gpu_memory / (1024 * 1024),
                gpu_utilization: 0.0, // Not directly available
            });
        }
        Ok(result)
    }

    pub fn apply_settings(&self, settings: &NvidiaSettings) -> Result<()> {
        let device = self.nvml.device_by_index(settings.gpu_index)?;

        // Power limit
        if let Some(limit) = settings.power_limit_w {
            let limit_mw = (limit * 1000.0) as u32;
            let max_limit = device.power_management_limit_constraints()?.max_limit;
            if limit_mw < max_limit {
                device.set_power_management_limit(limit_mw)?;
            } else {
                return Err(anyhow!("Power limit {}W exceeds maximum {}", limit, max_limit as f32 / 1000.0));
            }
        }

        // GPU clock offset (requires NVML 11+ and supported GPU)
        if let Some(offset) = settings.gpu_clock_offset_mhz {
            // Note: Clock offsets are typically set via NVAPI or nvidia-settings, not NVML
            // This is a placeholder for the actual implementation
            tracing::warn!("GPU clock offset via NVML not fully supported, use NVAPI or registry");
        }

        // Memory clock offset
        if let Some(offset) = settings.memory_clock_offset_mhz {
            tracing::warn!("Memory clock offset via NVML not fully supported, use NVAPI or registry");
        }

        // Fan speed (if not in auto mode)
        if let Some(speed) = settings.fan_speed_percent {
            // NVML doesn't directly control fan speed, this requires NVAPI
            // Or we can set fan policy to manual and then set speed
            tracing::warn!("Fan speed control requires NVAPI, not available via NVML");
        }

        // Temperature target
        if let Some(temp) = settings.target_temperature_c {
            // GPU target temperature is typically controlled via NVAPI
            tracing::warn!("Target temperature control requires NVAPI");
        }

        // Performance mode - this is done via registry or NVAPI
        if let Some(mode) = settings.performance_mode {
            self.set_performance_mode(settings.gpu_index, mode)?;
        }

        Ok(())
    }

    fn set_performance_mode(&self, gpu_index: u32, mode: PerformanceMode) -> Result<()> {
        // This is done via Windows Registry for NVIDIA Control Panel settings
        let hkcu = winreg::RegKey::predef(HKEY_CURRENT_USER);
        let nvidia_key_path = r"Software\NVIDIA Corporation\Global\NVTweak";

        let key = hkcu.open_subkey_with_flags(nvidia_key_path, KEY_READ | KEY_WRITE)?;

        let value = match mode {
            PerformanceMode::Adaptive => 0,
            PerformanceMode::PreferMaximumPerformance => 1,
            PerformanceMode::PreferConsistentPerformance => 2,
            PerformanceMode::MinimumPower => 3,
        };

        key.set_value("PerformanceMode", &value)?;
        Ok(())
    }

    pub fn get_performance_mode(&self, gpu_index: u32) -> Result<PerformanceMode> {
        let hkcu = winreg::RegKey::predef(HKEY_CURRENT_USER);
        let nvidia_key_path = r"Software\NVIDIA Corporation\Global\NVTweak";

        let key = hkcu.open_subkey_with_flags(nvidia_key_path, KEY_READ)?;
        let value: u32 = key.get_value("PerformanceMode").unwrap_or(0);

        Ok(match value {
            0 => PerformanceMode::Adaptive,
            1 => PerformanceMode::PreferMaximumPerformance,
            2 => PerformanceMode::PreferConsistentPerformance,
            3 => PerformanceMode::MinimumPower,
            _ => PerformanceMode::Adaptive,
        })
    }

    // Registry-based advanced settings (for things NVML can't do)
    pub fn set_registry_setting(&self, path: &str, name: &str, value: u32) -> Result<()> {
        let hkcu = winreg::RegKey::predef(HKEY_CURRENT_USER);
        let key = hkcu.open_subkey_with_flags(path, KEY_READ | KEY_WRITE)?;
        key.set_value(name, &value)?;
        Ok(())
    }

    pub fn get_registry_setting(&self, path: &str, name: &str) -> Result<u32> {
        let hkcu = winreg::RegKey::predef(HKEY_CURRENT_USER);
        let key = hkcu.open_subkey_with_flags(path, KEY_READ)?;
        Ok(key.get_value(name).unwrap_or(0))
    }

    // Get all supported power limits
    pub fn get_power_limit_range(&self, index: u32) -> Result<(f32, f32)> {
        let device = self.nvml.device_by_index(index)?;
        let constraints = device.power_management_limit_constraints()?;
        Ok((
            constraints.min_limit as f32 / 1000.0,
            constraints.max_limit as f32 / 1000.0,
        ))
    }

    // Reset to defaults
    pub fn reset_to_defaults(&self, index: u32) -> Result<()> {
        let device = self.nvml.device_by_index(index)?;
        let default_limit = device.power_management_limit_default()?;
        device.set_power_management_limit(default_limit)?;

        // Reset application clocks
        device.reset_applications_clocks()?;

        Ok(())
    }
}

impl Default for NvidiaController {
    fn default() -> Self {
        Self::new().expect("Failed to initialize NVML")
    }
}

// NVAPI bindings would go here for more advanced control
// For now, we use a combination of NVML + Registry