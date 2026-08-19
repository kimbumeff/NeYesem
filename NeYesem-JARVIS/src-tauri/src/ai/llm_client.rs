use anyhow::{anyhow, Result};
use reqwest::Client;
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::time::Duration;
use tokio::sync::Mutex;
use tracing::{debug, info, warn};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct LlmProvider {
    pub id: String,
    pub name: String,
    pub base_url: String,
    pub api_key: Option<String>,
    pub models: Vec<LlmModel>,
    pub enabled: bool,
    pub priority: u32,
    pub max_tokens: Option<u32>,
    pub temperature: Option<f32>,
    pub timeout_secs: u64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct LlmModel {
    pub id: String,
    pub name: String,
    pub provider: String,
    pub context_window: u32,
    pub max_output_tokens: u32,
    pub supports_functions: bool,
    pub supports_vision: bool,
    pub supports_streaming: bool,
    pub cost_per_1k_input: Option<f64>,
    pub cost_per_1k_output: Option<f64>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ChatMessage {
    pub role: MessageRole,
    pub content: String,
    pub name: Option<String>,
    pub function_call: Option<FunctionCall>,
    pub tool_calls: Option<Vec<ToolCall>>,
    pub tool_call_id: Option<String>,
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
pub struct FunctionCall {
    pub name: String,
    pub arguments: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolCall {
    pub id: String,
    pub function: FunctionCall,
    pub tool_type: String, // "function"
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct FunctionDefinition {
    pub name: String,
    pub description: String,
    pub parameters: serde_json::Value,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ChatRequest {
    pub model: String,
    pub messages: Vec<ChatMessage>,
    pub functions: Option<Vec<FunctionDefinition>>,
    pub function_call: Option<serde_json::Value>,
    pub tools: Option<Vec<ToolDefinition>>,
    pub tool_choice: Option<serde_json::Value>,
    pub temperature: Option<f32>,
    pub top_p: Option<f32>,
    pub max_tokens: Option<u32>,
    pub stream: bool,
    pub stop: Option<Vec<String>>,
    pub presence_penalty: Option<f32>,
    pub frequency_penalty: Option<f32>,
    pub user: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ToolDefinition {
    pub tool_type: String,
    pub function: FunctionDefinition,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ChatResponse {
    pub id: String,
    pub object: String,
    pub created: u64,
    pub model: String,
    pub choices: Vec<ChatChoice>,
    pub usage: Option<Usage>,
    pub system_fingerprint: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct ChatChoice {
    pub index: u32,
    pub message: ChatMessage,
    pub finish_reason: Option<String>,
    pub delta: Option<ChatMessage>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct Usage {
    pub prompt_tokens: u32,
    pub completion_tokens: u32,
    pub total_tokens: u32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct StreamingChatResponse {
    pub id: String,
    pub object: String,
    pub created: u64,
    pub model: String,
    pub choices: Vec<StreamingChoice>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct StreamingChoice {
    pub index: u32,
    pub delta: ChatMessage,
    pub finish_reason: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct EmbeddingRequest {
    pub model: String,
    pub input: Vec<String>,
    pub encoding_format: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct EmbeddingResponse {
    pub object: String,
    pub data: Vec<EmbeddingData>,
    pub model: String,
    pub usage: Usage,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct EmbeddingData {
    pub object: String,
    pub embedding: Vec<f32>,
    pub index: u32,
}

pub struct LlmClient {
    client: Client,
    providers: Mutex<HashMap<String, LlmProvider>>,
    default_provider: String,
}

impl LlmClient {
    pub fn new() -> Result<Self> {
        let client = Client::builder()
            .timeout(Duration::from_secs(120))
            .build()?;

        let mut providers = HashMap::new();

        // LM Studio (local)
        providers.insert("lm-studio".to_string(), LlmProvider {
            id: "lm-studio".to_string(),
            name: "LM Studio".to_string(),
            base_url: "http://localhost:1234/v1".to_string(),
            api_key: None,
            models: vec![],
            enabled: true,
            priority: 10,
            max_tokens: None,
            temperature: Some(0.7),
            timeout_secs: 60,
        });

        // Ollama (local)
        providers.insert("ollama".to_string(), LlmProvider {
            id: "ollama".to_string(),
            name: "Ollama".to_string(),
            base_url: "http://localhost:11434/v1".to_string(),
            api_key: None,
            models: vec![],
            enabled: true,
            priority: 20,
            max_tokens: None,
            temperature: Some(0.7),
            timeout_secs: 60,
        });

        // OpenAI compatible (configured via settings)
        providers.insert("openai".to_string(), LlmProvider {
            id: "openai".to_string(),
            name: "OpenAI".to_string(),
            base_url: "https://api.openai.com/v1".to_string(),
            api_key: None, // Loaded from settings
            models: vec![],
            enabled: false,
            priority: 30,
            max_tokens: None,
            temperature: Some(0.7),
            timeout_secs: 60,
        });

        // Anthropic (configured via settings)
        providers.insert("anthropic".to_string(), LlmProvider {
            id: "anthropic".to_string(),
            name: "Anthropic".to_string(),
            base_url: "https://api.anthropic.com/v1".to_string(),
            api_key: None,
            models: vec![],
            enabled: false,
            priority: 40,
            max_tokens: None,
            temperature: Some(0.7),
            timeout_secs: 60,
        });

        // OpenRouter
        providers.insert("openrouter".to_string(), LlmProvider {
            id: "openrouter".to_string(),
            name: "OpenRouter".to_string(),
            base_url: "https://openrouter.ai/api/v1".to_string(),
            api_key: None,
            models: vec![],
            enabled: false,
            priority: 50,
            max_tokens: None,
            temperature: Some(0.7),
            timeout_secs: 60,
        });

        Ok(Self {
            client,
            providers: Mutex::new(providers),
            default_provider: "lm-studio".to_string(),
        })
    }

    pub async fn load_providers_from_config(&self, config_providers: Vec<LlmProvider>) {
        let mut providers = self.providers.lock().await;
        for p in config_providers {
            providers.insert(p.id.clone(), p);
        }
    }

    pub async fn get_available_models(&self) -> Result<Vec<LlmModel>> {
        let providers = self.providers.lock().await;
        let mut all_models = Vec::new();

        for provider in providers.values() {
            if !provider.enabled {
                continue;
            }

            // Try to fetch models from provider
            if let Ok(models) = self.fetch_provider_models(provider).await {
                all_models.extend(models);
            } else {
                // Use cached models
                all_models.extend(provider.models.clone());
            }
        }

        Ok(all_models)
    }

    async fn fetch_provider_models(&self, provider: &LlmProvider) -> Result<Vec<LlmModel>> {
        let url = format!("{}/models", provider.base_url.trim_end_matches("/v1"));
        let mut request = self.client.get(&url);

        if let Some(key) = &provider.api_key {
            request = request.bearer_auth(key);
        }

        let response = request.send().await?;
        if !response.status().is_success() {
            return Err(anyhow!("Failed to fetch models: {}", response.status()));
        }

        let data: serde_json::Value = response.json().await?;

        // Parse based on provider format
        let models = if provider.id == "ollama" {
            data["models"].as_array()
                .map(|arr| arr.iter().filter_map(|m| {
                    Some(LlmModel {
                        id: m["name"].as_str()?.to_string(),
                        name: m["name"].as_str()?.to_string(),
                        provider: provider.id.clone(),
                        context_window: 4096,
                        max_output_tokens: 2048,
                        supports_functions: false,
                        supports_vision: false,
                        supports_streaming: true,
                        cost_per_1k_input: None,
                        cost_per_1k_output: None,
                    })
                }).collect::<Vec<_>>())
        } else {
            data["data"].as_array()
                .map(|arr| arr.iter().filter_map(|m| {
                    Some(LlmModel {
                        id: m["id"].as_str()?.to_string(),
                        name: m["id"].as_str()?.to_string(),
                        provider: provider.id.clone(),
                        context_window: m["context_window"].as_u64().unwrap_or(4096) as u32,
                        max_output_tokens: 2048,
                        supports_functions: m["supports_functions"].as_bool().unwrap_or(false),
                        supports_vision: m["supports_vision"].as_bool().unwrap_or(false),
                        supports_streaming: true,
                        cost_per_1k_input: m["cost_per_1k_input"].as_f64(),
                        cost_per_1k_output: m["cost_per_1k_output"].as_f64(),
                    })
                }).collect::<Vec<_>>())
        }.unwrap_or_default();

        Ok(models)
    }

    pub async fn chat(&self, request: ChatRequest) -> Result<ChatResponse> {
        let provider_id = self.select_provider(&request.model).await?;
        let provider = self.providers.lock().await.get(&provider_id).cloned()
            .ok_or_else(|| anyhow!("Provider not found: {}", provider_id))?;

        let url = format!("{}/chat/completions", provider.base_url);
        let mut req = self.client.post(&url)
            .json(&request);

        if let Some(key) = &provider.api_key {
            req = req.bearer_auth(key);
        }

        let response = req.send().await?;

        if !response.status().is_success() {
            let error = response.text().await.unwrap_or_default();
            return Err(anyhow!("LLM request failed: {} - {}", response.status(), error));
        }

        let chat_response: ChatResponse = response.json().await?;
        Ok(chat_response)
    }

    pub async fn chat_stream(&self, request: ChatRequest) -> Result<reqwest::Response> {
        let mut streaming_request = request;
        streaming_request.stream = true;

        let provider_id = self.select_provider(&streaming_request.model).await?;
        let provider = self.providers.lock().await.get(&provider_id).cloned()
            .ok_or_else(|| anyhow!("Provider not found: {}", provider_id))?;

        let url = format!("{}/chat/completions", provider.base_url);
        let mut req = self.client.post(&url)
            .json(&streaming_request);

        if let Some(key) = &provider.api_key {
            req = req.bearer_auth(key);
        }

        let response = req.send().await?;

        if !response.status().is_success() {
            let error = response.text().await.unwrap_or_default();
            return Err(anyhow!("LLM stream request failed: {} - {}", response.status(), error));
        }

        Ok(response)
    }

    pub async fn embeddings(&self, request: EmbeddingRequest) -> Result<EmbeddingResponse> {
        let provider_id = self.select_provider(&request.model).await?;
        let provider = self.providers.lock().await.get(&provider_id).cloned()
            .ok_or_else(|| anyhow!("Provider not found: {}", provider_id))?;

        let url = format!("{}/embeddings", provider.base_url);
        let mut req = self.client.post(&url)
            .json(&request);

        if let Some(key) = &provider.api_key {
            req = req.bearer_auth(key);
        }

        let response = req.send().await?;

        if !response.status().is_success() {
            let error = response.text().await.unwrap_or_default();
            return Err(anyhow!("Embeddings request failed: {} - {}", response.status(), error));
        }

        Ok(response.json().await?)
    }

    async fn select_provider(&self, model: &str) -> Result<String> {
        let providers = self.providers.lock().await;

        // Check if model specifies a provider (e.g., "openai:gpt-4")
        if let Some((provider_id, _)) = model.split_once(':') {
            if providers.contains_key(provider_id) && providers[provider_id].enabled {
                return Ok(provider_id.to_string());
            }
        }

        // Find provider that has this model
        for (id, provider) in providers.iter() {
            if provider.enabled && provider.models.iter().any(|m| m.id == model) {
                return Ok(id.clone());
            }
        }

        // Fallback to default
        if providers.get(&self.default_provider).map(|p| p.enabled).unwrap_or(false) {
            Ok(self.default_provider.clone())
        } else {
            // Find first enabled provider
            providers.iter()
                .find(|(_, p)| p.enabled)
                .map(|(id, _)| id.clone())
                .ok_or_else(|| anyhow!("No enabled providers available"))
        }
    }

    pub async fn set_provider_config(&self, provider_id: &str, config: LlmProvider) -> Result<()> {
        let mut providers = self.providers.lock().await;
        providers.insert(provider_id.to_string(), config);
        Ok(())
    }

    pub async fn get_providers(&self) -> Vec<LlmProvider> {
        let providers = self.providers.lock().await;
        providers.values().cloned().collect()
    }

    pub async fn test_connection(&self, provider_id: &str) -> Result<bool> {
        let providers = self.providers.lock().await;
        let provider = providers.get(provider_id).cloned()
            .ok_or_else(|| anyhow!("Provider not found"))?;

        let url = format!("{}/models", provider.base_url);
        let mut request = self.client.get(&url);

        if let Some(key) = &provider.api_key {
            request = request.bearer_auth(key);
        }

        let response = request.send().await?;
        Ok(response.status().is_success())
    }
}

impl Default for LlmClient {
    fn default() -> Self {
        Self::new().expect("Failed to create LlmClient")
    }
}