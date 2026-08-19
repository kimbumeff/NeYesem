pub mod hardware;
pub mod nvidia;
pub mod windows_update;
pub mod drivers;
pub mod processes;
pub mod registry;
pub mod network;
pub mod power;
pub mod audio;

use crate::system::hardware::{HardwareMonitor, HardwareSnapshot};
use crate::system::nvidia::{NvidiaController, NvidiaGpu, NvidiaSettings, NvidiaProcess};
use crate::system::windows_update::{WindowsUpdateManager, WindowsUpdate, UpdateIdentity, UpdateSearchCriteria, UpdateInstallResult, ResultCode, UpdateHistoryEntry, ServiceStatus, UpdateSettings};
use crate::system::drivers::{DriverManager, DriverInfo, DriverUpdate, WingetPackage};
use crate::system::processes::{ProcessManager, ProcessInfo, ServiceInfo, ServiceStatus as ProcessServiceStatus, ServiceStartType, StartupEntry, StartupLocation, ProcessPriority};
use crate::system::registry::{RegistryManager, RegistryValue, RegistryValueType, RegistryKeyInfo};
use crate::system::network::{NetworkManager, NetworkAdapter, IpAddress, AdapterStatus, FirewallRule, FirewallDirection, FirewallAction, DnsConfig, NetworkStats, ConnectivityResult};
use crate::system::power::{PowerManager, PowerPlan, BatteryStatus, BatteryState, SystemPowerState, LidAction, PowerButtonAction, SleepButtonAction};
use crate::system::audio::{AudioManager, AudioDevice, AudioDeviceType, AudioDeviceState, AudioFormat, AudioSession};

use anyhow::Result;

pub struct SystemController {
    hardware: HardwareMonitor,
    nvidia: NvidiaController,
    windows_update: WindowsUpdateManager,
    drivers: DriverManager,
    processes: ProcessManager,
    registry: RegistryManager,
    network: NetworkManager,
    power: PowerManager,
    audio: AudioManager,
}

impl SystemController {
    pub fn new() -> Result<Self> {
        Ok(Self {
            hardware: HardwareMonitor::new(),
            nvidia: NvidiaController::new()?,
            windows_update: WindowsUpdateManager::new(),
            drivers: DriverManager::new(),
            processes: ProcessManager::new(),
            registry: RegistryManager::new(),
            network: NetworkManager::new(),
            power: PowerManager::new(),
            audio: AudioManager::new(),
        })
    }

    // Hardware
    pub fn get_hardware_snapshot(&mut self) -> HardwareSnapshot {
        self.hardware.get_snapshot()
    }

    pub fn get_hardware_history(&self, duration_secs: u64) -> Vec<&HardwareSnapshot> {
        self.hardware.get_history(duration_secs)
    }

    // NVIDIA
    pub fn get_nvidia_gpus(&self) -> Result<Vec<NvidiaGpu>> {
        self.nvidia.get_all_gpus()
    }

    pub fn get_nvidia_processes(&self, index: u32) -> Result<Vec<NvidiaProcess>> {
        self.nvidia.get_processes(index)
    }

    pub fn apply_nvidia_settings(&self, settings: &NvidiaSettings) -> Result<()> {
        self.nvidia.apply_settings(settings)
    }

    pub fn get_nvidia_performance_mode(&self, index: u32) -> Result<crate::system::nvidia::PerformanceMode> {
        self.nvidia.get_performance_mode(index)
    }

    pub fn reset_nvidia_to_defaults(&self, index: u32) -> Result<()> {
        self.nvidia.reset_to_defaults(index)
    }

    // Windows Update
    pub async fn search_windows_updates(&self, criteria: Option<UpdateSearchCriteria>) -> Result<Vec<WindowsUpdate>> {
        self.windows_update.search_updates(criteria).await
    }

    pub async fn install_windows_updates(&self, updates: Vec<UpdateIdentity>, accept_eula: bool) -> Result<Vec<UpdateInstallResult>> {
        self.windows_update.install_updates(updates, accept_eula).await
    }

    pub async fn uninstall_windows_update(&self, update_id: &str, revision: u32) -> Result<UpdateInstallResult> {
        self.windows_update.uninstall_update(update_id, revision).await
    }

    pub async fn hide_windows_update(&self, update_id: &str, revision: u32, hide: bool) -> Result<()> {
        self.windows_update.hide_update(update_id, revision, hide).await
    }

