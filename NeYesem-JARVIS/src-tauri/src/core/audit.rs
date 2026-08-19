use super::permissions::{AuditEntry, AuditLevel, OperationResult, PermissionTier, RollbackSnapshot};
use anyhow::Result;
use chrono::{DateTime, Duration, Utc};
use serde::{Deserialize, Serialize};
use std::collections::VecDeque;
use std::fs::{File, OpenOptions};
use std::io::{BufReader, BufWriter, Write};
use std::path::{Path, PathBuf};
use std::sync::Arc;
use tokio::sync::RwLock;
use tracing::{error, info, warn};
use uuid::Uuid;

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct AuditConfig {
    pub log_dir: PathBuf,
    pub max_file_size_mb: u64,
    pub max_files: usize,
    pub retention_days: u32,
    pub flush_interval_secs: u64,
    pub compression_enabled: bool,
}

impl Default for AuditConfig {
    fn default() -> Self {
        let log_dir = dirs::data_dir()
            .unwrap_or_else(|| PathBuf::from("."))
            .join("NeYesem-JARVIS")
            .join("audit");

        Self {
            log_dir,
            max_file_size_mb: 50,
            max_files: 100,
            retention_days: 90,
            flush_interval_secs: 5,
            compression_enabled: true,
        }
    }
}

#[derive(Debug, Serialize, Deserialize)]
struct AuditFileHeader {
    version: u32,
    created_at: DateTime<Utc>,
    schema_version: u32,
}

pub struct AuditLogger {
    config: AuditConfig,
    current_file: Option<PathBuf>,
    current_writer: Option<BufWriter<File>>,
    current_size: u64,
    entry_buffer: VecDeque<AuditEntry>,
    buffer_limit: usize,
    stats: AuditStats,
}

#[derive(Debug, Default, Clone, Serialize, Deserialize)]
pub struct AuditStats {
    pub total_entries: u64,
    pub total_bytes: u64,
    pub entries_by_tier: std::collections::HashMap<String, u64>,
    pub entries_by_result: std::collections::HashMap<String, u64>,
    pub rollbacks_performed: u64,
    pub oldest_entry: Option<DateTime<Utc>>,
    pub newest_entry: Option<DateTime<Utc>>,
    pub errors: u64,
}

impl AuditLogger {
    pub async fn new(config: AuditConfig) -> Result<Arc<RwLock<Self>>> {
        let logger = Self {
            config,
            current_file: None,
            current_writer: None,
            current_size: 0,
            entry_buffer: VecDeque::new(),
            buffer_limit: 1000,
            stats: AuditStats::default(),
        };

        let arc = Arc::new(RwLock::new(logger));
        let arc_clone = arc.clone();

        // Initialize log directory and rotate if needed
        {
            let mut logger = arc_clone.write().await;
            logger.initialize().await?;
        }

        // Start background flush task
        let flush_arc = arc.clone();
        tokio::spawn(async move {
            let mut interval = tokio::time::interval(tokio::time::Duration::from_secs(
                flush_arc.read().await.config.flush_interval_secs,
            ));
            loop {
                interval.tick().await;
                if let Err(e) = flush_arc.write().await.flush_buffer().await {
                    error!("Audit flush error: {}", e);
                }
            }
        });

        // Start cleanup task (daily)
        let cleanup_arc = arc.clone();
        tokio::spawn(async move {
            let mut interval = tokio::time::interval(tokio::time::Duration::from_secs(24 * 3600));
            loop {
                interval.tick().await;
                if let Err(e) = cleanup_arc.write().await.cleanup_old_logs().await {
                    error!("Audit cleanup error: {}", e);
                }
            }
        });

        Ok(arc)
    }

    async fn initialize(&mut self) -> Result<()> {
        std::fs::create_dir_all(&self.config.log_dir)?;

        // Find latest log file or create new
        let files = self.list_log_files().await?;
        if let Some(latest) = files.first() {
            self.current_file = Some(latest.clone());
            self.open_current_file().await?;
        } else {
            self.rotate_log_file().await?;
        }

        // Load existing stats
        self.load_stats().await?;

        Ok(())
    }

