use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use std::process::Command;
use tokio::process::Command as TokioCommand;
use tracing::{debug, info, warn};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DriverInfo {
    pub name: String,
    pub version: String,
    pub provider: String,
    pub date: String,
    pub class: String,
    pub inf_name: String,
    pub hardware_ids: Vec<String>,
    pub compatible_ids: Vec<String>,
    pub is_signed: bool,
    pub signer: Option<String>,
    pub device_id: String,
    pub device_name: String,
    pub status: DriverStatus,
    pub problem_code: Option<u32>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DriverStatus {
    Unknown,
    Installed,
    NotInstalled,
    Disabled,
    Error,
    UpdateAvailable,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DriverUpdate {
    pub driver: DriverInfo,
    pub new_version: String,
    pub new_date: String,
    pub download_url: Option<String>,
    pub size_mb: Option<u64>,
    pub severity: UpdateSeverity,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum UpdateSeverity {
    Critical,
    Important,
    Recommended,
    Optional,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct WingetPackage {
    pub id: String,
    pub name: String,
    pub version: String,
    pub source: String,
    pub description: Option<String>,
    pub publisher: Option<String>,
    pub is_installed: bool,
    pub installed_version: Option<String>,
    pub available_version: Option<String>,
}

pub struct DriverManager {
    use_powershell: bool,
}

impl DriverManager {
    pub fn new() -> Self {
        Self { use_powershell: true }
    }

    /// Get all installed drivers using PowerShell
    pub async fn get_installed_drivers(&self) -> Result<Vec<DriverInfo>> {
        let script = r#"
            Get-WmiObject Win32_PnPSignedDriver | Select-Object DeviceName, DriverVersion, DriverProviderName, DriverDate, InfName, HardwareID, CompatID, IsSigned, Signer, DeviceID, ClassGuid | ConvertTo-Json -Depth 5
        "#;

        let output = self.run_powershell(script).await?;
        self.parse_drivers(&output)
    }

    /// Get driver updates via Windows Update
    pub async fn check_driver_updates(&self) -> Result<Vec<DriverUpdate>> {
        let script = r#"
            Import-Module PSWindowsUpdate
            Get-WindowsUpdate -Category Drivers -MicrosoftUpdate | Select-Object @{Name='UpdateId';Expression={$_.UpdateIdentity.UpdateId}}, @{Name='RevisionNumber';Expression={$_.UpdateIdentity.RevisionNumber}}, Title, Description, @{Name='Categories';Expression={$_.Categories | Select-Object -ExpandProperty Name}}, KBArticleIDs, DownloadSize, InstallSize, IsInstalled, IsHidden, IsMandatory, RebootRequired | ConvertTo-Json -Depth 5
        "#;

        let output = self.run_powershell(script).await?;
        // Parse and match with installed drivers
        Ok(vec![]) // Placeholder
    }

    /// Install/update a driver via pnputil
    pub async fn install_driver(&self, inf_path: &str) -> Result<()> {
        let output = TokioCommand::new("pnputil.exe")
            .args(["/add-driver", inf_path, "/install"])
            .output()
            .await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("pnputil install failed: {}", stderr));
        }

        Ok(())
    }

    /// Uninstall a driver
    pub async fn uninstall_driver(&self, oem_inf: &str) -> Result<()> {
        let output = TokioCommand::new("pnputil.exe")
            .args(["/delete-driver", oem_inf, "/uninstall", "/force"])
            .output()
            .await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("pnputil uninstall failed: {}", stderr));
        }

        Ok(())
    }

    /// Export driver backup
    pub async fn export_driver(&self, oem_inf: &str, destination: &str) -> Result<()> {
        let output = TokioCommand::new("pnputil.exe")
            .args(["/export-driver", oem_inf, destination])
            .output()
            .await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("pnputil export failed: {}", stderr));
        }

        Ok(())
    }

    /// List all third-party drivers (non-Microsoft)
    pub async fn get_third_party_drivers(&self) -> Result<Vec<DriverInfo>> {
        let all = self.get_installed_drivers().await?;
        Ok(all.into_iter()
            .filter(|d| !d.provider.to_lowercase().contains("microsoft"))
            .collect())
    }

    /// Check for driver updates via winget (for vendor packages)
    pub async fn check_vendor_updates(&self) -> Result<Vec<WingetPackage>> {
        let output = TokioCommand::new("winget.exe")
            .args(["list", "--source", "winget", "--accept-source-agreements"])
            .output()
            .await?;

        let stdout = String::from_utf8_lossy(&output.stdout);
        self.parse_winget_list(&stdout)
    }

    /// Update a package via winget
    pub async fn update_package(&self, package_id: &str) -> Result<()> {
        let output = TokioCommand::new("winget.exe")
            .args(["upgrade", "--id", package_id, "--accept-source-agreements", "--accept-package-agreements"])
            .output()
            .await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("winget upgrade failed: {}", stderr));
        }

        Ok(())
    }

    /// Use DISM to check component store health
    pub async fn dism_check_health(&self) -> Result<DismHealth> {
        let output = TokioCommand::new("dism.exe")
            .args(["/online", "/cleanup-image", "/checkhealth"])
            .output()
            .await?;

        let stdout = String::from_utf8_lossy(&output.stdout);
        Ok(DismHealth {
            healthy: output.status.success(),
            details: stdout.trim().to_string(),
        })
    }

    /// Use DISM to restore health
    pub async fn dism_restore_health(&self) -> Result<()> {
        let output = TokioCommand::new("dism.exe")
            .args(["/online", "/cleanup-image", "/restorehealth"])
            .output()
            .await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("DISM restorehealth failed: {}", stderr));
        }

        Ok(())
    }

    /// Use SFC to scan system files
    pub async fn sfc_scan(&self) -> Result<SfcResult> {
        let output = TokioCommand::new("sfc.exe")
            .args(["/scannow"])
            .output()
            .await?;

        let stdout = String::from_utf8_lossy(&output.stdout);
        Ok(SfcResult {
            success: output.status.success(),
            details: stdout.trim().to_string(),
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
            warn!("PowerShell stderr: {}", stderr);
        }

        Ok(String::from_utf8_lossy(&output.stdout).trim().to_string())
    }

    fn parse_drivers(&self, json: &str) -> Result<Vec<DriverInfo>> {
        if json.trim().is_empty() || json.trim() == "null" || json.trim() == "[]" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(json)?;
        let drivers = if value.is_array() {
            value.as_array().unwrap()
        } else {
            &vec![value]
        };

        let mut result = Vec::new();
        for d in drivers {
            result.push(DriverInfo {
                name: d.get("DeviceName").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                version: d.get("DriverVersion").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                provider: d.get("DriverProviderName").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                date: d.get("DriverDate").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                class: d.get("ClassGuid").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                inf_name: d.get("InfName").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                hardware_ids: d.get("HardwareID").and_then(|v| v.as_array())
                    .map(|arr| arr.iter().filter_map(|v| v.as_str()).map(|s| s.to_string()).collect())
                    .unwrap_or_default(),
                compatible_ids: d.get("CompatID").and_then(|v| v.as_array())
                    .map(|arr| arr.iter().filter_map(|v| v.as_str()).map(|s| s.to_string()).collect())
                    .unwrap_or_default(),
                is_signed: d.get("IsSigned").and_then(|v| v.as_bool()).unwrap_or(false),
                signer: d.get("Signer").and_then(|v| v.as_str()).map(|s| s.to_string()),
                device_id: d.get("DeviceID").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                device_name: d.get("DeviceName").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                status: DriverStatus::Installed,
                problem_code: None,
            });
        }

        Ok(result)
    }

    fn parse_winget_list(&self, output: &str) -> Result<Vec<WingetPackage>> {
        // Winget output is a table, not JSON. Parse lines.
        // This is a simplified parser - in production use `winget list --json`
        let mut packages = Vec::new();
        let lines: Vec<&str> = output.lines().collect();

        let mut in_table = false;
        for line in lines {
            if line.contains("---") {
                in_table = true;
                continue;
            }
            if !in_table || line.trim().is_empty() {
                continue;
            }

            // Simple column parsing - winget aligns columns with spaces
            let parts: Vec<&str> = line.split_whitespace().collect();
            if parts.len() >= 4 {
                packages.push(WingetPackage {
                    id: parts[0].to_string(),
                    name: parts[1].to_string(),
                    version: parts[2].to_string(),
                    source: parts[3].to_string(),
                    description: None,
                    publisher: None,
                    is_installed: true,
                    installed_version: Some(parts[2].to_string()),
                    available_version: None,
                });
            }
        }

        Ok(packages)
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct DismHealth {
    pub healthy: bool,
    pub details: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SfcResult {
    pub success: bool,
    pub details: String,
}

impl Default for DriverManager {
    fn default() -> Self {
        Self::new()
    }
}