    pub async fn get_windows_update_history(&self, count: Option<usize>) -> Result<Vec<UpdateHistoryEntry>> {
        self.windows_update.get_history(count).await
    }

    pub async fn is_reboot_required(&self) -> Result<bool> {
        self.windows_update.is_reboot_required().await
    }

    pub async fn get_wu_service_status(&self) -> Result<ServiceStatus> {
        self.windows_update.get_service_status().await
    }

    pub async fn configure_wu_settings(&self, settings: UpdateSettings) -> Result<()> {
        self.windows_update.configure_settings(settings).await
    }

    pub async fn get_wu_settings(&self) -> Result<UpdateSettings> {
        self.windows_update.get_settings().await
    }

    // Drivers
    pub async fn get_installed_drivers(&self) -> Result<Vec<DriverInfo>> {
        self.drivers.get_installed_drivers().await
    }

    pub async fn get_third_party_drivers(&self) -> Result<Vec<DriverInfo>> {
        self.drivers.get_third_party_drivers().await
    }

    pub async fn install_driver(&self, inf_path: &str) -> Result<()> {
        self.drivers.install_driver(inf_path).await
    }

    pub async fn uninstall_driver(&self, oem_inf: &str) -> Result<()> {
        self.drivers.uninstall_driver(oem_inf).await
    }

    pub async fn export_driver(&self, oem_inf: &str, destination: &str) -> Result<()> {
        self.drivers.export_driver(oem_inf, destination).await
    }

    pub async fn check_vendor_updates(&self) -> Result<Vec<WingetPackage>> {
        self.drivers.check_vendor_updates().await
    }

    pub async fn update_package(&self, package_id: &str) -> Result<()> {
        self.drivers.update_package(package_id).await
    }

    pub async fn dism_check_health(&self) -> Result<crate::system::drivers::DismHealth> {
        self.drivers.dism_check_health().await
    }

    pub async fn dism_restore_health(&self) -> Result<()> {
        self.drivers.dism_restore_health().await
    }

    pub async fn sfc_scan(&self) -> Result<crate::system::drivers::SfcResult> {
        self.drivers.sfc_scan().await
    }

    // Processes & Services
    pub fn get_processes(&mut self) -> Vec<ProcessInfo> {
        self.processes.get_all_processes()
    }

    pub fn get_process(&mut self, pid: u32) -> Option<ProcessInfo> {
        self.processes.get_process(pid)
    }

    pub async fn kill_process(&self, pid: u32, force: bool) -> Result<()> {
        self.processes.kill_process(pid, force).await
    }

    pub async fn set_process_priority(&self, pid: u32, priority: ProcessPriority) -> Result<()> {
        self.processes.set_priority(pid, priority).await
    }

    pub async fn get_services(&self) -> Result<Vec<ServiceInfo>> {
        self.processes.get_services().await
    }

    pub async fn start_service(&self, name: &str) -> Result<()> {
        self.processes.start_service(name).await
    }

    pub async fn stop_service(&self, name: &str) -> Result<()> {
        self.processes.stop_service(name).await
    }

    pub async fn restart_service(&self, name: &str) -> Result<()> {
        self.processes.restart_service(name).await
    }

    pub async fn set_service_start_type(&self, name: &str, start_type: ServiceStartType) -> Result<()> {
        self.processes.set_service_start_type(name, start_type).await
    }

    pub async fn get_startup_entries(&self) -> Result<Vec<StartupEntry>> {
        self.processes.get_startup_entries().await
    }

    pub async fn disable_startup(&self, name: &str, location: StartupLocation) -> Result<()> {
        self.processes.disable_startup(name, location).await
    }

    pub async fn enable_startup(&self, name: &str, command: &str, location: StartupLocation) -> Result<()> {
        self.processes.enable_startup(name, command, location).await
    }

    // Registry
    pub fn read_registry_key(&self, hive: &str, path: &str) -> Result<RegistryKeyInfo> {
        self.registry.read_key(hive, path)
    }

    pub fn write_registry_value(&self, hive: &str, path: &str, name: &str, value_type: RegistryValueType, data: &str) -> Result<()> {
        self.registry.write_value(hive, path, name, value_type, data)
    }

    pub fn delete_registry_value(&self, hive: &str, path: &str, name: &str) -> Result<()> {
        self.registry.delete_value(hive, path, name)
    }

    pub fn delete_registry_key(&self, hive: &str, path: &str, recursive: bool) -> Result<()> {
        self.registry.delete_key(hive, path, recursive)
    }

