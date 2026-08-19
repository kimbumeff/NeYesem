use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use winreg::{RegKey, RegType, RegValue};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RegistryValue {
    pub name: String,
    pub value_type: RegistryValueType,
    pub data: String,
    pub raw_data: Vec<u8>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum RegistryValueType {
    String,
    ExpandString,
    Binary,
    Dword,
    Qword,
    MultiString,
    Unknown(u32),
}

impl From<u32> for RegistryValueType {
    fn from(v: u32) -> Self {
        match v {
            winreg::enums::REG_SZ => RegistryValueType::String,
            winreg::enums::REG_EXPAND_SZ => RegistryValueType::ExpandString,
            winreg::enums::REG_BINARY => RegistryValueType::Binary,
            winreg::enums::REG_DWORD => RegistryValueType::Dword,
            winreg::enums::REG_QWORD => RegistryValueType::Qword,
            winreg::enums::REG_MULTI_SZ => RegistryValueType::MultiString,
            _ => RegistryValueType::Unknown(v),
        }
    }
}

impl From<RegistryValueType> for u32 {
    fn from(v: RegistryValueType) -> Self {
        match v {
            RegistryValueType::String => winreg::enums::REG_SZ,
            RegistryValueType::ExpandString => winreg::enums::REG_EXPAND_SZ,
            RegistryValueType::Binary => winreg::enums::REG_BINARY,
            RegistryValueType::Dword => winreg::enums::REG_DWORD,
            RegistryValueType::Qword => winreg::enums::REG_QWORD,
            RegistryValueType::MultiString => winreg::enums::REG_MULTI_SZ,
            RegistryValueType::Unknown(v) => v,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RegistryKeyInfo {
    pub path: String,
    pub name: String,
    pub subkeys: Vec<String>,
    pub values: Vec<RegistryValue>,
}

pub struct RegistryManager;

impl RegistryManager {
    pub fn new() -> Self {
        Self
    }

    fn get_root_key(hive: &str) -> Result<RegKey> {
        match hive {
            "HKLM" => Ok(RegKey::predef(winreg::enums::HKEY_LOCAL_MACHINE)),
            "HKCU" => Ok(RegKey::predef(winreg::enums::HKEY_CURRENT_USER)),
            "HKCR" => Ok(RegKey::predef(winreg::enums::HKEY_CLASSES_ROOT)),
            "HKU" => Ok(RegKey::predef(winreg::enums::HKEY_USERS)),
            "HKCC" => Ok(RegKey::predef(winreg::enums::HKEY_CURRENT_CONFIG)),
            _ => Err(anyhow!("Unknown hive: {}", hive)),
        }
    }

    fn open_key(root: &RegKey, path: &str, write: bool) -> Result<RegKey> {
        let access = if write { winreg::enums::KEY_READ | winreg::enums::KEY_WRITE } else { winreg::enums::KEY_READ };
        let key = root.open_subkey_with_flags(path, access)?;
        Ok(key)
    }

    pub fn read_key(&self, hive: &str, path: &str) -> Result<RegistryKeyInfo> {
        let root = Self::get_root_key(hive)?;
        let key = Self::open_key(&root, path, false)?;

        let subkeys: Vec<String> = key.enum_keys().filter_map(Result::ok).collect();

        let mut values = Vec::new();
        for val_name in key.enum_values().filter_map(Result::ok) {
            let reg_value: RegValue = key.get_raw_value(&val_name)?;
            let value_type = RegistryValueType::from(reg_value.vtype as u32);
            let data = reg_value.bytes;

            let data_str = match value_type {
                RegistryValueType::String | RegistryValueType::ExpandString => {
                    String::from_utf8_lossy(&data).to_string()
                }
                RegistryValueType::Dword => {
                    let mut bytes = [0u8; 4];
                    bytes.copy_from_slice(&data[..4.min(data.len())]);
                    u32::from_le_bytes(bytes).to_string()
                }
                RegistryValueType::Qword => {
                    let mut bytes = [0u8; 8];
                    bytes.copy_from_slice(&data[..8.min(data.len())]);
                    u64::from_le_bytes(bytes).to_string()
                }
                RegistryValueType::Binary => format!("0x{}", hex::encode(&data)),
                RegistryValueType::MultiString => {
                    String::from_utf8_lossy(&data).split('\0').filter(|s| !s.is_empty()).collect::<Vec<_>>().join("|")
                }
                RegistryValueType::Unknown(_) => format!("0x{}", hex::encode(&data)),
            };

            values.push(RegistryValue {
                name: val_name,
                value_type,
                data: data_str,
                raw_data: data,
            });
        }

        Ok(RegistryKeyInfo {
            path: format!("{}\\{}", hive, path),
            name: path.split('\\').last().unwrap_or(path).to_string(),
            subkeys,
            values,
        })
    }

    pub fn write_value(&self, hive: &str, path: &str, name: &str, value_type: RegistryValueType, data: &str) -> Result<()> {
        let root = Self::get_root_key(hive)?;
        let key = Self::open_key(&root, path, true)?;

        match value_type {
            RegistryValueType::String | RegistryValueType::ExpandString => {
                key.set_value(name, &data.to_string())?;
            }
            RegistryValueType::Dword => {
                let val: u32 = data.parse()?;
                key.set_value(name, &val)?;
            }
            RegistryValueType::Qword => {
                let val: u64 = data.parse()?;
                key.set_value(name, &val)?;
            }
            RegistryValueType::Binary => {
                let bytes = hex::decode(data.trim_start_matches("0x"))?;
                key.set_raw_value(name, &RegValue { vtype: winreg::enums::REG_BINARY, bytes })?;
            }
            RegistryValueType::MultiString => {
                let strings: Vec<String> = data.split('|').map(|s| s.to_string()).collect();
                key.set_value(name, &strings)?;
            }
            _ => return Err(anyhow!("Unsupported value type: {:?}", value_type)),
        }

        Ok(())
    }

    pub fn delete_value(&self, hive: &str, path: &str, name: &str) -> Result<()> {
        let root = Self::get_root_key(hive)?;
        let key = Self::open_key(&root, path, true)?;
        key.delete_value(name)?;
        Ok(())
    }

    pub fn delete_key(&self, hive: &str, path: &str, recursive: bool) -> Result<()> {
        let root = Self::get_root_key(hive)?;

        if recursive {
            // Need to recursively delete subkeys first
            self.delete_key_recursive(&root, path)?;
        } else {
            root.delete_subkey(path)?;
        }
        Ok(())
    }

    fn delete_key_recursive(&self, parent: &RegKey, path: &str) -> Result<()> {
        let key = parent.open_subkey_with_flags(path, winreg::enums::KEY_READ | winreg::enums::KEY_WRITE)?;
        for subkey_name in key.enum_keys().filter_map(Result::ok) {
            let sub_path = format!("{}\\{}", path, subkey_name);
            self.delete_key_recursive(parent, &sub_path)?;
        }
        parent.delete_subkey(path)?;
        Ok(())
    }

    pub fn search(&self, hive: &str, path: &str, pattern: &str, max_results: usize) -> Result<Vec<RegistryKeyInfo>> {
        let mut results = Vec::new();
        self.search_recursive(hive, path, pattern, max_results, &mut results)?;
        Ok(results)
    }

    fn search_recursive(&self, hive: &str, path: &str, pattern: &str, max_results: usize, results: &mut Vec<RegistryKeyInfo>) -> Result<()> {
        if results.len() >= max_results {
            return Ok(());
        }

        let key_info = self.read_key(hive, path)?;

        // Check if current key matches
        if key_info.name.to_lowercase().contains(&pattern.to_lowercase()) ||
           key_info.values.iter().any(|v| v.name.to_lowercase().contains(&pattern.to_lowercase()) ||
                                      v.data.to_lowercase().contains(&pattern.to_lowercase())) {
            results.push(key_info.clone());
        }

        // Recurse into subkeys
        for subkey in &key_info.subkeys {
            if results.len() >= max_results {
                break;
            }
            let sub_path = format!("{}\\{}", path, subkey);
            self.search_recursive(hive, &sub_path, pattern, max_results, results)?;
        }

        Ok(())
    }

    pub fn backup_key(&self, hive: &str, path: &str, backup_file: &str) -> Result<()> {
        // Use reg.exe to export
        let output = std::process::Command::new("reg.exe")
            .args(["export", &format!("{}\\{}", hive, path), backup_file, "/y"])
            .output()?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("reg export failed: {}", stderr));
        }
        Ok(())
    }

    pub fn restore_key(&self, backup_file: &str) -> Result<()> {
        let output = std::process::Command::new("reg.exe")
            .args(["import", backup_file])
            .output()?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("reg import failed: {}", stderr));
        }
        Ok(())
    }
}

impl Default for RegistryManager {
    fn default() -> Self {
        Self::new()
    }
}