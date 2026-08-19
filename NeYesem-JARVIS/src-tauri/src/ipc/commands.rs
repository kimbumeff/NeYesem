use crate::core::permissions::{PermissionEngine, PermissionRequest, PermissionTier, GrantSource};
use crate::core::audit::{AuditLogger, AuditConfig, AuditQueryFilter, ExportFormat, AuditStats};
use crate::system::{SystemController, HardwareSnapshot};
use crate::system::hardware::CpuInfo;
use crate::system::nvidia::{NvidiaGpu, NvidiaSettings, NvidiaProcess};
use crate::system::windows_update::{WindowsUpdate, UpdateIdentity, UpdateSearchCriteria, UpdateInstallResult, UpdateHistoryEntry, ServiceStatus, UpdateSettings};
use crate::system::drivers::{DriverInfo, DriverUpdate, WingetPackage, DismHealth, SfcResult};
use crate::system::processes::{ProcessInfo, ServiceInfo, ServiceStatus as ProcessServiceStatus, ServiceStartType, StartupEntry, StartupLocation, ProcessPriority};
use crate::system::registry::{RegistryKeyInfo, RegistryValue, RegistryValueType};
use crate::system::network::{NetworkAdapter, FirewallRule, FirewallDirection, FirewallAction, DnsConfig, NetworkStats, ConnectivityResult};
use crate::system::power::{PowerPlan, BatteryStatus, SystemPowerState, LidAction, PowerButtonAction};
use crate::system::audio::{AudioDevice, AudioDeviceType, AudioSession};
use crate::ai::{AiSystem, LlmClient, ChatRequest, ChatResponse, ChatMessage, MessageRole, TranscriptionResult, TtsRequest, TtsResult, VoiceInfo, Conversation, Message, Document, DocumentSourceType, KnowledgeEntry, SearchResult, ContextWindow, Planner, Plan, PlanStep, ToolSpec};
use crate::ai::context::ContextConfig;
use crate::ai::planner::PlannerConfig;
use tauri::{command, State, AppHandle, Emitter};
use serde::{Deserialize, Serialize};
use std::sync::Arc;
use tokio::sync::RwLock;
use uuid::Uuid;
use chrono::Utc;

// Core system state
pub struct AppState {
    pub permissions: Arc<PermissionEngine>,
    pub audit: Arc<RwLock<AuditLogger>>,
    pub system: Arc<RwLock<SystemController>>,
    pub ai: Arc<AiSystem>,
}

// Permission commands
#[command]
pub async fn request_permission(
    state: State<'_, AppState>,
    operation: String,
    tier: String,
    reason: String,
    rollback_plan: String,
    target: String,
    params: std::collections::HashMap<String, serde_json::Value>,
) -> Result<crate::core::permissions::PermissionGrant, String> {
    let tier = PermissionTier::from_str(&tier).unwrap_or(PermissionTier::Admin);
    let session_id = Uuid::new_v4().to_string();

    let request = PermissionRequest {
        operation,
        tier,
        reason,
        rollback_plan,
        target,
        params,
        timestamp: Utc::now(),
        session_id,
    };

    let mut permissions = state.permissions.as_ref().clone();
    // In real implementation, this would be async with proper locking
    // For now, we need to handle this differently - the engine needs &mut self
    Err("Not implemented - needs mutable access".to_string())
}

#[command]
pub async fn grant_permission(
    state: State<'_, AppState>,
    operation: String,
    tier: String,
    target: String,
    confirmed: bool,
) -> Result<crate::core::permissions::PermissionGrant, String> {
    Err("Not implemented".to_string())
}

// Audit commands
#[command]
pub async fn get_audit_log(
    state: State<'_, AppState>,
    limit: Option<usize>,
    offset: Option<usize>,
) -> Result<Vec<crate::core::audit::AuditEntry>, String> {
    let audit = state.audit.read().await;
    Ok(audit.get_audit_log(limit, offset).into_iter().cloned().collect())
}

#[command]
pub async fn query_audit_log(
    state: State<'_, AppState>,
    filter: AuditQueryFilter,
) -> Result<Vec<crate::core::audit::AuditEntry>, String> {
    let audit = state.audit.read().await;
    audit.query_entries(filter).await.map_err(|e| e.to_string())
}

