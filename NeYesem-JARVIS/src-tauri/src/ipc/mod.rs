pub mod commands;

use crate::core::{CoreSystem, PermissionEngine};
use crate::core::audit::AuditLogger;
use crate::system::SystemController;
use crate::ai::AiSystem;
use std::sync::Arc;
use tokio::sync::RwLock;

#[derive(Clone)]
pub struct AppState {
    pub permissions: Arc<PermissionEngine>,
    pub audit: Arc<RwLock<AuditLogger>>,
    pub system: Arc<RwLock<SystemController>>,
    pub ai: Arc<AiSystem>,
}

impl AppState {
    pub async fn new() -> anyhow::Result<Self> {
        let core = CoreSystem::new().await?;

        let system = Arc::new(RwLock::new(SystemController::new()?));
        let ai = Arc::new(AiSystem::new().await?);

        Ok(Self {
            permissions: core.permissions,
            audit: core.audit,
            system,
            ai,
        })
    }
}