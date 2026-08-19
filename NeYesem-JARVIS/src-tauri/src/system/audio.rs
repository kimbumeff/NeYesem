use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use tokio::process::Command as TokioCommand;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AudioDevice {
    pub id: String,
    pub name: String,
    pub description: String,
    pub device_type: AudioDeviceType,
    pub state: AudioDeviceState,
    pub is_default: bool,
    pub is_default_communications: bool,
    pub volume: f32, // 0.0 - 1.0
    pub is_muted: bool,
    pub channels: u32,
    pub sample_rate: u32,
    pub bit_depth: u32,
    pub supported_formats: Vec<AudioFormat>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AudioDeviceType {
    Render,    // Output (speakers, headphones)
    Capture,   // Input (microphone)
    All,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AudioDeviceState {
    Active,
    Disabled,
    NotPresent,
    Unplugged,
    Unknown,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AudioFormat {
    pub sample_rate: u32,
    pub bit_depth: u32,
    pub channels: u32,
    pub format_tag: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AudioSession {
    pub process_id: u32,
    pub process_name: String,
    pub display_name: String,
    pub volume: f32,
    pub is_muted: bool,
    pub is_system_sounds: bool,
    pub device_id: String,
}

pub struct AudioManager {}

impl AudioManager {
    pub fn new() -> Self {
        Self {}
    }

    pub async fn get_devices(&self, device_type: AudioDeviceType) -> Result<Vec<AudioDevice>> {
        let type_filter = match device_type {
            AudioDeviceType::Render => "Render",
            AudioDeviceType::Capture => "Capture",
            AudioDeviceType::All => "",
        };

        let script = format!(r#"
            Add-Type -AssemblyName System.Runtime.InteropServices
            $devices = @()

            # Use Windows Core Audio API via PowerShell
            $mmDeviceEnumerator = New-Object -ComObject MMDeviceEnumerator
            $devices = $mmDeviceEnumerator.EnumAudioEndpoints({{type}}, 1) # DEVICE_STATE_ACTIVE = 1

            $results = @()
            for ($i = 0; $i -lt $devices.Count; $i++) {{
                $device = $devices.Item($i)
                $id = $device.Id
                $props = $device.OpenPropertyStore(0) # STGM_READ

                $name = $props.GetValue([Guid]"{{a45c254e-df1c-4efd-8020-67d146a850e0}}", 14) # PKEY_Device_FriendlyName
                $desc = $props.GetValue([Guid]"{{a45c254e-df1c-4efd-8020-67d146a850e0}}", 2)   # PKEY_Device_DeviceDesc

                $state = $device.State
                $endpoint = $device.Endpoint

                $defaultRender = $mmDeviceEnumerator.GetDefaultAudioEndpoint(0, 0) # eRender, eConsole
                $defaultCapture = $mmDeviceEnumerator.GetDefaultAudioEndpoint(1, 0) # eCapture, eConsole
                $defaultCommRender = $mmDeviceEnumerator.GetDefaultAudioEndpoint(0, 1) # eRender, eCommunications
                $defaultCommCapture = $mmDeviceEnumerator.GetDefaultAudioEndpoint(1, 1) # eCapture, eCommunications

                $isDefault = ($type -eq 0 -and $defaultRender.Id -eq $id) -or ($type -eq 1 -and $defaultCapture.Id -eq $id)
                $isDefaultComm = ($type -eq 0 -and $defaultCommRender.Id -eq $id) -or ($type -eq 1 -and $defaultCommCapture.Id -eq $id)

                # Get audio client for format info
                $audioClient = $device.Activate([Guid]"{{1cb9ad4c-dbfa-4c32-b178-c2f568a703b2}}", 1, 0, $null)
                $mixFormat = $audioClient.GetMixFormat()

                $results += @{{
                    Id = $id
                    Name = $name
                    Description = $desc
                    DeviceType = if ($type -eq 0) {{ "Render" }} else {{ "Capture" }}
                    State = switch ($state) {{ 1 {{ "Active" }} 2 {{ "Disabled" }} 4 {{ "NotPresent" }} 8 {{ "Unplugged" }} default {{ "Unknown" }} }}
                    IsDefault = $isDefault
                    IsDefaultCommunications = $isDefaultComm
                    Volume = 1.0 # Would need IAudioEndpointVolume
                    IsMuted = $false
                    Channels = $mixFormat.Format.nChannels
                    SampleRate = $mixFormat.Format.nSamplesPerSec
                    BitDepth = $mixFormat.Format.wBitsPerSample
                }}
            }}
            $results | ConvertTo-Json -Depth 5
        "#);

        let output = self.run_powershell(&script).await?;
        self.parse_devices(&output)
    }

    pub async fn set_default_device(&self, device_id: &str, device_type: AudioDeviceType) -> Result<()> {
        // This requires PowerShell with audio endpoint policy
        let script = format!(r#"
            Set-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\MMDevices\Audio\{}\{}" -Name "DeviceName" -Value "{}" -Force
        "#,
            if matches!(device_type, AudioDeviceType::Render) { "Render" } else { "Capture" },
            device_id, device_id
        );

        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn set_volume(&self, device_id: &str, volume: f32) -> Result<()> {
        let script = format!(r#"
            Add-Type -TypeDefinition @"
                using System;
                using System.Runtime.InteropServices;
                public class AudioVolume {{
                    [DllImport("mmdevapi.dll")]
                    public static extern int SetMasterVolumeLevelScalar(IntPtr device, float level);
                }}
"@
            $device = Get-Item -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\MMDevices\Audio\Render\{}" -ErrorAction SilentlyContinue
            # Volume control via Windows Core Audio API requires COM interop
            # Simplified: use nircmd if available
            nircmd.exe setdefaultsounddevice "{}" 2>$null
            nircmd.exe setsysvolume {} 2>$null
        "#, device_id, device_id, (volume * 65535) as u32);

        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn set_mute(&self, device_id: &str, mute: bool) -> Result<()> {
        let script = format!(r#"nircmd.exe mutesysvolume {} 2>$null"#, if mute { 1 } else { 0 });
        self.run_powershell(&script).await?;
        Ok(())
    }

    pub async fn get_sessions(&self) -> Result<Vec<AudioSession>> {
        let script = r#"
            # Audio sessions via Audio Session API - simplified
            Get-Process | Where-Object { $_.MainWindowTitle -ne "" } | Select-Object Id, ProcessName, MainWindowTitle | ConvertTo-Json
        "#;

        let output = self.run_powershell(script).await?;
        // Parse and match with audio sessions
        Ok(vec![])
    }

    pub async fn set_session_volume(&self, process_id: u32, volume: f32) -> Result<()> {
        // Requires IAudioSessionControl2 / ISimpleAudioVolume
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

        Ok(String::from_utf8_lossy(&output.stdout).trim().to_string())
    }

    fn parse_devices(&self, json: &str) -> Result<Vec<AudioDevice>> {
        if json.trim().is_empty() || json.trim() == "null" || json.trim() == "[]" {
            return Ok(vec![]);
        }

        let value: serde_json::Value = serde_json::from_str(json)?;
        let devices = if value.is_array() { value.as_array().unwrap() } else { &vec![value] };

        let mut result = Vec::new();
        for d in devices {
            result.push(AudioDevice {
                id: d.get("Id").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                name: d.get("Name").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                description: d.get("Description").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                device_type: match d.get("DeviceType").and_then(|v| v.as_str()).unwrap_or("") {
                    "Render" => AudioDeviceType::Render,
                    "Capture" => AudioDeviceType::Capture,
                    _ => AudioDeviceType::All,
                },
                state: match d.get("State").and_then(|v| v.as_str()).unwrap_or("") {
                    "Active" => AudioDeviceState::Active,
                    "Disabled" => AudioDeviceState::Disabled,
                    "NotPresent" => AudioDeviceState::NotPresent,
                    "Unplugged" => AudioDeviceState::Unplugged,
                    _ => AudioDeviceState::Unknown,
                },
                is_default: d.get("IsDefault").and_then(|v| v.as_bool()).unwrap_or(false),
                is_default_communications: d.get("IsDefaultCommunications").and_then(|v| v.as_bool()).unwrap_or(false),
                volume: d.get("Volume").and_then(|v| v.as_f64()).unwrap_or(1.0) as f32,
                is_muted: d.get("IsMuted").and_then(|v| v.as_bool()).unwrap_or(false),
                channels: d.get("Channels").and_then(|v| v.as_u64()).unwrap_or(2) as u32,
                sample_rate: d.get("SampleRate").and_then(|v| v.as_u64()).unwrap_or(48000) as u32,
                bit_depth: d.get("BitDepth").and_then(|v| v.as_u64()).unwrap_or(24) as u32,
                supported_formats: vec![],
            });
        }

        Ok(result)
    }
}

impl Default for AudioManager {
    fn default() -> Self {
        Self::new()
    }
}