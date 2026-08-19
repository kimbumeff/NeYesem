import React, { useEffect, useState } from 'react';
import { motion } from 'framer-motion';
import {
  Cpu, MemoryStick, HardDrive, Wifi, Monitor, Zap, Thermometer,
  RefreshCw, Settings, Play, Pause, Square, TrendingUp, AlertTriangle,
  ChevronDown, ChevronUp, ExternalLink, Download, Upload, Shield
} from 'lucide-react';
import { useJarvis } from '../../lib/hooks/useJarvis';
import { invoke } from '@tauri-apps/api/core';

interface SystemInfo {
  hostname: string;
  os: string;
  version: string;
  uptime: number;
}

interface HardwareSnapshot {
  system: SystemInfo;
  cpus: CpuInfo[];
  memory: MemoryInfo;
  disks: DiskInfo[];
  networks: NetworkInfo[];
  gpus: GpuInfo[];
}

interface CpuInfo {
  name: string;
  usage: number;
  temperature?: number;
}

interface MemoryInfo {
  total: number;
  used: number;
  available: number;
  usagePercent: number;
}

interface DiskInfo {
  name: string;
  mountPoint: string;
  total: number;
  used: number;
  available: number;
  usagePercent: number;
}

interface NetworkInfo {
  name: string;
  ip: string;
  rx: number;
  tx: number;
}

interface GpuInfo {
  name: string;
  usage: number;
  memoryUsed: number;
  memoryTotal: number;
  temperature: number;
}

interface NvidiaSettings {
  powerMode: string;
  fanMode: string;
  targetFanSpeed: number;
  gpuClockOffset: number;
  memClockOffset: number;
  powerLimit: number;
  tempLimit: number;
}

