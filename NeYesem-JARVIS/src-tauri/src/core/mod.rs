pub mod permissions;
pub mod audit;

use crate::core::permissions::{PermissionEngine, PermissionConfig};
use crate::core::audit::{AuditLogger, AuditConfig};
use std::sync::Arc;
use tokio::sync::RwLock;

#[derive(Clone)]
pub struct CoreSystem {
    pub permissions: Arc<PermissionEngine>,
    pub audit: Arc<RwLock<AuditLogger>>,
}

impl CoreSystem {
    pub async fn new() -> anyhow::Result<Self> {
        let permission_config = PermissionConfig::default();
        let permissions = Arc::new(PermissionEngine::new(permission_config));

        let audit_config = AuditConfig::default();
        let audit = AuditLogger::new(audit_config).await?;

        Ok(Self { permissions, audit })
    }
}