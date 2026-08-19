use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use std::process::Command;
use std::time::Duration;
use tokio::process::Command as TokioCommand;
use tracing::{debug, info, warn};

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum UpdateCategory {
    Critical,
    Security,
    Definition,
    Driver,
    FeaturePack,
    Rollup,
    Tool,
    UpdateRollup,
    Other(String),
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum UpdateAction {
    Install,
    Uninstall,
    Hide,
    Restore,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct WindowsUpdate {
    pub identity: UpdateIdentity,
    pub title: String,
    pub description: String,
    pub categories: Vec<UpdateCategory>,
    pub kb_article_ids: Vec<String>,
    pub support_url: Option<String>,
    pub download_size_mb: Option<u64>,
    pub install_size_mb: Option<u64>,
    pub is_installed: bool,
    pub is_hidden: bool,
    pub is_mandatory: bool,
    pub requires_reboot: bool,
    pub last_deployment_change_time: Option<String>,
    pub more_info_url: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq, Hash)]
pub struct UpdateIdentity {
    pub update_id: String,
    pub revision_number: u32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateSearchCriteria {
    pub is_installed: Option<bool>,
    pub is_hidden: Option<bool>,
    pub categories: Vec<UpdateCategory>,
    pub kb_article_id: Option<String>,
    pub search_text: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateInstallResult {
    pub update_id: String,
    pub revision_number: u32,
    pub hresult: i32,
    pub result_code: ResultCode,
    pub reboot_required: bool,
    pub error_message: Option<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ResultCode {
    Succeeded,
    SucceededWithErrors,
    Failed,
    Aborted,
    InProgress,
    NotStarted,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateHistoryEntry {
    pub title: String,
    pub date: String,
    pub status: String,
    pub kb_article_ids: Vec<String>,
    pub update_id: String,
    pub revision_number: u32,
}

pub struct WindowsUpdateManager {
    use_powershell: bool,
}

impl WindowsUpdateManager {
    pub fn new() -> Self {
        Self { use_powershell: true }
    }

    /// Search for updates using PowerShell Windows Update module
    pub async fn search_updates(&self, criteria: Option<UpdateSearchCriteria>) -> Result<Vec<WindowsUpdate>> {
        let mut script = String::new();
        script.push_str(r#"
            # Ensure PSWindowsUpdate module is available
            if (-not (Get-Module -ListAvailable -Name PSWindowsUpdate)) {
                Write-Error "PSWindowsUpdate module not installed. Installing..."
                Install-Module -Name PSWindowsUpdate -Force -Scope CurrentUser -ErrorAction Stop
                Import-Module PSWindowsUpdate
            } else {
                Import-Module PSWindowsUpdate
            }
        "#);

        script.push_str("Get-WindowsUpdate ");

        if let Some(c) = criteria {
            let mut filters = Vec::new();

            if let Some(installed) = c.is_installed {
                filters.push(format!("-IsInstalled ${}", installed.to_string().to_lowercase()));
            }
            if let Some(hidden) = c.is_hidden {
                filters.push(format!("-IsHidden ${}", hidden.to_string().to_lowercase()));
            }
            if let Some(kb) = c.kb_article_id {
                filters.push(format!("-KBArticleID \"{}\"", kb));
            }

            if !filters.is_empty() {
                script.push_str(&filters.join(" "));
                script.push_str(" ");
            }
        }

        script.push_str(" | Select-Object @{Name='UpdateId';Expression={$_.UpdateIdentity.UpdateId}}, @{Name='RevisionNumber';Expression={$_.UpdateIdentity.RevisionNumber}}, Title, Description, @{Name='Categories';Expression={$_.Categories | Select-Object -ExpandProperty Name}}, KBArticleIDs, SupportUrl, DownloadSize, InstallSize, IsInstalled, IsHidden, IsMandatory, RebootRequired, LastDeploymentChangeTime, MoreInfoUrl | ConvertTo-Json -Depth 5");

        let output = self.run_powershell(&script).await?;
        self.parse_updates_json(&output)
    }

    /// Install specific updates by ID
    pub async fn install_updates(&self, update_ids: Vec<UpdateIdentity>, accept_eula: bool) -> Result<Vec<UpdateInstallResult>> {
        let ids_json = serde_json::to_string(&update_ids)?;

        let mut script = String::new();
        script.push_str(r#"
            Import-Module PSWindowsUpdate
            $ids = "#);
        script.push_str(&ids_json);
        script.push_str(r#"
            $results = @()
            foreach ($id in $ids) {
                try {
                    $result = Install-WindowsUpdate -UpdateID $id.UpdateId -RevisionNumber $id.RevisionNumber -AcceptAll -AutoReboot:$false -ErrorAction Stop
                    $results += @{
                        UpdateId = $id.UpdateId
                        RevisionNumber = $id.RevisionNumber
                        HResult = 0
                        ResultCode = "Succeeded"
                        RebootRequired = $result.RebootRequired
                        ErrorMessage = $null
                    }
                } catch {
                    $results += @{
                        UpdateId = $id.UpdateId
                        RevisionNumber = $id.RevisionNumber
                        HResult = $_.Exception.HResult
                        ResultCode = "Failed"
                        RebootRequired = $false
                        ErrorMessage = $_.Exception.Message
                    }
                }
            }
            $results | ConvertTo-Json -Depth 5
        "#);

        let output = self.run_powershell(&script).await?;
        self.parse_install_results(&output)
    }

    /// Uninstall an update
    pub async fn uninstall_update(&self, update_id: &str, revision: u32) -> Result<UpdateInstallResult> {
        let script = format!(r#"
            Import-Module PSWindowsUpdate
            $result = Uninstall-WindowsUpdate -UpdateID "{}" -RevisionNumber {} -ErrorAction Stop
            @{{
                UpdateId = "{}"
                RevisionNumber = {}
                HResult = 0
                ResultCode = "Succeeded"
                RebootRequired = $result.RebootRequired
                ErrorMessage = $null
            }} | ConvertTo-Json
        "#, update_id, revision, update_id, revision);

        let output = self.run_powershell(&script).await?;
        let mut results = self.parse_install_results(&output)?;
        Ok(results.pop().unwrap_or(UpdateInstallResult {
            update_id: update_id.to_string(),
            revision_number: revision,
            hresult: -1,
            result_code: ResultCode::Failed,
            reboot_required: false,
            error_message: Some("Parse error".to_string()),
        }))
    }

    /// Hide an update (prevent it from being installed)
    pub async fn hide_update(&self, update_id: &str, revision: u32, hide: bool) -> Result<()> {
        let action = if hide { "Hide" } else { "Restore" };
        let script = format!(r#"
            Import-Module PSWindowsUpdate
            {}-WindowsUpdate -UpdateID "{}" -RevisionNumber {} -ErrorAction Stop
        "#, action, update_id, revision);

        self.run_powershell(&script).await?;
        Ok(())
    }

    /// Get update history
    pub async fn get_history(&self, count: Option<usize>) -> Result<Vec<UpdateHistoryEntry>> {
        let count = count.unwrap_or(50);
        let script = format!(r#"
            Import-Module PSWindowsUpdate
            Get-WUHistory -MaxEntries {} | Select-Object Title, Date, Status, KBArticleIDs, @{{Name='UpdateId';Expression={{$_.UpdateIdentity.UpdateId}}}}, @{{Name='RevisionNumber';Expression={{$_.UpdateIdentity.RevisionNumber}}}} | ConvertTo-Json -Depth 5
        "#, count);

        let output = self.run_powershell(&script).await?;
        self.parse_history(&output)
    }

    /// Check if reboot is required
    pub async fn is_reboot_required(&self) -> Result<bool> {
        let script = r#"
            $pending = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired" -ErrorAction SilentlyContinue
            $pending2 = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Updates" -Name "UpdateExeVolatile" -ErrorAction SilentlyContinue
            $cim = Get-CimInstance -Namespace "root/ccm/ClientSDK" -ClassName "CCM_ClientUtilities" -ErrorAction SilentlyContinue
            $reboot = $pending -or $pending2 -or ($cim -and $cim.DetermineIfRebootPending().RebootPending)
            @{ RebootRequired = $reboot } | ConvertTo-Json
        "#;

        let output = self.run_powershell(script).await?;
        let json: serde_json::Value = serde_json::from_str(&output)?;
        Ok(json.get("RebootRequired").and_then(|v| v.as_bool()).unwrap_or(false))
    }

    /// Get Windows Update service status
    pub async fn get_service_status(&self) -> Result<ServiceStatus> {
        let script = r#"
            $wu = Get-Service wuauserv
            $bits = Get-Service bits
            $dosvc = Get-Service DoSvc
            @{
                Wuauserv = @{ Name = $wu.Name; Status = $wu.Status.ToString(); StartType = $wu.StartType.ToString() }
                Bits = @{ Name = $bits.Name; Status = $bits.Status.ToString(); StartType = $bits.StartType.ToString() }
                DoSvc = @{ Name = $dosvc.Name; Status = $dosvc.Status.ToString(); StartType = $dosvc.StartType.ToString() }
            } | ConvertTo-Json
        "#;

        let output = self.run_powershell(script).await?;
        Ok(serde_json::from_str(&output)?)
    }

    /// Configure Windows Update settings
    pub async fn configure_settings(&self, settings: UpdateSettings) -> Result<()> {
        let script = format!(r#"
            Import-Module PSWindowsUpdate
            # Configure via registry
            $reg = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
            if (-not (Test-Path $reg)) {{ New-Item -Path $reg -Force | Out-Null }}

            Set-ItemProperty -Path $reg -Name "NoAutoUpdate" -Value {} -Force
            Set-ItemProperty -Path $reg -Name "AUOptions" -Value {} -Force
            Set-ItemProperty -Path $reg -Name "ScheduledInstallDay" -Value {} -Force
            Set-ItemProperty -Path $reg -Name "ScheduledInstallTime" -Value {} -Force
            Set-ItemProperty -Path $reg -Name "AutoInstallMinorUpdates" -Value {} -Force
            Set-ItemProperty -Path $reg -Name "UseWUServer" -Value {} -Force

            # Restart service
            Restart-Service wuauserv -Force
        "#,
            if settings.no_auto_update { 1 } else { 0 },
            settings.au_options as u32,
            settings.scheduled_install_day as u32,
            settings.scheduled_install_time,
            if settings.auto_install_minor { 1 } else { 0 },
            if settings.use_wu_server { 1 } else { 0 }
        );

        self.run_powershell(&script).await?;
        Ok(())
    }

    /// Get current update settings
    pub async fn get_settings(&self) -> Result<UpdateSettings> {
        let script = r#"
            $reg = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU"
            if (Test-Path $reg) {
                $props = Get-ItemProperty -Path $reg
                @{
                    NoAutoUpdate = $props.NoAutoUpdate -eq 1
                    AUOptions = $props.AUOptions
                    ScheduledInstallDay = $props.ScheduledInstallDay
                    ScheduledInstallTime = $props.ScheduledInstallTime
                    AutoInstallMinorUpdates = $props.AutoInstallMinorUpdates -eq 1
                    UseWUServer = $props.UseWUServer -eq 1
                } | ConvertTo-Json
            } else {
                @{
                    NoAutoUpdate = $false
                    AUOptions = 4
                    ScheduledInstallDay = 0
                    ScheduledInstallTime = 3
                    AutoInstallMinorUpdates = $true
                    UseWUServer = $false
                } | ConvertTo-Json
            }
        "#;

        let output = self.run_powershell(script).await?;
        Ok(serde_json::from_str(&output)?)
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
            // Don't fail on stderr, some modules write to stderr
        }

        let stdout = String::from_utf8_lossy(&output.stdout);
        Ok(stdout.trim().to_string())
    }

    fn parse_updates_json(&self, json: &str) -> Result<Vec<WindowsUpdate>> {
        if json.trim().is_empty() || json.trim() == "null" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(json)?;
        let updates = if value.is_array() {
            value.as_array().unwrap()
        } else {
            &vec![value]
        };

        let mut result = Vec::new();
        for u in updates {
            let update = WindowsUpdate {
                identity: UpdateIdentity {
                    update_id: u.get("UpdateId").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                    revision_number: u.get("RevisionNumber").and_then(|v| v.as_u64()).unwrap_or(0) as u32,
                },
                title: u.get("Title").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                description: u.get("Description").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                categories: u.get("Categories").and_then(|v| v.as_array())
                    .map(|arr| arr.iter().filter_map(|v| v.as_str()).map(|s| self.parse_category(s)).collect())
                    .unwrap_or_default(),
                kb_article_ids: u.get("KBArticleIDs").and_then(|v| v.as_array())
                    .map(|arr| arr.iter().filter_map(|v| v.as_str()).map(|s| s.to_string()).collect())
                    .unwrap_or_default(),
                support_url: u.get("SupportUrl").and_then(|v| v.as_str()).map(|s| s.to_string()),
                download_size_mb: u.get("DownloadSize").and_then(|v| v.as_u64()).map(|b| b / (1024 * 1024)),
                install_size_mb: u.get("InstallSize").and_then(|v| v.as_u64()).map(|b| b / (1024 * 1024)),
                is_installed: u.get("IsInstalled").and_then(|v| v.as_bool()).unwrap_or(false),
                is_hidden: u.get("IsHidden").and_then(|v| v.as_bool()).unwrap_or(false),
                is_mandatory: u.get("IsMandatory").and_then(|v| v.as_bool()).unwrap_or(false),
                requires_reboot: u.get("RebootRequired").and_then(|v| v.as_bool()).unwrap_or(false),
                last_deployment_change_time: u.get("LastDeploymentChangeTime").and_then(|v| v.as_str()).map(|s| s.to_string()),
                more_info_url: u.get("MoreInfoUrl").and_then(|v| v.as_str()).map(|s| s.to_string()),
            };
            result.push(update);
        }

        Ok(result)
    }

    fn parse_category(&self, s: &str) -> UpdateCategory {
        match s.to_lowercase().as_str() {
            "criticalupdates" => UpdateCategory::Critical,
            "securityupdates" => UpdateCategory::Security,
            "definitionupdates" => UpdateCategory::Definition,
            "drivers" => UpdateCategory::Driver,
            "featurepacks" => UpdateCategory::FeaturePack,
            "updaterollups" => UpdateCategory::Rollup,
            "tools" => UpdateCategory::Tool,
            _ => UpdateCategory::Other(s.to_string()),
        }
    }

    fn parse_install_results(&self, json: &str) -> Result<Vec<UpdateInstallResult>> {
        if json.trim().is_empty() || json.trim() == "null" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(json)?;
        let results = if value.is_array() {
            value.as_array().unwrap()
        } else {
            &vec![value]
        };

        let mut out = Vec::new();
        for r in results {
            let result = UpdateInstallResult {
                update_id: r.get("UpdateId").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                revision_number: r.get("RevisionNumber").and_then(|v| v.as_u64()).unwrap_or(0) as u32,
                hresult: r.get("HResult").and_then(|v| v.as_i64()).unwrap_or(0) as i32,
                result_code: match r.get("ResultCode").and_then(|v| v.as_str()).unwrap_or("") {
                    "Succeeded" => ResultCode::Succeeded,
                    "SucceededWithErrors" => ResultCode::SucceededWithErrors,
                    "Failed" => ResultCode::Failed,
                    "Aborted" => ResultCode::Aborted,
                    "InProgress" => ResultCode::InProgress,
                    _ => ResultCode::NotStarted,
                },
                reboot_required: r.get("RebootRequired").and_then(|v| v.as_bool()).unwrap_or(false),
                error_message: r.get("ErrorMessage").and_then(|v| v.as_str()).map(|s| s.to_string()),
            };
            out.push(result);
        }

        Ok(out)
    }

    fn parse_history(&self, json: &str) -> Result<Vec<UpdateHistoryEntry>> {
        if json.trim().is_empty() || json.trim() == "null" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(json)?;
        let entries = if value.is_array() {
            value.as_array().unwrap()
        } else {
            &vec![value]
        };

        let mut out = Vec::new();
        for e in entries {
            out.push(UpdateHistoryEntry {
                title: e.get("Title").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                date: e.get("Date").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                status: e.get("Status").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                kb_article_ids: e.get("KBArticleIDs").and_then(|v| v.as_array())
                    .map(|arr| arr.iter().filter_map(|v| v.as_str()).map(|s| s.to_string()).collect())
                    .unwrap_or_default(),
                update_id: e.get("UpdateId").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                revision_number: e.get("RevisionNumber").and_then(|v| v.as_u64()).unwrap_or(0) as u32,
            });
        }

        Ok(out)
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ServiceStatus {
    pub wuauserv: ServiceInfo,
    pub bits: ServiceInfo,
    pub dosvc: ServiceInfo,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ServiceInfo {
    pub name: String,
    pub status: String,
    pub start_type: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct UpdateSettings {
    pub no_auto_update: bool,
    pub au_options: AUOptions,
    pub scheduled_install_day: ScheduledInstallDay,
    pub scheduled_install_time: u32, // 0-23
    pub auto_install_minor: bool,
    pub use_wu_server: bool,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AUOptions {
    NotifyOnly = 2,
    AutoDownloadNotifyInstall = 3,
    AutoDownloadScheduleInstall = 4,
    AllowLocalAdmin = 5,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ScheduledInstallDay {
    EveryDay = 0,
    Sunday = 1,
    Monday = 2,
    Tuesday = 3,
    Wednesday = 4,
    Thursday = 5,
    Friday = 6,
    Saturday = 7,
}

impl Default for WindowsUpdateManager {
    fn default() -> Self {
        Self::new()
    }
}