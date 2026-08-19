use anyhow::{anyhow, Result};
use serde::{Deserialize, Serialize};
use std::path::Path;
use std::process::Command;
use tokio::process::Command as TokioCommand;
use tracing::{debug, info, warn};

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TtsConfig {
    pub engine: TtsEngineType,
    pub piper: PiperConfig,
    pub coqui: CoquiConfig,
    pub system: SystemTtsConfig,
    pub default_voice: String,
    pub sample_rate: u32,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum TtsEngineType {
    Piper,
    Coqui,
    System,
    EdgeTts,
    AzureTts,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PiperConfig {
    pub binary_path: String,
    pub model_dir: String,
    pub voices: Vec<PiperVoice>,
    pub length_scale: f32,
    pub noise_scale: f32,
    pub noise_w: f32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct PiperVoice {
    pub id: String,
    pub name: String,
    pub language: String,
    pub quality: PiperQuality,
    pub speaker_count: usize,
    pub model_path: String,
    pub config_path: String,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum PiperQuality {
    Low,
    Medium,
    High,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CoquiConfig {
    pub python_path: String,
    pub model_dir: String,
    pub voices: Vec<CoquiVoice>,
    pub use_gpu: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct CoquiVoice {
    pub id: String,
    pub name: String,
    pub language: String,
    pub model_path: String,
    pub config_path: Option<String>,
    pub speaker_id: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct SystemTtsConfig {
    pub rate: i32,
    pub volume: i32,
    pub voice_name: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TtsRequest {
    pub text: String,
    pub voice_id: Option<String>,
    pub language: Option<String>,
    pub speed: Option<f32>,
    pub pitch: Option<f32>,
    pub volume: Option<f32>,
    pub output_path: Option<String>,
    pub stream: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct TtsResult {
    pub audio_data: Option<Vec<u8>>,
    pub output_path: Option<String>,
    pub duration_ms: u64,
    pub sample_rate: u32,
    pub channels: u32,
}

pub struct TtsEngineStruct {
    config: TtsConfig,
}

impl TtsEngineStruct {
    pub fn new(config: TtsConfig) -> Self {
        Self { config }
    }

    pub async fn synthesize(&self, request: TtsRequest) -> Result<TtsResult> {
        match self.config.engine {
            TtsEngineType::Piper => self.synthesize_piper(request).await,
            TtsEngineType::Coqui => self.synthesize_coqui(request).await,
            TtsEngineType::System => self.synthesize_system(request).await,
            TtsEngineType::EdgeTts => self.synthesize_edge_tts(request).await,
            TtsEngineType::AzureTts => self.synthesize_azure_tts(request).await,
        }
    }

    async fn synthesize_piper(&self, request: TtsRequest) -> Result<TtsResult> {
        let voice_id = request.voice_id.unwrap_or_else(|| self.config.default_voice.clone());
        let voice = self.config.piper.voices.iter()
            .find(|v| v.id == voice_id)
            .ok_or_else(|| anyhow!("Voice not found: {}", voice_id))?;

        let output_file = request.output_path.unwrap_or_else(|| {
            format!("{}/tts_output_{}.wav", std::env::temp_dir().display(), uuid::Uuid::new_v4())
        });

        let mut args = vec![
            "-m", &voice.model_path,
            "-c", &voice.config_path,
            "-f", &output_file,
            "--length_scale", &self.config.piper.length_scale.to_string(),
            "--noise_scale", &self.config.piper.noise_scale.to_string(),
            "--noise_w", &self.config.piper.noise_w.to_string(),
        ];

        if let Some(speaker) = request.language.as_ref().and_then(|l| voice.speaker_count.checked_sub(1)).filter(|_| voice.speaker_count > 1) {
            args.extend(["--speaker", &speaker.to_string()]);
        }

        let mut child = TokioCommand::new(&self.config.piper.binary_path)
            .args(&args)
            .stdin(std::process::Stdio::piped())
            .stdout(std::process::Stdio::piped())
            .stderr(std::process::Stdio::piped())
            .spawn()?;

        if let Some(mut stdin) = child.stdin.take() {
            use tokio::io::AsyncWriteExt;
            stdin.write_all(request.text.as_bytes()).await?;
            stdin.shutdown().await?;
        }

        let output = child.wait_with_output().await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("Piper TTS failed: {}", stderr));
        }

        let audio_data = if request.stream {
            Some(std::fs::read(&output_file)?)
        } else {
            None
        };

        Ok(TtsResult {
            audio_data,
            output_path: Some(output_file),
            duration_ms: 0,
            sample_rate: self.config.sample_rate,
            channels: 1,
        })
    }

    async fn synthesize_coqui(&self, request: TtsRequest) -> Result<TtsResult> {
        let voice_id = request.voice_id.unwrap_or_else(|| self.config.default_voice.clone());
        let voice = self.config.coqui.voices.iter()
            .find(|v| v.id == voice_id)
            .ok_or_else(|| anyhow!("Voice not found: {}", voice_id))?;

        let output_file = request.output_path.unwrap_or_else(|| {
            format!("{}/tts_output_{}.wav", std::env::temp_dir().display(), uuid::Uuid::new_v4())
        });

        let speaker_arg = voice.speaker_id.as_ref().map(|s| format!("--speaker_id {}", s)).unwrap_or_default();
        let config_arg = voice.config_path.as_ref().map(|c| format!("--config_path {}", c)).unwrap_or_default();

        let escaped_text = request.text.replace('"', "\\\"");
        let script = format!(r#"
import torch
from TTS.api import TTS

tts = TTS(model_path="{}", config_path="{}", gpu={})
tts.tts_to_file(text="{}", file_path="{}", speaker="{}")
        "#,
            voice.model_path,
            voice.config_path.as_deref().unwrap_or(""),
            self.config.coqui.use_gpu.to_string().to_lowercase(),
            escaped_text,
            output_file,
            voice.speaker_id.as_deref().unwrap_or("")
        );

        let output = TokioCommand::new(&self.config.coqui.python_path)
            .args(["-c", &script])
            .output()
            .await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("Coqui TTS failed: {}", stderr));
        }

        let audio_data = if request.stream {
            Some(std::fs::read(&output_file)?)
        } else {
            None
        };

        Ok(TtsResult {
            audio_data,
            output_path: Some(output_file),
            duration_ms: 0,
            sample_rate: self.config.sample_rate,
            channels: 1,
        })
    }

    async fn synthesize_system(&self, request: TtsRequest) -> Result<TtsResult> {
        let voice_name = request.voice_id.or(self.config.system.voice_name.clone()).unwrap_or_default();
        let rate = self.config.system.rate;
        let volume = self.config.system.volume;

        let output_file = request.output_path.unwrap_or_else(|| {
            format!("{}/tts_output_{}.wav", std::env::temp_dir().display(), uuid::Uuid::new_v4())
        });

        let escaped_text = request.text.replace('"', "\\\"");
        let script = format!(r#"
            Add-Type -AssemblyName System.Speech
            $synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
            $synth.Rate = {}
            $synth.Volume = {}
            if ("{}" -ne "") {{
                $voices = $synth.GetInstalledVoices() | Where-Object {{ $_.VoiceInfo.Name -like "*{}*" }}
                if ($voices) {{ $synth.SelectVoice($voices[0].VoiceInfo.Name) }}
            }}
            $synth.SetOutputToWaveFile("{}")
            $synth.Speak("{}")
            $synth.Dispose()
        "#, rate, volume, voice_name, voice_name, output_file, escaped_text);

        let output = TokioCommand::new("powershell.exe")
            .args(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", &script])
            .output()
            .await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("System TTS failed: {}", stderr));
        }

        let audio_data = if request.stream {
            Some(std::fs::read(&output_file)?)
        } else {
            None
        };

        Ok(TtsResult {
            audio_data,
            output_path: Some(output_file),
            duration_ms: 0,
            sample_rate: self.config.sample_rate,
            channels: 1,
        })
    }

    async fn synthesize_edge_tts(&self, request: TtsRequest) -> Result<TtsResult> {
        let voice = request.voice_id.unwrap_or_else(|| "tr-TR-EmelNeural".to_string());
        let output_file = request.output_path.unwrap_or_else(|| {
            format!("{}/tts_output_{}.wav", std::env::temp_dir().display(), uuid::Uuid::new_v4())
        });

        let escaped_text = request.text.replace('"', "\\\"");
        let script = format!(r#"
            edge-tts --voice "{}" --text "{}" --write-media "{}" --rate "+{}%" --pitch "+{}Hz"
        "#,
            voice,
            escaped_text,
            output_file,
            request.speed.unwrap_or(1.0) * 100.0 - 100.0,
            (request.pitch.unwrap_or(1.0) - 1.0) * 100.0
        );

        let output = TokioCommand::new("cmd.exe")
            .args(["/C", &script])
            .output()
            .await?;

        if !output.status.success() {
            let stderr = String::from_utf8_lossy(&output.stderr);
            return Err(anyhow!("Edge TTS failed: {}", stderr));
        }

        let audio_data = if request.stream {
            Some(std::fs::read(&output_file)?)
        } else {
            None
        };

        Ok(TtsResult {
            audio_data,
            output_path: Some(output_file),
            duration_ms: 0,
            sample_rate: self.config.sample_rate,
            channels: 1,
        })
    }

    async fn synthesize_azure_tts(&self, request: TtsRequest) -> Result<TtsResult> {
        Err(anyhow!("Azure TTS not implemented yet"))
    }

    pub async fn get_available_voices(&self) -> Result<Vec<VoiceInfo>> {
        match self.config.engine {
            TtsEngineType::Piper => {
                Ok(self.config.piper.voices.iter().map(|v| VoiceInfo {
                    id: v.id.clone(),
                    name: v.name.clone(),
                    language: v.language.clone(),
                    gender: None,
                    quality: format!("{:?}", v.quality),
                    engine: "piper".to_string(),
                }).collect())
            }
            TtsEngineType::Coqui => {
                Ok(self.config.coqui.voices.iter().map(|v| VoiceInfo {
                    id: v.id.clone(),
                    name: v.name.clone(),
                    language: v.language.clone(),
                    gender: None,
                    quality: "high".to_string(),
                    engine: "coqui".to_string(),
                }).collect())
            }
            TtsEngineType::System => {
                let script = r#"
                    Add-Type -AssemblyName System.Speech
                    $synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
                    $synth.GetInstalledVoices() | Select-Object @{Name='Name';Expression={$_.VoiceInfo.Name}}, @{Name='Culture';Expression={$_.VoiceInfo.Culture}}, @{Name='Gender';Expression={$_.VoiceInfo.Gender}} | ConvertTo-Json
                "#;

                let output = TokioCommand::new("powershell.exe")
                    .args(["-NoProfile", "-NonInteractive", "-ExecutionPolicy", "Bypass", "-Command", script])
                    .output()
                    .await?;

                let stdout = String::from_utf8_lossy(&output.stdout);
                let value: serde_json::Value = serde_json::from_str(&stdout)?;

                let voices = if value.is_array() { value.as_array().unwrap() } else { &vec![value] };

                Ok(voices.iter().map(|v| VoiceInfo {
                    id: v.get("Name").and_then(|x| x.as_str()).unwrap_or("").to_string(),
                    name: v.get("Name").and_then(|x| x.as_str()).unwrap_or("").to_string(),
                    language: v.get("Culture").and_then(|x| x.as_str()).unwrap_or("").to_string(),
                    gender: v.get("Gender").and_then(|x| x.as_str()).map(|s| s.to_string()),
                    quality: "standard".to_string(),
                    engine: "system".to_string(),
                }).collect())
            }
            _ => Ok(vec![]),
        }
    }

    pub fn set_engine(&mut self, engine: TtsEngineType) {
        self.config.engine = engine;
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
pub struct VoiceInfo {
    pub id: String,
    pub name: String,
    pub language: String,
    pub gender: Option<String>,
    pub quality: String,
    pub engine: String,
}

impl Default for TtsConfig {
    fn default() -> Self {
        Self {
            engine: TtsEngineType::Piper,
            piper: PiperConfig {
                binary_path: "piper/piper.exe".to_string(),
                model_dir: "models/piper".to_string(),
                voices: vec![
                    PiperVoice {
                        id: "tr-tr-fahrettin".to_string(),
                        name: "Fahrettin (Turkish)".to_string(),
                        language: "tr".to_string(),
                        quality: PiperQuality::Medium,
                        speaker_count: 1,
                        model_path: "models/piper/tr_TR-fahrettin-medium.onnx".to_string(),
                        config_path: "models/piper/tr_TR-fahrettin-medium.onnx.json".to_string(),
                    },
                    PiperVoice {
                        id: "en-us-lessac".to_string(),
                        name: "Lessac (English)".to_string(),
                        language: "en".to_string(),
                        quality: PiperQuality::High,
                        speaker_count: 1,
                        model_path: "models/piper/en_US-lessac-high.onnx".to_string(),
                        config_path: "models/piper/en_US-lessac-high.onnx.json".to_string(),
                    },
                ],
                length_scale: 1.0,
                noise_scale: 0.667,
                noise_w: 0.8,
            },
            coqui: CoquiConfig {
                python_path: "python".to_string(),
                model_dir: "models/coqui".to_string(),
                voices: vec![],
                use_gpu: true,
            },
            system: SystemTtsConfig {
                rate: 0,
                volume: 80,
                voice_name: None,
            },
            default_voice: "tr-tr-fahrettin".to_string(),
            sample_rate: 22050,
        }
    }
}