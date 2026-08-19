pub mod llm_client;
pub mod stt;
pub mod tts;
pub mod memory;
pub mod context;
pub mod planner;
pub mod wake_word;

use crate::ai::llm_client::{LlmClient, LlmProvider, LlmModel, ChatMessage, ChatRequest, ChatResponse, StreamingChatResponse, EmbeddingRequest, EmbeddingResponse, MessageRole};
use crate::ai::stt::{SttEngine, SttEngineType, SttConfig, TranscriptionResult, WhisperConfig, VadEngine, VadConfig, VadResult, WakeWordEngine, WakeWordConfig, WakeWordResult};
use crate::ai::tts::{TtsEngineStruct, TtsEngineType, TtsConfig, TtsRequest, TtsResult, VoiceInfo};
use crate::ai::memory::{MemoryEngine, MemoryConfig, Conversation, Message, Document, DocumentSourceType, KnowledgeEntry, SearchResult};
use crate::ai::context::{ContextWindow, ContextConfig, ContextMessage, ContextStats, ContextBuilder, MessageRole as ContextMessageRole};
use crate::ai::planner::{Planner, PlannerConfig, Plan, PlanStep, ToolSpec, ToolExample, PlanStatus, StepStatus};
use crate::ai::wake_word::{WakeWordDetector, WakeWordModel};

use anyhow::Result;
use std::sync::Arc;
use tokio::sync::RwLock;

pub struct AiSystem {
    pub llm: Arc<LlmClient>,
    pub stt: Arc<RwLock<SttEngine>>,
    pub tts: Arc<RwLock<TtsEngineStruct>>,
    pub memory: Arc<MemoryEngine>,
    pub context: Arc<RwLock<ContextWindow>>,
    pub planner: Arc<Planner>,
    pub wake_word: Arc<RwLock<WakeWordDetector>>,
}

impl AiSystem {
    pub async fn new() -> Result<Self> {
        let llm = Arc::new(LlmClient::new()?);

        let stt_config = SttConfig::default();
        let stt = Arc::new(RwLock::new(SttEngine::new(stt_config)));

        let tts_config = TtsConfig::default();
        let tts = Arc::new(RwLock::new(TtsEngineStruct::new(tts_config)));

        let memory_config = MemoryConfig::default();
        let memory = Arc::new(MemoryEngine::new(memory_config).await?);

        let context = Arc::new(RwLock::new(ContextWindow::new(ContextConfig::default())));

        let planner_config = PlannerConfig::default();
        let planner = Arc::new(Planner::new(planner_config));

        let wake_word = Arc::new(RwLock::new(WakeWordDetector::new()));

        Ok(Self {
            llm,
            stt,
            tts,
            memory,
            context,
            planner,
            wake_word,
        })
    }

    // High-level AI operations
    pub async fn chat(&self, request: ChatRequest) -> Result<ChatResponse> {
        self.llm.chat(request).await
    }

    pub async fn chat_stream(&self, request: ChatRequest) -> Result<reqwest::Response> {
        self.llm.chat_stream(request).await
    }

    pub async fn transcribe(&self, audio_path: &std::path::Path) -> Result<TranscriptionResult> {
        let stt = self.stt.read().await;
        stt.transcribe_file(audio_path).await
    }

    pub async fn synthesize(&self, request: TtsRequest) -> Result<TtsResult> {
        let tts = self.tts.read().await;
        tts.synthesize(request).await
    }

    pub async fn add_to_memory(&self, conversation_id: &str, role: MessageRole, content: &str) -> Result<()> {
        let message = Message {
            id: uuid::Uuid::new_v4().to_string(),
            conversation_id: conversation_id.to_string(),
            role,
            content: content.to_string(),
            name: None,
            function_call: None,
            tool_calls: None,
            tool_call_id: None,
            tokens: None,
            embedding: None,
            created_at: chrono::Utc::now(),
            metadata: serde_json::Value::Null,
        };
        self.memory.add_message(message).await
    }

    pub async fn search_memory(&self, query: &str, limit: usize) -> Result<Vec<SearchResult>> {
        self.memory.semantic_search(query, limit).await
    }
}

use uuid;