    pub fn search_registry(&self, hive: &str, path: &str, pattern: &str, max_results: usize) -> Result<Vec<RegistryKeyInfo>> {
        self.registry.search(hive, path, pattern, max_results)
    }

    pub fn backup_registry_key(&self, hive: &str, path: &str, backup_file: &str) -> Result<()> {
        self.registry.backup_key(hive, path, backup_file)
    }

    pub fn restore_registry_key(&self, backup_file: &str) -> Result<()> {
        self.registry.restore_key(backup_file)
    }

    // Network
    pub async fn get_network_adapters(&self) -> Result<Vec<NetworkAdapter>> {
        self.network.get_adapters().await
    }

    pub async fn get_firewall_rules(&self, enabled_only: bool) -> Result<Vec<FirewallRule>> {
        self.network.get_firewall_rules(enabled_only).await
    }

    pub async fn add_firewall_rule(&self, rule: FirewallRule) -> Result<()> {
        self.network.add_firewall_rule(rule).await
    }

    pub async fn remove_firewall_rule(&self, name: &str) -> Result<()> {
        self.network.remove_firewall_rule(name).await
    }

    pub async fn set_dns_servers(&self, adapter_name: &str, servers: Vec<String>) -> Result<()> {
        self.network.set_dns_servers(adapter_name, servers).await
    }

    pub async fn flush_dns(&self) -> Result<()> {
        self.network.flush_dns().await
    }

    pub async fn renew_dhcp(&self, adapter_name: &str) -> Result<()> {
        self.network.renew_dhcp(adapter_name).await
    }

    pub async fn get_network_stats(&self) -> Result<Vec<NetworkStats>> {
        self.network.get_network_stats().await
    }

    pub async fn test_connectivity(&self, target: &str, port: Option<u16>) -> Result<ConnectivityResult> {
        self.network.test_connectivity(target, port).await
    }

    // Power
    pub async fn get_power_state(&self) -> Result<SystemPowerState> {
        self.power.get_power_state().await
    }

    pub async fn get_power_plans(&self) -> Result<Vec<PowerPlan>> {
        self.power.get_power_plans().await
    }

    pub async fn set_active_power_plan(&self, guid: &str) -> Result<()> {
        self.power.set_active_power_plan(guid).await
    }

    pub async fn create_power_plan(&self, name: &str, based_on: Option<&str>) -> Result<String> {
        self.power.create_power_plan(name, based_on).await
    }

    pub async fn delete_power_plan(&self, guid: &str) -> Result<()> {
        self.power.delete_power_plan(guid).await
    }

    pub async fn set_lid_action(&self, action: LidAction) -> Result<()> {
        self.power.set_lid_action(action).await
    }

    pub async fn set_power_button_action(&self, action: PowerButtonAction) -> Result<()> {
        self.power.set_power_button_action(action).await
    }

    pub async fn enable_hibernate(&self, enable: bool) -> Result<()> {
        self.power.enable_hibernate(enable).await
    }

    pub async fn enable_fast_startup(&self, enable: bool) -> Result<()> {
        self.power.enable_fast_startup(enable).await
    }

    pub async fn sleep(&self) -> Result<()> {
        self.power.sleep().await
    }

    pub async fn hibernate(&self) -> Result<()> {
        self.power.hibernate().await
    }

    pub async fn shutdown(&self, force: bool, restart: bool) -> Result<()> {
        self.power.shutdown(force, restart).await
    }

    pub async fn get_battery_report(&self) -> Result<String> {
        self.power.get_battery_report().await
    }

    // Audio
    pub async fn get_audio_devices(&self, device_type: AudioDeviceType) -> Result<Vec<AudioDevice>> {
        self.audio.get_devices(device_type).await
    }

    pub async fn set_default_audio_device(&self, device_id: &str, device_type: AudioDeviceType) -> Result<()> {
        self.audio.set_default_device(device_id, device_type).await
    }

    pub async fn set_audio_volume(&self, device_id: &str, volume: f32) -> Result<()> {
        self.audio.set_volume(device_id, volume).await
    }

    pub async fn set_audio_mute(&self, device_id: &str, mute: bool) -> Result<()> {
        self.audio.set_mute(device_id, mute).await
    }

    pub async fn get_audio_sessions(&self) -> Result<Vec<AudioSession>> {
        self.audio.get_sessions().await
    }
}

impl Default for SystemController {
    fn default() -> Self {
        Self::new().expect("Failed to initialize SystemController")
    }
}