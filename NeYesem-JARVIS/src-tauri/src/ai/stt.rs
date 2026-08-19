use anyhow::{anyhow, Result};
use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use std::path::Path;
use std::process::Command;
use tokio::process::Command as TokioCommand;
use tracing::{debug, info, warn};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct WhisperConfig {
    pub model_path: String,
    pub language: Option<String>,
    pub translate: bool,
    pub no_speech_threshold: f32,
    pub beam_size: usize,
    pub best_of: usize,
    pub temperature: f32,
    pub word_timestamps: bool,
    pub threads: usize,
    pub processor: WhisperProcessor,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum WhisperProcessor {
    Auto,
    Cpu,
    Cuda,
    Metal,
    Vulkan,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TranscriptionResult {
    pub text: String,
    pub language: Option<String>,
    pub language_probability: Option<f32>,
    pub duration: f32,
    pub segments: Vec<TranscriptionSegment>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TranscriptionSegment {
    pub id: usize,
    pub start: f32,
    pub end: f32,
    pub text: String,
    pub tokens: Vec<u32>,
    pub temperature: f32,
    pub avg_logprob: f32,
    pub compression_ratio: f32,
    pub no_speech_prob: f32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SttConfig {
    pub engine: SttEngineType,
    pub whisper: WhisperConfig,
    pub wake_word: WakeWordConfig,
    pub vad: VadConfig,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum SttEngineType {
    WhisperCpp,
    WhisperPython,
    Vosk,
    System,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct WakeWordConfig {
    pub enabled: bool,
    pub model_path: String,
    pub sensitivity: f32,
    pub keywords: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct VadConfig {
    pub enabled: bool,
    pub threshold: f32,
    pub min_speech_duration_ms: u32,
    pub min_silence_duration_ms: u32,
    pub speech_pad_ms: u32,
}

pub struct SttEngine {
    config: SttConfig,
    whisper_process: Option<tokio::process::Child>,
    is_listening: bool,
}

impl SttEngine {
    pub fn new(config: SttConfig) -> Self {
        Self {
            config,
            whisper_process: None,
            is_listening: false,
        }
    }

    pub async fn transcribe_file(&self, audio_path: &Path) -> Result<TranscriptionResult> {
        match self.config.engine {
            SttEngineType::WhisperCpp => self.transcribe_whisper_cpp(audio_path).await,
            SttEngineType::WhisperPython => self.transcribe_whisper_python(audio_path).await,
            SttEngineType::Vosk => self.transcribe_vosk(audio_path).await,
            SttEngineType::System => self.transcribe_system(audio_path).await,
        }
    }

    pub async fn transcribe_whisper_cpp(&self, audio_path: &Path) -> Result<TranscriptionResult> {
        let model_path = &self.config.whisper.model_path;
        let main_exe = std::path::Path::new(model_path).parent()
            .unwrap_or_else(|| std::path::Path::new("."))
            .join("main.exe");

        if !main_exe.exists() {
            let alt_paths = vec![
                "whisper.cpp/main.exe",
                "whisper.cpp/build/bin/main.exe",
                "whisper.cpp/build/bin/Release/main.exe",
            ];
            for p in alt_paths {
                if std::path::Path::new(p).exists() {
                    return self.run_whisper_cpp(&std::path::Path::new(p), audio_path).await;
                }
            }
            return Err(anyhow!("whisper.cpp main.exe not found. Please build whisper.cpp or set correct path."));
        }

        self.run_whisper_cpp(&main_exe, audio_path).await
    }

    async fn run_whisper_cpp(&self, exe_path: &Path, audio_path: &Path) -> Result<TranscriptionResult> {
        let mut args = vec![
            "-m", &self.config.whisper.model_path,
            "-f", audio_path.to_str().unwrap(),
            "-oj",
            "-t", &self.config.whisper.threads.to_string(),
            "-bs", &self.config.whisper.beam_size.to_string(),
            "--temperature", &self.config.whisper.temperature.to_string(),
        ];

        if let Some(lang) = &self.config.whisper.language {
            args.extend(["-l", lang]);
        }

        if self.config.whisper.translate {
            args.push("-tr");
        }

        if self.config.whisper.word_timestamps {
            args.push("-owts");
        }

        let output = TokioCommand::new(exe_path)
            .args(&args)
            .output()
            .await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("whisper.cpp failed: {}", stderr));
        }

        let stdout = String::from_utf8_lossy(&output.stdout);
        self.parse_whisper_json(&stdout)
    }

    async fn transcribe_whisper_python(&self, audio_path: &Path) -> Result<TranscriptionResult> {
        let script = format!(r#"
import whisper
import json
import sys

model = whisper.load_model("{}")
result = model.transcribe("{}", language={}, word_timestamps={}, temperature={})
print(json.dumps(result))
        "#,
            self.get_model_size(),
            audio_path.display(),
            self.config.whisper.language.as_deref().map(|l| format!("\"{}\"", l)).unwrap_or("None"),
            self.config.whisper.word_timestamps,
            self.config.whisper.temperature
        );

        let output = TokioCommand::new("python")
            .args(["-c", &script])
            .output()
            .await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("Python whisper failed: {}", stderr));
        }

        let stdout = String::from_utf8_lossy(&output.stdout);
        self.parse_whisper_python_json(&stdout)
    }

    async fn transcribe_vosk(&self, audio_path: &Path) -> Result<TranscriptionResult> {
        Err(anyhow!("Vosk not implemented yet"))
    }

    async fn transcribe_system(&self, audio_path: &Path) -> Result<TranscriptionResult> {
        Err(anyhow!("System STT not implemented yet"))
    }

    fn get_model_size(&self) -> String {
        let path = std::path::Path::new(&self.config.whisper.model_path);
        let name = path.file_name().and_then(|s| s.to_str()).unwrap_or("");
        if name.contains("tiny") { "tiny".to_string() }
        else if name.contains("base") { "base".to_string() }
        else if name.contains("small") { "small".to_string() }
        else if name.contains("medium") { "medium".to_string() }
        else if name.contains("large") { "large".to_string() }
        else { "base".to_string() }
    }

    fn parse_whisper_json(&self, json: &str) -> Result<TranscriptionResult> {
        let value: serde_json::Value = serde_json::from_str(json)?;

        Ok(TranscriptionResult {
            text: value.get("text").and_then(|v| v.as_str()).unwrap_or("").to_string(),
            language: value.get("language").and_then(|v| v.as_str()).map(|s| s.to_string()),
            language_probability: None,
            duration: value.get("duration").and_then(|v| v.as_f64()).unwrap_or(0.0) as f32,
            segments: value.get("segments").and_then(|v| v.as_array())
                .map(|arr| arr.iter().enumerate().filter_map(|(i, s)| Some(TranscriptionSegment {
                    id: i,
                    start: s.get("start").and_then(|v| v.as_f64()).unwrap_or(0.0) as f32,
                    end: s.get("end").and_then(|v| v.as_f64()).unwrap_or(0.0) as f32,
                    text: s.get("text").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                    tokens: s.get("tokens").and_then(|v| v.as_array())
                        .map(|a| a.iter().filter_map(|v| v.as_u64()).map(|v| v as u32).collect())
                        .unwrap_or_default(),
                    temperature: s.get("temperature").and_then(|v| v.as_f64()).unwrap_or(0.0) as f32,
                    avg_logprob: s.get("avg_logprob").and_then(|v| v.as_f64()).unwrap_or(0.0) as f32,
                    compression_ratio: s.get("compression_ratio").and_then(|v| v.as_f64()).unwrap_or(0.0) as f32,
                    no_speech_prob: s.get("no_speech_prob").and_then(|v| v.as_f64()).unwrap_or(0.0) as f32,
                })).collect()).unwrap_or_default(),
        })
    }

    fn parse_whisper_python_json(&self, json: &str) -> Result<TranscriptionResult> {
        let value: serde_json::Value = serde_json::from_str(json)?;

        Ok(TranscriptionResult {
            text: value.get("text").and_then(|v| v.as_str()).unwrap_or("").to_string(),
            language: value.get("language").and_then(|v| v.as_str()).map(|s| s.to_string()),
            language_probability: None,
            duration: 0.0,
            segments: value.get("segments").and_then(|v| v.as_array())
                .map(|arr| arr.iter().enumerate().filter_map(|(i, s)| Some(TranscriptionSegment {
                    id: i,
                    start: s.get("start").and_then(|v| v.as_f64()).unwrap_or(0.0) as f32,
                    end: s.get("end").and_then(|v| v.as_f64()).unwrap_or(0.0) as f32,
                    text: s.get("text").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                    tokens: vec![],
                    temperature: 0.0,
                    avg_logprob: 0.0,
                    compression_ratio: 0.0,
                    no_speech_prob: 0.0,
                })).collect()).unwrap_or_default(),
        })
    }

    pub async fn start_streaming(&mut self, on_segment: impl Fn(TranscriptionSegment) + Send + 'static) -> Result<()> {
        Err(anyhow!("Streaming not implemented yet"))
    }

    pub async fn stop_streaming(&mut self) -> Result<()> {
        if let Some(mut process) = self.whisper_process.take() {
            process.kill().await.ok();
        }
        Ok(())
    }
}

pub struct VadEngine {
    config: VadConfig,
}

impl VadEngine {
    pub fn new(config: VadConfig) -> Self {
        Self { config }
    }

    pub fn process_audio(&self, audio: &[f32], sample_rate: u32) -> VadResult {
        let energy: f32 = audio.iter().map(|x| x * x).sum::<f32>() / audio.len() as f32;
        let is_speech = energy > self.config.threshold;

        VadResult {
            is_speech,
            energy,
            timestamp: Utc::now(),
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct VadResult {
    pub is_speech: bool,
    pub energy: f32,
    pub timestamp: DateTime<Utc>,
}

pub struct WakeWordEngine {
    config: WakeWordConfig,
}

impl WakeWordEngine {
    pub fn new(config: WakeWordConfig) -> Self {
        Self { config }
    }

    pub async fn detect(&self, audio: &[f32]) -> Result<WakeWordResult> {
        Ok(WakeWordResult {
            detected: false,
            keyword: None,
            confidence: 0.0,
        })
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct WakeWordResult {
    pub detected: bool,
    pub keyword: Option<String>,
    pub confidence: f32,
}

impl Default for SttConfig {
    fn default() -> Self {
        Self {
            engine: SttEngineType::WhisperCpp,
            whisper: WhisperConfig {
                model_path: "models/whisper/ggml-base.bin".to_string(),
                language: Some("tr".to_string()),
                translate: false,
                no_speech_threshold: 0.6,
                beam_size: 5,
                best_of: 5,
                temperature: 0.0,
                word_timestamps: true,
                threads: 4,
                processor: WhisperProcessor::Auto,
            },
            wake_word: WakeWordConfig {
                enabled: true,
                model_path: "models/porcupine/hey_jarvis.ppn".to_string(),
                sensitivity: 0.5,
                keywords: vec!["hey jarvis".to_string(), "jarvis".to_string()],
            },
            vad: VadConfig {
                enabled: true,
                threshold: 0.01,
                min_speech_duration_ms: 250,
                min_silence_duration_ms: 1000,
                speech_pad_ms: 300,
            },
        }
    }
}