    async fn list_log_files(&self) -> Result<Vec<PathBuf>> {
        let mut files: Vec<PathBuf> = std::fs::read_dir(&self.config.log_dir)?
            .filter_map(|e| e.ok())
            .filter(|e| {
                e.path().extension().map(|ext| ext == "jsonl").unwrap_or(false)
                    && e.file_name().to_string_lossy().starts_with("audit-")
            })
            .map(|e| e.path())
            .collect();

        files.sort_by(|a, b| b.cmp(a)); // Newest first
        Ok(files)
    }

    async fn open_current_file(&mut self) -> Result<()> {
        if let Some(path) = &self.current_file {
            let file = OpenOptions::new().create(true).append(true).open(path)?;
            self.current_size = file.metadata()?.len();
            self.current_writer = Some(BufWriter::new(file));
        }
        Ok(())
    }

    async fn rotate_log_file(&mut self) -> Result<()> {
        // Close current writer
        if let Some(mut writer) = self.current_writer.take() {
            writer.flush()?;
        }

        // Create new file
        let timestamp = Utc::now().format("%Y%m%d-%H%M%S");
        let filename = format!("audit-{}.jsonl", timestamp);
        let path = self.config.log_dir.join(filename);

        let file = OpenOptions::new().create(true).write(true).open(&path)?;
        self.current_size = 0;
        self.current_file = Some(path.clone());
        self.current_writer = Some(BufWriter::new(file));

        // Write header
        let header = AuditFileHeader {
            version: 1,
            created_at: Utc::now(),
            schema_version: 1,
        };
        self.write_json_line(&header).await?;

        info!("Rotated audit log to: {}", path.display());
        Ok(())
    }

    async fn write_json_line<T: Serialize>(&mut self, value: &T) -> Result<()> {
        if let Some(writer) = &mut self.current_writer {
            let line = serde_json::to_string(value)?;
            let bytes = line.len() as u64 + 1; // +1 for newline
            writer.write_all(line.as_bytes())?;
            writer.write_all(b"\n")?;
            self.current_size += bytes;

            // Check rotation
            if self.current_size >= self.config.max_file_size_mb * 1024 * 1024 {
                drop(writer); // Release borrow
                self.rotate_log_file().await?;
            }
        }
        Ok(())
    }

    pub async fn log_entry(&mut self, entry: AuditEntry) -> Result<()> {
        // Update stats
        self.stats.total_entries += 1;
        *self.stats.entries_by_tier.entry(format!("{:?}", entry.request.tier)).or_insert(0) += 1;
        let result_key = match &entry.result {
            OperationResult::Success { .. } => "success",
            OperationResult::Failed { .. } => "failed",
            OperationResult::RolledBack { .. } => "rolled_back",
            OperationResult::Timeout => "timeout",
        };
        *self.stats.entries_by_result.entry(result_key.to_string()).or_insert(0) += 1;

        if self.stats.oldest_entry.is_none() || Some(entry.request.timestamp) < self.stats.oldest_entry {
            self.stats.oldest_entry = Some(entry.request.timestamp);
        }
        self.stats.newest_entry = Some(entry.request.timestamp);

        // Buffer entry
        self.entry_buffer.push_back(entry);
        if self.entry_buffer.len() >= self.buffer_limit {
            self.flush_buffer().await?;
        }

        Ok(())
    }

    pub async fn flush_buffer(&mut self) -> Result<()> {
        while let Some(entry) = self.entry_buffer.pop_front() {
            self.write_json_line(&entry).await?;
            self.stats.total_bytes += 1; // Approximate
        }

        if let Some(writer) = &mut self.current_writer {
            writer.flush()?;
        }

        Ok(())
    }

