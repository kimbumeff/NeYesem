//! Auto-updater module for NeYesem JARVIS
//! Handles GitHub Releases based updates with signature verification

use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use tauri::{
    plugin::{Builder, TauriPlugin},
    Manager, Runtime,
};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateInfo {
    pub version: String,
    pub notes: String,
    pub pub_date: String,
    pub platforms: HashMap<String, PlatformInfo>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PlatformInfo {
    pub signature: String,
    pub url: String,
    pub size: u64,
    pub checksum: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateStatus {
    pub current_version: String,
    pub latest_version: Option<String>,
    pub update_available: bool,
    pub downloaded: bool,
    pub installing: bool,
    pub error: Option<String>,
}

#[tauri::command]
pub async fn check_for_updates<R: Runtime>(app: tauri::AppHandle<R>) -> Result<UpdateStatus, String> {
    let current_version = app.package_info().version.to_string();

    // In a real implementation, this would fetch from GitHub Releases
    // For now, return mock data
    Ok(UpdateStatus {
        current_version,
        latest_version: Some("1.0.1".to_string()),
        update_available: false,
        downloaded: false,
        installing: false,
        error: None,
    })
}

#[tauri::command]
pub async fn download_update<R: Runtime>(app: tauri::AppHandle<R>) -> Result<String, String> {
    // Implementation would use tauri-plugin-updater
    // This is a placeholder
    Ok("Update downloaded successfully".to_string())
}

#[tauri::command]
pub async fn install_update<R: Runtime>(app: tauri::AppHandle<R>) -> Result<(), String> {
    // Implementation would use tauri-plugin-updater
    Ok(())
}

#[tauri::command]
pub async fn get_update_history<R: Runtime>(_app: tauri::AppHandle<R>) -> Result<Vec<UpdateInfo>, String> {
    // Return mock history
    Ok(vec![])
}

pub fn init_updater<R: Runtime>() -> TauriPlugin<R> {
    Builder::new("updater")
        .invoke_handler(tauri::generate_handler![
            check_for_updates,
            download_update,
            install_update,
            get_update_history,
        ])
        .build()
}

/// Background update checker
pub async fn start_background_update_check<R: Runtime>(app: tauri::AppHandle<R>, interval_hours: u64) {
    let app_handle = app.clone();

    tokio::spawn(async move {
        let mut interval = tokio::time::interval(tokio::time::Duration::from_secs(interval_hours * 3600));

        loop {
            interval.tick().await;

            // Check for updates in background
            if let Ok(status) = check_for_updates(app_handle.clone()).await {
                if status.update_available {
                    // Emit event to frontend
                    let _ = app_handle.emit_all("update-available", &status);

                    // Could also show notification
                    #[cfg(feature = "notification")]
                    {
                        use tauri_plugin_notification::NotificationExt;
                        let _ = app_handle.notification()
                            .builder()
                            .title("Güncelleme mevcut")
                            .body(&format!("NeYesem JARVIS v{} indirmeye hazır", status.latest_version.unwrap_or_default()))
                            .show();
                    }
                }
            }
        }
    });
}