import React, { useEffect, useRef, useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import {
  Search, X, Zap, Terminal, Mic, Settings, FolderOpen, Globe,
  Code, Database, Shield, Wrench, Key, Moon, Sun, Copy, AlertCircle,
  MessageSquare, Cpu, Puzzle, Brain, Volume2
} from 'lucide-react';
import { useJarvis } from '../lib/hooks/useJarvis';
import { invoke } from '@tauri-apps/api/core';

interface Command {
  id: string;
  label: string;
  description: string;
  icon: React.ComponentType<{ className?: string }>;
  category: string;
  shortcut?: string;
  action: () => void;
  keywords: string[];
}

export function CommandPalette() {
  const { commandPaletteOpen, closeCommandPalette, currentView, setCurrentView, voiceEnabled, toggleVoice } = useJarvis();
  const [query, setQuery] = useState('');
  const [selectedIndex, setSelectedIndex] = useState(0);
  const inputRef = useRef<HTMLInputElement>(null);
  const [commands] = useState<Command[]>(buildCommands(setCurrentView, currentView, voiceEnabled, toggleVoice, closeCommandPalette));
  const filteredCommands = commands
    .filter(cmd => cmd.label.toLowerCase().includes(query.toLowerCase()) ||
                   cmd.description.toLowerCase().includes(query.toLowerCase()) ||
                   cmd.keywords.some(k => k.toLowerCase().includes(query.toLowerCase())))
    .slice(0, 8);

  // Focus input on open
  useEffect(() => {
    if (commandPaletteOpen) {
      setTimeout(() => inputRef.current?.focus(), 50);
      setQuery('');
      setSelectedIndex(0);
    }
  }, [commandPaletteOpen]);

  // Handle keyboard navigation
  useEffect(() => {
    if (!commandPaletteOpen) return;

    const handleKeyDown = (e: KeyboardEvent) => {
      switch (e.key) {
        case 'ArrowDown':
          e.preventDefault();
          setSelectedIndex(prev => Math.min(prev + 1, filteredCommands.length - 1));
          break;
        case 'ArrowUp':
          e.preventDefault();
          setSelectedIndex(prev => Math.max(prev - 1, 0));
          break;
        case 'Enter':
          e.preventDefault();
          if (filteredCommands[selectedIndex]) {
            filteredCommands[selectedIndex].action();
            closeCommandPalette();
          }
          break;
        case 'Escape':
          closeCommandPalette();
          break;
      }
    };

    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [commandPaletteOpen, filteredCommands, selectedIndex, closeCommandPalette]);

  // Close on outside click
  useEffect(() => {
    if (!commandPaletteOpen) return;
    const handleClickOutside = (e: MouseEvent) => {
      if (!(e.target as HTMLElement).closest('.command-palette')) {
        closeCommandPalette();
      }
    };
    setTimeout(() => document.addEventListener('mousedown', handleClickOutside), 0);
    return () => document.removeEventListener('mousedown', handleClickOutside);
  }, [commandPaletteOpen, closeCommandPalette]);

  return (
    <AnimatePresence>
      {commandPaletteOpen && (
        <motion.div
          className="fixed inset-0 z-50 flex items-start justify-center pt-20"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          exit={{ opacity: 0 }}
          onClick={closeCommandPalette}
        >
          {/* Backdrop */}
          <motion.div
            className="absolute inset-0 bg-black/50 backdrop-blur-sm"
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
          />

          {/* Palette */}
          <motion.div
            className="command-palette w-full max-w-2xl mx-4"
            initial={{ opacity: 0, scale: 0.95, y: -20 }}
            animate={{ opacity: 1, scale: 1, y: 0 }}
            exit={{ opacity: 0, scale: 0.95, y: -20 }}
            transition={{ type: 'spring', stiffness: 300, damping: 30 }}
            onClick={e => e.stopPropagation()}
          >
            {/* Input */}
            <div className="relative p-4 border-b border-white/10 dark:border-gray-800/50">
              <div className="relative">
                <Search className="absolute left-4 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-500" />
                <input
                  ref={inputRef}
                  type="text"
                  value={query}
                  onChange={e => { setQuery(e.target.value); setSelectedIndex(0); }}
                  placeholder="Komut ara veya yaz... (⌘K)"
                  className="w-full pl-12 pr-12 py-3 bg-white/5 dark:bg-gray-900/50 border border-white/10 dark:border-gray-800 rounded-xl text-white placeholder-gray-500 focus:outline-none focus:border-primary-500 focus:ring-2 focus:ring-primary-500/20 transition-all"
                  autoComplete="off"
                  spellCheck={false}
                />
                <kbd className="absolute right-4 top-1/2 -translate-y-1/2 px-2 py-1 bg-gray-800/50 dark:bg-gray-700/50 rounded text-xs text-gray-400 font-mono">
                  ⎋
                </kbd>
              </div>
            </div>

            {/* Results */}
            <AnimatePresence mode="popLayout">
              {filteredCommands.length > 0 ? (
                <motion.div
                  key="results"
                  initial={{ opacity: 0 }}
                  animate={{ opacity: 1 }}
                  exit={{ opacity: 0 }}
                  className="max-h-96 overflow-y-auto"
                >
                  <div className="p-2 space-y-1">
                    {filteredCommands.map((cmd, index) => (
                      <motion.button
                        key={cmd.id}
                        onClick={() => { cmd.action(); closeCommandPalette(); }}
                        className={`w-full flex items-center gap-3 px-3 py-3 rounded-xl transition-all duration-150 ${
                          index === selectedIndex
                            ? 'bg-primary-500/20 text-white border border-primary-500/30'
                            : 'text-gray-300 dark:text-gray-400 hover:bg-white/5 dark:hover:bg-gray-800/50'
                        }`}
                        whileHover={{ x: 4 }}
                        whileTap={{ scale: 0.98 }}
                        initial={{ opacity: 0, x: -20 }}
                        animate={{ opacity: 1, x: 0 }}
                        transition={{ delay: index * 0.03 }}
                      >
                        <div className={`w-10 h-10 rounded-lg flex items-center justify-center flex-shrink-0 ${
                          index === selectedIndex
                            ? 'bg-primary-500 text-white'
                            : 'bg-white/5 dark:bg-gray-800/50 text-gray-400'
                        }`}>
                          <cmd.icon className="w-5 h-5" />
                        </div>
                        <div className="flex-1 text-left min-w-0">
                          <p className="font-medium text-sm truncate">{cmd.label}</p>
                          <p className="text-xs text-gray-500 dark:text-gray-400 truncate">{cmd.description}</p>
                        </div>
                        {cmd.shortcut && (
                          <kbd className="px-2 py-1 bg-white/5 dark:bg-gray-800/50 rounded text-xs text-gray-500 font-mono">
                            {cmd.shortcut}
                          </kbd>
                        )}
                        <span className="px-2 py-0.5 text-xs text-gray-500 dark:text-gray-400 uppercase tracking-wider font-mono">
                          {cmd.category}
                        </span>
                      </motion.button>
                    ))}
                  </div>
                </motion.div>
              ) : (
                <motion.div
                  key="empty"
                  className="p-8 text-center"
                  initial={{ opacity: 0 }}
                  animate={{ opacity: 1 }}
                >
                  <AlertCircle className="w-12 h-12 mx-auto text-gray-500 mb-3" />
                  <p className="text-gray-500">"{query}" için komut bulunamadı</p>
                  <p className="text-xs text-gray-400 mt-1">Farklı anahtar kelimeler deneyin</p>
                </motion.div>
              )}
            </AnimatePresence>

            {/* Footer hints */}
            <div className="px-4 py-3 border-t border-white/10 dark:border-gray-800/50">
              <div className="flex items-center justify-between text-xs text-gray-500">
                <span>↑↓ Seç · ⏎ Çalıştır · ⎋ Kapat</span>
                <span className="flex items-center gap-2">
                  <kbd className="px-1.5 py-0.5 bg-white/5 dark:bg-gray-800/50 rounded">⌘K</kbd>
                  <span className="text-gray-400">Aç/Kapat</span>
                </span>
              </div>
            </div>
          </motion.div>
        </motion.div>
      )}
    </AnimatePresence>
  );
}

function buildCommands(
  setCurrentView: (view: string) => void,
  currentView: string,
  voiceEnabled: boolean,
  toggleVoice: () => void,
  closeCommandPalette: () => void
): Command[] {
  return [
    // Navigation
    {
      id: 'nav-chat',
      label: 'Sohbet',
      description: 'Jarvis ile sohbet et',
      icon: MessageSquare,
      category: 'Navigasyon',
      shortcut: '⌘1',
      action: () => setCurrentView('chat'),
      keywords: ['chat', 'sohbet', 'mesaj', 'konuş'],
    },
    {
      id: 'nav-system',
      label: 'Sistem Kontrolü',
      description: 'Donanım, GPU, ağ ve sistem ayarları',
      icon: Cpu,
      category: 'Navigasyon',
      shortcut: '⌘2',
      action: () => setCurrentView('system'),
      keywords: ['sistem', 'system', 'donanım', 'hardware', 'gpu', 'cpu'],
    },
    {
      id: 'nav-plugins',
      label: 'Eklentiler',
      description: 'Eklenti yönetimi ve marketplace',
      icon: Puzzle,
      category: 'Navigasyon',
      shortcut: '⌘3',
      action: () => setCurrentView('plugins'),
      keywords: ['eklenti', 'plugin', 'eğitimi', 'marketplace'],
    },
    {
      id: 'nav-audit',
      label: 'Denetim Kayıtları',
      description: 'İşlem geçmişi ve güvenlik denetimi',
      icon: Shield,
      category: 'Navigasyon',
      shortcut: '⌘4',
      action: () => setCurrentView('audit'),
      keywords: ['denetim', 'audit', 'log', 'kayıt', 'geçmiş'],
    },
    {
      id: 'nav-settings',
      label: 'Ayarlar',
      description: 'Uygulama yapılandırması',
      icon: Settings,
      category: 'Navigasyon',
      shortcut: '⌘,',
      action: () => setCurrentView('settings'),
      keywords: ['ayar', 'settings', 'config', 'yapılandırma'],
    },

    // Voice
    {
      id: 'voice-toggle',
      label: voiceEnabled ? 'Sesli Kontrolü Kapat' : 'Sesli Kontrolü Aç',
      description: voiceEnabled ? 'Wake word ve STT/TTS devre dışı' : 'Wake word: "Hey Jarvis"',
      icon: voiceEnabled ? Mic : Volume2,
      category: 'Ses',
      shortcut: 'Ctrl+Space',
      action: toggleVoice,
      keywords: ['ses', 'voice', 'konuş', 'speak', 'dinle', 'mikrofon'],
    },

    // Quick actions
    {
      id: 'quick-terminal',
      label: 'Terminal Aç',
      description: 'Sistem terminalini başlat',
      icon: Terminal,
      category: 'Araçlar',
      shortcut: '⌘T',
      action: () => invoke('open_terminal'),
      keywords: ['terminal', 'cmd', 'powershell', 'shell', 'komut satırı'],
    },
    {
      id: 'quick-file-search',
      label: 'Dosya Ara',
      description: 'Sistemde dosya arama',
      icon: FolderOpen,
      category: 'Araçlar',
      shortcut: '⌘P',
      action: () => invoke('search_files', { query: '' }),
      keywords: ['dosya', 'file', 'ara', 'search', 'bul', 'find'],
    },
    {
      id: 'quick-web-search',
      label: 'Web Arama',
      description: 'Tarayıcıda arama yap',
      icon: Globe,
      category: 'Araçlar',
      shortcut: '⌘W',
      action: () => invoke('web_search', { query: '' }),
      keywords: ['web', 'arama', 'search', 'google', 'internet', 'tarayıcı'],
    },
    {
      id: 'quick-code',
      label: 'Kod Çalıştır',
      description: 'Python/Node/JS kod snippet çalıştır',
      icon: Code,
      category: 'Araçlar',
      shortcut: '⌘E',
      action: () => invoke('run_code_snippet', { code: '' }),
      keywords: ['kod', 'code', 'çalıştır', 'run', 'script', 'python', 'node'],
    },

    // System operations
    {
      id: 'sys-update',
      label: 'Windows Güncelleme Kontrol',
      description: 'Kullanılabilir güncellemeleri kontrol et',
      icon: Database,
      category: 'Sistem',
      action: () => invoke('check_windows_updates'),
      keywords: ['güncelle', 'update', 'windows update', 'patch', 'güncelleme'],
    },
    {
      id: 'sys-nvidia',
      label: 'NVIDIA Ayarları',
      description: 'GPU güç modu, fan, overclock ayarları',
      icon: Wrench,
      category: 'Sistem',
      action: () => { setCurrentView('system'); invoke('open_nvidia_panel'); },
      keywords: ['nvidia', 'gpu', 'ekran kartı', 'fan', 'overclock', 'power'],
    },
    {
      id: 'sys-drivers',
      label: 'Sürücü Yönetimi',
      description: 'Eski/sürücüleri tara ve güncelle',
      icon: Key,
      category: 'Sistem',
      action: () => invoke('scan_drivers'),
      keywords: ['sürücü', 'driver', 'güncelle', 'update', 'pnputil'],
    },
    {
      id: 'sys-processes',
      label: 'İşlem Yöneticisi',
      description: 'Çalışan işlemleri görüntüle ve yönet',
      icon: Database,
      category: 'Sistem',
      action: () => invoke('list_processes'),
      keywords: ['işlem', 'process', 'task manager', 'cpu', 'bellek', 'ram'],
    },
    {
      id: 'sys-services',
      label: 'Servis Yönetimi',
      description: 'Windows servislerini başlat/durdur',
      icon: Wrench,
      category: 'Sistem',
      action: () => invoke('list_services'),
      keywords: ['servis', 'service', 'servisler', 'başlat', 'durdur'],
    },
    {
      id: 'sys-network',
      label: 'Ağ Araçları',
      description: 'IP, DNS, firewall, bağlantı testi',
      icon: Globe,
      category: 'Sistem',
      action: () => invoke('network_diagnostics'),
      keywords: ['ağ', 'network', 'ip', 'dns', 'firewall', 'bağlantı', 'internet'],
    },
    {
      id: 'sys-power',
      label: 'Güç Yönetimi',
      description: 'Güç planları, uyku, hibernate, kapanış',
      icon: Zap,
      category: 'Sistem',
      action: () => invoke('list_power_plans'),
      keywords: ['güç', 'power', 'plan', 'uyku', 'sleep', 'hibernate', 'kapat', 'shutdown'],
    },
    {
      id: 'sys-audio',
      label: 'Ses Cihazları',
      description: 'Çıkış/giriş cihazları, seviye, mikrofon',
      icon: Mic,
      category: 'Sistem',
      action: () => invoke('list_audio_devices'),
      keywords: ['ses', 'audio', 'sound', 'hoparlör', 'mikrofon', 'microphone', 'volume'],
    },
    {
      id: 'sys-registry',
      label: 'Kayıt Defteri',
      description: 'Registry oku/yaz/yedekle/geri yükle',
      icon: Key,
      category: 'Sistem',
      action: () => { setCurrentView('system'); },
      keywords: ['registry', 'kayıt defteri', 'regedit', 'anahtar', 'değer'],
    },

    // AI Operations
    {
      id: 'ai-memory',
      label: 'Hafıza Yönetimi',
      description: 'Konuşma geçmişi, vektör arama, bilgi tabanı',
      icon: Database,
      category: 'AI',
      action: () => invoke('search_memory', { query: '' }),
      keywords: ['hafıza', 'memory', 'geçmiş', 'history', 'vector', 'embedding', 'arama'],
    },
    {
      id: 'ai-model-switch',
      label: 'Model Değiştir',
      description: 'LLM sağlayıcı ve model seç',
      icon: Brain,
      category: 'AI',
      action: () => invoke('list_llm_models'),
      keywords: ['model', 'llm', 'sağlayıcı', 'provider', 'ollama', 'lm studio', 'openai'],
    },

    // Utility
    {
      id: 'util-clipboard',
      label: 'Panoya Kopyala',
      description: 'Son cevabı panoya kopyala',
      icon: Copy,
      category: 'Yardımcı',
      shortcut: '⌘Shift+C',
      action: () => invoke('copy_last_response'),
      keywords: ['kopyala', 'copy', 'panoya', 'clipboard', 'son cevap'],
    },
    {
      id: 'util-theme',
      label: 'Tema Değiştir',
      description: 'Karanlık/Aydınlık mod değiştir',
      icon: Moon,
      category: 'Yardımcı',
      action: () => invoke('toggle_theme'),
      keywords: ['tema', 'theme', 'dark', 'light', 'karanlık', 'aydınlık', 'mod'],
    },
    {
      id: 'util-reload',
      label: 'Uygulamayı Yeniden Başlat',
      description: 'Tauri uygulamasını yeniden başlat',
      icon: AlertCircle,
      category: 'Yardımcı',
      action: () => invoke('restart_app'),
      keywords: ['yeniden başlat', 'restart', 'reload', 'reboot', 'baştan'],
    },
  ];
}