#[command]
pub async fn export_audit_log(
    state: State<'_, AppState>,
    filter: AuditQueryFilter,
    format: ExportFormat,
) -> Result<Vec<u8>, String> {
    let audit = state.audit.read().await;
    audit.export_entries(filter, format).await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_audit_stats(state: State<'_, AppState>) -> Result<AuditStats, String> {
    let audit = state.audit.read().await;
    Ok(audit.get_stats().await)
}

// Hardware commands
#[command]
pub async fn get_hardware_snapshot(state: State<'_, AppState>) -> Result<HardwareSnapshot, String> {
    let mut system = state.system.write().await;
    Ok(system.get_hardware_snapshot())
}

#[command]
pub async fn get_hardware_history(state: State<'_, AppState>, duration_secs: u64) -> Result<Vec<HardwareSnapshot>, String> {
    let system = state.system.read().await;
    Ok(system.get_hardware_history(duration_secs).into_iter().cloned().collect())
}

// NVIDIA commands
#[command]
pub async fn get_nvidia_gpus(state: State<'_, AppState>) -> Result<Vec<NvidiaGpu>, String> {
    let system = state.system.read().await;
    system.get_nvidia_gpus().map_err(|e| e.to_string())
}

#[command]
pub async fn get_nvidia_processes(state: State<'_, AppState>, index: u32) -> Result<Vec<NvidiaProcess>, String> {
    let system = state.system.read().await;
    system.get_nvidia_processes(index).map_err(|e| e.to_string())
}

#[command]
pub async fn apply_nvidia_settings(state: State<'_, AppState>, settings: NvidiaSettings) -> Result<(), String> {
    let system = state.system.read().await;
    system.apply_nvidia_settings(&settings).map_err(|e| e.to_string())
}

#[command]
pub async fn get_nvidia_performance_mode(state: State<'_, AppState>, index: u32) -> Result<String, String> {
    let system = state.system.read().await;
    system.get_nvidia_performance_mode(index).map_err(|e| e.to_string()).map(|m| format!("{:?}", m))
}

#[command]
pub async fn reset_nvidia_to_defaults(state: State<'_, AppState>, index: u32) -> Result<(), String> {
    let system = state.system.read().await;
    system.reset_nvidia_to_defaults(index).map_err(|e| e.to_string())
}

// Windows Update commands
#[command]
pub async fn search_windows_updates(state: State<'_, AppState>, criteria: Option<UpdateSearchCriteria>) -> Result<Vec<WindowsUpdate>, String> {
    let system = state.system.read().await;
    system.search_windows_updates(criteria).await.map_err(|e| e.to_string())
}

#[command]
pub async fn install_windows_updates(state: State<'_, AppState>, updates: Vec<UpdateIdentity>, accept_eula: bool) -> Result<Vec<UpdateInstallResult>, String> {
    let system = state.system.read().await;
    system.install_windows_updates(updates, accept_eula).await.map_err(|e| e.to_string())
}

#[command]
pub async fn uninstall_windows_update(state: State<'_, AppState>, update_id: String, revision: u32) -> Result<UpdateInstallResult, String> {
    let system = state.system.read().await;
    system.uninstall_windows_update(&update_id, revision).await.map_err(|e| e.to_string())
}

#[command]
pub async fn hide_windows_update(state: State<'_, AppState>, update_id: String, revision: u32, hide: bool) -> Result<(), String> {
    let system = state.system.read().await;
    system.hide_windows_update(&update_id, revision, hide).await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_windows_update_history(state: State<'_, AppState>, count: Option<usize>) -> Result<Vec<UpdateHistoryEntry>, String> {
    let system = state.system.read().await;
    system.get_windows_update_history(count).await.map_err(|e| e.to_string())
}

#[command]
pub async fn is_reboot_required(state: State<'_, AppState>) -> Result<bool, String> {
    let system = state.system.read().await;
    system.is_reboot_required().await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_wu_service_status(state: State<'_, AppState>) -> Result<ServiceStatus, String> {
    let system = state.system.read().await;
    system.get_wu_service_status().await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_wu_settings(state: State<'_, AppState>) -> Result<UpdateSettings, String> {
    let system = state.system.read().await;
    system.get_wu_settings().await.map_err(|e| e.to_string())
}

#[command]
pub async fn configure_wu_settings(state: State<'_, AppState>, settings: UpdateSettings) -> Result<(), String> {
    let system = state.system.read().await;
    system.configure_wu_settings(settings).await.map_err(|e| e.to_string())
}

// Driver commands
#[command]
pub async fn get_installed_drivers(state: State<'_, AppState>) -> Result<Vec<DriverInfo>, String> {
    let system = state.system.read().await;
    system.get_installed_drivers().await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_third_party_drivers(state: State<'_, AppState>) -> Result<Vec<DriverInfo>, String> {
    let system = state.system.read().await;
    system.get_third_party_drivers().await.map_err(|e| e.to_string())
}

#[command]
pub async fn install_driver(state: State<'_, AppState>, inf_path: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.install_driver(&inf_path).await.map_err(|e| e.to_string())
}

#[command]
pub async fn uninstall_driver(state: State<'_, AppState>, oem_inf: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.uninstall_driver(&oem_inf).await.map_err(|e| e.to_string())
}

#[command]
pub async fn export_driver(state: State<'_, AppState>, oem_inf: String, destination: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.export_driver(&oem_inf, &destination).await.map_err(|e| e.to_string())
}

#[command]
pub async fn check_vendor_updates(state: State<'_, AppState>) -> Result<Vec<WingetPackage>, String> {
    let system = state.system.read().await;
    system.check_vendor_updates().await.map_err(|e| e.to_string())
}

#[command]
pub async fn update_package(state: State<'_, AppState>, package_id: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.update_package(&package_id).await.map_err(|e| e.to_string())
}

#[command]
pub async fn dism_check_health(state: State<'_, AppState>) -> Result<DismHealth, String> {
    let system = state.system.read().await;
    system.dism_check_health().await.map_err(|e| e.to_string())
}

#[command]
pub async fn dism_restore_health(state: State<'_, AppState>) -> Result<(), String> {
    let system = state.system.read().await;
    system.dism_restore_health().await.map_err(|e| e.to_string())
}

#[command]
pub async fn sfc_scan(state: State<'_, AppState>) -> Result<SfcResult, String> {
    let system = state.system.read().await;
    system.sfc_scan().await.map_err(|e| e.to_string())
}

// Process commands
#[command]
pub async fn get_processes(state: State<'_, AppState>) -> Result<Vec<ProcessInfo>, String> {
    let mut system = state.system.write().await;
    Ok(system.get_processes())
}

#[command]
pub async fn get_process(state: State<'_, AppState>, pid: u32) -> Result<Option<ProcessInfo>, String> {
    let mut system = state.system.write().await;
    Ok(system.get_process(pid))
}

#[command]
pub async fn kill_process(state: State<'_, AppState>, pid: u32, force: bool) -> Result<(), String> {
    let system = state.system.read().await;
    system.kill_process(pid, force).await.map_err(|e| e.to_string())
}

#[command]
pub async fn set_process_priority(state: State<'_, AppState>, pid: u32, priority: ProcessPriority) -> Result<(), String> {
    let system = state.system.read().await;
    system.set_process_priority(pid, priority).await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_services(state: State<'_, AppState>) -> Result<Vec<ServiceInfo>, String> {
    let system = state.system.read().await;
    system.get_services().await.map_err(|e| e.to_string())
}

#[command]
pub async fn start_service(state: State<'_, AppState>, name: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.start_service(&name).await.map_err(|e| e.to_string())
}

#[command]
pub async fn stop_service(state: State<'_, AppState>, name: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.stop_service(&name).await.map_err(|e| e.to_string())
}

#[command]
pub async fn restart_service(state: State<'_, AppState>, name: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.restart_service(&name).await.map_err(|e| e.to_string())
}

#[command]
pub async fn set_service_start_type(state: State<'_, AppState>, name: String, start_type: ServiceStartType) -> Result<(), String> {
    let system = state.system.read().await;
    system.set_service_start_type(&name, start_type).await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_startup_entries(state: State<'_, AppState>) -> Result<Vec<StartupEntry>, String> {
    let system = state.system.read().await;
    system.get_startup_entries().await.map_err(|e| e.to_string())
}

#[command]
pub async fn disable_startup(state: State<'_, AppState>, name: String, location: StartupLocation) -> Result<(), String> {
    let system = state.system.read().await;
    system.disable_startup(&name, location).await.map_err(|e| e.to_string())
}

#[command]
pub async fn enable_startup(state: State<'_, AppState>, name: String, command: String, location: StartupLocation) -> Result<(), String> {
    let system = state.system.read().await;
    system.enable_startup(&name, &command, location).await.map_err(|e| e.to_string())
}

// Registry commands
#[command]
pub async fn read_registry_key(state: State<'_, AppState>, hive: String, path: String) -> Result<RegistryKeyInfo, String> {
    let system = state.system.read().await;
    system.read_registry_key(&hive, &path).map_err(|e| e.to_string())
}

#[command]
pub async fn write_registry_value(state: State<'_, AppState>, hive: String, path: String, name: String, value_type: RegistryValueType, data: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.write_registry_value(&hive, &path, &name, value_type, &data).map_err(|e| e.to_string())
}

#[command]
pub async fn delete_registry_value(state: State<'_, AppState>, hive: String, path: String, name: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.delete_registry_value(&hive, &path, &name).map_err(|e| e.to_string())
}

#[command]
pub async fn delete_registry_key(state: State<'_, AppState>, hive: String, path: String, recursive: bool) -> Result<(), String> {
    let system = state.system.read().await;
    system.delete_registry_key(&hive, &path, recursive).map_err(|e| e.to_string())
}

#[command]
pub async fn search_registry(state: State<'_, AppState>, hive: String, path: String, pattern: String, max_results: usize) -> Result<Vec<RegistryKeyInfo>, String> {
    let system = state.system.read().await;
    system.search_registry(&hive, &path, &pattern, max_results).map_err(|e| e.to_string())
}

#[command]
pub async fn backup_registry_key(state: State<'_, AppState>, hive: String, path: String, backup_file: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.backup_registry_key(&hive, &path, &backup_file).map_err(|e| e.to_string())
}

#[command]
pub async fn restore_registry_key(state: State<'_, AppState>, backup_file: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.restore_registry_key(&backup_file).map_err(|e| e.to_string())
}

// Network commands
#[command]
pub async fn get_network_adapters(state: State<'_, AppState>) -> Result<Vec<NetworkAdapter>, String> {
    let system = state.system.read().await;
    system.get_network_adapters().await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_firewall_rules(state: State<'_, AppState>, enabled_only: bool) -> Result<Vec<FirewallRule>, String> {
    let system = state.system.read().await;
    system.get_firewall_rules(enabled_only).await.map_err(|e| e.to_string())
}

#[command]
pub async fn add_firewall_rule(state: State<'_, AppState>, rule: FirewallRule) -> Result<(), String> {
    let system = state.system.read().await;
    system.add_firewall_rule(rule).await.map_err(|e| e.to_string())
}

#[command]
pub async fn remove_firewall_rule(state: State<'_, AppState>, name: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.remove_firewall_rule(&name).await.map_err(|e| e.to_string())
}

#[command]
pub async fn set_dns_servers(state: State<'_, AppState>, adapter_name: String, servers: Vec<String>) -> Result<(), String> {
    let system = state.system.read().await;
    system.set_dns_servers(&adapter_name, servers).await.map_err(|e| e.to_string())
}

#[command]
pub async fn flush_dns(state: State<'_, AppState>) -> Result<(), String> {
    let system = state.system.read().await;
    system.flush_dns().await.map_err(|e| e.to_string())
}

#[command]
pub async fn renew_dhcp(state: State<'_, AppState>, adapter_name: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.renew_dhcp(&adapter_name).await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_network_stats(state: State<'_, AppState>) -> Result<Vec<NetworkStats>, String> {
    let system = state.system.read().await;
    system.get_network_stats().await.map_err(|e| e.to_string())
}

#[command]
pub async fn test_connectivity(state: State<'_, AppState>, target: String, port: Option<u16>) -> Result<ConnectivityResult, String> {
    let system = state.system.read().await;
    system.test_connectivity(&target, port).await.map_err(|e| e.to_string())
}

// Power commands
#[command]
pub async fn get_power_state(state: State<'_, AppState>) -> Result<SystemPowerState, String> {
    let system = state.system.read().await;
    system.get_power_state().await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_power_plans(state: State<'_, AppState>) -> Result<Vec<PowerPlan>, String> {
    let system = state.system.read().await;
    system.get_power_plans().await.map_err(|e| e.to_string())
}

#[command]
pub async fn set_active_power_plan(state: State<'_, AppState>, guid: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.set_active_power_plan(&guid).await.map_err(|e| e.to_string())
}

#[command]
pub async fn create_power_plan(state: State<'_, AppState>, name: String, based_on: Option<String>) -> Result<String, String> {
    let system = state.system.read().await;
    system.create_power_plan(&name, based_on.as_deref()).await.map_err(|e| e.to_string())
}

#[command]
pub async fn delete_power_plan(state: State<'_, AppState>, guid: String) -> Result<(), String> {
    let system = state.system.read().await;
    system.delete_power_plan(&guid).await.map_err(|e| e.to_string())
}

#[command]
pub async fn set_lid_action(state: State<'_, AppState>, action: LidAction) -> Result<(), String> {
    let system = state.system.read().await;
    system.set_lid_action(action).await.map_err(|e| e.to_string())
}

#[command]
pub async fn set_power_button_action(state: State<'_, AppState>, action: PowerButtonAction) -> Result<(), String> {
    let system = state.system.read().await;
    system.set_power_button_action(action).await.map_err(|e| e.to_string())
}

#[command]
pub async fn enable_hibernate(state: State<'_, AppState>, enable: bool) -> Result<(), String> {
    let system = state.system.read().await;
    system.enable_hibernate(enable).await.map_err(|e| e.to_string())
}

#[command]
pub async fn enable_fast_startup(state: State<'_, AppState>, enable: bool) -> Result<(), String> {
    let system = state.system.read().await;
    system.enable_fast_startup(enable).await.map_err(|e| e.to_string())
}

#[command]
pub async fn sleep(state: State<'_, AppState>) -> Result<(), String> {
    let system = state.system.read().await;
    system.sleep().await.map_err(|e| e.to_string())
}

#[command]
pub async fn hibernate(state: State<'_, AppState>) -> Result<(), String> {
    let system = state.system.read().await;
    system.hibernate().await.map_err(|e| e.to_string())
}

#[command]
pub async fn shutdown_system(state: State<'_, AppState>, force: bool, restart: bool) -> Result<(), String> {
    let system = state.system.read().await;
    system.shutdown(force, restart).await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_battery_report(state: State<'_, AppState>) -> Result<String, String> {
    let system = state.system.read().await;
    system.get_battery_report().await.map_err(|e| e.to_string())
}

// Audio commands
#[command]
pub async fn get_audio_devices(state: State<'_, AppState>, device_type: AudioDeviceType) -> Result<Vec<AudioDevice>, String> {
    let system = state.system.read().await;
    system.get_audio_devices(device_type).await.map_err(|e| e.to_string())
}

#[command]
pub async fn set_default_audio_device(state: State<'_, AppState>, device_id: String, device_type: AudioDeviceType) -> Result<(), String> {
    let system = state.system.read().await;
    system.set_default_audio_device(&device_id, device_type).await.map_err(|e| e.to_string())
}

#[command]
pub async fn set_audio_volume(state: State<'_, AppState>, device_id: String, volume: f32) -> Result<(), String> {
    let system = state.system.read().await;
    system.set_audio_volume(&device_id, volume).await.map_err(|e| e.to_string())
}

#[command]
pub async fn set_audio_mute(state: State<'_, AppState>, device_id: String, mute: bool) -> Result<(), String> {
    let system = state.system.read().await;
    system.set_audio_mute(&device_id, mute).await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_audio_sessions(state: State<'_, AppState>) -> Result<Vec<AudioSession>, String> {
    let system = state.system.read().await;
    system.get_audio_sessions().await.map_err(|e| e.to_string())
}

// AI commands
#[command]
pub async fn ai_chat(state: State<'_, AppState>, request: ChatRequest) -> Result<ChatResponse, String> {
    state.ai.chat(request).await.map_err(|e| e.to_string())
}

#[command]
pub async fn ai_transcribe(state: State<'_, AppState>, audio_path: String) -> Result<TranscriptionResult, String> {
    state.ai.transcribe(std::path::Path::new(&audio_path)).await.map_err(|e| e.to_string())
}

#[command]
pub async fn ai_synthesize(state: State<'_, AppState>, request: TtsRequest) -> Result<TtsResult, String> {
    state.ai.synthesize(request).await.map_err(|e| e.to_string())
}

#[command]
pub async fn ai_get_voices(state: State<'_, AppState>) -> Result<Vec<VoiceInfo>, String> {
    let tts = state.ai.tts.read().await;
    tts.get_available_voices().await.map_err(|e| e.to_string())
}

#[command]
pub async fn ai_search_memory(state: State<'_, AppState>, query: String, limit: usize) -> Result<Vec<SearchResult>, String> {
    state.ai.search_memory(&query, limit).await.map_err(|e| e.to_string())
}

#[command]
pub async fn ai_create_conversation(state: State<'_, AppState>, title: String) -> Result<Conversation, String> {
    state.ai.memory.create_conversation(&title, serde_json::Value::Null).await.map_err(|e| e.to_string())
}

#[command]
pub async fn ai_get_conversations(state: State<'_, AppState>, limit: usize, offset: usize) -> Result<Vec<Conversation>, String> {
    state.ai.memory.list_conversations(limit, offset).await.map_err(|e| e.to_string())
}

#[command]
pub async fn ai_get_messages(state: State<'_, AppState>, conversation_id: String, limit: Option<usize>) -> Result<Vec<Message>, String> {
    state.ai.memory.get_messages(&conversation_id, limit, None).await.map_err(|e| e.to_string())
}

#[command]
pub async fn ai_add_document(state: State<'_, AppState>, document: Document) -> Result<(), String> {
    state.ai.memory.add_document(document).await.map_err(|e| e.to_string())
}

#[command]
pub async fn ai_set_knowledge(state: State<'_, AppState>, key: String, value: String, category: String, confidence: f32, source: String) -> Result<(), String> {
    state.ai.memory.set_knowledge(&key, &value, &category, confidence, &source).await.map_err(|e| e.to_string())
}

#[command]
pub async fn ai_get_knowledge(state: State<'_, AppState>, key: String) -> Result<Option<KnowledgeEntry>, String> {
    state.ai.memory.get_knowledge(&key).await.map_err(|e| e.to_string())
}

// Context commands
#[command]
pub async fn get_context(state: State<'_, AppState>) -> Result<Vec<crate::ai::context::ContextMessage>, String> {
    let context = state.ai.context.read().await;
    Ok(context.get_messages())
}

#[command]
pub async fn add_context_message(state: State<'_, AppState>, role: String, content: String, name: Option<String>) -> Result<(), String> {
    let mut context = state.ai.context.write().await;
    match role.as_str() {
        "system" => context.add_system(&content),
        "user" => context.add_user(&content, name),
        "assistant" => context.add_assistant(&content, name),
        _ => return Err("Invalid role".to_string()),
    }
    Ok(())
}

#[command]
pub async fn clear_context(state: State<'_, AppState>, keep_system: bool) -> Result<(), String> {
    let mut context = state.ai.context.write().await;
    context.clear(keep_system);
    Ok(())
}

// Planner commands
#[command]
pub async fn create_plan(state: State<'_, AppState>, goal: String, context: String) -> Result<Plan, String> {
    state.ai.planner.create_plan(&goal, &context).await.map_err(|e| e.to_string())
}

#[command]
pub async fn execute_plan(state: State<'_, AppState>, plan: Plan) -> Result<Plan, String> {
    // In production, would use a callback that prompts user for confirmation
    let confirm_callback = |_: &PlanStep| -> Result<bool, String> { Ok(true) };
    state.ai.planner.execute_plan(plan, confirm_callback).await.map_err(|e| e.to_string())
}

#[command]
pub async fn get_available_tools(state: State<'_, AppState>) -> Result<Vec<ToolSpec>, String> {
    Ok(state.ai.planner.list_tools().into_iter().cloned().collect())
}

// System info
#[command]
pub async fn get_app_version() -> Result<String, String> {
    Ok(env!("CARGO_PKG_VERSION").to_string())
}

#[command]
pub async fn get_system_info(state: State<'_, AppState>) -> Result<serde_json::Value, String> {
    let mut system = state.system.write().await;
    let snapshot = system.get_hardware_snapshot();
    Ok(serde_json::to_value(snapshot).map_err(|e| e.to_string())?)
}