export function SystemPanel() {
  const { hardwareSnapshot, setHardwareSnapshot, refreshSystemInfo } = useJarvis();
  const [selectedTab, setSelectedTab] = useState<'overview' | 'cpu' | 'memory' | 'disk' | 'network' | 'gpu' | 'nvidia' | 'power' | 'audio'>('overview');
  const [isRefreshing, setIsRefreshing] = useState(false);
  const [nvidiaSettings, setNvidiaSettings] = useState<NvidiaSettings | null>(null);
  const [powerPlans, setPowerPlans] = useState<any[]>([]);
  const [audioDevices, setAudioDevices] = useState<any[]>([]);

  const tabs = [
    { id: 'overview', label: 'Genel Bakış', icon: Monitor },
    { id: 'cpu', label: 'İşlemci', icon: Cpu },
    { id: 'memory', label: 'Bellek', icon: MemoryStick },
    { id: 'disk', label: 'Depolama', icon: HardDrive },
    { id: 'network', label: 'Ağ', icon: Wifi },
    { id: 'gpu', label: 'GPU', Icon: Monitor },
    { id: 'nvidia', label: 'NVIDIA', icon: Settings },
    { id: 'power', label: 'Güç', icon: Zap },
    { id: 'audio', label: 'Ses', icon: Shield },
  ] as const;

  // Load data on mount
  useEffect(() => {
    loadAllData();
    const interval = setInterval(loadAllData, 5000);
    return () => clearInterval(interval);
  }, []);

  const loadAllData = async () => {
    setIsRefreshing(true);
    try {
      const snapshot = await invoke<HardwareSnapshot>('get_hardware_snapshot');
      setHardwareSnapshot(snapshot);

      // Load NVIDIA settings
      try {
        const nvidia = await invoke<NvidiaSettings>('get_nvidia_settings');
        setNvidiaSettings(nvidia);
      } catch {}

      // Load power plans
      try {
        const plans = await invoke<any[]>('list_power_plans');
        setPowerPlans(plans);
      } catch {}

      // Load audio devices
      try {
        const devices = await invoke<any[]>('list_audio_devices');
        setAudioDevices(devices);
      } catch {}
    } catch (err) {
      console.error('Failed to load system data:', err);
    } finally {
      setIsRefreshing(false);
    }
  };

  const formatBytes = (bytes: number) => {
    if (bytes === 0) return '0 B';
    const k = 1024;
    const sizes = ['B', 'KB', 'MB', 'GB', 'TB'];
    const i = Math.floor(Math.log(bytes) / Math.log(k));
    return parseFloat((bytes / Math.pow(k, i)).toFixed(2)) + ' ' + sizes[i];
  };

  const formatUptime = (seconds: number) => {
    const days = Math.floor(seconds / 86400);
    const hours = Math.floor((seconds % 86400) / 3600);
    const minutes = Math.floor((seconds % 3600) / 60);
    return `${days}g ${hours}s ${minutes}d`;
  };

  const getUsageColor = (percent: number) => {
    if (percent >= 90) return 'bg-red-500';
    if (percent >= 70) return 'bg-yellow-500';
    if (percent >= 50) return 'bg-blue-500';
    return 'bg-green-500';
  };

  return (
    <div className="h-full p-6 space-y-6">
      {/* Header */}
      <motion.div
        className="flex items-center justify-between"
        initial={{ opacity: 0, y: -20 }}
        animate={{ opacity: 1, y: 0 }}
      >
        <div>
          <h1 className="text-2xl font-bold text-gradient">Sistem Kontrol Merkezi</h1>
          <p className="text-gray-500 mt-1">Donanım izleme ve sistem yönetimi</p>
        </div>
        <button
          onClick={loadAllData}
          disabled={isRefreshing}
          className="btn-secondary"
          whileTap={{ scale: 0.95 }}
        >
          <RefreshCw className={`w-4 h-4 ${isRefreshing ? 'animate-spin' : ''}`} />
          Yenile
        </button>
      </motion.div>

      {/* System Info Cards */}
      <motion.div
        className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4"
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.1 }}
      >
        <SystemCard
          title="İşletim Sistemi"
          value={hardwareSnapshot?.system.os || 'Yükleniyor...'}
          subtitle={`${hardwareSnapshot?.system.version || ''} • ${hardwareSnapshot?.system.hostname || ''}`}
          icon={Monitor}
        />
        <SystemCard
          title="Çalışma Süresi"
          value={hardwareSnapshot ? formatUptime(hardwareSnapshot.system.uptime) : 'Yükleniyor...'}
          subtitle="Son başlatma以来"
          icon={Zap}
        />
        <SystemCard
          title="CPU"
          value={hardwareSnapshot?.cpus[0]?.name || 'Yükleniyor...'}
          subtitle={`${hardwareSnapshot?.cpus.length || 0} çekirdek`}
          icon={Cpu}
        />
        <SystemCard
          title="GPU"
          value={hardwareSnapshot?.gpus[0]?.name || 'Yükleniyor...'}
          subtitle={hardwareSnapshot?.gpus.length > 1 ? `${hardwareSnapshot.gpus.length} GPU` : 'Tek GPU'}
          icon=Monitor
        />
      </motion.div>

      {/* Tabs */}
      <motion.div
        className="glass rounded-2xl overflow-hidden"
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.2 }}
      >
        {/* Tab Navigation */}
        <div className="border-b border-white/10 dark:border-gray-800/50 overflow-x-auto">
          <nav className="flex gap-1 p-1 min-w-max" role="tablist">
            {tabs.map((tab, index) => (
              <button
                key={tab.id}
                onClick={() => setSelectedTab(tab.id)}
                role="tab"
                aria-selected={selectedTab === tab.id}
                className={`flex items-center gap-2 px-4 py-2.5 rounded-xl text-sm font-medium transition-all duration-200 whitespace-nowrap ${
                  selectedTab === tab.id
                    ? 'bg-primary-500/20 text-primary-400 border border-primary-500/30'
                    : 'text-gray-500 hover:text-white hover:bg-white/5 dark:hover:bg-gray-800/50'
                }`}
                style={{ animationDelay: `${index * 0.03}s` }}
              >
                <tab.icon className="w-4 h-4" />
                {tab.label}
              </button>
            ))}
          </nav>
        </div>

        {/* Tab Content */}
        <div className="p-6">
          {selectedTab === 'overview' && <OverviewTab snapshot={hardwareSnapshot} />}
          {selectedTab === 'cpu' && <CpuTab snapshot={hardwareSnapshot} />}
          {selectedTab === 'memory' && <MemoryTab snapshot={hardwareSnapshot} />}
          {selectedTab === 'disk' && <DiskTab snapshot={hardwareSnapshot} />}
          {selectedTab === 'network' && <NetworkTab snapshot={hardwareSnapshot} />}
          {selectedTab === 'gpu' && <GpuTab snapshot={hardwareSnapshot} />}
          {selectedTab === 'nvidia' && <NvidiaTab settings={nvidiaSettings} onChange={setNvidiaSettings} />}
          {selectedTab === 'power' && <PowerTab plans={powerPlans} />}
          {selectedTab === 'audio' && <AudioTab devices={audioDevices} />}
        </div>
      </motion.div>
    </div>
  );
}

// ===== Tab Components =====

function SystemCard({ title, value, subtitle, icon: Icon }: { title: string; value: string; subtitle: string; icon: React.ComponentType<{ className?: string }> }) {
  return (
    <div className="card-interactive">
      <div className="flex items-start justify-between">
        <div>
          <p className="text-sm text-gray-500 mb-1">{title}</p>
          <p className="font-semibold text-lg truncate">{value}</p>
          <p className="text-xs text-gray-400 mt-1">{subtitle}</p>
        </div>
        <div className="w-12 h-12 rounded-xl bg-white/5 dark:bg-gray-800/50 flex items-center justify-center">
          <Icon className="w-6 h-6 text-primary-500" />
        </div>
      </div>
    </div>
  );
}