    pub async fn log_rollback(&mut self, snapshot_id: Uuid, reason: String) -> Result<()> {
        self.stats.rollbacks_performed += 1;

        let entry = AuditEntry {
            id: Uuid::new_v4(),
            request: super::permissions::PermissionRequest {
                operation: "rollback".to_string(),
                tier: PermissionTier::Destructive,
                reason,
                rollback_plan: format!("Restore snapshot {}", snapshot_id),
                target: snapshot_id.to_string(),
                params: serde_json::Map::new(),
                timestamp: Utc::now(),
                session_id: "system".to_string(),
            },
            grant: super::permissions::PermissionGrant {
                request_id: Uuid::new_v4().to_string(),
                approved: true,
                granted_by: super::permissions::GrantSource::PolicyAuto,
                granted_at: Utc::now(),
                expires_at: None,
                constraints: vec![],
            },
            result: OperationResult::RolledBack { reason: "Manual rollback".to_string() },
            rollback_data: Some(serde_json::json!({ "snapshot_id": snapshot_id })),
            duration_ms: 0,
        };

        self.log_entry(entry).await
    }

    async fn cleanup_old_logs(&mut self) -> Result<()> {
        let files = self.list_log_files().await?;
        let cutoff = Utc::now() - Duration::days(self.config.retention_days as i64);

        for file in files.iter().skip(self.config.max_files) {
            // Delete excess files
            if let Err(e) = std::fs::remove_file(file) {
                warn!("Failed to delete old audit log {}: {}", file.display(), e);
            }
        }

        for file in files {
            // Also delete by date
            if let Some(created) = self.get_file_creation_time(&file).await? {
                if created < cutoff {
                    if let Err(e) = std::fs::remove_file(&file) {
                        warn!("Failed to delete old audit log {}: {}", file.display(), e);
                    }
                }
            }
        }

        // Compress old logs if enabled
        if self.config.compression_enabled {
            self.compress_old_logs().await?;
        }

        Ok(())
    }

    async fn get_file_creation_time(&self, path: &Path) -> Result<Option<DateTime<Utc>>> {
        // Extract timestamp from filename: audit-YYYYMMDD-HHMMSS.jsonl
        let name = path.file_stem().and_then(|s| s.to_str()).unwrap_or("");
        if let Some(ts_str) = name.strip_prefix("audit-") {
            if let Ok(naive) = chrono::NaiveDateTime::parse_from_str(ts_str, "%Y%m%d-%H%M%S") {
                return Ok(Some(DateTime::<Utc>::from_naive_utc_and_offset(naive, Utc)));
            }
        }
        Ok(None)
    }

    async fn compress_old_logs(&mut self) -> Result<()> {
        let files = self.list_log_files().await?;
        let cutoff = Utc::now() - Duration::days(7); // Compress logs older than 7 days

        for file in files {
            if let Some(created) = self.get_file_creation_time(&file).await? {
                if created < cutoff && !file.extension().map(|e| e == "gz").unwrap_or(false) {
                    let compressed = file.with_extension("jsonl.gz");
                    if !compressed.exists() {
                        let input = std::fs::read(&file)?;
                        let mut encoder = flate2::write::GzEncoder::new(Vec::new(), flate2::Compression::default());
                        encoder.write_all(&input)?;
                        let compressed_data = encoder.finish()?;
                        std::fs::write(&compressed, compressed_data)?;
                        std::fs::remove_file(&file)?;
                        info!("Compressed audit log: {}", file.display());
                    }
                }
            }
        }
        Ok(())
    }

    async fn load_stats(&mut self) -> Result<()> {
        // For simplicity, we'll recompute stats from recent logs on startup
        // In production, you'd persist stats to a separate file
        self.stats = AuditStats::default();
        Ok(())
    }

    pub async fn get_stats(&self) -> AuditStats {
        self.stats.clone()
    }

    pub async fn query_entries(
        &self,
        filter: AuditQueryFilter,
    ) -> Result<Vec<AuditEntry>> {
        // For now, read from current buffer and recent files
        // In production, you'd use an index or database
        let mut entries = Vec::new();

        // Add buffered entries
        for entry in &self.entry_buffer {
            if filter.matches(entry) {
                entries.push(entry.clone());
            }
        }

        // TODO: Read from logged files

        // Sort by timestamp descending
        entries.sort_by(|a, b| b.request.timestamp.cmp(&a.request.timestamp));

        // Apply pagination
        let offset = filter.offset.unwrap_or(0);
        let limit = filter.limit.unwrap_or(100);
        entries.into_iter().skip(offset).take(limit).collect()
    }

