use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use sqlx::{sqlite::SqlitePoolOptions, Pool, Sqlite, Row};
use std::path::Path;
use std::sync::Arc;
use tokio::sync::Mutex;
use uuid::Uuid;
use chrono::{DateTime, Utc};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct MemoryConfig {
    pub database_path: String,
    pub vector_dimension: usize,
    pub max_context_tokens: usize,
    pub embedding_model: String,
    pub auto_summarize: bool,
    pub summary_threshold: usize, // messages
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Conversation {
    pub id: String,
    pub title: String,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
    pub message_count: i64,
    pub summary: Option<String>,
    pub metadata: serde_json::Value,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Message {
    pub id: String,
    pub conversation_id: String,
    pub role: MessageRole,
    pub content: String,
    pub name: Option<String>,
    pub function_call: Option<serde_json::Value>,
    pub tool_calls: Option<Vec<serde_json::Value>>,
    pub tool_call_id: Option<String>,
    pub tokens: Option<u32>,
    pub embedding: Option<Vec<f32>>,
    pub created_at: DateTime<Utc>,
    pub metadata: serde_json::Value,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum MessageRole {
    System,
    User,
    Assistant,
    Function,
    Tool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Document {
    pub id: String,
    pub title: String,
    pub content: String,
    pub source: String,
    pub source_type: DocumentSourceType,
    pub tags: Vec<String>,
    pub embedding: Option<Vec<f32>>,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
    pub metadata: serde_json::Value,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum DocumentSourceType {
    File,
    Web,
    Note,
    Code,
    Conversation,
    System,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct KnowledgeEntry {
    pub id: String,
    pub key: String,
    pub value: String,
    pub category: String,
    pub confidence: f32,
    pub source: String,
    pub created_at: DateTime<Utc>,
    pub updated_at: DateTime<Utc>,
    pub access_count: u32,
    pub last_accessed: Option<DateTime<Utc>>,
}

pub struct MemoryEngine {
    pool: Pool<Sqlite>,
    config: MemoryConfig,
    embedding_cache: Arc<Mutex<std::collections::HashMap<String, Vec<f32>>>>,
}

impl MemoryEngine {
    pub async fn new(config: MemoryConfig) -> Result<Self> {
        std::fs::create_dir_all(std::path::Path::new(&config.database_path).parent().unwrap())?;

        let pool = SqlitePoolOptions::new()
            .max_connections(5)
            .connect(&format!("sqlite://{}", config.database_path))
            .await?;

        let engine = Self {
            pool,
            config,
            embedding_cache: Arc::new(Mutex::new(std::collections::HashMap::new())),
        };

        engine.init_database().await?;
        Ok(engine)
    }

    async fn init_database(&self) -> Result<()> {
        sqlx::query(r#"
            CREATE TABLE IF NOT EXISTS conversations (
                id TEXT PRIMARY KEY,
                title TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                message_count INTEGER NOT NULL DEFAULT 0,
                summary TEXT,
                metadata TEXT NOT NULL DEFAULT '{}'
            );

            CREATE TABLE IF NOT EXISTS messages (
                id TEXT PRIMARY KEY,
                conversation_id TEXT NOT NULL,
                role TEXT NOT NULL,
                content TEXT NOT NULL,
                name TEXT,
                function_call TEXT,
                tool_calls TEXT,
                tool_call_id TEXT,
                tokens INTEGER,
                embedding TEXT,
                created_at TEXT NOT NULL,
                metadata TEXT NOT NULL DEFAULT '{}',
                FOREIGN KEY (conversation_id) REFERENCES conversations (id) ON DELETE CASCADE
            );

            CREATE INDEX IF NOT EXISTS idx_messages_conversation ON messages (conversation_id);
            CREATE INDEX IF NOT EXISTS idx_messages_created ON messages (created_at);

            CREATE TABLE IF NOT EXISTS documents (
                id TEXT PRIMARY KEY,
                title TEXT NOT NULL,
                content TEXT NOT NULL,
                source TEXT NOT NULL,
                source_type TEXT NOT NULL,
                tags TEXT NOT NULL DEFAULT '[]',
                embedding TEXT,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                metadata TEXT NOT NULL DEFAULT '{}'
            );

            CREATE INDEX IF NOT EXISTS idx_documents_source ON documents (source);
            CREATE INDEX IF NOT EXISTS idx_documents_tags ON documents (tags);

            CREATE TABLE IF NOT EXISTS knowledge (
                id TEXT PRIMARY KEY,
                key TEXT NOT NULL UNIQUE,
                value TEXT NOT NULL,
                category TEXT NOT NULL,
                confidence REAL NOT NULL DEFAULT 1.0,
                source TEXT NOT NULL,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL,
                access_count INTEGER NOT NULL DEFAULT 0,
                last_accessed TEXT
            );

            CREATE INDEX IF NOT EXISTS idx_knowledge_key ON knowledge (key);
            CREATE INDEX IF NOT EXISTS idx_knowledge_category ON knowledge (category);

            CREATE TABLE IF NOT EXISTS embeddings_cache (
                id TEXT PRIMARY KEY,
                content_hash TEXT NOT NULL UNIQUE,
                embedding TEXT NOT NULL,
                model TEXT NOT NULL,
                created_at TEXT NOT NULL
            );
        "#).execute(&self.pool).await?;

        Ok(())
    }

    // Conversations
    pub async fn create_conversation(&self, title: &str, metadata: serde_json::Value) -> Result<Conversation> {
        let id = Uuid::new_v4().to_string();
        let now = Utc::now();

        sqlx::query(r#"
            INSERT INTO conversations (id, title, created_at, updated_at, message_count, summary, metadata)
            VALUES (?, ?, ?, ?, 0, ?, ?)
        "#)
        .bind(&id)
        .bind(title)
        .bind(now.to_rfc3339())
        .bind(now.to_rfc3339())
        .bind(None::<String>)
        .bind(metadata.to_string())
        .execute(&self.pool)
        .await?;

        Ok(Conversation {
            id,
            title: title.to_string(),
            created_at: now,
            updated_at: now,
            message_count: 0,
            summary: None,
            metadata,
        })
    }

    pub async fn get_conversation(&self, id: &str) -> Result<Option<Conversation>> {
        let row = sqlx::query("SELECT * FROM conversations WHERE id = ?")
            .bind(id)
            .fetch_optional(&self.pool)
            .await?;

        Ok(row.map(self.row_to_conversation))
    }

    pub async fn list_conversations(&self, limit: usize, offset: usize) -> Result<Vec<Conversation>> {
        let rows = sqlx::query("SELECT * FROM conversations ORDER BY updated_at DESC LIMIT ? OFFSET ?")
            .bind(limit as i64)
            .bind(offset as i64)
            .fetch_all(&self.pool)
            .await?;

        Ok(rows.into_iter().map(|r| self.row_to_conversation(&r)).collect())
    }

    pub async fn update_conversation(&self, id: &str, title: Option<&str>, summary: Option<&str>, metadata: Option<serde_json::Value>) -> Result<()> {
        let mut query = "UPDATE conversations SET updated_at = ?".to_string();
        let mut args: Vec<Box<dyn sqlx::Encode<'_, Sqlite> + Send + Sync>> = vec![Box::new(Utc::now().to_rfc3339())];

        if let Some(title) = title {
            query.push_str(", title = ?");
            args.push(Box::new(title.to_string()));
        }
        if let Some(summary) = summary {
            query.push_str(", summary = ?");
            args.push(Box::new(summary.to_string()));
        }
        if let Some(metadata) = metadata {
            query.push_str(", metadata = ?");
            args.push(Box::new(metadata.to_string()));
        }

        query.push_str(" WHERE id = ?");
        args.push(Box::new(id.to_string()));

        // This is simplified - in reality would use query_as with proper binding
        sqlx::query(
            "UPDATE conversations SET updated_at = ?, title = COALESCE(?, title), summary = COALESCE(?, summary), metadata = COALESCE(?, metadata) WHERE id = ?"
        )
        .bind(Utc::now().to_rfc3339())
        .bind(title)
        .bind(summary)
        .bind(metadata.map(|m| m.to_string()))
        .bind(id)
        .execute(&self.pool)
        .await?;

        Ok(())
    }

    pub async fn delete_conversation(&self, id: &str) -> Result<()> {
        sqlx::query("DELETE FROM conversations WHERE id = ?")
            .bind(id)
            .execute(&self.pool)
            .await?;
        Ok(())
    }

    // Messages
    pub async fn add_message(&self, message: Message) -> Result<()> {
        sqlx::query(r#"
            INSERT INTO messages (id, conversation_id, role, content, name, function_call, tool_calls, tool_call_id, tokens, embedding, created_at, metadata)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        "#)
        .bind(&message.id)
        .bind(&message.conversation_id)
        .bind(format!("{:?}", message.role).to_lowercase())
        .bind(&message.content)
        .bind(&message.name)
        .bind(message.function_call.map(|v| v.to_string()))
        .bind(message.tool_calls.map(|v| serde_json::to_string(&v).unwrap()))
        .bind(&message.tool_call_id)
        .bind(message.tokens.map(|v| v as i64))
        .bind(message.embedding.map(|v| serde_json::to_string(&v).unwrap()))
        .bind(message.created_at.to_rfc3339())
        .bind(message.metadata.to_string())
        .execute(&self.pool)
        .await?;

        // Update conversation message count
        sqlx::query("UPDATE conversations SET message_count = message_count + 1, updated_at = ? WHERE id = ?")
            .bind(Utc::now().to_rfc3339())
            .bind(&message.conversation_id)
            .execute(&self.pool)
            .await?;

        Ok(())
    }

    pub async fn get_messages(&self, conversation_id: &str, limit: Option<usize>, before: Option<DateTime<Utc>>) -> Result<Vec<Message>> {
        let mut query = "SELECT * FROM messages WHERE conversation_id = ?".to_string();
        let mut args: Vec<Box<dyn sqlx::Encode<'_, Sqlite> + Send + Sync>> = vec![Box::new(conversation_id.to_string())];

        if let Some(before) = before {
            query.push_str(" AND created_at < ?");
            args.push(Box::new(before.to_rfc3339()));
        }

        query.push_str(" ORDER BY created_at DESC");
        if let Some(limit) = limit {
            query.push_str(" LIMIT ?");
            args.push(Box::new(limit as i64));
        }

        // Simplified - using raw query
        let rows = sqlx::query("SELECT * FROM messages WHERE conversation_id = ? ORDER BY created_at DESC LIMIT ?")
            .bind(conversation_id)
            .bind(limit.unwrap_or(100) as i64)
            .fetch_all(&self.pool)
            .await?;

        Ok(rows.into_iter().map(|r| self.row_to_message(&r)).collect())
    }

    pub async fn search_messages(&self, query: &str, limit: usize) -> Result<Vec<Message>> {
        // Full-text search would need FTS5 extension
        let rows = sqlx::query("SELECT * FROM messages WHERE content LIKE ? ORDER BY created_at DESC LIMIT ?")
            .bind(format!("%{}%", query))
            .bind(limit as i64)
            .fetch_all(&self.pool)
            .await?;

        Ok(rows.into_iter().map(|r| self.row_to_message(&r)).collect())
    }

    // Documents
    pub async fn add_document(&self, document: Document) -> Result<()> {
        sqlx::query(r#"
            INSERT INTO documents (id, title, content, source, source_type, tags, embedding, created_at, updated_at, metadata)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        "#)
        .bind(&document.id)
        .bind(&document.title)
        .bind(&document.content)
        .bind(&document.source)
        .bind(format!("{:?}", document.source_type).to_lowercase())
        .bind(serde_json::to_string(&document.tags)?)
        .bind(document.embedding.map(|v| serde_json::to_string(&v).unwrap()))
        .bind(document.created_at.to_rfc3339())
        .bind(document.updated_at.to_rfc3339())
        .bind(document.metadata.to_string())
        .execute(&self.pool)
        .await?;

        Ok(())
    }

    pub async fn search_documents(&self, query: &str, limit: usize) -> Result<Vec<Document>> {
        let rows = sqlx::query("SELECT * FROM documents WHERE content LIKE ? OR title LIKE ? ORDER BY updated_at DESC LIMIT ?")
            .bind(format!("%{}%", query))
            .bind(format!("%{}%", query))
            .bind(limit as i64)
            .fetch_all(&self.pool)
            .await?;

        Ok(rows.into_iter().map(|r| self.row_to_document(&r)).collect())
    }

    pub async fn get_document(&self, id: &str) -> Result<Option<Document>> {
        let row = sqlx::query("SELECT * FROM documents WHERE id = ?")
            .bind(id)
            .fetch_optional(&self.pool)
            .await?;

        Ok(row.map(|r| self.row_to_document(&r)))
    }

    // Knowledge
    pub async fn set_knowledge(&self, key: &str, value: &str, category: &str, confidence: f32, source: &str) -> Result<()> {
        let now = Utc::now();
        sqlx::query(r#"
            INSERT INTO knowledge (id, key, value, category, confidence, source, created_at, updated_at, access_count, last_accessed)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, 0, ?)
            ON CONFLICT(key) DO UPDATE SET
                value = excluded.value,
                category = excluded.category,
                confidence = excluded.confidence,
                source = excluded.source,
                updated_at = excluded.updated_at
        "#)
        .bind(Uuid::new_v4().to_string())
        .bind(key)
        .bind(value)
        .bind(category)
        .bind(confidence)
        .bind(source)
        .bind(now.to_rfc3339())
        .bind(now.to_rfc3339())
        .bind(now.to_rfc3339())
        .execute(&self.pool)
        .await?;

        Ok(())
    }

    pub async fn get_knowledge(&self, key: &str) -> Result<Option<KnowledgeEntry>> {
        let row = sqlx::query("SELECT * FROM knowledge WHERE key = ?")
            .bind(key)
            .fetch_optional(&self.pool)
            .await?;

        if let Some(row) = row {
            let mut entry = self.row_to_knowledge(&row);
            entry.access_count += 1;
            entry.last_accessed = Some(Utc::now());

            sqlx::query("UPDATE knowledge SET access_count = ?, last_accessed = ? WHERE key = ?")
                .bind(entry.access_count as i64)
                .bind(entry.last_accessed.unwrap().to_rfc3339())
                .bind(key)
                .execute(&self.pool)
                .await?;

            Ok(Some(entry))
        } else {
            Ok(None)
        }
    }

    pub async fn search_knowledge(&self, category: Option<&str>, query: &str, limit: usize) -> Result<Vec<KnowledgeEntry>> {
        let mut sql = "SELECT * FROM knowledge WHERE (key LIKE ? OR value LIKE ?)".to_string();
        if category.is_some() {
            sql.push_str(" AND category = ?");
        }
        sql.push_str(" ORDER BY confidence DESC, access_count DESC LIMIT ?");

        let rows = if let Some(cat) = category {
            sqlx::query(&sql)
                .bind(format!("%{}%", query))
                .bind(format!("%{}%", query))
                .bind(cat)
                .bind(limit as i64)
                .fetch_all(&self.pool)
                .await?
        } else {
            sqlx::query(&sql)
                .bind(format!("%{}%", query))
                .bind(format!("%{}%", query))
                .bind(limit as i64)
                .fetch_all(&self.pool)
                .await?
        };

        Ok(rows.into_iter().map(|r| self.row_to_knowledge(&r)).collect())
    }

    // Embeddings
    pub async fn get_or_compute_embedding(&self, content: &str, model: &str) -> Result<Vec<f32>> {
        let content_hash = format!("{:x}", md5::compute(content));

        // Check cache
        {
            let cache = self.embedding_cache.lock().await;
            if let Some(embedding) = cache.get(&content_hash) {
                return Ok(embedding.clone());
            }
        }

        // Check database
        let row = sqlx::query("SELECT embedding FROM embeddings_cache WHERE content_hash = ? AND model = ?")
            .bind(&content_hash)
            .bind(model)
            .fetch_optional(&self.pool)
            .await?;

        if let Some(row) = row {
            let embedding_json: String = row.get("embedding");
            let embedding: Vec<f32> = serde_json::from_str(&embedding_json)?;

            let mut cache = self.embedding_cache.lock().await;
            cache.insert(content_hash.clone(), embedding.clone());

            return Ok(embedding);
        }

        // Compute embedding (would call LLM client)
        // For now return dummy embedding
        let embedding = vec![0.0; self.config.vector_dimension];

        // Store in cache
        sqlx::query("INSERT INTO embeddings_cache (id, content_hash, embedding, model, created_at) VALUES (?, ?, ?, ?, ?)")
            .bind(Uuid::new_v4().to_string())
            .bind(&content_hash)
            .bind(serde_json::to_string(&embedding)?)
            .bind(model)
            .bind(Utc::now().to_rfc3339())
            .execute(&self.pool)
            .await?;

        let mut cache = self.embedding_cache.lock().await;
        cache.insert(content_hash, embedding.clone());

        Ok(embedding)
    }

    // Semantic search (placeholder - would use vector extension)
    pub async fn semantic_search(&self, query: &str, limit: usize) -> Result<Vec<SearchResult>> {
        // This would use sqlite-vec or similar for vector similarity search
        // For now, fall back to keyword search
        let messages = self.search_messages(query, limit).await?;
        let documents = self.search_documents(query, limit).await?;
        let knowledge = self.search_knowledge(None, query, limit).await?;

        let mut results = Vec::new();
        for m in messages {
            results.push(SearchResult {
                id: m.id,
                type_: "message".to_string(),
                title: format!("{} message", format!("{:?}", m.role)),
                content: m.content,
                score: 0.5,
                metadata: serde_json::json!({ "conversation_id": m.conversation_id }),
            });
        }
        for d in documents {
            results.push(SearchResult {
                id: d.id,
                type_: "document".to_string(),
                title: d.title,
                content: d.content,
                score: 0.7,
                metadata: serde_json::json!({ "source": d.source }),
            });
        }
        for k in knowledge {
            results.push(SearchResult {
                id: k.id,
                type_: "knowledge".to_string(),
                title: k.key,
                content: k.value,
                score: 0.9,
                metadata: serde_json::json!({ "category": k.category, "confidence": k.confidence }),
            });
        }

        results.sort_by(|a, b| b.score.partial_cmp(&a.score).unwrap());
        results.truncate(limit);
        Ok(results)
    }

    // Summarization
    pub async fn summarize_conversation(&self, conversation_id: &str) -> Result<String> {
        let messages = self.get_messages(conversation_id, Some(50), None).await?;

        let content = messages.iter()
            .rev()
            .map(|m| format!("{}: {}", format!("{:?}", m.role), m.content))
            .collect::<Vec<_>>()
            .join("\n");

        // In production, this would call LLM to generate summary
        let summary = format!("Conversation with {} messages", messages.len());

        self.update_conversation(conversation_id, None, Some(&summary), None).await?;

        Ok(summary)
    }

    // Row conversions
    fn row_to_conversation(&self, row: &sqlx::sqlite::SqliteRow) -> Conversation {
        let metadata: String = row.get("metadata");
        Conversation {
            id: row.get("id"),
            title: row.get("title"),
            created_at: DateTime::parse_from_rfc3339(&row.get::<String, _>("created_at")).unwrap().with_timezone(&Utc),
            updated_at: DateTime::parse_from_rfc3339(&row.get::<String, _>("updated_at")).unwrap().with_timezone(&Utc),
            message_count: row.get("message_count"),
            summary: row.get("summary"),
            metadata: serde_json::from_str(&metadata).unwrap_or_default(),
        }
    }

    fn row_to_message(&self, row: &sqlx::sqlite::SqliteRow) -> Message {
        let embedding: Option<String> = row.get("embedding");
        let metadata: String = row.get("metadata");
        Message {
            id: row.get("id"),
            conversation_id: row.get("conversation_id"),
            role: match row.get::<String, _>("role").as_str() {
                "system" => MessageRole::System,
                "user" => MessageRole::User,
                "assistant" => MessageRole::Assistant,
                "function" => MessageRole::Function,
                "tool" => MessageRole::Tool,
                _ => MessageRole::User,
            },
            content: row.get("content"),
            name: row.get("name"),
            function_call: row.get::<Option<String>, _>("function_call").and_then(|s| serde_json::from_str(&s).ok()),
            tool_calls: row.get::<Option<String>, _>("tool_calls").and_then(|s| serde_json::from_str(&s).ok()),
            tool_call_id: row.get("tool_call_id"),
            tokens: row.get::<Option<i64>, _>("tokens").map(|v| v as u32),
            embedding: embedding.and_then(|s| serde_json::from_str(&s).ok()),
            created_at: DateTime::parse_from_rfc3339(&row.get::<String, _>("created_at")).unwrap().with_timezone(&Utc),
            metadata: serde_json::from_str(&metadata).unwrap_or_default(),
        }
    }

    fn row_to_document(&self, row: &sqlx::sqlite::SqliteRow) -> Document {
        let tags: String = row.get("tags");
        let embedding: Option<String> = row.get("embedding");
        let metadata: String = row.get("metadata");
        Document {
            id: row.get("id"),
            title: row.get("title"),
            content: row.get("content"),
            source: row.get("source"),
            source_type: match row.get::<String, _>("source_type").as_str() {
                "file" => DocumentSourceType::File,
                "web" => DocumentSourceType::Web,
                "note" => DocumentSourceType::Note,
                "code" => DocumentSourceType::Code,
                "conversation" => DocumentSourceType::Conversation,
                "system" => DocumentSourceType::System,
                _ => DocumentSourceType::File,
            },
            tags: serde_json::from_str(&tags).unwrap_or_default(),
            embedding: embedding.and_then(|s| serde_json::from_str(&s).ok()),
            created_at: DateTime::parse_from_rfc3339(&row.get::<String, _>("created_at")).unwrap().with_timezone(&Utc),
            updated_at: DateTime::parse_from_rfc3339(&row.get::<String, _>("updated_at")).unwrap().with_timezone(&Utc),
            metadata: serde_json::from_str(&metadata).unwrap_or_default(),
        }
    }

    fn row_to_knowledge(&self, row: &sqlx::sqlite::SqliteRow) -> KnowledgeEntry {
        KnowledgeEntry {
            id: row.get("id"),
            key: row.get("key"),
            value: row.get("value"),
            category: row.get("category"),
            confidence: row.get("confidence"),
            source: row.get("source"),
            created_at: DateTime::parse_from_rfc3339(&row.get::<String, _>("created_at")).unwrap().with_timezone(&Utc),
            updated_at: DateTime::parse_from_rfc3339(&row.get::<String, _>("updated_at")).unwrap().with_timezone(&Utc),
            access_count: row.get("access_count"),
            last_accessed: row.get::<Option<String>, _>("last_accessed").and_then(|s| DateTime::parse_from_rfc3339(&s).ok()).map(|d| d.with_timezone(&Utc)),
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SearchResult {
    pub id: String,
    pub type_: String,
    pub title: String,
    pub content: String,
    pub score: f32,
    pub metadata: serde_json::Value,
}

impl Default for MemoryConfig {
    fn default() -> Self {
        let db_path = dirs::data_dir()
            .unwrap_or_else(|| std::path::PathBuf::from("."))
            .join("NeYesem-JARVIS")
            .join("memory.db")
            .to_string_lossy()
            .to_string();

        Self {
            database_path: db_path,
            vector_dimension: 384,
            max_context_tokens: 8192,
            embedding_model: "all-MiniLM-L6-v2".to_string(),
            auto_summarize: true,
            summary_threshold: 100,
        }
    }
}