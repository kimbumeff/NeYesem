use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use thiserror::Error;

#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum PermissionTier {
    Read = 0,
    Write = 1,
    Admin = 2,
    Destructive = 3,
}

impl PermissionTier {
    pub fn from_str(s: &str) -> Option<Self> {
        match s.to_lowercase().as_str() {
            "read" => Some(Self::Read),
            "write" => Some(Self::Write),
            "admin" => Some(Self::Admin),
            "destructive" => Some(Self::Destructive),
            _ => None,
        }
    }

    pub fn required_tier_for_operation(operation: &str) -> Self {
        match operation {
            // Read operations
            "system_info" | "hardware_info" | "process_list" | "service_list"
            | "network_info" | "audio_devices" | "power_status" | "storage_info"
            | "registry_read" | "file_read" | "clipboard_read" => Self::Read,

            // Write operations
            "file_write" | "registry_write" | "clipboard_write"
            | "process_priority" | "service_start" | "service_stop"
            | "network_dns_flush" | "audio_volume" | "power_plan" => Self::Write,

            // Admin operations
            "windows_update_scan" | "windows_update_install"
            | "nvidia_settings" | "driver_install" | "driver_update"
            | "service_install" | "service_uninstall" | "firewall_rule"
            | "scheduled_task" | "startup_program" | "environment_variable"
            | "bitlocker" | "disk_management" => Self::Admin,

            // Destructive operations
            "process_kill" | "service_disable" | "registry_delete"
            | "file_delete" | "disk_format" | "system_reset"
            | "driver_uninstall" | "update_uninstall" => Self::Destructive,

            _ => Self::Admin, // Default to admin for unknown
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PermissionRequest {
    pub operation: String,
    pub tier: PermissionTier,
    pub reason: String,
    pub rollback_plan: String,
    pub target: String,
    pub params: HashMap<String, serde_json::Value>,
    pub timestamp: chrono::DateTime<chrono::Utc>,
    pub session_id: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PermissionGrant {
    pub request_id: String,
    pub approved: bool,
    pub granted_by: GrantSource,
    pub granted_at: chrono::DateTime<chrono::Utc>,
    pub expires_at: Option<chrono::DateTime<chrono::Utc>>,
    pub constraints: Vec<String>,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum GrantSource {
    UserInteractive,
    UserPreApproved,
    PolicyAuto,
    EmergencyOverride,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PermissionPolicy {
    pub operation: String,
    pub tier: PermissionTier,
    pub auto_approve: bool,
    pub max_duration_secs: Option<u64>,
    pub allowed_targets: Vec<String>,
    pub denied_targets: Vec<String>,
    pub requires_confirmation: bool,
    pub audit_level: AuditLevel,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum AuditLevel {
    None,
    Basic,
    Detailed,
    Full,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AuditEntry {
    pub id: uuid::Uuid,
    pub request: PermissionRequest,
    pub grant: PermissionGrant,
    pub result: OperationResult,
    pub rollback_data: Option<serde_json::Value>,
    pub duration_ms: u64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(tag = "status")]
pub enum OperationResult {
    Success { output: serde_json::Value },
    Failed { error: String },
    RolledBack { reason: String },
    Timeout,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct RollbackSnapshot {
    pub id: uuid::Uuid,
    pub operation: String,
    pub target: String,
    pub pre_state: serde_json::Value,
    pub created_at: chrono::DateTime<chrono::Utc>,
    pub applied: bool,
}

pub struct PermissionEngine {
    policies: HashMap<String, PermissionPolicy>,
    pre_approved: HashMap<String, PermissionTier>,
    audit_log: Vec<AuditEntry>,
    rollback_snapshots: HashMap<uuid::Uuid, RollbackSnapshot>,
    config: PermissionConfig,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PermissionConfig {
    pub default_tier: PermissionTier,
    pub audit_retention_days: u32,
    pub max_rollback_snapshots: usize,
    pub require_confirmation_for: Vec<PermissionTier>,
    pub emergency_override_enabled: bool,
}

impl Default for PermissionConfig {
    fn default() -> Self {
        Self {
            default_tier: PermissionTier::Admin,
            audit_retention_days: 90,
            max_rollback_snapshots: 1000,
            require_confirmation_for: vec![PermissionTier::Admin, PermissionTier::Destructive],
            emergency_override_enabled: false,
        }
    }
}

#[derive(Debug, Error)]
pub enum PermissionError {
    #[error("Permission denied: {0}")]
    Denied(String),
    #[error("Operation requires confirmation")]
    RequiresConfirmation,
    #[error("Operation not allowed by policy: {0}")]
    PolicyDenied(String),
    #[error("Rollback failed: {0}")]
    RollbackFailed(String),
    #[error("Invalid operation: {0}")]
    InvalidOperation(String),
}

impl PermissionEngine {
    pub fn new(config: PermissionConfig) -> Self {
        let mut engine = Self {
            policies: HashMap::new(),
            pre_approved: HashMap::new(),
            audit_log: Vec::new(),
            rollback_snapshots: HashMap::new(),
            config,
        };
        engine.load_default_policies();
        engine
    }

    fn load_default_policies(&mut self) {
        let policies = vec![
            // Read operations - auto approve
            PermissionPolicy {
                operation: "system_info".into(),
                tier: PermissionTier::Read,
                auto_approve: true,
                max_duration_secs: None,
                allowed_targets: vec!["*".into()],
                denied_targets: vec![],
                requires_confirmation: false,
                audit_level: AuditLevel::Basic,
            },
            PermissionPolicy {
                operation: "hardware_info".into(),
                tier: PermissionTier::Read,
                auto_approve: true,
                max_duration_secs: None,
                allowed_targets: vec!["*".into()],
                denied_targets: vec![],
                requires_confirmation: false,
                audit_level: AuditLevel::Basic,
            },
            // Windows Update - admin, requires confirmation
            PermissionPolicy {
                operation: "windows_update_scan".into(),
                tier: PermissionTier::Admin,
                auto_approve: false,
                max_duration_secs: Some(300),
                allowed_targets: vec!["*".into()],
                denied_targets: vec![],
                requires_confirmation: true,
                audit_level: AuditLevel::Detailed,
            },
            PermissionPolicy {
                operation: "windows_update_install".into(),
                tier: PermissionTier::Admin,
                auto_approve: false,
                max_duration_secs: Some(3600),
                allowed_targets: vec!["*".into()],
                denied_targets: vec![],
                requires_confirmation: true,
                audit_level: AuditLevel::Full,
            },
            // NVIDIA - admin, requires confirmation
            PermissionPolicy {
                operation: "nvidia_settings".into(),
                tier: PermissionTier::Admin,
                auto_approve: false,
                max_duration_secs: Some(60),
                allowed_targets: vec!["*".into()],
                denied_targets: vec!["power_limit_max".into(), "voltage_offset".into()],
                requires_confirmation: true,
                audit_level: AuditLevel::Detailed,
            },
            // Process kill - destructive, requires confirmation
            PermissionPolicy {
                operation: "process_kill".into(),
                tier: PermissionTier::Destructive,
                auto_approve: false,
                max_duration_secs: Some(10),
                allowed_targets: vec!["*".into()],
                denied_targets: vec!["system".into(), "csrss".into(), "wininit".into(), "services".into()],
                requires_confirmation: true,
                audit_level: AuditLevel::Full,
            },
            // Registry write - admin
            PermissionPolicy {
                operation: "registry_write".into(),
                tier: PermissionTier::Admin,
                auto_approve: false,
                max_duration_secs: Some(30),
                allowed_targets: vec!["HKEY_CURRENT_USER\\*".into(), "HKEY_LOCAL_MACHINE\\SOFTWARE\\*".into()],
                denied_targets: vec!["HKEY_LOCAL_MACHINE\\SYSTEM\\*".into(), "HKEY_LOCAL_MACHINE\\SAM\\*".into(), "HKEY_LOCAL_MACHINE\\SECURITY\\*".into()],
                requires_confirmation: true,
                audit_level: AuditLevel::Detailed,
            },
        ];

        for policy in policies {
            self.policies.insert(policy.operation.clone(), policy);
        }
    }

    pub fn request_permission(&mut self, mut request: PermissionRequest) -> Result<PermissionGrant, PermissionError> {
        let policy = self.policies.get(&request.operation).cloned().unwrap_or_else(|| {
            PermissionPolicy {
                operation: request.operation.clone(),
                tier: PermissionTier::from_str(&request.operation).unwrap_or(self.config.default_tier),
                auto_approve: false,
                max_duration_secs: Some(60),
                allowed_targets: vec!["*".into()],
                denied_targets: vec![],
                requires_confirmation: self.config.require_confirmation_for.contains(&request.tier),
                audit_level: AuditLevel::Detailed,
            }
        });

        // Check if pre-approved
        if let Some(pre_approved_tier) = self.pre_approved.get(&request.operation) {
            if *pre_approved_tier >= request.tier && policy.auto_approve {
                return Ok(self.grant_permission(&request, GrantSource::UserPreApproved, &policy));
            }
        }

        // Check denied targets
        if policy.denied_targets.iter().any(|d| self.match_target(&request.target, d)) {
            return Err(PermissionError::PolicyDenied(format!("Target {} is denied for operation {}", request.target, request.operation)));
        }

        // Check allowed targets
        if !policy.allowed_targets.iter().any(|a| self.match_target(&request.target, a)) {
            return Err(PermissionError::PolicyDenied(format!("Target {} not allowed for operation {}", request.target, request.operation)));
        }

        // Check if confirmation required
        if policy.requires_confirmation && request.params.get("confirmed").and_then(|v| v.as_bool()) != Some(true) {
            return Err(PermissionError::RequiresConfirmation);
        }

        // Auto approve if policy allows
        if policy.auto_approve {
            return Ok(self.grant_permission(&request, GrantSource::PolicyAuto, &policy));
        }

        // Otherwise requires user interaction - would be handled by UI
        Err(PermissionError::RequiresConfirmation)
    }

    pub fn grant_permission(&mut self, request: &PermissionRequest, source: GrantSource, policy: &PermissionPolicy) -> PermissionGrant {
        let request_id = uuid::Uuid::new_v4().to_string();
        let expires_at = policy.max_duration_secs.map(|secs| {
            chrono::Utc::now() + chrono::Duration::seconds(secs as i64)
        });

        let grant = PermissionGrant {
            request_id: request_id.clone(),
            approved: true,
            granted_by: source,
            granted_at: chrono::Utc::now(),
            expires_at,
            constraints: vec![],
        };

        // Log audit
        let audit_entry = AuditEntry {
            id: uuid::Uuid::new_v4(),
            request: request.clone(),
            grant: grant.clone(),
            result: OperationResult::Success { output: serde_json::Value::Null },
            rollback_data: None,
            duration_ms: 0,
        };
        self.audit_log.push(audit_entry);

        grant
    }

    pub fn record_result(&mut self, request_id: &str, result: OperationResult, rollback_data: Option<serde_json::Value>, duration_ms: u64) {
        if let Some(entry) = self.audit_log.iter_mut().find(|e| e.grant.request_id == request_id) {
            entry.result = result;
            entry.rollback_data = rollback_data;
            entry.duration_ms = duration_ms;
        }
    }

    pub fn create_rollback_snapshot(&mut self, operation: &str, target: &str, pre_state: serde_json::Value) -> uuid::Uuid {
        let id = uuid::Uuid::new_v4();
        let snapshot = RollbackSnapshot {
            id,
            operation: operation.to_string(),
            target: target.to_string(),
            pre_state,
            created_at: chrono::Utc::now(),
            applied: false,
        };

        // Cleanup old snapshots if needed
        if self.rollback_snapshots.len() >= self.config.max_rollback_snapshots {
            let oldest_key = self.rollback_snapshots.keys().next().cloned();
            if let Some(key) = oldest_key {
                self.rollback_snapshots.remove(&key);
            }
        }

        self.rollback_snapshots.insert(id, snapshot);
        id
    }

    pub fn rollback(&mut self, snapshot_id: uuid::Uuid) -> Result<serde_json::Value, PermissionError> {
        let snapshot = self.rollback_snapshots.get_mut(&snapshot_id)
            .ok_or_else(|| PermissionError::RollbackFailed("Snapshot not found".into()))?;

        if snapshot.applied {
            return Err(PermissionError::RollbackFailed("Rollback already applied".into()));
        }

        snapshot.applied = true;
        Ok(snapshot.pre_state.clone())
    }

    pub fn get_audit_log(&self, limit: Option<usize>, offset: Option<usize>) -> Vec<&AuditEntry> {
        let offset = offset.unwrap_or(0);
        let limit = limit.unwrap_or(100);
        self.audit_log.iter().rev().skip(offset).take(limit).collect()
    }

    pub fn add_pre_approved(&mut self, operation: &str, tier: PermissionTier) {
        self.pre_approved.insert(operation.to_string(), tier);
    }

    pub fn remove_pre_approved(&mut self, operation: &str) {
        self.pre_approved.remove(operation);
    }

    fn match_target(&self, target: &str, pattern: &str) -> bool {
        if pattern == "*" { return true; }
        if pattern.ends_with("*") {
            let prefix = &pattern[..pattern.len()-1];
            return target.starts_with(prefix);
        }
        target == pattern
    }
}