    pub async fn export_entries(
        &self,
        filter: AuditQueryFilter,
        format: ExportFormat,
    ) -> Result<Vec<u8>> {
        let entries = self.query_entries(filter).await?;

        match format {
            ExportFormat::Json => Ok(serde_json::to_vec_pretty(&entries)?),
            ExportFormat::JsonLines => {
                let mut buf = Vec::new();
                for entry in entries {
                    let line = serde_json::to_string(&entry)?;
                    buf.extend_from_slice(line.as_bytes());
                    buf.push(b'\n');
                }
                Ok(buf)
            }
            ExportFormat::Csv => {
                let mut wtr = csv::Writer::from_writer(Vec::new());
                for entry in entries {
                    wtr.serialize(entry.to_csv_record())?;
                }
                Ok(wtr.into_inner()?)
            }
        }
    }
}

#[derive(Debug, Default, Clone, Serialize, Deserialize)]
pub struct AuditQueryFilter {
    pub tier: Option<PermissionTier>,
    pub operation: Option<String>,
    pub target: Option<String>,
    pub result: Option<String>,
    pub start_time: Option<DateTime<Utc>>,
    pub end_time: Option<DateTime<Utc>>,
    pub session_id: Option<String>,
    pub limit: Option<usize>,
    pub offset: Option<usize>,
}

impl AuditQueryFilter {
    fn matches(&self, entry: &AuditEntry) -> bool {
        if let Some(tier) = &self.tier {
            if entry.request.tier != *tier {
                return false;
            }
        }
        if let Some(op) = &self.operation {
            if entry.request.operation != *op {
                return false;
            }
        }
        if let Some(target) = &self.target {
            if !entry.request.target.contains(target) {
                return false;
            }
        }
        if let Some(result) = &self.result {
            let result_str = match &entry.result {
                OperationResult::Success { .. } => "success",
                OperationResult::Failed { .. } => "failed",
                OperationResult::RolledBack { .. } => "rolled_back",
                OperationResult::Timeout => "timeout",
            };
            if result_str != result {
                return false;
            }
        }
        if let Some(start) = &self.start_time {
            if entry.request.timestamp < *start {
                return false;
            }
        }
        if let Some(end) = &self.end_time {
            if entry.request.timestamp > *end {
                return false;
            }
        }
        if let Some(session) = &self.session_id {
            if entry.request.session_id != *session {
                return false;
            }
        }
        true
    }
}

#[derive(Debug, Clone, Copy, Serialize, Deserialize)]
pub enum ExportFormat {
    Json,
    JsonLines,
    Csv,
}

impl AuditEntry {
    fn to_csv_record(&self) -> CsvRecord {
        let result_str = match &self.result {
            OperationResult::Success { .. } => "success",
            OperationResult::Failed { error } => &format!("failed: {}", error),
            OperationResult::RolledBack { reason } => &format!("rolled_back: {}", reason),
            OperationResult::Timeout => "timeout",
        };

        CsvRecord {
            id: self.id.to_string(),
            timestamp: self.request.timestamp.to_rfc3339(),
            operation: self.request.operation.clone(),
            tier: format!("{:?}", self.request.tier),
            target: self.request.target.clone(),
            reason: self.request.reason.clone(),
            granted_by: format!("{:?}", self.grant.granted_by),
            result: result_str.to_string(),
            duration_ms: self.duration_ms,
            session_id: self.request.session_id.clone(),
        }
    }
}

#[derive(Debug, Serialize)]
struct CsvRecord {
    id: String,
    timestamp: String,
    operation: String,
    tier: String,
    target: String,
    reason: String,
    granted_by: String,
    result: String,
    duration_ms: u64,
    session_id: String,
}