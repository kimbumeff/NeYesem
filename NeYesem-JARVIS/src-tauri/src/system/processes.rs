use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use sysinfo::{ProcessRefreshKind, ProcessStatus, Signal, System};
use tokio::process::Command as TokioCommand;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ProcessInfo {
    pub pid: u32,
    pub name: String,
    pub exe: Option<String>,
    pub cmd: Vec<String>,
    pub cwd: Option<String>,
    pub status: String,
    pub cpu_usage: f32,
    pub memory_kb: u64,
    pub virtual_memory_kb: u64,
    pub parent_pid: Option<u32>,
    pub start_time: u64,
    pub run_time: u64,
    pub user: Option<String>,
    pub priority: Option<i32>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ServiceInfo {
    pub name: String,
    pub display_name: String,
    pub status: ServiceStatus,
    pub start_type: ServiceStartType,
    pub description: Option<String>,
    pub binary_path: Option<String>,
    pub dependencies: Vec<String>,
    pub pid: Option<u32>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ServiceStatus {
    Stopped,
    Running,
    Paused,
    StartPending,
    StopPending,
    ContinuePending,
    PausePending,
    Unknown,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ServiceStartType {
    Automatic,
    Manual,
    Disabled,
    AutomaticDelayed,
    Unknown,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct StartupEntry {
    pub name: String,
    pub command: String,
    pub location: StartupLocation,
    pub enabled: bool,
    pub user: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum StartupLocation {
    RegistryRun,
    RegistryRunOnce,
    StartupFolder,
    TaskScheduler,
    Services,
    Drivers,
    Other,
}

pub struct ProcessManager {
    system: System,
}

impl ProcessManager {
    pub fn new() -> Self {
        let mut system = System::new();
        system.refresh_processes(ProcessRefreshKind::everything());
        system.refresh_all();
        Self { system }
    }

    pub fn refresh(&mut self) {
        self.system.refresh_processes(ProcessRefreshKind::everything());
    }

    pub fn get_all_processes(&mut self) -> Vec<ProcessInfo> {
        self.refresh();

        self.system.processes().iter()
            .map(|(pid, proc_)| ProcessInfo {
                pid: pid.as_u32(),
                name: proc_.name().to_string(),
                exe: proc_.exe().map(|p| p.to_string_lossy().to_string()),
                cmd: proc_.cmd().map(|s| s.to_string()).collect(),
                cwd: proc_.cwd().map(|p| p.to_string_lossy().to_string()),
                status: format!("{:?}", proc_.status()),
                cpu_usage: proc_.cpu_usage(),
                memory_kb: proc_.memory(),
                virtual_memory_kb: proc_.virtual_memory(),
                parent_pid: proc_.parent().map(|p| p.as_u32()),
                start_time: proc_.start_time(),
                run_time: proc_.run_time(),
                user: proc_.user_id().map(|u| format!("{:?}", u)),
                priority: None, // Not directly available
            })
            .collect()
    }

    pub fn get_process(&mut self, pid: u32) -> Option<ProcessInfo> {
        self.refresh();
        self.system.process(sysinfo::Pid::from_u32(pid)).map(|proc_| ProcessInfo {
            pid: pid,
            name: proc_.name().to_string(),
            exe: proc_.exe().map(|p| p.to_string_lossy().to_string()),
            cmd: proc_.cmd().map(|s| s.to_string()).collect(),
            cwd: proc_.cwd().map(|p| p.to_string_lossy().to_string()),
            status: format!("{:?}", proc_.status()),
            cpu_usage: proc_.cpu_usage(),
            memory_kb: proc_.memory(),
            virtual_memory_kb: proc_.virtual_memory(),
            parent_pid: proc_.parent().map(|p| p.as_u32()),
            start_time: proc_.start_time(),
            run_time: proc_.run_time(),
            user: proc_.user_id().map(|u| format!("{:?}", u)),
            priority: None,
        })
    }

    pub async fn kill_process(&self, pid: u32, force: bool) -> Result<()> {
        let signal = if force { Signal::Kill } else { Signal::Term };
        if let Some(proc) = self.system.process(sysinfo::Pid::from_u32(pid)) {
            proc.kill_with(signal);
            Ok(())
        } else {
            Err(anyhow!("Process {} not found", pid))
        }
    }

    pub async fn set_priority(&self, pid: u32, priority: ProcessPriority) -> Result<()> {
        // On Windows, use PowerShell to set priority
        let priority_str = match priority {
            ProcessPriority::Idle => "Idle",
            ProcessPriority::BelowNormal => "BelowNormal",
            ProcessPriority::Normal => "Normal",
            ProcessPriority::AboveNormal => "AboveNormal",
            ProcessPriority::High => "High",
            ProcessPriority::RealTime => "RealTime",
        };

        let script = format!(r#"
            $proc = Get-Process -Id {} -ErrorAction Stop
            $proc.PriorityClass = "{}"
        "#, pid, priority_str);

        let output = TokioCommand::new("powershell.exe")
            .args(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", &script])
            .output()
            .await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("Failed to set priority: {}", stderr));
        }

        Ok(())
    }

    pub async fn get_services(&self) -> Result<Vec<ServiceInfo>> {
        let script = r#"
            Get-Service | Select-Object Name, DisplayName, Status, StartType, Description, @{Name='BinaryPath';Expression={$_ | Get-WmiObject Win32_Service | Select-Object -ExpandProperty PathName}}, @{Name='Dependencies';Expression={$_ | Get-WmiObject Win32_Service | Select-Object -ExpandProperty ServicesDependedOn | Select-Object -ExpandProperty Name}}, @{Name='PID';Expression={$_ | Get-WmiObject Win32_Service | Select-Object -ExpandProperty ProcessId}} | ConvertTo-Json -Depth 5
        "#;

        let output = TokioCommand::new("powershell.exe")
            .args(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", script])
            .output()
            .await?;

        let stdout = String::from_utf8_lossy(&output.stdout);
        self.parse_services(&stdout)
    }

    pub async fn start_service(&self, name: &str) -> Result<()> {
        let script = format!(r#"Start-Service -Name "{}" -ErrorAction Stop"#, name);
        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn stop_service(&self, name: &str) -> Result<()> {
        let script = format!(r#"Stop-Service -Name "{}" -Force -ErrorAction Stop"#, name);
        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn restart_service(&self, name: &str) -> Result<()> {
        let script = format!(r#"Restart-Service -Name "{}" -Force -ErrorAction Stop"#, name);
        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn set_service_start_type(&self, name: &str, start_type: ServiceStartType) -> Result<()> {
        let start_type_str = match start_type {
            ServiceStartType::Automatic => "Automatic",
            ServiceStartType::Manual => "Manual",
            ServiceStartType::Disabled => "Disabled",
            ServiceStartType::AutomaticDelayed => "AutomaticDelayed",
            ServiceStartType::Unknown => "Manual",
        };

        let script = format!(r#"Set-Service -Name "{}" -StartupType {} -ErrorAction Stop"#, name, start_type_str);
        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn get_startup_entries(&self) -> Result<Vec<StartupEntry>> {
        let script = r#"
            $entries = @()

            # Registry Run
            $run = Get-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -ErrorAction SilentlyContinue
            $runlm = Get-ItemProperty -Path "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run" -ErrorAction SilentlyContinue
            $runonce = Get-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce" -ErrorAction SilentlyContinue
            $runonceLM = Get-ItemProperty -Path "HKLM:\Software\Microsoft\Windows\CurrentVersion\RunOnce" -ErrorAction SilentlyContinue

            foreach ($reg in @($run, $runlm, $runonce, $runonceLM)) {
                if ($reg) {
                    $reg.PSObject.Properties | Where-Object { $_.Name -notlike "PS*" } | ForEach-Object {
                        $entries += @{
                            Name = $_.Name
                            Command = $_.Value
                            Location = "RegistryRun"
                            Enabled = $true
                            User = if ($reg.PSPath -like "*HKCU*") { "CurrentUser" } else { "LocalMachine" }
                        }
                    }
                }
            }

            # Startup folder
            $startup = [Environment]::GetFolderPath("Startup")
            if (Test-Path $startup) {
                Get-ChildItem $startup | ForEach-Object {
                    $entries += @{
                        Name = $_.Name
                        Command = $_.FullName
                        Location = "StartupFolder"
                        Enabled = $true
                        User = "CurrentUser"
                    }
                }
            }

            $startupAll = [Environment]::GetFolderPath("CommonStartup")
            if (Test-Path $startupAll) {
                Get-ChildItem $startupAll | ForEach-Object {
                    $entries += @{
                        Name = $_.Name
                        Command = $_.FullName
                        Location = "StartupFolder"
                        Enabled = $true
                        User = "AllUsers"
                    }
                }
            }

            # Task Scheduler
            $tasks = Get-ScheduledTask | Where-Object { $_.Triggers -match "AtStartup|AtLogOn" } | Select-Object TaskName, @{Name='Command';Expression={($_.Actions | Select-Object -ExpandProperty Execute) + " " + ($_.Actions | Select-Object -ExpandProperty Arguments)}}
            foreach ($task in $tasks) {
                $entries += @{
                    Name = $task.TaskName
                    Command = $task.Command
                    Location = "TaskScheduler"
                    Enabled = $task.State -eq "Ready"
                    User = "System"
                }
            }

            $entries | ConvertTo-Json -Depth 5
        "#;

        let output = self.run_powershell(script).await?;
        self.parse_startup_entries(&output)
    }

    pub async fn disable_startup(&self, name: &str, location: StartupLocation) -> Result<()> {
        match location {
            StartupLocation::RegistryRun | StartupLocation::RegistryRunOnce => {
                let path = match location {
                    StartupLocation::RegistryRun => "HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\Run",
                    StartupLocation::RegistryRunOnce => "HKCU:\\Software\\Microsoft\\Windows\\CurrentVersion\\RunOnce",
                    _ => "",
                };
                let script = format!(r#"Remove-ItemProperty -Path "{}" -Name "{}" -ErrorAction SilentlyContinue"#, path, name);
                self.run_powershell(&script).await?;
            }
            StartupLocation::StartupFolder => {
                let script = format!(r#"Remove-Item -Path "$([Environment]::GetFolderPath('Startup'))\{}" -ErrorAction SilentlyContinue"#, name);
                self.run_powershell(&script).await?;
            }
            StartupLocation::TaskScheduler => {
                let script = format!(r#"Disable-ScheduledTask -TaskName "{}" -ErrorAction SilentlyContinue"#, name);
                self.run_powershell(&script).await?;
            }
            _ => {}
        }
        Ok(())
    }

    pub async fn enable_startup(&self, name: &str, command: &str, location: StartupLocation) -> Result<()> {
        match location {
            StartupLocation::RegistryRun => {
                let script = format!(r#"Set-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run" -Name "{}" -Value "{}" -ErrorAction Stop"#, name, command);
                self.run_powershell(&script).await?;
            }
            StartupLocation::StartupFolder => {
                // Create shortcut
                let script = format!(r#"
                    $shell = New-Object -ComObject WScript.Shell
                    $shortcut = $shell.CreateShortcut("$([Environment]::GetFolderPath('Startup'))\{}.lnk")
                    $shortcut.TargetPath = "{}"
                    $shortcut.Save()
                "#, name, command);
                self.run_powershell(&script).await?;
            }
            StartupLocation::TaskScheduler => {
                let script = format!(r#"Enable-ScheduledTask -TaskName "{}" -ErrorAction Stop"#, name);
                self.run_powershell(&script).await?;
            }
            _ => {}
        }
        Ok(())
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
            return Err(anyhow!("PowerShell failed: {}", stderr));
        }

        Ok(String::from_utf8_lossy(&output.stdout).trim().to_string())
    }

    fn parse_services(&self, json: &str) -> Result<Vec<ServiceInfo>> {
        if json.trim().is_empty() || json.trim() == "null" || json.trim() == "[]" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(json)?;
        let services = if value.is_array() { value.as_array().unwrap() } else { &vec![value] };

        let mut result = Vec::new();
        for s in services {
            result.push(ServiceInfo {
                name: s.get("Name").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                display_name: s.get("DisplayName").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                status: match s.get("Status").and_then(|v| v.as_str()).unwrap_or("") {
                    "Running" => ServiceStatus::Running,
                    "Stopped" => ServiceStatus::Stopped,
                    "Paused" => ServiceStatus::Paused,
                    "StartPending" => ServiceStatus::StartPending,
                    "StopPending" => ServiceStatus::StopPending,
                    "ContinuePending" => ServiceStatus::ContinuePending,
                    "PausePending" => ServiceStatus::PausePending,
                    _ => ServiceStatus::Unknown,
                },
                start_type: match s.get("StartType").and_then(|v| v.as_str()).unwrap_or("") {
                    "Automatic" => ServiceStartType::Automatic,
                    "Manual" => ServiceStartType::Manual,
                    "Disabled" => ServiceStartType::Disabled,
                    "AutomaticDelayed" => ServiceStartType::AutomaticDelayed,
                    _ => ServiceStartType::Unknown,
                },
                description: s.get("Description").and_then(|v| v.as_str()).map(|s| s.to_string()),
                binary_path: s.get("BinaryPath").and_then(|v| v.as_str()).map(|s| s.to_string()),
                dependencies: s.get("Dependencies").and_then(|v| v.as_array())
                    .map(|arr| arr.iter().filter_map(|v| v.as_str()).map(|s| s.to_string()).collect())
                    .unwrap_or_default(),
                pid: s.get("PID").and_then(|v| v.as_u64()).map(|v| v as u32),
            });
        }

        Ok(result)
    }

    fn parse_startup_entries(&self, json: &str) -> Result<Vec<StartupEntry>> {
        if json.trim().is_empty() || json.trim() == "null" || json.trim() == "[]" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(json)?;
        let entries = if value.is_array() { value.as_array().unwrap() } else { &vec![value] };

        let mut result = Vec::new();
        for e in entries {
            result.push(StartupEntry {
                name: e.get("Name").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                command: e.get("Command").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                location: match e.get("Location").and_then(|v| v.as_str()).unwrap_or("") {
                    "RegistryRun" => StartupLocation::RegistryRun,
                    "RegistryRunOnce" => StartupLocation::RegistryRunOnce,
                    "StartupFolder" => StartupLocation::StartupFolder,
                    "TaskScheduler" => StartupLocation::TaskScheduler,
                    _ => StartupLocation::Other,
                },
                enabled: e.get("Enabled").and_then(|v| v.as_bool()).unwrap_or(true),
                user: e.get("User").and_then(|v| v.as_str()).unwrap_or("").to_string(),
            });
        }

        Ok(result)
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum ProcessPriority {
    Idle,
    BelowNormal,
    Normal,
    AboveNormal,
    High,
    RealTime,
}

impl Default for ProcessManager {
    fn default() -> Self {
        Self::new()
    }
}