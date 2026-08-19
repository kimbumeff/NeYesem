use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use tokio::process::Command as TokioCommand;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PowerPlan {
    pub guid: String,
    pub name: String,
    pub is_active: bool,
    pub is_default: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct BatteryStatus {
    pub present: bool,
    pub charge_percent: u8,
    pub voltage_mv: Option<u32>,
    pub charge_rate_mw: Option<i32>,
    pub capacity_mwh: Option<u32>,
    pub design_capacity_mwh: Option<u32>,
    pub chemistry: Option<String>,
    pub status: BatteryState,
    pub estimated_time_remaining: Option<u32>, // minutes
    pub temperature: Option<f32>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum BatteryState {
    Unknown,
    Charging,
    Discharging,
    Full,
    NotCharging,
    Critical,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SystemPowerState {
    pub ac_online: bool,
    pub battery: Option<BatteryStatus>,
    pub power_plan: Option<PowerPlan>,
    pub sleep_enabled: bool,
    pub hibernate_enabled: bool,
    pub fast_startup_enabled: bool,
    pub lid_action: LidAction,
    pub power_button_action: PowerButtonAction,
    pub sleep_button_action: SleepButtonAction,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum LidAction {
    DoNothing,
    Sleep,
    Hibernate,
    Shutdown,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PowerButtonAction {
    DoNothing,
    Sleep,
    Hibernate,
    Shutdown,
    TurnOffDisplay,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SleepButtonAction {
    DoNothing,
    Sleep,
    Hibernate,
    TurnOffDisplay,
}

pub struct PowerManager {}

impl PowerManager {
    pub fn new() -> Self {
        Self {}
    }

    pub async fn get_power_state(&self) -> Result<SystemPowerState> {
        let script = r#"
            $battery = Get-WmiObject Win32_Battery | Select-Object EstimatedChargeRemaining, BatteryStatus, Voltage, Current, FullChargeCapacity, DesignCapacity, Chemistry, EstimatedRunTime, Temperature
            $plan = powercfg /getactivescheme
            $hiber = powercfg /a
            $settings = Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Power" -ErrorAction SilentlyContinue
            $btn = Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" -ErrorAction SilentlyContinue

            @{
                AcOnline = (Get-WmiObject Win32_Battery -ErrorAction SilentlyContinue) -eq $null -or (Get-WmiObject Win32_Battery).BatteryStatus -ne 1
                Battery = if ($battery) {
                    @{
                        Present = $true
                        ChargePercent = $battery.EstimatedChargeRemaining
                        VoltageMv = $battery.Voltage
                        ChargeRateMw = $battery.Current
                        CapacityMwh = $battery.FullChargeCapacity
                        DesignCapacityMwh = $battery.DesignCapacity
                        Chemistry = $battery.Chemistry
                        EstimatedTimeRemaining = $battery.EstimatedRunTime
                        Temperature = if ($battery.Temperature) { [double]$battery.Temperature / 10.0 - 273.15 } else { $null }
                        Status = switch ($battery.BatteryStatus) {
                            1 { "Discharging" }
                            2 { "Charging" }
                            3 { "Full" }
                            4 { "NotCharging" }
                            default { "Unknown" }
                        }
                    }
                } else { @{ Present = $false } }
                PowerPlan = $plan -match "Active Power Scheme" -replace ".*GUID: ([^,]+).*", '$1'
                HibernateEnabled = $hiber -match "Hibernate"
                FastStartupEnabled = $settings.HiberbootEnabled -eq 1
                LidAction = switch ((Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\*" -Name "LidAction" -ErrorAction SilentlyContinue).LidAction) {
                    0 { "DoNothing" }
                    1 { "Sleep" }
                    2 { "Hibernate" }
                    3 { "Shutdown" }
                    default { "Sleep" }
                }
                PowerButtonAction = switch ((Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Power\User\PowerSchemes\*" -Name "PowerButtonAction" -ErrorAction SilentlyContinue).PowerButtonAction) {
                    0 { "DoNothing" }
                    1 { "Sleep" }
                    2 { "Hibernate" }
                    3 { "Shutdown" }
                    4 { "TurnOffDisplay" }
                    default { "Shutdown" }
                }
            } | ConvertTo-Json -Depth 5
        "#;

        let output = self.run_powershell(script).await?;
        self.parse_power_state(&output)
    }

    pub async fn get_power_plans(&self) -> Result<Vec<PowerPlan>> {
        let script = r#"
            powercfg /list | Select-String "Power Scheme GUID" | ForEach-Object {
                $line = $_
                $guid = $line -replace ".*GUID: ([^,]+).*", '$1'
                $name = $line -replace ".*\((.+)\).*", '$1'
                $active = $line -match "\*"
                @{
                    Guid = $guid.Trim()
                    Name = $name.Trim()
                    IsActive = $active
                    IsDefault = $name -match "Balanced"
                }
            } | ConvertTo-Json -Depth 3
        "#;

        let output = self.run_powershell(script).await?;
        self.parse_power_plans(&output)
    }

    pub async fn set_active_power_plan(&self, guid: &str) -> Result<()> {
        let script = format!(r#"powercfg /setactive "{}" "#, guid);
        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn create_power_plan(&self, name: &str, based_on: Option<&str>) -> Result<String> {
        let base = based_on.unwrap_or("381b4222-f694-41f0-9685-ff5bb260df2e"); // Balanced
        let script = format!(r#"powercfg /duplicatescheme "{}" | Select-String "GUID: ([^,]+)" | ForEach-Object {{ $_.Matches.Groups[1].Value }} | ForEach-Object {{ powercfg /changename $_ "{}" ; $_ }}"#, base, name);
        let output = self.run_powershell(&script).await?;
        Ok(output.trim().to_string())
    }

    pub async fn delete_power_plan(&self, guid: &str) -> Result<()> {
        let script = format!(r#"powercfg /delete "{}" "#, guid);
        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn set_lid_action(&self, action: LidAction) -> Result<()> {
        let value = match action {
            LidAction::DoNothing => 0,
            LidAction::Sleep => 1,
            LidAction::Hibernate => 2,
            LidAction::Shutdown => 3,
        };
        let script = format!(r#"
            powercfg /setacvalueindex scheme_current sub_buttons lidaction {}
            powercfg /setdcvalueindex scheme_current sub_buttons lidaction {}
            powercfg /setactive scheme_current
        "#, value, value);
        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn set_power_button_action(&self, action: PowerButtonAction) -> Result<()> {
        let value = match action {
            PowerButtonAction::DoNothing => 0,
            PowerButtonAction::Sleep => 1,
            PowerButtonAction::Hibernate => 2,
            PowerButtonAction::Shutdown => 3,
            PowerButtonAction::TurnOffDisplay => 4,
        };
        let script = format!(r#"
            powercfg /setacvalueindex scheme_current sub_buttons powerbuttonaction {}
            powercfg /setdcvalueindex scheme_current sub_buttons powerbuttonaction {}
            powercfg /setactive scheme_current
        "#, value, value);
        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn enable_hibernate(&self, enable: bool) -> Result<()> {
        let script = if enable {
            r#"powercfg /hibernate on"#
        } else {
            r#"powercfg /hibernate off"#
        };
        self.run_powershell(script).await?;
        Ok(())
    }

    pub async fn enable_fast_startup(&self, enable: bool) -> Result<()> {
        let value = if enable { 1 } else { 0 };
        let script = format!(r#"
            Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power" -Name "HiberbootEnabled" -Value {} -Force
        "#, value);
        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn sleep(&self) -> Result<()> {
        let script = r#"rundll32.exe powrprof.dll,SetSuspendState 0,1,0"#;
        self.run_powershell(script).await?;
        Ok(())
    }

    pub async fn hibernate(&self) -> Result<()> {
        let script = r#"rundll32.exe powrprof.dll,SetSuspendState 1,1,0"#;
        self.run_powershell(script).await?;
        Ok(())
    }

    pub async fn shutdown(&self, force: bool, restart: bool) -> Result<()> {
        let force_flag = if force { "/f" } else { "" };
        let restart_flag = if restart { "/r" } else { "/s" };
        let script = format!(r#"shutdown {} {} /t 0"#, force_flag, restart_flag);
        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn get_battery_report(&self) -> Result<String> {
        let script = r#"powercfg /batteryreport /output "$env:TEMP\battery-report.html" ; Get-Content "$env:TEMP\battery-report.html""#;
        self.run_powershell(script).await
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

    fn parse_power_state(&self, json: &str) -> Result<SystemPowerState> {
        let value: serde_json::Value = serde_json::from_str(json)?;

        let battery = value.get("Battery").and_then(|b| {
            if b.get("Present").and_then(|v| v.as_bool()) == Some(true) {
                Some(BatteryStatus {
                    present: true,
                    charge_percent: b.get("ChargePercent").and_then(|v| v.as_u64()).unwrap_or(0) as u8,
                    voltage_mv: b.get("VoltageMv").and_then(|v| v.as_u64()).map(|v| v as u32),
                    charge_rate_mw: b.get("ChargeRateMw").and_then(|v| v.as_i64()).map(|v| v as i32),
                    capacity_mwh: b.get("CapacityMwh").and_then(|v| v.as_u64()).map(|v| v as u32),
                    design_capacity_mwh: b.get("DesignCapacityMwh").and_then(|v| v.as_u64()).map(|v| v as u32),
                    chemistry: b.get("Chemistry").and_then(|v| v.as_str()).map(|s| s.to_string()),
                    estimated_time_remaining: b.get("EstimatedTimeRemaining").and_then(|v| v.as_u64()).map(|v| v as u32),
                    temperature: b.get("Temperature").and_then(|v| v.as_f64()).map(|v| v as f32),
                    status: match b.get("Status").and_then(|v| v.as_str()).unwrap_or("Unknown") {
                        "Charging" => BatteryState::Charging,
                        "Discharging" => BatteryState::Discharging,
                        "Full" => BatteryState::Full,
                        "NotCharging" => BatteryState::NotCharging,
                        _ => BatteryState::Unknown,
                    },
                })
            } else {
                None
            }
        });

        let power_plan = value.get("PowerPlan").and_then(|p| p.as_str()).map(|s| PowerPlan {
            guid: s.to_string(),
            name: "Active".to_string(),
            is_active: true,
            is_default: false,
        });

        Ok(SystemPowerState {
            ac_online: value.get("AcOnline").and_then(|v| v.as_bool()).unwrap_or(true),
            battery,
            power_plan,
            sleep_enabled: true,
            hibernate_enabled: value.get("HibernateEnabled").and_then(|v| v.as_bool()).unwrap_or(false),
            fast_startup_enabled: value.get("FastStartupEnabled").and_then(|v| v.as_bool()).unwrap_or(true),
            lid_action: match value.get("LidAction").and_then(|v| v.as_str()).unwrap_or("Sleep") {
                "DoNothing" => LidAction::DoNothing,
                "Sleep" => LidAction::Sleep,
                "Hibernate" => LidAction::Hibernate,
                "Shutdown" => LidAction::Shutdown,
                _ => LidAction::Sleep,
            },
            power_button_action: match value.get("PowerButtonAction").and_then(|v| v.as_str()).unwrap_or("Shutdown") {
                "DoNothing" => PowerButtonAction::DoNothing,
                "Sleep" => PowerButtonAction::Sleep,
                "Hibernate" => PowerButtonAction::Hibernate,
                "Shutdown" => PowerButtonAction::Shutdown,
                "TurnOffDisplay" => PowerButtonAction::TurnOffDisplay,
                _ => PowerButtonAction::Shutdown,
            },
            sleep_button_action: SleepButtonAction::DoNothing,
        })
    }

    fn parse_power_plans(&self, json: &str) -> Result<Vec<PowerPlan>> {
        if json.trim().is_empty() || json.trim() == "null" || json.trim() == "[]" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(json)?;
        let plans = if value.is_array() { value.as_array().unwrap() } else { &vec![value] };

        let mut result = Vec::new();
        for p in plans {
            result.push(PowerPlan {
                guid: p.get("Guid").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                name: p.get("Name").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                is_active: p.get("IsActive").and_then(|v| v.as_bool()).unwrap_or(false),
                is_default: p.get("IsDefault").and_then(|v| v.as_bool()).unwrap_or(false),
            });
        }

        Ok(result)
    }
}

impl Default for PowerManager {
    fn default() -> Self {
        Self::new()
    }
}