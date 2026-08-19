#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod core;
mod system;
mod ai;
mod ipc;

use crate::core::CoreSystem;
use crate::ipc::AppState;
use tauri::{Manager, WindowEvent};

#[cfg(target_os = "windows")]
use tauri_plugin_global_shortcut::{GlobalShortcutExt, Shortcut};

fn main() {
    // Initialize logging
    tracing_subscriber::fmt()
        .with_env_filter(tracing_subscriber::EnvFilter::from_default_env())
        .init();

    tauri::Builder::default()
        .plugin(tauri_plugin_global_shortcut::Builder::new()
            .with_handler(|app, shortcut, event| {
                if shortcut == &Shortcut::new(Some(tauri_plugin_global_shortcut::Modifiers::CONTROL), tauri_plugin_global_shortcut::Code::Space) {
                    if let Some(window) = app.get_webview_window("main") {
                        if event.state == tauri_plugin_global_shortcut::ShortcutState::Pressed {
                            let visible = window.is_visible().unwrap_or(false);
                            if visible {
                                window.hide().unwrap();
                            } else {
                                window.show().unwrap();
                                window.set_focus().unwrap();
                            }
                        }
                    }
                }
            })
            .build())
        .plugin(tauri_plugin_updater::Builder::new().build())
        .setup(|app| {
            // Initialize app state
            let state = tauri::async_runtime::block_on(async {
                AppState::new().await
            })?;
            app.manage(state);

            // Configure main window
            if let Some(window) = app.get_webview_window("main") {
                #[cfg(target_os = "windows")]
                {
                    window.set_decorations(false).ok();
                    window.set_shadow(true).ok();
                }
            }

            // Register global shortcut
            let _ = app.global_shortcut().register(Shortcut::new(
                Some(tauri_plugin_global_shortcut::Modifiers::CONTROL),
                tauri_plugin_global_shortcut::Code::Space
            ));

            Ok(())
        })
        .on_window_event(|event| match event.event() {
            WindowEvent::CloseRequested { api, .. } => {
                // Hide instead of close for tray apps
                if let Some(window) = event.window().app_handle().get_webview_window("main") {
                    if window.is_visible().unwrap_or(false) {
                        window.hide().unwrap();
                        api.prevent_close();
                    }
                }
            }
            WindowEvent::Focused(focused) => {
                event.window().emit("focus-changed", focused).unwrap();
            }
            _ => {}
        })
        .invoke_handler(tauri::generate_handler![
            // Core
            crate::ipc::commands::request_permission,
            crate::ipc::commands::grant_permission,
            crate::ipc::commands::get_audit_log,
            crate::ipc::commands::query_audit_log,
            crate::ipc::commands::export_audit_log,
            crate::ipc::commands::get_audit_stats,

            // Hardware
            crate::ipc::commands::get_hardware_snapshot,
            crate::ipc::commands::get_hardware_history,

            // NVIDIA
            crate::ipc::commands::get_nvidia_gpus,
            crate::ipc::commands::get_nvidia_processes,
            crate::ipc::commands::apply_nvidia_settings,
            crate::ipc::commands::get_nvidia_performance_mode,
            crate::ipc::commands::reset_nvidia_to_defaults,

            // Windows Update
            crate::ipc::commands::search_windows_updates,
            crate::ipc::commands::install_windows_updates,
            crate::ipc::commands::uninstall_windows_update,
            crate::ipc::commands::hide_windows_update,
            crate::ipc::commands::get_windows_update_history,
            crate::ipc::commands::is_reboot_required,
            crate::ipc::commands::get_wu_service_status,
            crate::ipc::commands::get_wu_settings,
            crate::ipc::commands::configure_wu_settings,

            // Drivers
            crate::ipc::commands::get_installed_drivers,
            crate::ipc::commands::get_third_party_drivers,
            crate::ipc::commands::install_driver,
            crate::ipc::commands::uninstall_driver,
            crate::ipc::commands::export_driver,
            crate::ipc::commands::check_vendor_updates,
            crate::ipc::commands::update_package,
            crate::ipc::commands::dism_check_health,
            crate::ipc::commands::dism_restore_health,
            crate::ipc::commands::sfc_scan,

            // Processes
            crate::ipc::commands::get_processes,
            crate::ipc::commands::get_process,
            crate::ipc::commands::kill_process,
            crate::ipc::commands::set_process_priority,
            crate::ipc::commands::get_services,
            crate::ipc::commands::start_service,
            crate::ipc::commands::stop_service,
            crate::ipc::commands::restart_service,
            crate::ipc::commands::set_service_start_type,
            crate::ipc::commands::get_startup_entries,
            crate::ipc::commands::disable_startup,
            crate::ipc::commands::enable_startup,

            // Registry
            crate::ipc::commands::read_registry_key,
            crate::ipc::commands::write_registry_value,
            crate::ipc::commands::delete_registry_value,
            crate::ipc::commands::delete_registry_key,
            crate::ipc::commands::search_registry,
            crate::ipc::commands::backup_registry_key,
            crate::ipc::commands::restore_registry_key,

            // Network
            crate::ipc::commands::get_network_adapters,
            crate::ipc::commands::get_firewall_rules,
            crate::ipc::commands::add_firewall_rule,
            crate::ipc::commands::remove_firewall_rule,
            crate::ipc::commands::set_dns_servers,
            crate::ipc::commands::flush_dns,
            crate::ipc::commands::renew_dhcp,
            crate::ipc::commands::get_network_stats,
            crate::ipc::commands::test_connectivity,

            // Power
            crate::ipc::commands::get_power_state,
            crate::ipc::commands::get_power_plans,
            crate::ipc::commands::set_active_power_plan,
            crate::ipc::commands::create_power_plan,
            crate::ipc::commands::delete_power_plan,
            crate::ipc::commands::set_lid_action,
            crate::ipc::commands::set_power_button_action,
            crate::ipc::commands::enable_hibernate,
            crate::ipc::commands::enable_fast_startup,
            crate::ipc::commands::sleep,
            crate::ipc::commands::hibernate,
            crate::ipc::commands::shutdown_system,
            crate::ipc::commands::get_battery_report,

            // Audio
            crate::ipc::commands::get_audio_devices,
            crate::ipc::commands::set_default_audio_device,
            crate::ipc::commands::set_audio_volume,
            crate::ipc::commands::set_audio_mute,
            crate::ipc::commands::get_audio_sessions,

            // AI
            crate::ipc::commands::ai_chat,
            crate::ipc::commands::ai_transcribe,
            crate::ipc::commands::ai_synthesize,
            crate::ipc::commands::ai_get_voices,
            crate::ipc::commands::ai_search_memory,
            crate::ipc::commands::ai_create_conversation,
            crate::ipc::commands::ai_get_conversations,
            crate::ipc::commands::ai_get_messages,
            crate::ipc::commands::ai_add_document,
            crate::ipc::commands::ai_set_knowledge,
            crate::ipc::commands::ai_get_knowledge,

            // Context
            crate::ipc::commands::get_context,
            crate::ipc::commands::add_context_message,
            crate::ipc::commands::clear_context,

            // Planner
            crate::ipc::commands::create_plan,
            crate::ipc::commands::execute_plan,
            crate::ipc::commands::get_available_tools,

            // System info
            crate::ipc::commands::get_app_version,
            crate::ipc::commands::get_system_info,
        ])
        .run(tauri::generate_context!())
        .expect("error while running tauri application");
}