function OverviewTab({ snapshot }: { snapshot: HardwareSnapshot | null }) {
  if (!snapshot) return <LoadingSkeleton count={4} />;

  return (
    <div className="space-y-6">
      {/* CPU Usage */}
      <SectionTitle title="İşlemci Kullanımı" icon={Cpu} />
      <div className="grid gap-4 md:grid-cols-2">
        {snapshot.cpus.map((cpu, i) => (
          <UsageBar
            key={i}
            label={`Çekirdek ${i}`}
            value={cpu.usage}
            max={100}
            unit="%"
            color="blue"
            showGraph={true}
          />
        ))}
      </div>

      {/* Memory */}
      <SectionTitle title="Bellek Kullanımı" icon={MemoryStick} />
      <UsageBar
        label="RAM"
        value={snapshot.memory.usagePercent}
        max={100}
        unit="%"
        color="green"
        detail={`${formatBytes(snapshot.memory.used)} / ${formatBytes(snapshot.memory.total)}`}
      />

      {/* Disks */}
      <SectionTitle title="Depolama" icon={HardDrive} />
      <div className="space-y-3">
        {snapshot.disks.map((disk, i) => (
          <UsageBar
            key={i}
            label={disk.name}
            value={disk.usagePercent}
            max={100}
            unit="%"
            color={disk.usagePercent > 90 ? 'red' : disk.usagePercent > 70 ? 'yellow' : 'blue'}
            detail={`${formatBytes(disk.used)} / ${formatBytes(disk.total)} (${disk.mountPoint})`}
          />
        ))}
      </div>

      {/* Network */}
      <SectionTitle title="Ağ Trafiği" icon={Wifi} />
      <div className="grid gap-4 md:grid-cols-2">
        {snapshot.networks.map((net, i) => (
          <div key={i} className="card p-4">
            <div className="flex items-center justify-between mb-2">
              <span className="font-medium">{net.name}</span>
              <span className="text-sm text-gray-500">{net.ip}</span>
            </div>
            <div className="grid grid-cols-2 gap-4 text-center">
              <div>
                <p className="text-2xl font-bold text-blue-500">{formatBytes(net.rx)}/s</p>
                <p className="text-xs text-gray-500">İndirilen</p>
              </div>
              <div>
                <p className="text-2xl font-bold text-green-500">{formatBytes(net.tx)}/s</p>
                <p className="text-xs text-gray-500">Gönderilen</p>
              </div>
            </div>
          </div>
        ))}
      </div>

      {/* GPU */}
      <SectionTitle title="GPU Durumu" icon={Monitor} />
      <div className="grid gap-4 md:grid-cols-2">
        {snapshot.gpus.map((gpu, i) => (
          <div key={i} className="card p-4">
            <h4 className="font-medium mb-3">{gpu.name}</h4>
            <div className="space-y-3">
              <UsageBar label="GPU Kullanım" value={gpu.usage} max={100} unit="%" color="purple" compact />
              <UsageBar label="VRAM" value={(gpu.memoryUsed / gpu.memoryTotal) * 100} max={100} unit="%" color="pink" compact
                detail={`${formatBytes(gpu.memoryUsed)} / ${formatBytes(gpu.memoryTotal)}`} />
              <div className="flex items-center justify-between text-sm">
                <span>Sıcaklık</span>
                <span className="font-mono">{gpu.temperature}°C</span>
              </div>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
}

function CpuTab({ snapshot }: { snapshot: HardwareSnapshot | null }) {
  if (!snapshot) return <LoadingSkeleton count={3} />;

  const avgUsage = snapshot.cpus.reduce((sum, c) => sum + c.usage, 0) / snapshot.cpus.length;

  return (
    <div className="space-y-6">
      {/* Summary */}
      <div className="grid gap-4 md:grid-cols-3">
        <StatCard label="Ortalama Kullanım" value={`${avgUsage.toFixed(1)}%`} icon={Cpu} color="blue" />
        <StatCard label="Çekirdek Sayısı" value={snapshot.cpus.length.toString()} icon={Cpu} color="green" />
        <StatCard label="İşlem Sayısı" value={(snapshot as any).processCount || '—'} icon={TrendingUp} color="yellow" />
      </div>

      {/* Per Core */}
      <SectionTitle title="Çekirdek Bazında Kullanım" icon={Cpu} />
      <div className="grid gap-3">
        {snapshot.cpus.map((cpu, i) => (
          <UsageBar
            key={i}
            label={`Çekirdek ${i}`}
            value={cpu.usage}
            max={100}
            unit="%"
            color="blue"
            detail={cpu.temperature ? `${cpu.temperature}°C` : undefined}
          />
        ))}
      </div>

      {/* Top Processes would go here */}
      <SectionTitle title="En Çok CPU Kullanan İşlemler" icon={TrendingUp} />
      <div className="card p-4">
        <p className="text-gray-500 text-center py-8">İşlem listesi için "İşlem Yöneticisi" eklentisini kullanın</p>
      </div>
    </div>
  );
}

function MemoryTab({ snapshot }: { snapshot: HardwareSnapshot | null }) {
  if (!snapshot) return <LoadingSkeleton count={2} />;

  const { memory } = snapshot;

  return (
    <div className="space-y-6">
      {/* Summary */}
      <div className="grid gap-4 md:grid-cols-4">
        <StatCard label="Toplam" value={formatBytes(memory.total)} icon={MemoryStick} color="blue" />
        <StatCard label="Kullanılan" value={formatBytes(memory.used)} icon={MemoryStick} color="green" />
        <StatCard label="Boş" value={formatBytes(memory.available)} icon={MemoryStick} color="yellow" />
        <StatCard label="Kullanım %" value={`${memory.usagePercent.toFixed(1)}%`} icon={TrendingUp} color={memory.usagePercent > 80 ? 'red' : 'blue'} />
      </div>

      {/* Usage Bar */}
      <UsageBar
        label="Bellek Kullanımı"
        value={memory.usagePercent}
        max={100}
        unit="%"
        color={memory.usagePercent > 80 ? 'red' : memory.usagePercent > 60 ? 'yellow' : 'green'}
        detail={`${formatBytes(memory.used)} / ${formatBytes(memory.total)}`}
        height="h-6"
      />

      {/* Memory Details */}
      <SectionTitle title="Detaylar" icon={Settings} />
      <div className="grid gap-3 md:grid-cols-2">
        <DetailRow label="Toplam Fiziksel Bellek" value={formatBytes(memory.total)} />
        <DetailRow label="Kullanılan" value={formatBytes(memory.used)} />
        <DetailRow label="Mevcut" value={formatBytes(memory.available)} />
        <DetailRow label="Kullanım Oranı" value={`%${memory.usagePercent.toFixed(1)}`} />
        <DetailRow label="Takas Dosyası" value="—" />
        <DetailRow label="Önbellek" value="—" />
      </div>
    </div>
  );
}

function DiskTab({ snapshot }: { snapshot: HardwareSnapshot | null }) {
  if (!snapshot) return <LoadingSkeleton count={3} />;

  return (
    <div className="space-y-6">
      <SectionTitle title="Disk Kullanımı" icon={HardDrive} />
      <div className="space-y-3">
        {snapshot.disks.map((disk, i) => (
          <motion.div
            key={i}
            className="card p-4"
            initial={{ opacity: 0, x: -20 }}
            animate={{ opacity: 1, x: 0 }}
            transition={{ delay: i * 0.05 }}
          >
            <div className="flex items-center justify-between mb-3">
              <div className="flex items-center gap-3">
                <div className="w-10 h-10 rounded-lg bg-blue-500/20 flex items-center justify-center">
                  <HardDrive className="w-5 h-5 text-blue-500" />
                </div>
                <div>
                  <p className="font-medium">{disk.name}</p>
                  <p className="text-sm text-gray-500">{disk.mountPoint}</p>
                </div>
              </div>
              <span className={`px-2 py-1 rounded-full text-xs font-medium ${
                disk.usagePercent > 90 ? 'bg-red-500/20 text-red-400' :
                disk.usagePercent > 70 ? 'bg-yellow-500/20 text-yellow-400' :
                'bg-green-500/20 text-green-400'
              }`}>
                %{disk.usagePercent.toFixed(1)}
              </span>
            </div>

            <UsageBar
              label=""
              value={disk.usagePercent}
              max={100}
              unit=""
              color={disk.usagePercent > 90 ? 'red' : disk.usagePercent > 70 ? 'yellow' : 'blue'}
              compact
              detail={`${formatBytes(disk.used)} / ${formatBytes(disk.total)} boş: ${formatBytes(disk.available)}`}
              height="h-3"
            />
          </motion.div>
        ))}
      </div>
    </div>
  );
}

function NetworkTab({ snapshot }: { snapshot: HardwareSnapshot | null }) {
  if (!snapshot) return <LoadingSkeleton count={2} />;

  return (
    <div className="space-y-6">
      <SectionTitle title="Ağ Bağdaştırıcılar" icon={Wifi} />
      <div className="space-y-3">
        {snapshot.networks.map((net, i) => (
          <motion.div
            key={i}
            className="card p-4"
            initial={{ opacity: 0, y: 10 }}
            animate={{ opacity: 1, y: 0 }}
            transition={{ delay: i * 0.05 }}
          >
            <div className="flex items-center justify-between mb-4">
              <div className="flex items-center gap-3">
                <div className="w-10 h-10 rounded-lg bg-green-500/20 flex items-center justify-center">
                  <Wifi className="w-5 h-5 text-green-500" />
                </div>
                <div>
                  <p className="font-medium">{net.name}</p>
                  <p className="text-sm text-gray-500 font-mono">{net.ip}</p>
                </div>
              </div>
            </div>

            <div className="grid grid-cols-2 gap-4">
              <div className="text-center p-3 bg-blue-500/10 rounded-xl">
                <p className="text-2xl font-bold text-blue-500 font-mono">{formatBytes(net.rx)}/s</p>
                <p className="text-xs text-gray-500">İndirme Hızı</p>
              </div>
              <div className="text-center p-3 bg-green-500/10 rounded-xl">
                <p className="text-2xl font-bold text-green-500 font-mono">{formatBytes(net.tx)}/s</p>
                <p className="text-xs text-gray-500">Yükleme Hızı</p>
              </div>
            </div>
          </motion.div>
        ))}
      </div>

      {/* Network Actions */}
      <SectionTitle title="Ağ Araçları" icon={Settings} />
      <div className="grid gap-3 md:grid-cols-3">
        <ActionButton label="Bağlantı Testi" description="İnternet bağlantısını kontrol et" icon={Wifi} onClick={() => invoke('test_connectivity')} />
        <ActionButton label="DNS Değiştir" description="DNS sunucularını yapılandır" icon=Settings onClick={() => invoke('set_dns', { servers: ['1.1.1.1', '8.8.8.8'] })} />
        <ActionButton label="Firewall Kuralları" description="Güvenlik duvarını yönet" icon=Shield onClick={() => invoke('list_firewall_rules')} />
      </div>
    </div>
  );
}

function GpuTab({ snapshot }: { snapshot: HardwareSnapshot | null }) {
  if (!snapshot || snapshot.gpus.length === 0) {
    return (
      <div className="card p-12 text-center">
        <Monitor className="w-16 h-16 mx-auto text-gray-500 mb-4" />
        <h3 className="text-lg font-medium mb-2">GPU Bulunamadı</h3>
        <p className="text-gray-500">Sistemde dedike GPU tespit edilmedi</p>
      </div>
    );
  }

  return (
    <div className="space-y-6">
      {snapshot.gpus.map((gpu, i) => (
        <motion.div
          key={i}
          className="card p-6"
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: i * 0.1 }}
        >
          <h3 className="text-xl font-bold mb-4">{gpu.name}</h3>

          <div className="grid gap-4 md:grid-cols-4 mb-6">
            <StatCard label="GPU Kullanım" value={`${gpu.usage.toFixed(1)}%`} icon={Monitor} color={gpu.usage > 80 ? 'red' : 'blue'} />
            <StatCard label="VRAM Kullanım" value={`${((gpu.memoryUsed / gpu.memoryTotal) * 100).toFixed(1)}%`} icon={MemoryStick} color="purple" />
            <StatCard label="Sıcaklık" value={`${gpu.temperature}°C`} icon={Thermometer} color={gpu.temperature > 80 ? 'red' : gpu.temperature > 65 ? 'yellow' : 'green'} />
            <StatCard label="VRAM" value={`${formatBytes(gpu.memoryUsed)} / ${formatBytes(gpu.memoryTotal)}`} icon={Database} color="pink" />
          </div>

          <div className="space-y-4">
            <UsageBar label="GPU Kullanımı" value={gpu.usage} max={100} unit="%" color="purple" />
            <UsageBar label="VRAM" value={(gpu.memoryUsed / gpu.memoryTotal) * 100} max={100} unit="%" color="pink"
              detail={`${formatBytes(gpu.memoryUsed)} / ${formatBytes(gpu.memoryTotal)}`} />
          </div>
        </motion.div>
      ))}
    </div>
  );
}

function NvidiaTab({ settings, onChange }: { settings: NvidiaSettings | null; onChange: (s: NvidiaSettings) => void }) {
  if (!settings) {
    return (
      <div className="card p-12 text-center">
        <Settings className="w-16 h-16 mx-auto text-gray-500 mb-4" />
        <h3 className="text-lg font-medium mb-2">NVIDIA Ayarları Yüklenemedi</h3>
        <p className="text-gray-500">NVML sürücüsü bulunamadı veya GPU desteklenmiyor</p>
        <button onClick={() => invoke('get_nvidia_settings').then(onChange).catch(console.error)} className="btn-primary mt-4">
          <RefreshCw className="w-4 h-4 mr-2" /> Yeniden Dene
        </button>
      </div>
    );
  }

  const handleChange = (key: keyof NvidiaSettings, value: any) => {
    const newSettings = { ...settings, [key]: value };
    onChange(newSettings);
    invoke('set_nvidia_settings', newSettings).catch(console.error);
  };

  return (
    <div className="space-y-6 max-w-2xl">
      <SectionTitle title="NVIDIA Kontrol Paneli" icon={Settings} subtitle="GPU güç, fan ve overclock ayarları" />

      {/* Power Mode */}
      <SettingCard
        title="Güç Modu"
        description="GPU performans/güç tasarrufu dengesi"
      >
        <select
          value={settings.powerMode}
          onChange={e => handleChange('powerMode', e.target.value)}
          className="input w-auto"
        >
          <option value="adaptive">Adaptif (Varsayılan)</option>
          <option value="prefer_maximum_performance">Maksimum Performans</option>
          <option value="optimal_power">Optimal Güç</option>
        </select>
      </SettingCard>

      {/* Fan Control */}
      <SettingCard
        title="Fan Kontrolü"
        description="Fan hızı yönetimi"
      >
        <div className="space-y-3">
          <select
            value={settings.fanMode}
            onChange={e => handleChange('fanMode', e.target.value)}
            className="input w-auto"
          >
            <option value="auto">Otomatik</option>
            <option value="manual">Manuel</option>
          </select>

          {settings.fanMode === 'manual' && (
            <div className="flex items-center gap-4">
              <label className="flex items-center gap-2 text-sm">Hedef Hız: %{settings.targetFanSpeed}</label>
              <input
                type="range"
                min="0"
                max="100"
                value={settings.targetFanSpeed}
                onChange={e => handleChange('targetFanSpeed', parseInt(e.target.value))}
                className="flex-1 accent-primary-500"
              />
            </div>
          )}
        </div>
      </SettingCard>

      {/* Overclock Settings */}
      <SettingCard
        title="GPU Çekirdek Offset"
        description="GPU clock offset (MHz)"
      >
        <div className="flex items-center gap-4">
          <input
            type="range"
            min="-500"
            max="500"
            value={settings.gpuClockOffset}
            onChange={e => handleChange('gpuClockOffset', parseInt(e.target.value))}
            className="flex-1 accent-primary-500"
          />
          <span className="font-mono w-16 text-right">{settings.gpuClockOffset > 0 ? '+' : ''}{settings.gpuClockOffset} MHz</span>
        </div>
      </SettingCard>

      <SettingCard
        title="Bellek Offset"
        description="Memory clock offset (MHz)"
      >
        <div className="flex items-center gap-4">
          <input
            type="range"
            min="-1000"
            max="2000"
            value={settings.memClockOffset}
            onChange={e => handleChange('memClockOffset', parseInt(e.target.value))}
            className="flex-1 accent-primary-500"
          />
          <span className="font-mono w-16 text-right">{settings.memClockOffset > 0 ? '+' : ''}{settings.memClockOffset} MHz</span>
        </div>
      </SettingCard>

      {/* Power & Temp Limits */}
      <div className="grid gap-4 md:grid-cols-2">
        <SettingCard
          title="Güç Limiti"
          description="Maksimum güç tüketimi (%)"
        >
          <div className="flex items-center gap-4">
            <input
              type="range"
              min="50"
              max="150"
              value={settings.powerLimit}
              onChange={e => handleChange('powerLimit', parseInt(e.target.value))}
              className="flex-1 accent-primary-500"
            />
            <span className="font-mono w-12">{settings.powerLimit}%</span>
          </div>
        </SettingCard>

        <SettingCard
          title="Sıcaklık Limiti"
          description="Maksimum GPU sıcaklığı (°C)"
        >
          <div className="flex items-center gap-4">
            <input
              type="range"
              min="60"
              max="95"
              value={settings.tempLimit}
              onChange={e => handleChange('tempLimit', parseInt(e.target.value))}
              className="flex-1 accent-primary-500"
            />
            <span className="font-mono w-12">{settings.tempLimit}°C</span>
          </div>
        </SettingCard>
      </div>

      {/* Apply/Reset Buttons */}
      <div className="flex gap-3 pt-4 border-t border-white/10 dark:border-gray-800/50">
        <button
          onClick={() => invoke('apply_nvidia_settings', settings).then(() => loadAllData()).catch(console.error)}
          className="btn-primary flex-1"
        >
          Uygula
        </button>
        <button
          onClick={() => invoke('reset_nvidia_settings').then(() => loadAllData()).catch(console.error)}
          className="btn-outline flex-1"
        >
          Sıfırla
        </button>
      </div>
    </div>
  );
}

function PowerTab({ plans }: { plans: any[] }) {
  return (
    <div className="space-y-6">
      <SectionTitle title="Güç Yönetimi" icon={Zap} subtitle="Güç planları ve sistem gücü" />

      {/* Power Plans */}
      <div className="space-y-3">
        {plans.length > 0 ? (
          plans.map((plan, i) => (
            <motion.div
              key={i}
              className={`card p-4 flex items-center justify-between ${plan.active ? 'border-primary-500/30 bg-primary-500/10' : ''}`}
              initial={{ opacity: 0, x: -20 }}
              animate={{ opacity: 1, x: 0 }}
              transition={{ delay: i * 0.05 }}
            >
              <div className="flex items-center gap-4">
                <div className={`w-12 h-12 rounded-xl flex items-center justify-center ${plan.active ? 'bg-primary-500' : 'bg-gray-800/50'}`}>
                  <Zap className={`w-6 h-6 ${plan.active ? 'text-white' : 'text-gray-500'}`} />
                </div>
                <div>
                  <p className="font-medium">{plan.name}</p>
                  <p className="text-sm text-gray-500">{plan.description}</p>
                </div>
              </div>
              <div className="flex items-center gap-2">
                {plan.active && <span className="badge badge-success">Aktif</span>}
                {!plan.active && (
                  <button
                    onClick={() => invoke('set_power_plan', { planId: plan.id }).then(loadAllData).catch(console.error)}
                    className="btn-primary text-sm"
                  >
                    Etkinleştir
                  </button>
                )}
              </div>
            </motion.div>
          ))
        ) : (
          <div className="card p-8 text-center">
            <Zap className="w-12 h-12 mx-auto text-gray-500 mb-3" />
            <p className="text-gray-500">Güç planları yükleniyor...</p>
            <button onClick={loadAllData} className="btn-secondary mt-4">Yenile</button>
          </div>
        )}
      </div>

      {/* Power Actions */}
      <SectionTitle title="Sistem Güç İşlemleri" icon={Settings} />
      <div className="grid gap-3 md:grid-cols-4">
        <ActionButton label="Uyku Modu" description="Sistemi uykuya al" icon=Moon onClick={() => invoke('sleep_system')} color="blue" />
        <ActionButton label="Hibernate" description="Sistemi hibernate et" icon=Download onClick={() => invoke('hibernate_system')} color="purple" />
        <ActionButton label="Yeniden Başlat" description="Sistemi yeniden başlat" icon=RefreshCw onClick={() => invoke('restart_system')} color="yellow" />
        <ActionButton label="Kapat", description="Sistemi tamamen kapat" icon=Square onClick={() => invoke('shutdown_system')} color="red" />
      </div>

      {/* Scheduled Shutdown */}
      <SettingCard title="Zamanlı Kapanış" description="Belirli bir süre sonra kapanış planla">
        <div className="flex items-center gap-3">
          <input
            type="number"
            min="1"
            max="1440"
            placeholder="Dakika"
            className="input w-32"
            id="shutdown-minutes"
          />
          <button
            onClick={() => {
              const minutes = (document.getElementById('shutdown-minutes') as HTMLInputElement).value;
              if (minutes) invoke('schedule_shutdown', { minutes: parseInt(minutes) });
            }}
            className="btn-primary"
          >
            Planla
          </button>
          <button
            onClick={() => invoke('cancel_shutdown')}
            className="btn-outline"
          >
            İptal
          </button>
        </div>
      </SettingCard>
    </div>
  );
}

function AudioTab({ devices }: { devices: any[] }) {
  return (
    <div className="space-y-6">
      <SectionTitle title="Ses Cihazları" icon={Shield} subtitle="Çıkış ve giriş cihazlarını yönet" />

      {/* Output Devices */}
      <h4 className="font-medium text-gray-400 mb-3">Çıkış Cihazları (Hoparlör/Kulaklık)</h4>
      <div className="space-y-2">
        {devices.filter(d => d.type === 'output').map((device, i) => (
          <AudioDeviceCard key={i} device={device} />
        ))}
      </div>

      {/* Input Devices */}
      <h4 className="font-medium text-gray-400 mb-3 mt-6">Giriş Cihazları (Mikrofon)</h4>
      <div className="space-y-2">
        {devices.filter(d => d.type === 'input').map((device, i) => (
          <AudioDeviceCard key={i} device={device} />
        ))}
      </div>

      {devices.length === 0 && (
        <div className="card p-8 text-center">
          <Shield className="w-12 h-12 mx-auto text-gray-500 mb-3" />
          <p className="text-gray-500">Ses cihazları yükleniyor...</p>
          <button onClick={() => invoke('list_audio_devices').then(setAudioDevices).catch(console.error)} className="btn-secondary mt-4">
            Yenile
          </button>
        </div>
      )}
    </div>
  );
}

// ===== Helper Components =====

function SectionTitle({ title, icon: Icon, subtitle }: { title: string; icon: React.ComponentType<{ className?: string }>; subtitle?: string }) {
  return (
    <div className="flex items-center gap-3 mb-4">
      <div className="w-10 h-10 rounded-lg bg-primary-500/20 flex items-center justify-center">
        <Icon className="w-5 h-5 text-primary-500" />
      </div>
      <div>
        <h3 className="text-lg font-semibold">{title}</h3>
        {subtitle && <p className="text-sm text-gray-500">{subtitle}</p>}
      </div>
    </div>
  );
}

function UsageBar({
  label,
  value,
  max = 100,
  unit = '%',
  color = 'blue',
  detail,
  compact = false,
  height = 'h-2',
  showGraph = false,
}: {
  label: string;
  value: number;
  max?: number;
  unit?: string;
  color?: 'blue' | 'green' | 'yellow' | 'red' | 'purple' | 'pink';
  detail?: string;
  compact?: boolean;
  height?: string;
  showGraph?: boolean;
}) {
  const percent = Math.min(100, Math.max(0, (value / max) * 100));
  const colorClasses = {
    blue: 'bg-blue-500',
    green: 'bg-green-500',
    yellow: 'bg-yellow-500',
    red: 'bg-red-500',
    purple: 'bg-purple-500',
    pink: 'bg-pink-500',
  };
  const bgClasses = {
    blue: 'bg-blue-500/10',
    green: 'bg-green-500/10',
    yellow: 'bg-yellow-500/10',
    red: 'bg-red-500/10',
    purple: 'bg-purple-500/10',
    pink: 'bg-pink-500/10',
  };

  return (
    <div className={compact ? 'space-y-1' : 'space-y-2'}>
      {!compact && label && (
        <div className="flex items-center justify-between text-sm">
          <span className="font-medium">{label}</span>
          <span className="font-mono text-primary-500">{value.toFixed(1)}{unit}</span>
        </div>
      )}
      <div className={`relative ${height} rounded-full overflow-hidden ${bgClasses[color]}`}>
        <motion.div
          className={`${colorClasses[color]} h-full rounded-full transition-all duration-500 ease-out`}
          initial={{ width: 0 }}
          animate={{ width: `${percent}%` }}
        />
      </div>
      {detail && <p className="text-xs text-gray-500">{detail}</p>}
    </div>
  );
}

function StatCard({ label, value, icon: Icon, color }: { label: string; value: string; icon: React.ComponentType<{ className?: string }>; color: string }) {
  const colorMap: Record<string, string> = {
    blue: 'bg-blue-500/20 text-blue-400',
    green: 'bg-green-500/20 text-green-400',
    yellow: 'bg-yellow-500/20 text-yellow-400',
    red: 'bg-red-500/20 text-red-400',
    purple: 'bg-purple-500/20 text-purple-400',
    pink: 'bg-pink-500/20 text-pink-400',
  };

  return (
    <div className="card p-4 text-center">
      <div className={`w-12 h-12 rounded-xl flex items-center justify-center mx-auto mb-3 ${colorMap[color] || colorMap.blue}`}>
        <Icon className="w-6 h-6" />
      </div>
      <p className="text-2xl font-bold mb-1">{value}</p>
      <p className="text-sm text-gray-500">{label}</p>
    </div>
  );
}

function DetailRow({ label, value }: { label: string; value: string }) {
  return (
    <div className="flex items-center justify-between py-2 px-3 bg-white/5 dark:bg-gray-800/50 rounded-xl">
      <span className="text-gray-400">{label}</span>
      <span className="font-mono font-medium">{value}</span>
    </div>
  );
}

function SettingCard({ title, description, children }: { title: string; description: string; children: React.ReactNode }) {
  return (
    <div className="card p-4">
      <div className="mb-3">
        <h4 className="font-medium">{title}</h4>
        <p className="text-sm text-gray-500">{description}</p>
      </div>
      {children}
    </div>
  );
}

function ActionButton({ label, description, icon: Icon, onClick, color = 'blue' }: { label: string; description: string; icon: React.ComponentType<{ className?: string }>; onClick: () => void; color?: string }) {
  const colorMap: Record<string, string> = {
    blue: 'bg-blue-500/20 text-blue-400 hover:bg-blue-500/30',
    green: 'bg-green-500/20 text-green-400 hover:bg-green-500/30',
    yellow: 'bg-yellow-500/20 text-yellow-400 hover:bg-yellow-500/30',
    red: 'bg-red-500/20 text-red-400 hover:bg-red-500/30',
    purple: 'bg-purple-500/20 text-purple-400 hover:bg-purple-500/30',
  };

  return (
    <button
      onClick={onClick}
      className={`card p-4 text-left group ${colorMap[color] || colorMap.blue} border border-transparent hover:border-white/10 transition-all`}
      whileTap={{ scale: 0.98 }}
    >
      <div className="flex items-start gap-3">
        <div className={`w-10 h-10 rounded-lg flex items-center justify-center flex-shrink-0 ${colorMap[color]?.replace('hover:bg', 'bg') || colorMap.blue.replace('hover:bg', 'bg')}`}>
          <Icon className="w-5 h-5" />
        </div>
        <div className="flex-1 min-w-0">
          <p className="font-medium group-hover:text-white transition-colors">{label}</p>
          <p className="text-sm text-gray-500">{description}</p>
        </div>
        <ExternalLink className="w-4 h-4 text-gray-500 group-hover:text-white transition-colors" />
      </div>
    </button>
  );
}

function AudioDeviceCard({ device }: { device: any }) {
  const [volume, setVolume] = useState(device.volume || 50);
  const [muted, setMuted] = useState(device.muted || false);

  const handleVolumeChange = (val: number) => {
    setVolume(val);
    invoke('set_audio_volume', { deviceId: device.id, volume: val }).catch(console.error);
  };

  const handleMuteToggle = () => {
    const newMuted = !muted;
    setMuted(newMuted);
    invoke('set_audio_mute', { deviceId: device.id, mute: newMuted }).catch(console.error);
  };

  const handleSetDefault = () => {
    invoke('set_default_audio_device', { deviceId: device.id, type: device.type }).catch(console.error);
  };

  return (
    <div className="card p-4 flex items-center gap-4">
      <div className={`w-12 h-12 rounded-lg flex items-center justify-center ${device.active ? 'bg-primary-500/20' : 'bg-gray-800/50'}`}>
        {device.icon || <Shield className={`w-6 h-6 ${device.active ? 'text-primary-500' : 'text-gray-500'}`} />}
      </div>
      <div className="flex-1 min-w-0">
        <div className="flex items-center gap-2">
          <p className="font-medium truncate">{device.name}</p>
          {device.active && <span className="badge badge-primary">Varsayılan</span>}
          {device.default && !device.active && <span className="badge badge-info">Sistem Varsayılanı</span>}
        </div>
        <p className="text-sm text-gray-500 truncate">{device.description}</p>
      </div>
      <div className="flex items-center gap-3">
        <button
          onClick={handleMuteToggle}
          className={`p-2 rounded-lg transition-colors ${muted ? 'bg-red-500/20 text-red-400' : 'bg-gray-800/50 text-gray-400 hover:text-white'}`}
        >
          {muted ? <Volume2 className="w-5 h-5" style={{ textDecoration: 'line-through' }} /> : <Volume2 className="w-5 h-5" />}
        </button>
        <input
          type="range"
          min="0"
          max="100"
          value={muted ? 0 : volume}
          onChange={e => handleVolumeChange(parseInt(e.target.value))}
          disabled={muted}
          className="w-32 accent-primary-500"
        />
        {!device.active && (
          <button
            onClick={handleSetDefault}
            className="btn-secondary text-sm"
          >
            Varsayılan Yap
          </button>
        )}
      </div>
    </div>
  );
}

function LoadingSkeleton({ count }: { count: number }) {
  return (
    <div className="space-y-4">
      {[...Array(count)].map((_, i) => (
        <motion.div
          key={i}
          className="card p-6 animate-pulse"
          initial={{ opacity: 0 }}
          animate={{ opacity: 1 }}
          transition={{ delay: i * 0.1 }}
        >
          <div className="h-6 bg-gray-800/50 rounded w-3/4 mb-4" />
          <div className="h-4 bg-gray-800/50 rounded w-1/2" />
        </motion.div>
      ))}
    </div>
  );
}

// Import missing icons
import { Database, Volume2, Moon, Download, Upload, Square, RefreshCw } from 'lucide-react';
import { useState } from 'react';