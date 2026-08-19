use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use std::path::Path;
use tokio::sync::broadcast;
use tracing::{debug, info, warn};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct WakeWordConfig {
    pub enabled: bool,
    pub model_path: String,
    pub sensitivity: f32,
    pub keywords: Vec<String>,
    pub audio_device: Option<String>,
    pub sample_rate: u32,
    pub frame_length: usize,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct WakeWordEvent {
    pub keyword: String,
    pub confidence: f32,
    pub timestamp: chrono::DateTime<chrono::Utc>,
    pub audio_context: Option<Vec<f32>>, // Pre-trigger audio buffer
}

pub struct WakeWordDetector {
    config: WakeWordConfig,
    is_running: bool,
    event_tx: broadcast::Sender<WakeWordEvent>,
    porcupine_handle: Option<PorcupineHandle>,
}

#[derive(Debug)]
struct PorcupineHandle {
    // Would hold pv_porcupine handle in real implementation
    _placeholder: (),
}

impl WakeWordDetector {
    pub fn new() -> Self {
        let (tx, _rx) = broadcast::channel(100);
        Self {
            config: WakeWordConfig::default(),
            is_running: false,
            event_tx: tx,
            porcupine_handle: None,
        }
    }

    pub fn with_config(config: WakeWordConfig) -> Self {
        let (tx, _rx) = broadcast::channel(100);
        Self {
            config,
            is_running: false,
            event_tx: tx,
            porcupine_handle: None,
        }
    }

    pub async fn start(&mut self) -> Result<()> {
        if self.is_running {
            return Ok(());
        }

        // Initialize Porcupine
        self.porcupine_handle = Some(self.init_porcupine().await?);

        // Start audio capture loop
        self.is_running = true;
        self.start_audio_loop().await?;

        info!("Wake word detector started");
        Ok(())
    }

    pub async fn stop(&mut self) -> Result<()> {
        self.is_running = false;
        self.porcupine_handle = None;
        info!("Wake word detector stopped");
        Ok(())
    }

    pub fn subscribe(&self) -> broadcast::Receiver<WakeWordEvent> {
        self.event_tx.subscribe()
    }

    async fn init_porcupine(&self) -> Result<PorcupineHandle> {
        // In production, would initialize pv_porcupine with model file
        // For now, return placeholder
        if !Path::new(&self.config.model_path).exists() {
            warn!("Wake word model not found at: {}", self.config.model_path);
        }
        Ok(PorcupineHandle { _placeholder: () })
    }

    async fn start_audio_loop(&self) -> Result<()> {
        // In production, would:
        // 1. Open audio input device (default or specified)
        // 2. Read frames of config.frame_length samples at config.sample_rate
        // 3. Feed to Porcupine
        // 4. On detection, emit event with pre-roll buffer
        // 5. Handle multiple keywords

        // Placeholder implementation
        tokio::spawn(async move {
            // Audio capture loop would run here
        });

        Ok(())
    }

    pub fn is_running(&self) -> bool {
        self.is_running
    }

    pub fn get_config(&self) -> &WakeWordConfig {
        &self.config
    }

    pub fn set_config(&mut self, config: WakeWordConfig) {
        self.config = config;
    }
}

impl Default for WakeWordConfig {
    fn default() -> Self {
        Self {
            enabled: true,
            model_path: "models/porcupine/hey_jarvis_windows.ppn".to_string(),
            sensitivity: 0.5,
            keywords: vec!["hey jarvis".to_string(), "jarvis".to_string()],
            audio_device: None,
            sample_rate: 16000,
            frame_length: 512,
        }
    }
}

pub struct WakeWordModel {
    pub name: String,
    pub language: String,
    pub keywords: Vec<String>,
    pub model_path: String,
    pub sensitivity_range: (f32, f32),
}

impl WakeWordModel {
    pub fn built_in() -> Vec<WakeWordModel> {
        vec![
            WakeWordModel {
                name: "Hey Jarvis (English)".to_string(),
                language: "en".to_string(),
                keywords: vec!["hey jarvis".to_string()],
                model_path: "models/porcupine/hey_jarvis_windows.ppn".to_string(),
                sensitivity_range: (0.1, 0.9),
            },
            WakeWordModel {
                name: "Hey Jarvis (Turkish)".to_string(),
                language: "tr".to_string(),
                keywords: vec!["hey jarvis".to_string(), "jarvis".to_string()],
                model_path: "models/porcupine/hey_jarvis_tr_windows.ppn".to_string(),
                sensitivity_range: (0.1, 0.9),
            },
            WakeWordModel {
                name: "Computer".to_string(),
                language: "en".to_string(),
                keywords: vec!["computer".to_string()],
                model_path: "models/porcupine/computer_windows.ppn".to_string(),
                sensitivity_range: (0.1, 0.9),
            },
            WakeWordModel {
                name: "Hey Google".to_string(),
                language: "en".to_string(),
                keywords: vec!["hey google".to_string()],
                model_path: "models/porcupine/hey_google_windows.ppn".to_string(),
                sensitivity_range: (0.1, 0.9),
            },
            WakeWordModel {
                name: "Alexa".to_string(),
                language: "en".to_string(),
                keywords: vec!["alexa".to_string()],
                model_path: "models/porcupine/alexa_windows.ppn".to_string(),
                sensitivity_range: (0.1, 0.9),
            },
        ]
    }
}