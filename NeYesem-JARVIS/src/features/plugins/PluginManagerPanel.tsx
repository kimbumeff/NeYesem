import React, { useEffect, useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import {
  Puzzle, Cube, Plus, Minus, Play, Pause, Settings, Trash2, Eye,
  Download, Upload, RefreshCw, Info, AlertCircle, CheckCircle,
  ExternalLink, Code, FolderOpen, Zap, Shield, Wrench
} from 'lucide-react';
import { invoke } from '@tauri-apps/api/core';

interface Plugin {
  id: string;
  name: string;
  version: string;
  description: string;
  author: string;
  enabled: boolean;
  builtin: boolean;
  category: string;
  permissions: string[];
  commands: PluginCommand[];
  config: Record<string, any>;
  status: 'loaded' | 'unloaded' | 'error' | 'loading';
  error?: string;
}

interface PluginCommand {
  name: string;
  description: string;
  usage: string;
}

interface MarketplacePlugin {
  id: string;
  name: string;
  version: string;
  description: string;
  author: string;
  category: string;
  downloads: number;
  rating: number;
  repository: string;
  icon?: string;
}

const categories = [
  { id: 'all', label: 'Tümü', icon: Cube },
  { id: 'system', label: 'Sistem', icon: Wrench },
  { id: 'ai', label: 'AI/ML', icon: Zap },
  { id: 'utility', label: 'Araçlar', icon: Code },
  { id: 'integration', label: 'Entegrasyon', icon: Shield },
] as const;

const builtinPlugins: Omit<Plugin, 'status' | 'error' | 'config'>[] = [
  {
    id: 'windows-update',
    name: 'Windows Update',
    version: '1.0.0',
    description: 'Windows güncellemelerini kontrol et, indir ve kur',
    author: 'NeYesem Team',
    enabled: true,
    builtin: true,
    category: 'system',
    permissions: ['system:admin', 'windows:update'],
    commands: [
      { name: 'check_updates', description: 'Kullanılabilir güncellemeleri kontrol et', usage: 'check_updates' },
      { name: 'install_updates', description: 'Seçili güncellemeleri kur', usage: 'install_updates [update_ids]' },
      { name: 'update_history', description: 'Kurulum geçmişini göster', usage: 'update_history' },
    ],
  },
  {
    id: 'nvidia-control',
    name: 'NVIDIA Control',
    version: '1.0.0',
    description: 'GPU güç modu, fan hızı, overclock ve sıcaklık limitleri',
    author: 'NeYesem Team',
    enabled: true,
    builtin: true,
    category: 'system',
    permissions: ['hardware:gpu', 'nvidia:control'],
    commands: [
      { name: 'gpu_info', description: 'GPU detaylı bilgiler', usage: 'gpu_info' },
      { name: 'set_power_mode', description: 'Güç modu değiştir', usage: 'set_power_mode <mode>' },
      { name: 'set_fan_curve', description: 'Fan eğrisi ayarla', usage: 'set_fan_curve <points>' },
      { name: 'overclock', description: 'GPU/Memory clock offset', usage: 'overclock <gpu_offset> <mem_offset>' },
    ],
  },
  {
    id: 'file-search',
    name: 'File Search',
    version: '1.0.0',
    description: 'Hızlı dosya arama ve indeksleme (Everything/locate tabanlı)',
    author: 'NeYesem Team',
    enabled: true,
    builtin: true,
    category: 'utility',
    permissions: ['filesystem:read', 'filesystem:search'],
    commands: [
      { name: 'search', description: 'Dosya ara', usage: 'search <query> [path]' },
      { name: 'index', description: 'Dizini yeniden oluştur', usage: 'index [path]' },
      { name: 'recent', description: 'Son değiştirilen dosyalar', usage: 'recent [count]' },
    ],
  },
  {
    id: 'app-launcher',
    name: 'App Launcher',
    version: '1.0.0',
    description: 'Uygulama başlatıcı ve kısayol yöneticisi',
    author: 'NeYesem Team',
    enabled: true,
    builtin: true,
    category: 'utility',
    permissions: ['system:exec', 'filesystem:read'],
    commands: [
      { name: 'launch', description: 'Uygulama başlat', usage: 'launch <app_name>' },
      { name: 'list_apps', description: 'Kurulu uygulamaları listele', usage: 'list_apps' },
      { name: 'add_shortcut', description: 'Özel kısayol ekle', usage: 'add_shortcut <name> <path> [args]' },
    ],
  },
  {
    id: 'clipboard-history',
    name: 'Clipboard History',
    version: '1.0.0',
    description: 'Panoya kopyalanan metin/geçmiş yönetimi',
    author: 'NeYesem Team',
    enabled: true,
    builtin: true,
    category: 'utility',
    permissions: ['clipboard:read', 'clipboard:write'],
    commands: [
      { name: 'history', description: 'Kopyalama geçmişi', usage: 'history [count]' },
      { name: 'pin', description: 'Öğeyi sabitle', usage: 'pin <id>' },
      { name: 'clear', description: 'Geçmişi temizle', usage: 'clear' },
    ],
  },
  {
    id: 'window-manager',
    name: 'Window Manager',
    version: '1.0.0',
    description: 'Pencere düzenleme, snap, sanal masaüstü kontrolü',
    author: 'NeYesem Team',
    enabled: true,
    builtin: true,
    category: 'system',
    permissions: ['window:manage', 'window:move'],
    commands: [
      { name: 'snap', description: 'Pencereyi kenara yasla', usage: 'snap <left|right|up|down|corner>' },
      { name: 'move', description: 'Pencereyi taşıma/boyutlandır', usage: 'move <x> <y> <w> <h>' },
      { name: 'virtual_desktop', description: 'Sanal masaüstü değiştir', usage: 'virtual_desktop <next|prev|create|close>' },
    ],
  },
  {
    id: 'dev-tools',
    name: 'Developer Tools',
    version: '1.0.0',
    description: 'Kod çalıştırma, API test, veritabanı araçları',
    author: 'NeYesem Team',
    enabled: true,
    builtin: true,
    category: 'utility',
    permissions: ['system:exec', 'network:request', 'database:query'],
    commands: [
      { name: 'run_code', description: 'Kod snippet çalıştır', usage: 'run_code <language> <code>' },
      { name: 'http_request', description: 'HTTP isteği gönder', usage: 'http_request <method> <url> [body]' },
      { name: 'sql_query', description: 'SQL sorgusu çalıştır', usage: 'sql_query <connection> <query>' },
      { name: 'json_format', description: 'JSON formatla/doğrula', usage: 'json_format <json>' },
    ],
  },
];

export function PluginManagerPanel() {
  const [plugins, setPlugins] = useState<Plugin[]>([]);
  const [marketplacePlugins, setMarketplacePlugins] = useState<MarketplacePlugin[]>([]);
  const [selectedCategory, setSelectedCategory] = useState<'all' | string>('all');
  const [searchQuery, setSearchQuery] = useState('');
  const [showMarketplace, setShowMarketplace] = useState(false);
  const [installing, setInstalling] = useState<string | null>(null);
  const [loadingMarketplace, setLoadingMarketplace] = useState(false);
  const [selectedPlugin, setSelectedPlugin] = useState<Plugin | null>(null);
  const [showConfig, setShowConfig] = useState(false);

  // Load plugins on mount
  useEffect(() => {
    loadPlugins();
  }, []);

  const loadPlugins = async () => {
    try {
      const loaded = await invoke<Plugin[]>('list_plugins');
      // Merge with builtin plugins
      const merged = builtinPlugins.map(bp => {
        const loadedPlugin = loaded.find(p => p.id === bp.id);
        return {
          ...bp,
          ...loadedPlugin,
          status: loadedPlugin?.status || 'loaded',
          config: loadedPlugin?.config || {},
        } as Plugin;
      });
      // Add any extra loaded plugins not in builtin
      loaded.filter(p => !builtinPlugins.some(bp => bp.id === p.id)).forEach(p => merged.push(p));
      setPlugins(merged);
    } catch (err) {
      console.error('Failed to load plugins:', err);
      // Fallback to builtin
      setPlugins(builtinPlugins.map(bp => ({ ...bp, status: 'loaded' as const, config: {} })));
    }
  };

  const togglePlugin = async (plugin: Plugin) => {
    const newEnabled = !plugin.enabled;
    setPlugins(prev => prev.map(p =>
      p.id === plugin.id ? { ...p, enabled: newEnabled, status: newEnabled ? 'loading' : 'unloaded' } : p
    ));
    try {
      await invoke('toggle_plugin', { pluginId: plugin.id, enabled: newEnabled });
      setPlugins(prev => prev.map(p =>
        p.id === plugin.id ? { ...p, status: newEnabled ? 'loaded' : 'unloaded' } : p
      ));
    } catch (err) {
      console.error('Failed to toggle plugin:', err);
      setPlugins(prev => prev.map(p =>
        p.id === plugin.id ? { ...p, enabled: plugin.enabled, status: 'error', error: (err as Error).message } : p
      ));
    }
  };

  const configurePlugin = (plugin: Plugin) => {
    setSelectedPlugin(plugin);
    setShowConfig(true);
  };

  const handleConfigSave = async (config: Record<string, any>) => {
    if (!selectedPlugin) return;
    try {
      await invoke('configure_plugin', { pluginId: selectedPlugin.id, config });
      setPlugins(prev => prev.map(p =>
        p.id === selectedPlugin.id ? { ...p, config } : p
      ));
      setShowConfig(false);
      setSelectedPlugin(null);
    } catch (err) {
      console.error('Failed to save config:', err);
    }
  };

  const uninstallPlugin = async (plugin: Plugin) => {
    if (plugin.builtin) return;
    if (!confirm(`"${plugin.name}" eklentisini kaldırmak istediğinizden emin misiniz?`)) return;
    try {
      await invoke('uninstall_plugin', { pluginId: plugin.id });
      setPlugins(prev => prev.filter(p => p.id !== plugin.id));
    } catch (err) {
      console.error('Failed to uninstall plugin:', err);
    }
  };

  const loadMarketplace = async () => {
    setLoadingMarketplace(true);
    try {
      const plugins = await invoke<MarketplacePlugin[]>('fetch_marketplace_plugins');
      setMarketplacePlugins(plugins);
    } catch (err) {
      console.error('Failed to load marketplace:', err);
      // Mock data for demo
      setMarketplacePlugins([
        {
          id: 'spotify-control',
          name: 'Spotify Control',
          version: '1.2.0',
          description: 'Spotify çalma listesi, şarkı arama ve kontrol',
          author: 'Community',
          category: 'integration',
          downloads: 12500,
          rating: 4.8,
          repository: 'https://github.com/neyesem/spotify-plugin',
        },
        {
          id: 'discord-rpc',
          name: 'Discord Rich Presence',
          version: '2.0.0',
          description: 'Oynadığınız oyun/çalışmanızı Discord\'ta göster',
          author: 'Community',
          category: 'integration',
          downloads: 8900,
          rating: 4.5,
          repository: 'https://github.com/neyesem/discord-rpc-plugin',
        },
        {
          id: 'home-assistant',
          name: 'Home Assistant',
          version: '1.5.0',
          description: 'Akıllı ev cihazlarını kontrol et',
          author: 'NeYesem Team',
          category: 'integration',
          downloads: 5600,
          rating: 4.9,
          repository: 'https://github.com/neyesem/home-assistant-plugin',
        },
        {
          id: 'docker-manager',
          name: 'Docker Manager',
          version: '1.0.0',
          description: 'Container yönetimi, loglar, stats',
          author: 'Community',
          category: 'system',
          downloads: 3200,
          rating: 4.3,
          repository: 'https://github.com/neyesem/docker-plugin',
        },
        {
          id: 'kubernetes',
          name: 'Kubernetes CLI',
          version: '0.9.0',
          description: 'kubectl komutları ve cluster yönetimi',
          author: 'Community',
          category: 'system',
          downloads: 2100,
          rating: 4.1,
          repository: 'https://github.com/neyesem/k8s-plugin',
        },
        {
          id: 'ai-image-gen',
          name: 'AI Image Generator',
          version: '1.3.0',
          description: 'Stable Diffusion / DALL-E entegrasyonu',
          author: 'NeYesem Team',
          category: 'ai',
          downloads: 15000,
          rating: 4.7,
          repository: 'https://github.com/neyesem/ai-image-plugin',
        },
      ]);
    } finally {
      setLoadingMarketplace(false);
    }
  };

  const installPlugin = async (plugin: MarketplacePlugin) => {
    setInstalling(plugin.id);
    try {
      await invoke('install_plugin', { pluginId: plugin.id, repository: plugin.repository });
      loadPlugins();
      setShowMarketplace(false);
    } catch (err) {
      console.error('Failed to install plugin:', err);
    } finally {
      setInstalling(null);
    }
  };

  const filteredPlugins = plugins
    .filter(p => selectedCategory === 'all' || p.category === selectedCategory)
    .filter(p => p.name.toLowerCase().includes(searchQuery.toLowerCase()) ||
                 p.description.toLowerCase().includes(searchQuery.toLowerCase()));

  const stats = {
    total: plugins.length,
    enabled: plugins.filter(p => p.enabled).length,
    builtin: plugins.filter(p => p.builtin).length,
    community: plugins.filter(p => !p.builtin).length,
    errors: plugins.filter(p => p.status === 'error').length,
  };

  return (
    <div className="h-full p-6 space-y-6">
      {/* Header */}
      <motion.div
        className="flex items-center justify-between flex-wrap gap-4"
        initial={{ opacity: 0, y: -20 }}
        animate={{ opacity: 1, y: 0 }}
      >
        <div>
          <h1 className="text-2xl font-bold text-gradient">Eklenti Yöneticisi</h1>
          <p className="text-gray-500 mt-1">Yüklü eklentileri yönetin ve yenilerini keşfedin</p>
        </div>
        <div className="flex items-center gap-3">
          <button
            onClick={() => { setShowMarketplace(true); loadMarketplace(); }}
            className="btn-primary"
            whileTap={{ scale: 0.95 }}
          >
            <Plus className="w-4 h-4 mr-2" />
            Mağazadan Ekle
          </button>
          <button
            onClick={loadPlugins}
            className="btn-secondary"
            whileTap={{ scale: 0.95 }}
          >
            <RefreshCw className="w-4 h-4 mr-2" />
            Yenile
          </button>
        </div>
      </motion.div>

      {/* Stats */}
      <motion.div
        className="grid gap-4 grid-cols-2 md:grid-cols-5"
        initial={{ opacity: 0, y: 10 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.1 }}
      >
        <StatCard label="Toplam" value={stats.total} icon={Cube} color="blue" />
        <StatCard label="Etkin" value={stats.enabled} icon={CheckCircle} color="green" />
        <StatCard label="Dahili" value={stats.builtin} icon={Puzzle} color="purple" />
        <StatCard label="Topluluk" value={stats.community} icon={FolderOpen} color="yellow" />
        <StatCard label="Hatalı" value={stats.errors} icon={AlertCircle} color={stats.errors > 0 ? 'red' : 'green'} />
      </motion.div>

      {/* Search & Filter */}
      <motion.div
        className="glass rounded-2xl p-4 flex flex-col sm:flex-row gap-4"
        initial={{ opacity: 0, y: 10 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.15 }}
      >
        <div className="relative flex-1">
          <Search className="absolute left-4 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-500" />
          <input
            type="text"
            value={searchQuery}
            onChange={e => setSearchQuery(e.target.value)}
            placeholder="Eklenti ara..."
            className="input pl-12"
          />
        </div>
        <div className="flex gap-2 overflow-x-auto">
          {categories.map(cat => (
            <button
              key={cat.id}
              onClick={() => setSelectedCategory(cat.id as typeof selectedCategory)}
              className={`flex items-center gap-2 px-4 py-2 rounded-xl whitespace-nowrap transition-all ${
                selectedCategory === cat.id
                  ? 'bg-primary-500/20 text-primary-400 border border-primary-500/30'
                  : 'text-gray-500 hover:text-white hover:bg-white/5 dark:hover:bg-gray-800/50'
              }`}
            >
              <cat.icon className="w-4 h-4" />
              {cat.label}
            </button>
          ))}
        </div>
      </motion.div>

      {/* Plugin List */}
      <motion.div
        className="glass-strong rounded-2xl overflow-hidden"
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.2 }}
      >
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead>
              <tr className="border-b border-white/10 dark:border-gray-800/50">
                <th className="px-6 py-4 text-left text-sm font-semibold text-gray-500">Eklenti</th>
                <th className="px-6 py-4 text-left text-sm font-semibold text-gray-500 hidden md:table-cell">Kategori</th>
                <th className="px-6 py-4 text-left text-sm font-semibold text-gray-500 hidden lg:table-cell">Sürüm</th>
                <th className="px-6 py-4 text-left text-sm font-semibold text-gray-500 hidden lg:table-cell">Yazar</th>
                <th className="px-6 py-4 text-left text-sm font-semibold text-gray-500">Durum</th>
                <th className="px-6 py-4 text-right text-sm font-semibold text-gray-500">İşlemler</th>
              </tr>
            </thead>
            <tbody>
              {filteredPlugins.map((plugin, index) => (
                <PluginRow
                  key={plugin.id}
                  plugin={plugin}
                  index={index}
                  onToggle={togglePlugin}
                  onConfigure={configurePlugin}
                  onUninstall={uninstallPlugin}
                />
              ))}
              {filteredPlugins.length === 0 && (
                <tr>
                  <td colSpan={6} className="px-6 py-12 text-center text-gray-500">
                    {searchQuery || selectedCategory !== 'all'
                      ? 'Arama kriterlerinize uygun eklenti bulunamadı'
                      : 'Henüz eklenti yüklü değil'}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </motion.div>

      {/* Marketplace Modal */}
      <AnimatePresence>
        {showMarketplace && (
          <MarketplaceModal
            plugins={marketplacePlugins}
            loading={loadingMarketplace}
            installing={installing}
            onClose={() => setShowMarketplace(false)}
            onInstall={installPlugin}
          />
        )}
      </AnimatePresence>

      {/* Config Modal */}
      <AnimatePresence>
        {showConfig && selectedPlugin && (
          <ConfigModal
            plugin={selectedPlugin}
            onClose={() => { setShowConfig(false); setSelectedPlugin(null); }}
            onSave={handleConfigSave}
          />
        )}
      </AnimatePresence>
    </div>
  );
}

// ===== Components =====

function StatCard({ label, value, icon: Icon, color }: { label: string; value: number; icon: React.ComponentType<{ className?: string }>; color: string }) {
  const colorMap: Record<string, string> = {
    blue: 'bg-blue-500/20 text-blue-400',
    green: 'bg-green-500/20 text-green-400',
    yellow: 'bg-yellow-500/20 text-yellow-400',
    red: 'bg-red-500/20 text-red-400',
    purple: 'bg-purple-500/20 text-purple-400',
  };
  return (
    <div className="card p-4 text-center">
      <div className={`w-12 h-12 rounded-xl flex items-center justify-center mx-auto mb-2 ${colorMap[color] || colorMap.blue}`}>
        <Icon className="w-6 h-6" />
      </div>
      <p className="text-2xl font-bold">{value}</p>
      <p className="text-sm text-gray-500">{label}</p>
    </div>
  );
}

function PluginRow({ plugin, index, onToggle, onConfigure, onUninstall }: {
  plugin: Plugin;
  index: number;
  onToggle: (p: Plugin) => void;
  onConfigure: (p: Plugin) => void;
  onUninstall: (p: Plugin) => void;
}) {
  const statusConfig = {
    loaded: { label: 'Yüklü', color: 'bg-green-500/20 text-green-400', icon: CheckCircle },
    unloaded: { label: 'Yüklenmedi', color: 'bg-gray-500/20 text-gray-400', icon: Pause },
    loading: { label: 'Yükleniyor...', color: 'bg-blue-500/20 text-blue-400', icon: RefreshCw },
    error: { label: 'Hata', color: 'bg-red-500/20 text-red-400', icon: AlertCircle },
  } as const;

  const status = statusConfig[plugin.status] || statusConfig.unloaded;
  const StatusIcon = status.icon;

  return (
    <motion.tr
      className="border-b border-white/5 dark:border-gray-800/50 hover:bg-white/5 dark:hover:bg-gray-800/50"
      initial={{ opacity: 0, x: -20 }}
      animate={{ opacity: 1, x: 0 }}
      transition={{ delay: index * 0.03 }}
    >
      <td className="px-6 py-4">
        <div className="flex items-center gap-4">
          <div className="w-10 h-10 rounded-lg bg-primary-500/20 flex items-center justify-center flex-shrink-0">
            <Puzzle className="w-5 h-5 text-primary-500" />
          </div>
          <div>
            <div className="flex items-center gap-2">
              <p className="font-medium">{plugin.name}</p>
              {plugin.builtin && <span className="badge badge-info text-xs">Dahili</span>}
            </div>
            <p className="text-sm text-gray-500 truncate max-w-xs">{plugin.description}</p>
          </div>
        </div>
      </td>
      <td className="px-6 py-4 hidden md:table-cell">
        <span className="px-2 py-1 text-xs bg-white/5 dark:bg-gray-800/50 rounded">{plugin.category}</span>
      </td>
      <td className="px-6 py-4 hidden lg:table-cell text-sm text-gray-500 font-mono">v{plugin.version}</td>
      <td className="px-6 py-4 hidden lg:table-cell text-sm text-gray-500 truncate max-w-xs">{plugin.author}</td>
      <td className="px-6 py-4">
        <span className={`inline-flex items-center gap-1.5 px-2 py-1 rounded-full text-xs font-medium ${status.color}`}>
          <StatusIcon className="w-3 h-3" />
          {plugin.enabled ? status.label : 'Devre Dışı'}
        </span>
      </td>
      <td className="px-6 py-4 text-right">
        <div className="flex items-center justify-end gap-2">
          {plugin.config && Object.keys(plugin.config).length > 0 && (
            <button
              onClick={() => onConfigure(plugin)}
              className="btn-ghost p-2"
              whileTap={{ scale: 0.95 }}
              title="Yapılandır"
            >
              <Settings className="w-4 h-4" />
            </button>
          )}
          <button
            onClick={() => onToggle(plugin)}
            className={`btn-ghost p-2 ${plugin.enabled ? 'text-green-400' : 'text-gray-500'}`}
            whileTap={{ scale: 0.95 }}
            title={plugin.enabled ? 'Devre Dışı Bırak' : 'Etkinleştir'}
          >
            {plugin.enabled ? <Pause className="w-4 h-4" /> : <Play className="w-4 h-4" />}
          </button>
          {!plugin.builtin && (
            <button
              onClick={() => onUninstall(plugin)}
              className="btn-ghost p-2 text-red-500 hover:bg-red-500/10"
              whileTap={{ scale: 0.95 }}
              title="Kaldır"
            >
              <Trash2 className="w-4 h-4" />
            </button>
          )}
        </div>
      </td>
    </motion.tr>
  );
}

function MarketplaceModal({ plugins, loading, installing, onClose, onInstall }: {
  plugins: MarketplacePlugin[];
  loading: boolean;
  installing: string | null;
  onClose: () => void;
  onInstall: (p: MarketplacePlugin) => void;
}) {
  return (
    <motion.div
      className="fixed inset-0 z-50 flex items-center justify-center p-4"
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      onClick={onClose}
    >
      <div className="absolute inset-0 bg-black/70 backdrop-blur-sm" />
      <motion.div
        className="relative glass-strong rounded-2xl w-full max-w-4xl max-h-[80vh] flex flex-col"
        initial={{ opacity: 0, scale: 0.95, y: 20 }}
        animate={{ opacity: 1, scale: 1, y: 0 }}
        exit={{ opacity: 0, scale: 0.95, y: 20 }}
        onClick={e => e.stopPropagation()}
      >
        {/* Header */}
        <div className="flex items-center justify-between p-6 border-b border-white/10 dark:border-gray-800/50">
          <h2 className="text-xl font-bold">Eklenti Mağazası</h2>
          <button onClick={onClose} className="btn-ghost p-2" whileTap={{ scale: 0.95 }}>
            <X className="w-5 h-5" />
          </button>
        </div>

        {/* Content */}
        <div className="flex-1 overflow-y-auto p-6">
          {loading ? (
            <div className="flex items-center justify-center h-64">
              <RefreshCw className="w-8 h-8 animate-spin text-primary-500" />
            </div>
          ) : (
            <div className="grid gap-4 md:grid-cols-2">
              {plugins.map((plugin, index) => (
                <motion.div
                  key={plugin.id}
                  className="card p-5 hover:shadow-xl transition-shadow"
                  initial={{ opacity: 0, y: 20 }}
                  animate={{ opacity: 1, y: 0 }}
                  transition={{ delay: index * 0.05 }}
                >
                  <div className="flex items-start gap-4">
                    <div className="w-14 h-14 rounded-xl bg-primary-500/20 flex items-center justify-center flex-shrink-0">
                      <Cube className="w-7 h-7 text-primary-500" />
                    </div>
                    <div className="flex-1 min-w-0">
                      <div className="flex items-center justify-between">
                        <h3 className="font-semibold truncate">{plugin.name}</h3>
                        <span className="text-sm text-gray-500 font-mono">v{plugin.version}</span>
                      </div>
                      <p className="text-sm text-gray-500 mt-1 line-clamp-2">{plugin.description}</p>
                      <div className="flex items-center gap-4 mt-3 text-xs text-gray-500">
                        <span className="flex items-center gap-1">
                          <Star className="w-3 h-3 text-yellow-500" />
                          {plugin.rating}
                        </span>
                        <span className="flex items-center gap-1">
                          <Download className="w-3 h-3" />
                          {plugin.downloads.toLocaleString()}
                        </span>
                        <span className="px-2 py-0.5 bg-white/5 rounded text-gray-400">{plugin.category}</span>
                      </div>
                    </div>
                  </div>
                  <div className="mt-4 flex gap-2">
                    <button
                      onClick={() => onInstall(plugin)}
                      disabled={installing === plugin.id}
                      className="btn-primary flex-1"
                      whileTap={{ scale: 0.98 }}
                    >
                      {installing === plugin.id ? (
                        <RefreshCw className="w-4 h-4 animate-spin mr-2" />
                      ) : (
                        <Download className="w-4 h-4 mr-2" />
                      )}
                      {installing === plugin.id ? 'Kuruluyor...' : 'Kur'}
                    </button>
                    <a
                      href={plugin.repository}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="btn-secondary"
                    >
                      <ExternalLink className="w-4 h-4 mr-2" />
                      Repo
                    </a>
                  </div>
                </motion.div>
              ))}
            </div>
          )}
        </div>
      </motion.div>
    </motion.div>
  );
}

function ConfigModal({ plugin, onClose, onSave }: { plugin: Plugin; onClose: () => void; onSave: (config: Record<string, any>) => void }) {
  const [config, setConfig] = useState(plugin.config || {});

  const handleChange = (key: string, value: any) => {
    setConfig(prev => ({ ...prev, [key]: value }));
  };

  return (
    <motion.div
      className="fixed inset-0 z-50 flex items-center justify-center p-4"
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      onClick={onClose}
    >
      <div className="absolute inset-0 bg-black/70 backdrop-blur-sm" />
      <motion.div
        className="relative glass-strong rounded-2xl w-full max-w-md"
        initial={{ opacity: 0, scale: 0.95, y: 20 }}
        animate={{ opacity: 1, scale: 1, y: 0 }}
        exit={{ opacity: 0, scale: 0.95, y: 20 }}
        onClick={e => e.stopPropagation()}
      >
        <div className="p-6 border-b border-white/10 dark:border-gray-800/50">
          <h2 className="text-lg font-bold">{plugin.name} Yapılandırması</h2>
          <p className="text-sm text-gray-500 mt-1">Eklenti ayarlarını düzenleyin</p>
        </div>
        <div className="p-6 max-h-96 overflow-y-auto">
          {Object.keys(config).length === 0 ? (
            <div className="text-center py-8 text-gray-500">
              <Settings className="w-12 h-12 mx-auto mb-3 opacity-50" />
              <p>Bu eklenti için yapılandırılabilir ayar yok</p>
            </div>
          ) : (
            <div className="space-y-4">
              {Object.entries(config).map(([key, value]) => (
                <div key={key}>
                  <label className="block text-sm font-medium mb-1 capitalize">{key.replace(/_/g, ' ')}</label>
                  {typeof value === 'boolean' ? (
                    <label className="flex items-center justify-between cursor-pointer">
                      <span></span>
                      <button
                        onClick={() => handleChange(key, !value)}
                        className={`relative w-12 h-7 rounded-full transition-colors ${
                          value ? 'bg-primary-500' : 'bg-gray-700'
                        }`}
                      >
                        <span className={`absolute top-0.5 left-0.5 w-6 h-6 rounded-full bg-white transition-transform ${value ? 'translate-x-5' : ''}`} />
                      </button>
                    </label>
                  ) : typeof value === 'number' ? (
                    <input
                      type="number"
                      value={value}
                      onChange={e => handleChange(key, parseFloat(e.target.value))}
                      className="input"
                    />
                  ) : (
                    <input
                      type="text"
                      value={String(value)}
                      onChange={e => handleChange(key, e.target.value)}
                      className="input"
                    />
                  )}
                </div>
              ))}
            </div>
          )}
        </div>
        <div className="p-6 border-t border-white/10 dark:border-gray-800/50 flex justify-end gap-3">
          <button onClick={onClose} className="btn-secondary" whileTap={{ scale: 0.95 }}>İptal</button>
          <button onClick={() => onSave(config)} className="btn-primary" whileTap={{ scale: 0.95 }}>
            <Save className="w-4 h-4 mr-2" /> Kaydet
          </button>
        </div>
      </motion.div>
    </motion.div>
  );
}

// Import missing icons
import { Search, X, Save, Star, Download, Settings, Puzzle, Cube, Plus, Minus, Play, Pause, Trash2, Eye, RefreshCw, Info, AlertCircle, CheckCircle, ExternalLink, Code, FolderOpen, Zap, Shield, Wrench } from 'lucide-react';