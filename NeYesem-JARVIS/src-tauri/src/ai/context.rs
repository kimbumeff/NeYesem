use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use std::collections::VecDeque;
use uuid::Uuid;
use chrono::{DateTime, Utc};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ContextConfig {
    pub max_tokens: usize,
    pub max_messages: usize,
    pub system_prompt: String,
    pub auto_trim: bool,
    pub preserve_system: bool,
    pub preserve_recent: usize,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ContextMessage {
    pub id: String,
    pub role: MessageRole,
    pub content: String,
    pub name: Option<String>,
    pub tokens: usize,
    pub timestamp: DateTime<Utc>,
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
pub struct ContextWindow {
    pub messages: VecDeque<ContextMessage>,
    pub total_tokens: usize,
    pub config: ContextConfig,
}

impl ContextWindow {
    pub fn new(config: ContextConfig) -> Self {
        Self {
            messages: VecDeque::new(),
            total_tokens: 0,
            config,
        }
    }

    pub fn with_system_prompt(system_prompt: &str) -> Self {
        let config = ContextConfig {
            system_prompt: system_prompt.to_string(),
            ..Default::default()
        };
        let mut window = Self::new(config);
        if !system_prompt.is_empty() {
            window.add_system(system_prompt);
        }
        window
    }

    pub fn add_system(&mut self, content: &str) {
        let tokens = self.estimate_tokens(content);
        let msg = ContextMessage {
            id: Uuid::new_v4().to_string(),
            role: MessageRole::System,
            content: content.to_string(),
            name: None,
            tokens,
            timestamp: Utc::now(),
            metadata: serde_json::Value::Null,
        };
        self.messages.push_front(msg);
        self.total_tokens += tokens;
    }

    pub fn add_user(&mut self, content: &str, name: Option<String>) {
        let tokens = self.estimate_tokens(content);
        let msg = ContextMessage {
            id: Uuid::new_v4().to_string(),
            role: MessageRole::User,
            content: content.to_string(),
            name,
            tokens,
            timestamp: Utc::now(),
            metadata: serde_json::Value::Null,
        };
        self.messages.push_back(msg);
        self.total_tokens += tokens;
        self.trim_if_needed();
    }

    pub fn add_assistant(&mut self, content: &str, name: Option<String>) {
        let tokens = self.estimate_tokens(content);
        let msg = ContextMessage {
            id: Uuid::new_v4().to_string(),
            role: MessageRole::Assistant,
            content: content.to_string(),
            name,
            tokens,
            timestamp: Utc::now(),
            metadata: serde_json::Value::Null,
        };
        self.messages.push_back(msg);
        self.total_tokens += tokens;
        self.trim_if_needed();
    }

    pub fn add_function(&mut self, name: &str, content: &str) {
        let tokens = self.estimate_tokens(content);
        let msg = ContextMessage {
            id: Uuid::new_v4().to_string(),
            role: MessageRole::Function,
            content: content.to_string(),
            name: Some(name.to_string()),
            tokens,
            timestamp: Utc::now(),
            metadata: serde_json::Value::Null,
        };
        self.messages.push_back(msg);
        self.total_tokens += tokens;
        self.trim_if_needed();
    }

    pub fn add_tool(&mut self, tool_call_id: &str, content: &str) {
        let tokens = self.estimate_tokens(content);
        let msg = ContextMessage {
            id: Uuid::new_v4().to_string(),
            role: MessageRole::Tool,
            content: content.to_string(),
            name: Some(tool_call_id.to_string()),
            tokens,
            timestamp: Utc::now(),
            metadata: serde_json::Value::Null,
        };
        self.messages.push_back(msg);
        self.total_tokens += tokens;
        self.trim_if_needed();
    }

    fn estimate_tokens(&self, text: &str) -> usize {
        // Rough estimation: ~4 characters per token for English, ~2-3 for Turkish
        // More accurate would use tiktoken
        (text.len() as f32 / 3.5).ceil() as usize
    }

    fn trim_if_needed(&mut self) {
        if !self.config.auto_trim {
            return;
        }

        while (self.total_tokens > self.config.max_tokens || self.messages.len() > self.config.max_messages)
            && self.messages.len() > self.config.preserve_recent {
            // Don't remove system messages if preserve_system is true
            let can_remove_front = !self.config.preserve_system
                || self.messages.front().map(|m| m.role != MessageRole::System).unwrap_or(false);

            if can_remove_front && self.messages.len() > self.config.preserve_recent {
                if let Some(msg) = self.messages.pop_front() {
                    self.total_tokens = self.total_tokens.saturating_sub(msg.tokens);
                }
            } else {
                break;
            }
        }
    }

    pub fn get_messages(&self) -> Vec<ContextMessage> {
        self.messages.iter().cloned().collect()
    }

    pub fn get_recent(&self, count: usize) -> Vec<ContextMessage> {
        self.messages.iter().rev().take(count).rev().cloned().collect()
    }

    pub fn clear(&mut self, keep_system: bool) {
        if keep_system && self.config.preserve_system {
            let system_msgs: Vec<_> = self.messages.iter()
                .filter(|m| m.role == MessageRole::System)
                .cloned()
                .collect();
            self.messages.clear();
            for msg in system_msgs {
                self.messages.push_front(msg);
            }
            self.total_tokens = self.messages.iter().map(|m| m.tokens).sum();
        } else {
            self.messages.clear();
            self.total_tokens = 0;
        }
    }

    pub fn to_chat_messages(&self) -> Vec<crate::ai::llm_client::ChatMessage> {
        self.messages.iter().map(|m| crate::ai::llm_client::ChatMessage {
            role: match m.role {
                MessageRole::System => crate::ai::llm_client::MessageRole::System,
                MessageRole::User => crate::ai::llm_client::MessageRole::User,
                MessageRole::Assistant => crate::ai::llm_client::MessageRole::Assistant,
                MessageRole::Function => crate::ai::llm_client::MessageRole::Function,
                MessageRole::Tool => crate::ai::llm_client::MessageRole::Tool,
            },
            content: m.content.clone(),
            name: m.name.clone(),
            function_call: None,
            tool_calls: None,
            tool_call_id: m.name.clone(), // For tool messages, name holds tool_call_id
        }).collect()
    }

    pub fn get_stats(&self) -> ContextStats {
        let role_counts = self.messages.iter().fold(
            std::collections::HashMap::new(),
            |mut acc, m| {
                *acc.entry(format!("{:?}", m.role)).or_insert(0) += 1;
                acc
            }
        );

        ContextStats {
            message_count: self.messages.len(),
            total_tokens: self.total_tokens,
            max_tokens: self.config.max_tokens,
            role_counts,
            oldest_message: self.messages.front().map(|m| m.timestamp),
            newest_message: self.messages.back().map(|m| m.timestamp),
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ContextStats {
    pub message_count: usize,
    pub total_tokens: usize,
    pub max_tokens: usize,
    pub role_counts: std::collections::HashMap<String, usize>,
    pub oldest_message: Option<DateTime<Utc>>,
    pub newest_message: Option<DateTime<Utc>>,
}

impl Default for ContextConfig {
    fn default() -> Self {
        Self {
            max_tokens: 8192,
            max_messages: 100,
            system_prompt: r#"You are JARVIS, a local AI assistant with full system control capabilities. You run on the user's machine and can help with:
- System administration (Windows Update, drivers, services, processes)
- Hardware control (NVIDIA GPU settings, fan curves, power limits)
- File operations, registry, network, power management
- Voice interaction (speech-to-text, text-to-speech)
- Local LLM inference (LM Studio, Ollama)
- Automation and scripting

Always ask for confirmation before making system changes. Explain what you're doing and why. Provide rollback plans for destructive operations. Be concise but thorough."#.to_string(),
            auto_trim: true,
            preserve_system: true,
            preserve_recent: 10,
        }
    }
}

// Context builder for different task types
pub struct ContextBuilder;

impl ContextBuilder {
    pub fn for_chat(system_prompt: Option<String>) -> ContextWindow {
        let mut config = ContextConfig::default();
        if let Some(prompt) = system_prompt {
            config.system_prompt = prompt;
        }
        ContextWindow::new(config)
    }

    pub fn for_system_control() -> ContextWindow {
        let config = ContextConfig {
            max_tokens: 12000,
            max_messages: 50,
            system_prompt: r#"You are JARVIS in SYSTEM CONTROL MODE. You have access to powerful system administration tools.
CRITICAL RULES:
1. ALWAYS confirm before making changes - explain what, why, and rollback plan
2. Use tiered permissions: Read < Write < Admin < Destructive
3. Prefer safe operations over risky ones
4. Log all actions to audit trail
5. If unsure, ask the user

Available tools: Windows Update, NVIDIA control, drivers, processes, services, registry, network, power, audio, hardware monitoring.
Current system info will be provided in context."#.to_string(),
            auto_trim: true,
            preserve_system: true,
            preserve_recent: 20,
        };
        ContextWindow::new(config)
    }

    pub fn for_voice_assistant() -> ContextWindow {
        let config = ContextConfig {
            max_tokens: 4096,
            max_messages: 20,
            system_prompt: r#"You are JARVIS, a voice-activated AI assistant. Keep responses concise and conversational.
- Speak naturally, like a helpful assistant
- Confirm actions before executing
- Use text-to-speech friendly language
- Ask clarifying questions if ambiguous
- Maximum 2-3 sentences per response unless asked for details"#.to_string(),
            auto_trim: true,
            preserve_system: true,
            preserve_recent: 10,
        };
        ContextWindow::new(config)
    }

    pub fn for_automation() -> ContextWindow {
        let config = ContextConfig {
            max_tokens: 16000,
            max_messages: 100,
            system_prompt: r#"You are JARVIS in AUTOMATION MODE. You can create and execute scripts, routines, and scheduled tasks.
- Use PowerShell, batch, or Python scripts
- Always test in dry-run mode first
- Provide rollback/undo procedures
- Log all automation actions
- Support triggers: time, event, voice, system state"#.to_string(),
            auto_trim: true,
            preserve_system: true,
            preserve_recent: 30,
        };
        ContextWindow::new(config)
    }
}