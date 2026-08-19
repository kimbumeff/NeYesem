import React, { useEffect, useState } from 'react';
import { motion } from 'framer-motion';
import {
  Mic, Volume2, Brain, Database, Shield, Bell, Moon, Sun,
  Globe, Key, Wrench, RefreshCw, Save, Check, AlertCircle,
  ChevronDown, ChevronUp, Trash2, Download, Upload, Eye, EyeOff
} from 'lucide-react';
import { useJarvis } from '../../lib/hooks/useJarvis';
import { invoke } from '@tauri-apps/api/core';

interface SettingsState {
  // Voice
  voiceEnabled: boolean;
  wakeWord: string;
  wakeWordSensitivity: number;
  sttProvider: 'whisper_cpp' | 'whisper_api';
  sttModel: string;
  sttLanguage: string;
  ttsProvider: 'piper' | 'coqui' | 'system' | 'edge';
  ttsVoice: string;
  ttsSpeed: number;
  ttsVolume: number;

  // LLM
  llmProvider: 'lm_studio' | 'ollama' | 'openai' | 'anthropic' | 'openrouter';
  llmBaseUrl: string;
  llmApiKey: string;
  llmModel: string;
  llmTemperature: number;
  llmMaxTokens: number;
  llmTimeout: number;

  // Memory
  memoryEnabled: boolean;
  memoryMaxMessages: number;
  memoryEmbeddingModel: string;
  memoryAutoSave: boolean;
  memoryRetentionDays: number;

  // System
  autoStart: boolean;
  minimizeToTray: boolean;
  closeToTray: boolean;
  checkUpdates: boolean;
  telemetryEnabled: boolean;

  // UI
  theme: 'light' | 'dark' | 'system';
  language: string;
  animationsEnabled: boolean;
  compactMode: boolean;

  // Advanced
  logLevel: 'debug' | 'info' | 'warn' | 'error';
  auditLogRetentionDays: number;
  maxConcurrentOperations: number;
  requestTimeout: number;
}

const defaultSettings: SettingsState = {
  voiceEnabled: true,
  wakeWord: 'Hey Jarvis',
  wakeWordSensitivity: 0.5,
  sttProvider: 'whisper_cpp',
  sttModel: 'base',
  sttLanguage: 'tr',
  ttsProvider: 'piper',
  ttsVoice: 'tr_TR-murat-medium',
  ttsSpeed: 1.0,
  ttsVolume: 0.8,
  llmProvider: 'lm_studio',
  llmBaseUrl: 'http://localhost:1234/v1',
  llmApiKey: '',
  llmModel: 'auto',
  llmTemperature: 0.7,
  llmMaxTokens: 4096,
  llmTimeout: 60000,
  memoryEnabled: true,
  memoryMaxMessages: 100,
  memoryEmbeddingModel: 'all-MiniLM-L6-v2',
  memoryAutoSave: true,
  memoryRetentionDays: 365,
  autoStart: false,
  minimizeToTray: true,
  closeToTray: true,
  checkUpdates: true,
  telemetryEnabled: false,
  theme: 'system',
  language: 'tr',
  animationsEnabled: true,
  compactMode: false,
  logLevel: 'info',
  auditLogRetentionDays: 30,
  maxConcurrentOperations: 3,
  requestTimeout: 30000,
};

const providers = {
  llm: [
    { id: 'lm_studio', name: 'LM Studio', description: 'Yerel modeller (Önerilen)', icon: Brain },
    { id: 'ollama', name: 'Ollama', description: 'Yerel modeller', icon: Brain },
    { id: 'openai', name: 'OpenAI', description: 'GPT-4, GPT-3.5', icon: Globe },
    { id: 'anthropic', name: 'Anthropic', description: 'Claude 3', icon: Globe },
    { id: 'openrouter', name: 'OpenRouter', description: '100+ model erişimi', icon: Globe },
  ],
  stt: [
    { id: 'whisper_cpp', name: 'Whisper.cpp', description: 'Tamamen yerel, GPU hızlandırılmış', icon: Mic },
    { id: 'whisper_api', name: 'OpenAI Whisper API', description: 'Bulut tabanlı, yüksek doğruluk', icon: Globe },
  ],
  tts: [
    { id: 'piper', name: 'Piper TTS', description: 'Yerel, hızlı, çok dilli', icon: Volume2 },
    { id: 'coqui', name: 'Coqui TTS', description: 'Yerel, yüksek kalite', icon: Volume2 },
    { id: 'system', name: 'Sistem TTS', description: 'Windows Speech Platform', icon: Volume2 },
    { id: 'edge', name: 'Edge TTS', description: 'Microsoft Edge neural voices', icon: Globe },
  ],
};

export function SettingsPanel() {
  const [settings, setSettings] = useState<SettingsState>(defaultSettings);
  const [activeSection, setActiveSection] = useState<string>('voice');
  const [saving, setSaving] = useState(false);
  const [saved, setSaved] = useState(false);
  const [testing, setTesting] = useState<string | null>(null);
  const [testResult, setTestResult] = useState<{ success: boolean; message: string } | null>(null);
  const [showApiKey, setShowApiKey] = useState(false);
  const [availableModels, setAvailableModels] = useState<string[]>([]);
  const [loadingModels, setLoadingModels] = useState(false);

  const sections = [
    { id: 'voice', label: 'Ses', icon: Mic, description: 'Wake word, STT/TTS ayarları' },
    { id: 'llm', label: 'AI Model', icon: Brain, description: 'LLM sağlayıcı ve model ayarları' },
    { id: 'memory', label: 'Hafıza', icon: Database, description: 'Konuşma geçmişi ve vektör arama' },
    { id: 'system', label: 'Sistem', icon: Shield, description: 'Başlangıç, tepsi, güncellemeler' },
    { id: 'ui', label: 'Arayüz', icon: Moon, description: 'Tema, dil, animasyonlar' },
    { id: 'advanced', label: 'Gelişmiş', icon: Wrench, description: 'Log, timeout, performans' },
  ];

  // Load settings on mount
  useEffect(() => {
    loadSettings();
  }, []);

  const loadSettings = async () => {
    try {
      const savedSettings = await invoke<Partial<SettingsState>>('get_settings');
      setSettings(prev => ({ ...prev, ...savedSettings }));
    } catch (err) {
      console.error('Failed to load settings:', err);
    }
  };

  const saveSettings = async () => {
    setSaving(true);
    setSaved(false);
    try {
      await invoke('save_settings', { settings });
      setSaved(true);
      setTimeout(() => setSaved(false), 3000);
    } catch (err) {
      console.error('Failed to save settings:', err);
      setTestResult({ success: false, message: 'Kaydetme başarısız: ' + (err as Error).message });
    } finally {
      setSaving(false);
    }
  };

  const handleChange = (key: keyof SettingsState, value: any) => {
    setSettings(prev => ({ ...prev, [key]: value }));
  };

  const testConnection = async (type: string) => {
    setTesting(type);
    setTestResult(null);
    try {
      let result;
      switch (type) {
        case 'llm':
          result = await invoke('test_llm_connection', { settings: { provider: settings.llmProvider, baseUrl: settings.llmBaseUrl, apiKey: settings.llmApiKey, model: settings.llmModel } });
          break;
        case 'stt':
          result = await invoke('test_stt_connection', { provider: settings.sttProvider, model: settings.sttModel });
          break;
        case 'tts':
          result = await invoke('test_tts_connection', { provider: settings.ttsProvider, voice: settings.ttsVoice });
          break;
        case 'memory':
          result = await invoke('test_memory_connection');
          break;
      }
      setTestResult({ success: true, message: typeof result === 'string' ? result : 'Bağlantı başarılı!' });
    } catch (err) {
      setTestResult({ success: false, message: 'Bağlantı hatası: ' + (err as Error).message });
    } finally {
      setTesting(null);
    }
  };

  const loadModels = async () => {
    setLoadingModels(true);
    try {
      const models = await invoke<string[]>('list_llm_models', { provider: settings.llmProvider, baseUrl: settings.llmBaseUrl, apiKey: settings.llmApiKey });
      setAvailableModels(models);
    } catch (err) {
      console.error('Failed to load models:', err);
      setTestResult({ success: false, message: 'Modeller yüklenemedi: ' + (err as Error).message });
    } finally {
      setLoadingModels(false);
    }
  };

  const exportSettings = async () => {
    try {
      const data = await invoke<string>('export_settings');
      const blob = new Blob([data], { type: 'application/json' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = `neyesem-jarvis-settings-${new Date().toISOString().split('T')[0]}.json`;
      a.click();
      URL.revokeObjectURL(url);
    } catch (err) {
      console.error('Export failed:', err);
    }
  };

  const importSettings = async (file: File) => {
    const text = await file.text();
    try {
      await invoke('import_settings', { data: text });
      loadSettings();
      setTestResult({ success: true, message: 'Ayarlar içe aktarıldı!' });
    } catch (err) {
      setTestResult({ success: false, message: 'İçe aktarma başarısız: ' + (err as Error).message });
    }
  };

  return (
    <div className="h-full max-w-4xl mx-auto">
      {/* Header */}
      <motion.div
        className="flex items-center justify-between mb-8"
        initial={{ opacity: 0, y: -20 }}
        animate={{ opacity: 1, y: 0 }}
      >
        <div>
          <h1 className="text-2xl font-bold text-gradient">Ayarlar</h1>
          <p className="text-gray-500 mt-1">NeYesem Jarvis yapılandırması</p>
        </div>
        <div className="flex items-center gap-3">
          <button onClick={exportSettings} className="btn-ghost" whileTap={{ scale: 0.95 }}>
            <Download className="w-4 h-4 mr-2" /> Dışa Aktar
          </button>
          <input
            type="file"
            accept=".json"
            onChange={e => e.target.files?.[0] && importSettings(e.target.files[0])}
            className="hidden"
            id="import-file"
          />
          <label htmlFor="import-file" className="btn-ghost cursor-pointer" whileTap={{ scale: 0.95 }}>
            <Upload className="w-4 h-4 mr-2" /> İçe Aktar
          </label>
          <button
            onClick={saveSettings}
            disabled={saving}
            className="btn-primary"
            whileTap={{ scale: 0.95 }}
          >
            <Save className="w-4 h-4 mr-2" />
            {saving ? 'Kaydediliyor...' : 'Kaydet'}
          </button>
        </div>
      </motion.div>

      {/* Save confirmation */}
      {saved && (
        <motion.div
          className="fixed top-6 right-6 z-50 bg-green-500/20 border border-green-500/30 text-green-400 px-4 py-3 rounded-xl flex items-center gap-2 shadow-2xl"
          initial={{ opacity: 0, x: 100 }}
          animate={{ opacity: 1, x: 0 }}
          exit={{ opacity: 0, x: 100 }}
          transition={{ type: 'spring', stiffness: 300, damping: 30 }}
        >
          <Check className="w-5 h-5" />
          <span>Ayarlar kaydedildi</span>
        </motion.div>
      )}

      {/* Test result toast */}
      {testResult && (
        <motion.div
          className={`fixed top-6 right-6 z-50 px-4 py-3 rounded-xl flex items-center gap-2 shadow-2xl ${
            testResult.success
              ? 'bg-green-500/20 border border-green-500/30 text-green-400'
              : 'bg-red-500/20 border border-red-500/30 text-red-400'
          }`}
          initial={{ opacity: 0, x: 100 }}
          animate={{ opacity: 1, x: 0 }}
          exit={{ opacity: 0, x: 100 }}
        >
          {testResult.success ? <Check className="w-5 h-5" /> : <AlertCircle className="w-5 h-5" />}
          <span>{testResult.message}</span>
        </motion.div>
      )}

      <div className="grid gap-6 lg:grid-cols-[260px_1fr]">
        {/* Sidebar Navigation */}
        <motion.aside
          className="glass-strong rounded-2xl p-4 h-fit sticky top-24"
          initial={{ opacity: 0, x: -30 }}
          animate={{ opacity: 1, x: 0 }}
        >
          <nav className="space-y-1" role="navigation" aria-label="Ayarlar bölümleri">
            {sections.map((section, index) => (
              <button
                key={section.id}
                onClick={() => setActiveSection(section.id)}
                className={`w-full flex items-center gap-3 px-3 py-3 rounded-xl text-left transition-all duration-200 ${
                  activeSection === section.id
                    ? 'bg-primary-500/20 text-primary-400 border border-primary-500/30'
                    : 'text-gray-500 hover:text-white hover:bg-white/5 dark:hover:bg-gray-800/50'
                }`}
                style={{ animationDelay: `${index * 0.03}s` }}
              >
                <div className={`w-10 h-10 rounded-lg flex items-center justify-center flex-shrink-0 ${
                  activeSection === section.id
                    ? 'bg-primary-500 text-white'
                    : 'bg-white/5 dark:bg-gray-800/50 text-gray-400'
                }`}>
                  <section.icon className="w-5 h-5" />
                </div>
                <div className="flex-1 min-w-0">
                  <p className="font-medium text-sm truncate">{section.label}</p>
                  <p className="text-xs text-gray-500 truncate">{section.description}</p>
                </div>
              </button>
            ))}
          </nav>
        </motion.aside>

        {/* Content */}
        <motion.div
          className="glass-strong rounded-2xl p-6 md:p-8 overflow-y-auto max-h-[calc(100vh-200px)]"
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
        >
          {activeSection === 'voice' && <VoiceSettings settings={settings} onChange={handleChange} onTest={testConnection} testing={testing} />}
          {activeSection === 'llm' && <LLMSettings settings={settings} onChange={handleChange} onTest={testConnection} onLoadModels={loadModels} loadingModels={loadingModels} availableModels={availableModels} showApiKey={showApiKey} setShowApiKey={setShowApiKey} />}
          {activeSection === 'memory' && <MemorySettings settings={settings} onChange={handleChange} onTest={testConnection} testing={testing} />}
          {activeSection === 'system' && <SystemSettings settings={settings} onChange={handleChange} />}
          {activeSection === 'ui' && <UISettings settings={settings} onChange={handleChange} />}
          {activeSection === 'advanced' && <AdvancedSettings settings={settings} onChange={handleChange} />}
        </motion.div>
      </div>
    </div>
  );
}

// ===== Section Components =====

function VoiceSettings({ settings, onChange, onTest, testing }: { settings: SettingsState; onChange: (k: keyof SettingsState, v: any) => void; onTest: (t: string) => void; testing: string | null }) {
  return (
    <SettingsSection title="Ses Ayarları" description="Wake word, speech-to-text ve text-to-speech yapılandırması">
      {/* Voice Enabled */}
      <SettingGroup title="Sesli Kontrol">
        <ToggleSetting
          label="Sesli Kontrolü Etkinleştir"
          description="Wake word dinleme ve sesli komutları aç/kapat"
          value={settings.voiceEnabled}
          onChange={v => onChange('voiceEnabled', v)}
        />
      </SettingGroup>

      {/* Wake Word */}
      <SettingGroup title="Wake Word">
        <TextSetting
          label="Wake Word"
          description="Jarvis'i uyandırmak için kullanılacak kelime"
          value={settings.wakeWord}
          onChange={v => onChange('wakeWord', v)}
          placeholder="Hey Jarvis"
        />
        <SliderSetting
          label="Hassasiyet"
          description="Wake word algılama eşiği (daha yüksek = daha hassas)"
          value={settings.wakeWordSensitivity}
          onChange={v => onChange('wakeWordSensitivity', v)}
          min={0.1}
          max={1}
          step={0.05}
          unit=""
        />
      </SettingGroup>

      {/* STT */}
      <SettingGroup title="Speech-to-Text (Konuşma Tanıma)">
        <SelectSetting
          label="Sağlayıcı"
          value={settings.sttProvider}
          onChange={v => onChange('sttProvider', v as any)}
          options={providers.stt.map(p => ({ value: p.id, label: p.name, description: p.description }))}
        />
        <TextSetting
          label="Model"
          description="Whisper model boyutu (tiny, base, small, medium, large)"
          value={settings.sttModel}
          onChange={v => onChange('sttModel', v)}
          placeholder="base"
        />
        <SelectSetting
          label="Dil"
          value={settings.sttLanguage}
          onChange={v => onChange('sttLanguage', v)}
          options={[
            { value: 'tr', label: 'Türkçe' },
            { value: 'en', label: 'İngilizce' },
            { value: 'auto', label: 'Otomatik Algıla' },
            { value: 'de', label: 'Almanca' },
            { value: 'fr', label: 'Fransızca' },
            { value: 'es', label: 'İspanyolca' },
          ]}
        />
        <ActionButton
          label="STT Test Et"
          description="Mikrofon izinlerini kontrol et ve test et"
          icon={Mic}
          onClick={() => onTest('stt')}
          loading={testing === 'stt'}
        />
      </SettingGroup>

      {/* TTS */}
      <SettingGroup title="Text-to-Speech (Sesli Yanıt)">
        <SelectSetting
          label="Sağlayıcı"
          value={settings.ttsProvider}
          onChange={v => onChange('ttsProvider', v as any)}
          options={providers.tts.map(p => ({ value: p.id, label: p.name, description: p.description }))}
        />
        <TextSetting
          label="Ses"
          description="Piper/Coqui ses modeli adı"
          value={settings.ttsVoice}
          onChange={v => onChange('ttsVoice', v)}
          placeholder="tr_TR-murat-medium"
        />
        <SliderSetting
          label="Hız"
          description="Konuşma hızı (0.5 - 2.0)"
          value={settings.ttsSpeed}
          onChange={v => onChange('ttsSpeed', v)}
          min={0.5}
          max={2}
          step={0.1}
          unit="x"
        />
        <SliderSetting
          label="Ses Seviyesi"
          description="Çıkış ses seviyesi (0 - 1)"
          value={settings.ttsVolume}
          onChange={v => onChange('ttsVolume', v)}
          min={0}
          max={1}
          step={0.1}
          unit=""
        />
        <ActionButton
          label="TTS Test Et"
          description="Seçili ses için test konuşması çal"
          icon={Volume2}
          onClick={() => onTest('tts')}
          loading={testing === 'tts'}
        />
      </SettingGroup>
    </SettingsSection>
  );
}

function LLMSettings({ settings, onChange, onTest, onLoadModels, loadingModels, availableModels, showApiKey, setShowApiKey }: {
  settings: SettingsState;
  onChange: (k: keyof SettingsState, v: any) => void;
  onTest: (t: string) => void;
  onLoadModels: () => void;
  loadingModels: boolean;
  availableModels: string[];
  showApiKey: boolean;
  setShowApiKey: (v: boolean) => void;
}) {
  return (
    <SettingsSection title="AI Model Ayarları" description="LLM sağlayıcı, model ve parametre yapılandırması">
      {/* Provider */}
      <SettingGroup title="Sağlayıcı">
        <SelectSetting
          label="LLM Sağlayıcı"
          value={settings.llmProvider}
          onChange={v => { onChange('llmProvider', v as any); onLoadModels(); }}
          options={providers.llm.map(p => ({ value: p.id, label: p.name, description: p.description }))}
        />
      </SettingGroup>

      {/* Connection */}
      <SettingGroup title="Bağlantı">
        <TextSetting
          label="Base URL"
          description="API endpoint adresi (LM Studio/Ollama için local URL)"
          value={settings.llmBaseUrl}
          onChange={v => onChange('llmBaseUrl', v)}
          placeholder="http://localhost:1234/v1"
        />
        <div className="relative">
          <TextSetting
            label="API Key"
            description={settings.llmProvider === 'lm_studio' || settings.llmProvider === 'ollama' ? 'Yerel sağlayıcılar için gerekli değil' : 'API anahtarınız (gizli tutulur)'}
            value={settings.llmApiKey}
            onChange={v => onChange('llmApiKey', v)}
            placeholder="sk-... veya boş bırakın"
            type={showApiKey ? 'text' : 'password'}
          />
          <button
            onClick={() => setShowApiKey(!showApiKey)}
            className="absolute right-12 top-[38px] p-1 text-gray-500 hover:text-white"
            aria-label={showApiKey ? 'Gizle' : 'Göster'}
          >
            {showApiKey ? <EyeOff className="w-5 h-5" /> : <Eye className="w-5 h-5" />}
          </button>
        </div>
      </SettingGroup>

      {/* Model */}
      <SettingGroup title="Model Seçimi">
        <div className="flex items-center gap-3">
          <select
            value={settings.llmModel}
            onChange={e => onChange('llmModel', e.target.value)}
            className="input flex-1"
          >
            <option value="auto">Otomatik (İlk kullanılabilir)</option>
            {availableModels.map(m => <option key={m} value={m}>{m}</option>)}
          </select>
          <button
            onClick={onLoadModels}
            disabled={loadingModels}
            className="btn-secondary whitespace-nowrap"
            whileTap={{ scale: 0.95 }}
          >
            {loadingModels ? <RefreshCw className="w-4 h-4 animate-spin" /> : <RefreshCw className="w-4 h-4" />}
          </button>
        </div>
        {loadingModels && <p className="text-xs text-gray-500 mt-1">Modeller yükleniyor...</p>}
        {availableModels.length > 0 && (
          <p className="text-xs text-gray-500 mt-1">{availableModels.length} model bulundu</p>
        )}
      </SettingGroup>

      {/* Parameters */}
      <SettingGroup title="Model Parametreleri">
        <SliderSetting
          label="Sıcaklık (Temperature)"
          description="Yaratıcılık seviyesi (0.0 - 2.0)"
          value={settings.llmTemperature}
          onChange={v => onChange('llmTemperature', v)}
          min={0}
          max={2}
          step={0.1}
          unit=""
        />
        <NumberSetting
          label="Maksimum Token"
          description="Yanıt için maksimum token sayısı"
          value={settings.llmMaxTokens}
          onChange={v => onChange('llmMaxTokens', v)}
          min={100}
          max={32768}
          step={100}
        />
        <NumberSetting
          label="Timeout (ms)"
          description="İsteğe verilecek maksimum süre"
          value={settings.llmTimeout}
          onChange={v => onChange('llmTimeout', v)}
          min={5000}
          max={300000}
          step={5000}
        />
      </SettingGroup>

      {/* Test */}
      <SettingGroup title="Bağlantı Testi">
        <ActionButton
          label="LLM Bağlantısını Test Et"
          description="Seçili sağlayıcı ve model ile test isteği gönder"
          icon={Brain}
          onClick={() => onTest('llm')}
          loading={testing === 'llm'}
        />
      </SettingGroup>
    </SettingsSection>
  );
}

function MemorySettings({ settings, onChange, onTest, testing }: { settings: SettingsState; onChange: (k: keyof SettingsState, v: any) => void; onTest: (t: string) => void; testing: string | null }) {
  return (
    <SettingsSection title="Hafıza Ayarları" description="Konuşma geçmişi, vektör veritabanı ve bilgi tabanı">
      <SettingGroup title="Genel">
        <ToggleSetting
          label="Hafıza Etkin"
          description="Konuşma geçmişini ve bilgi tabanını sakla"
          value={settings.memoryEnabled}
          onChange={v => onChange('memoryEnabled', v)}
        />
        <ToggleSetting
          label="Otomatik Kaydet"
          description="Her konuşmayı otomatik veritabanına kaydet"
          value={settings.memoryAutoSave}
          onChange={v => onChange('memoryAutoSave', v)}
        />
      </SettingGroup>

      <SettingGroup title="Depolama">
        <NumberSetting
          label="Maksimum Mesaj Sayısı"
          description="Bağlam penceresinde tutulacak maksimum mesaj"
          value={settings.memoryMaxMessages}
          onChange={v => onChange('memoryMaxMessages', v)}
          min={10}
          max={1000}
          step={10}
        />
        <NumberSetting
          label="Saklama Süresi (Gün)"
          description="Eski konuşmaların ne kadar süre saklanacağı"
          value={settings.memoryRetentionDays}
          onChange={v => onChange('memoryRetentionDays', v)}
          min={1}
          max={3650}
          step={1}
        />
      </SettingGroup>

      <SettingGroup title="Embedding">
        <TextSetting
          label="Embedding Modeli"
          description="Vektörleştirme için kullanılan model"
          value={settings.memoryEmbeddingModel}
          onChange={v => onChange('memoryEmbeddingModel', v)}
          placeholder="all-MiniLM-L6-v2"
        />
      </SettingGroup>

      <SettingGroup title="Bakım">
        <ActionButton
          label="Hafıza Bağlantısını Test Et"
          description="Vektör veritabanı bağlantısını kontrol et"
          icon={Database}
          onClick={() => onTest('memory')}
          loading={testing === 'memory'}
        />
        <ActionButton
          label="Hafızayı Temizle"
          description="Tüm konuşma geçmişini ve vektörleri sil (Geri alınamaz!)"
          icon={Trash2}
          onClick={() => { if (confirm('Tüm hafıza silinecek. Emin misiniz?')) invoke('clear_memory'); }}
          variant="danger"
        />
      </SettingGroup>
    </SettingsSection>
  );
}

function SystemSettings({ settings, onChange }: { settings: SettingsState; onChange: (k: keyof SettingsState, v: any) => void }) {
  return (
    <SettingsSection title="Sistem Ayarları" description="Uygulama davranışı ve sistem entegrasyonu">
      <SettingGroup title="Başlangıç ve Pencere">
        <ToggleSetting
          label="Windows ile Başlat"
          description="Bilgisayar açıldığında otomatik başlat"
          value={settings.autoStart}
          onChange={v => { onChange('autoStart', v); invoke('set_autostart', { enabled: v }); }}
        />
        <ToggleSetting
          label="Tepsiye Küçült"
          description="Kapatma butonuna basılda tepsiye küçült"
          value={settings.minimizeToTray}
          onChange={v => onChange('minimizeToTray', v)}
        />
        <ToggleSetting
          label="Kapatırken Tepsiye Gönder"
          description="Uygulama kapatılırken tamamen kapanmaz, tepside kalır"
          value={settings.closeToTray}
          onChange={v => onChange('closeToTray', v)}
        />
      </SettingGroup>

      <SettingGroup title="Güncellemeler ve Telemetri">
        <ToggleSetting
          label="Otomatik Güncelleme Kontrolü"
          description="Başlangıçta ve periyodik olarak güncelleme kontrol et"
          value={settings.checkUpdates}
          onChange={v => onChange('checkUpdates', v)}
        />
        <ToggleSetting
          label="Anonim Kullanım İstatistikleri"
          description="Hata raporları ve performans verileri gönder (Kişisel veri toplanmaz)"
          value={settings.telemetryEnabled}
          onChange={v => onChange('telemetryEnabled', v)}
        />
      </SettingGroup>

      <SettingGroup title="Sistem Entegrasyonu">
        <ActionButton
          label="Sistem Tray İkonunu Test Et"
          description="Tepsideki ikon ve menüyü test et"
          icon=Shield
          onClick={() => invoke('test_system_tray')}
        />
        <ActionButton
          label="Genel Kısayolları Kaydet"
          description="⌘K ve Ctrl+Space kısayollarını sistem düzeyinde kaydet"
          icon=Key
          onClick={() => invoke('register_global_shortcuts')}
        />
      </SettingGroup>
    </SettingsSection>
  );
}

function UISettings({ settings, onChange }: { settings: SettingsState; onChange: (k: keyof SettingsState, v: any) => void }) {
  return (
    <SettingsSection title="Arayüz Ayarları" description="Tema, dil ve görsel tercihler">
      <SettingGroup title="Görünüm">
        <SelectSetting
          label="Tema"
          value={settings.theme}
          onChange={v => { onChange('theme', v as any); invoke('set_theme', { theme: v }); }}
          options={[
            { value: 'light', label: 'Aydınlık', description: 'Açık tema' },
            { value: 'dark', label: 'Karanlık', description: 'Koyu tema' },
            { value: 'system', label: 'Sistem', description: 'İşletim sistemi teması' },
          ]}
        />
        <ToggleSetting
          label="Animasyonlar"
          description="Geçiş animasyonları ve mikro etkileşimler"
          value={settings.animationsEnabled}
          onChange={v => onChange('animationsEnabled', v)}
        />
        <ToggleSetting
          label="Kompakt Mod"
          description="Daha az boşluk, daha fazla bilgi"
          value={settings.compactMode}
          onChange={v => onChange('compactMode', v)}
        />
      </SettingGroup>

      <SettingGroup title="Yerelleştirme">
        <SelectSetting
          label="Dil"
          value={settings.language}
          onChange={v => onChange('language', v)}
          options={[
            { value: 'tr', label: 'Türkçe' },
            { value: 'en', label: 'English' },
            { value: 'de', label: 'Deutsch' },
            { value: 'fr', label: 'Français' },
            { value: 'es', label: 'Español' },
          ]}
        />
      </SettingGroup>
    </SettingsSection>
  );
}

function AdvancedSettings({ settings, onChange }: { settings: SettingsState; onChange: (k: keyof SettingsState, v: any) => void }) {
  return (
    <SettingsSection title="Gelişmiş Ayarlar" description="Performans, loglama ve geliştirici seçenekleri">
      <SettingGroup title="Performans">
        <NumberSetting
          label="Maksimum Eşzamanlı İşlem"
          description="Aynı anda çalışabilecek maksimum sistem işlemi"
          value={settings.maxConcurrentOperations}
          onChange={v => onChange('maxConcurrentOperations', v)}
          min={1}
          max={10}
          step={1}
        />
        <NumberSetting
          label="İstek Timeout (ms)"
          description="Sistem komutları için varsayılan zaman aşımı"
          value={settings.requestTimeout}
          onChange={v => onChange('requestTimeout', v)}
          min={5000}
          max={120000}
          step={5000}
        />
      </SettingGroup>

      <SettingGroup title="Loglama">
        <SelectSetting
          label="Log Seviyesi"
          value={settings.logLevel}
          onChange={v => onChange('logLevel', v as any)}
          options={[
            { value: 'debug', label: 'Debug', description: 'Tüm detaylar' },
            { value: 'info', label: 'Info', description: 'Genel bilgi' },
            { value: 'warn', label: 'Warn', description: 'Uyarılar' },
            { value: 'error', label: 'Error', description: 'Sadece hatalar' },
          ]}
        />
        <NumberSetting
          label="Denetim Logu Saklama (Gün)"
          description="İşlem geçmişi ne kadar süre saklanacak"
          value={settings.auditLogRetentionDays}
          onChange={v => onChange('auditLogRetentionDays', v)}
          min={1}
          max={365}
          step={1}
        />
      </SettingGroup>

      <SettingGroup title="Geliştirici">
        <ActionButton
          label="Geliştirici Araçlarını Aç"
          description="WebView geliştirici konsolunu aç"
          icon={Wrench}
          onClick={() => invoke('open_devtools')}
        />
        <ActionButton
          label="Uygulamayı Yeniden Başlat"
          description="Tauri uygulamasını tamamen yeniden başlat"
          icon={RefreshCw}
          onClick={() => invoke('restart_app')}
        />
      </SettingGroup>
    </SettingsSection>
  );
}

// ===== Reusable Setting Components =====

function SettingsSection({ title, description, children }: { title: string; description: string; children: React.ReactNode }) {
  return (
    <div className="space-y-6">
      <div>
        <h2 className="text-xl font-semibold">{title}</h2>
        <p className="text-gray-500 mt-1">{description}</p>
      </div>
      {children}
    </div>
  );
}

function SettingGroup({ title, children }: { title: string; children: React.ReactNode }) {
  return (
    <motion.div
      className="card p-6 space-y-4"
      initial={{ opacity: 0, y: 10 }}
      animate={{ opacity: 1, y: 0 }}
    >
      <h3 className="font-medium text-gray-400 text-sm uppercase tracking-wider mb-4">{title}</h3>
      {children}
    </motion.div>
  );
}

function ToggleSetting({ label, description, value, onChange }: { label: string; description: string; value: boolean; onChange: (v: boolean) => void }) {
  return (
    <label className="flex items-center justify-between cursor-pointer">
      <div>
        <p className="font-medium">{label}</p>
        <p className="text-sm text-gray-500">{description}</p>
      </div>
      <button
        onClick={() => onChange(!value)}
        className={`relative w-12 h-7 rounded-full transition-colors ${
          value ? 'bg-primary-500' : 'bg-gray-700'
        }`}
        role="switch"
        aria-checked={value}
        aria-label={label}
      >
        <span
          className={`absolute top-0.5 left-0.5 w-6 h-6 rounded-full bg-white transition-transform ${
            value ? 'translate-x-5' : 'translate-x-0'
          }`}
        />
      </button>
    </label>
  );
}

function TextSetting({ label, description, value, onChange, placeholder, type = 'text' }: {
  label: string;
  description: string;
  value: string;
  onChange: (v: string) => void;
  placeholder?: string;
  type?: string;
}) {
  return (
    <div>
      <label className="block text-sm font-medium mb-1">{label}</label>
      <input
        type={type}
        value={value}
        onChange={e => onChange(e.target.value)}
        placeholder={placeholder}
        className="input"
      />
      <p className="text-xs text-gray-500 mt-1">{description}</p>
    </div>
  );
}

function NumberSetting({ label, description, value, onChange, min, max, step }: {
  label: string;
  description: string;
  value: number;
  onChange: (v: number) => void;
  min: number;
  max: number;
  step: number;
}) {
  return (
    <div>
      <label className="block text-sm font-medium mb-1">{label}</label>
      <div className="flex items-center gap-3">
        <input
          type="number"
          min={min}
          max={max}
          step={step}
          value={value}
          onChange={e => onChange(parseInt(e.target.value) || min)}
          className="input w-32"
        />
        <input
          type="range"
          min={min}
          max={max}
          step={step}
          value={value}
          onChange={e => onChange(parseInt(e.target.value))}
          className="flex-1 accent-primary-500"
        />
      </div>
      <p className="text-xs text-gray-500 mt-1">{description}</p>
    </div>
  );
}

function SliderSetting({ label, description, value, onChange, min, max, step, unit }: {
  label: string;
  description: string;
  value: number;
  onChange: (v: number) => void;
  min: number;
  max: number;
  step: number;
  unit: string;
}) {
  return (
    <div>
      <div className="flex items-center justify-between mb-1">
        <label className="text-sm font-medium">{label}</label>
        <span className="font-mono text-primary-500">{value}{unit}</span>
      </div>
      <input
        type="range"
        min={min}
        max={max}
        step={step}
        value={value}
        onChange={e => onChange(parseFloat(e.target.value))}
        className="w-full accent-primary-500"
      />
      <p className="text-xs text-gray-500 mt-1">{description}</p>
    </div>
  );
}

interface SelectOption { value: string; label: string; description?: string; }

function SelectSetting({ label, value, onChange, options }: { label: string; value: string; onChange: (v: string) => void; options: SelectOption[] }) {
  return (
    <div>
      <label className="block text-sm font-medium mb-1">{label}</label>
      <select value={value} onChange={e => onChange(e.target.value)} className="input">
        {options.map(opt => (
          <option key={opt.value} value={opt.value}>{opt.label}</option>
        ))}
      </select>
    </div>
  );
}

function ActionButton({ label, description, icon: Icon, onClick, loading, variant = 'secondary' }: {
  label: string;
  description: string;
  icon: React.ComponentType<{ className?: string }>;
  onClick: () => void;
  loading?: boolean;
  variant?: 'primary' | 'secondary' | 'danger';
}) {
  const baseClass = variant === 'danger' ? 'btn-danger' : variant === 'primary' ? 'btn-primary' : 'btn-secondary';
  return (
    <button
      onClick={onClick}
      disabled={loading}
      className={`${baseClass} w-full justify-start gap-3`}
      whileTap={{ scale: 0.98 }}
    >
      <div className="w-10 h-10 rounded-lg bg-white/5 flex items-center justify-center">
        <Icon className="w-5 h-5" />
      </div>
      <div className="flex-1 text-left">
        <p className="font-medium">{label}</p>
        <p className="text-sm text-gray-500">{description}</p>
      </div>
      {loading && <RefreshCw className="w-5 h-5 animate-spin" />}
    </button>
  );
}

// Import missing icons
import { RefreshCw, Eye, EyeOff, Shield, Key } from 'lucide-react';