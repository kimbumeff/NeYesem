import React, { useEffect, useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import {
  Shield, Search, Filter, Download, Upload, Trash2, RefreshCw,
  ChevronLeft, ChevronRight, ChevronDown, ChevronUp, Eye, FileText,
  AlertCircle, CheckCircle, XCircle, Info, Clock, User, Terminal,
  Database, Wrench, Key, Globe, Zap, Mic, Volume2, Brain
} from 'lucide-react';
import { invoke } from '@tauri-apps/api/core';

interface AuditEntry {
  id: string;
  timestamp: string;
  operation: string;
  category: string;
  tier: 'read' | 'write' | 'admin' | 'dangerous';
  status: 'success' | 'failure' | 'pending' | 'rolled_back';
  user: string;
  details: Record<string, any>;
  result?: string;
  error?: string;
  rollbackId?: string;
  durationMs: number;
  riskScore: number;
  tags: string[];
}

interface AuditStats {
  total: number;
  success: number;
  failure: number;
  rolledBack: number;
  pending: number;
  byCategory: Record<string, number>;
  byTier: Record<string, number>;
  avgDuration: number;
  topOperations: Array<{ operation: string; count: number }>;
}

const categories = [
  { id: 'all', label: 'Tümü', icon: Shield },
  { id: 'system', label: 'Sistem', icon: Wrench },
  { id: 'windows_update', label: 'Windows Güncelleme', icon: RefreshCw },
  { id: 'nvidia', label: 'NVIDIA', icon: Database },
  { id: 'drivers', label: 'Sürücüler', icon: Key },
  { id: 'processes', label: 'İşlemler', icon: Terminal },
  { id: 'services', label: 'Servisler', icon: Globe },
  { id: 'registry', label: 'Kayıt Defteri', icon: Key },
  { id: 'network', label: 'Ağ', icon: Globe },
  { id: 'power', label: 'Güç', icon: Zap },
  { id: 'audio', label: 'Ses', icon: Volume2 },
  { id: 'ai', label: 'AI/ML', icon: Brain },
  { id: 'voice', label: 'Sesli', icon: Mic },
  { id: 'memory', label: 'Hafıza', icon: Database },
  { id: 'filesystem', label: 'Dosya Sistemi', icon: FileText },
] as const;

const tierColors = {
  read: 'bg-blue-500/20 text-blue-400 border-blue-500/30',
  write: 'bg-yellow-500/20 text-yellow-400 border-yellow-500/30',
  admin: 'bg-orange-500/20 text-orange-400 border-orange-500/30',
  dangerous: 'bg-red-500/20 text-red-400 border-red-500/30',
};

const tierLabels = {
  read: 'Salt Okuma',
  write: 'Yazma',
  admin: 'Yönetici',
  dangerous: 'Tehlikeli',
};

const statusColors = {
  success: 'bg-green-500/20 text-green-400 border-green-500/30',
  failure: 'bg-red-500/20 text-red-400 border-red-500/30',
  pending: 'bg-blue-500/20 text-blue-400 border-blue-500/30',
  rolled_back: 'bg-purple-500/20 text-purple-400 border-purple-500/30',
};

const statusLabels = {
  success: 'Başarılı',
  failure: 'Başarısız',
  pending: 'Bekliyor',
  rolled_back: 'Geri Alındı',
};

const statusIcons = {
  success: CheckCircle,
  failure: XCircle,
  pending: Clock,
  rolled_back: ChevronLeft,
};

export function AuditLogPanel() {
  const [entries, setEntries] = useState<AuditEntry[]>([]);
  const [stats, setStats] = useState<AuditStats | null>(null);
  const [loading, setLoading] = useState(false);
  const [page, setPage] = useState(1);
  const [pageSize, setPageSize] = useState(50);
  const [totalPages, setTotalPages] = useState(1);
  const [selectedCategory, setSelectedCategory] = useState<string>('all');
  const [selectedTier, setSelectedTier] = useState<string>('all');
  const [selectedStatus, setSelectedStatus] = useState<string>('all');
  const [searchQuery, setSearchQuery] = useState('');
  const [dateFrom, setDateFrom] = useState('');
  const [dateTo, setDateTo] = useState('');
  const [expandedEntry, setExpandedEntry] = useState<string | null>(null);
  const [showFilters, setShowFilters] = useState(false);
  const [exporting, setExporting] = useState(false);
  const [selectedEntries, setSelectedEntries] = useState<string[]>([]);
  const [showRollbackConfirm, setShowRollbackConfirm] = useState<AuditEntry | null>(null);

  // Load data on mount and filter changes
  useEffect(() => {
    loadEntries();
    loadStats();
  }, [page, pageSize, selectedCategory, selectedTier, selectedStatus, searchQuery, dateFrom, dateTo]);

  const loadEntries = async () => {
    setLoading(true);
    try {
      const result = await invoke<{ entries: AuditEntry[]; total: number }>('query_audit_log', {
        filters: {
          category: selectedCategory === 'all' ? undefined : selectedCategory,
          tier: selectedTier === 'all' ? undefined : selectedTier as any,
          status: selectedStatus === 'all' ? undefined : selectedStatus as any,
          search: searchQuery || undefined,
          dateFrom: dateFrom || undefined,
          dateTo: dateTo || undefined,
        },
        page,
        pageSize,
      });
      setEntries(result.entries);
      setTotalPages(Math.ceil(result.total / pageSize));
    } catch (err) {
      console.error('Failed to load audit entries:', err);
    } finally {
      setLoading(false);
    }
  };

  const loadStats = async () => {
    try {
      const result = await invoke<AuditStats>('get_audit_stats');
      setStats(result);
    } catch (err) {
      console.error('Failed to load audit stats:', err);
    }
  };

  const handleExport = async (format: 'json' | 'csv' | 'jsonl') => {
    setExporting(true);
    try {
      const data = await invoke<string>('export_audit_log', {
        format,
        filters: {
          category: selectedCategory === 'all' ? undefined : selectedCategory,
          tier: selectedTier === 'all' ? undefined : selectedTier as any,
          status: selectedStatus === 'all' ? undefined : selectedStatus as any,
          search: searchQuery || undefined,
          dateFrom: dateFrom || undefined,
          dateTo: dateTo || undefined,
        },
      });
      const blob = new Blob([data], { type: format === 'csv' ? 'text/csv' : 'application/json' });
      const url = URL.createObjectURL(blob);
      const a = document.createElement('a');
      a.href = url;
      a.download = `audit-log-${new Date().toISOString().split('T')[0]}.${format}`;
      a.click();
      URL.revokeObjectURL(url);
    } catch (err) {
      console.error('Export failed:', err);
    } finally {
      setExporting(false);
    }
  };

  const handleRollback = async (entry: AuditEntry) => {
    if (!entry.rollbackId) return;
    if (!confirm(`"${entry.operation}" işlemini geri almak istediğinizden emin misiniz? Bu işlem tersine çevrilemez.`)) return;
    try {
      await invoke('rollback_operation', { rollbackId: entry.rollbackId });
      loadEntries();
      setShowRollbackConfirm(null);
    } catch (err) {
      console.error('Rollback failed:', err);
      alert('Geri alma başarısız: ' + (err as Error).message);
    }
  };

  const handleClearLogs = async () => {
    if (!confirm('Tüm denetim kayıtları silinecek. Bu işlem geri alınamaz! Emin misiniz?')) return;
    try {
      await invoke('clear_audit_log');
      loadEntries();
      loadStats();
    } catch (err) {
      console.error('Clear failed:', err);
    }
  };

  const toggleSelectEntry = (id: string) => {
    setSelectedEntries(prev => prev.includes(id) ? prev.filter(x => x !== id) : [...prev, id]);
  };

  const toggleSelectAll = () => {
    if (selectedEntries.length === entries.length) {
      setSelectedEntries([]);
    } else {
      setSelectedEntries(entries.map(e => e.id));
    }
  };

  const formatDate = (iso: string) => {
    const date = new Date(iso);
    return date.toLocaleString('tr-TR', {
      year: 'numeric',
      month: '2-digit',
      day: '2-digit',
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit',
    });
  };

  const formatDuration = (ms: number) => {
    if (ms < 1000) return `${ms}ms`;
    return `${(ms / 1000).toFixed(2)}s`;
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
          <h1 className="text-2xl font-bold text-gradient">Denetim Kayıtları</h1>
          <p className="text-gray-500 mt-1">Sistem işlemleri güvenlik denetimi ve geri alma</p>
        </div>
        <div className="flex items-center gap-3">
          <button onClick={() => handleExport('json')} disabled={exporting} className="btn-secondary" whileTap={{ scale: 0.95 }}>
            <Download className="w-4 h-4 mr-2" /> JSON
          </button>
          <button onClick={() => handleExport('csv')} disabled={exporting} className="btn-secondary" whileTap={{ scale: 0.95 }}>
            <FileText className="w-4 h-4 mr-2" /> CSV
          </button>
          <button onClick={() => handleExport('jsonl')} disabled={exporting} className="btn-secondary" whileTap={{ scale: 0.95 }}>
            <Download className="w-4 h-4 mr-2" /> JSONL
          </button>
          <button onClick={handleClearLogs} className="btn-danger" whileTap={{ scale: 0.95 }}>
            <Trash2 className="w-4 h-4 mr-2" /> Temizle
          </button>
          <button onClick={() => { loadEntries(); loadStats(); }} disabled={loading} className="btn-primary" whileTap={{ scale: 0.95 }}>
            <RefreshCw className={`w-4 h-4 mr-2 ${loading ? 'animate-spin' : ''}`} /> Yenile
          </button>
        </div>
      </motion.div>

      {/* Stats Cards */}
      <motion.div
        className="grid gap-4 grid-cols-2 md:grid-cols-4 lg:grid-cols-6"
        initial={{ opacity: 0, y: 10 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.1 }}
      >
        <StatCard label="Toplam" value={stats?.total || 0} icon={Shield} color="blue" />
        <StatCard label="Başarılı" value={stats?.success || 0} icon={CheckCircle} color="green" />
        <StatCard label="Başarısız" value={stats?.failure || 0} icon={XCircle} color="red" />
        <StatCard label="Geri Alındı" value={stats?.rolledBack || 0} icon={ChevronLeft} color="purple" />
        <StatCard label="Bekliyor" value={stats?.pending || 0} icon={Clock} color="yellow" />
        <StatCard label="Ort. Süre" value={stats?.avgDuration ? formatDuration(stats.avgDuration) : '—'} icon={Clock} color="blue" />
      </motion.div>

      {/* Filters */}
      <motion.div
        className={`
          glass rounded-2xl overflow-hidden transition-all duration-300
          ${showFilters ? 'max-h-96 opacity-100' : 'max-h-0 opacity-0 pointer-events-none'}
        `}
      >
        <div className="p-4 border-b border-white/10 dark:border-gray-800/50 flex items-center justify-between">
          <h3 className="font-semibold">Filtreler</h3>
          <button onClick={() => setShowFilters(!showFilters)} className="btn-ghost p-2" whileTap={{ scale: 0.95 }}>
            {showFilters ? <ChevronUp className="w-5 h-5" /> : <ChevronDown className="w-5 h-5" />}
          </button>
        </div>
        <div className="p-4 space-y-4">
          <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-4">
            {/* Search */}
            <div className="relative">
              <Search className="absolute left-4 top-1/2 -translate-y-1/2 w-5 h-5 text-gray-500" />
              <input
                type="text"
                value={searchQuery}
                onChange={e => setSearchQuery(e.target.value)}
                placeholder="İşlem, detay, hata ara..."
                className="input pl-12"
              />
            </div>

            {/* Category Filter */}
            <select
              value={selectedCategory}
              onChange={e => setSelectedCategory(e.target.value)}
              className="input"
            >
              {categories.map(cat => (
                <option key={cat.id} value={cat.id}>{cat.label}</option>
              ))}
            </select>

            {/* Tier Filter */}
            <select
              value={selectedTier}
              onChange={e => setSelectedTier(e.target.value)}
              className="input"
            >
              <option value="all">Tüm Seviyeler</option>
              <option value="read">Salt Okuma</option>
              <option value="write">Yazma</option>
              <option value="admin">Yönetici</option>
              <option value="dangerous">Tehlikeli</option>
            </select>

            {/* Status Filter */}
            <select
              value={selectedStatus}
              onChange={e => setSelectedStatus(e.target.value)}
              className="input"
            >
              <option value="all">Tüm Durumlar</option>
              <option value="success">Başarılı</option>
              <option value="failure">Başarısız</option>
              <option value="pending">Bekliyor</option>
              <option value="rolled_back">Geri Alındı</option>
            </select>
          </div>

          <div className="grid gap-4 md:grid-cols-2">
            <div>
              <label className="block text-sm font-medium mb-1">Başlangıç Tarihi</label>
              <input
                type="date"
                value={dateFrom}
                onChange={e => setDateFrom(e.target.value)}
                className="input"
              />
            </div>
            <div>
              <label className="block text-sm font-medium mb-1">Bitiş Tarihi</label>
              <input
                type="date"
                value={dateTo}
                onChange={e => setDateTo(e.target.value)}
                className="input"
              />
            </div>
          </div>
        </div>
      </motion.div>

      {/* Toggle Filters Button (when collapsed) */}
      {!showFilters && (
        <button
          onClick={() => setShowFilters(true)}
          className="btn-ghost w-full justify-center"
          whileTap={{ scale: 0.98 }}
        >
          <Filter className="w-4 h-4 mr-2" /> Filtreleri Göster
        </button>
      )}

      {/* Entries Table */}
      <motion.div
        className="glass-strong rounded-2xl overflow-hidden"
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 1, y: 0 }}
        transition={{ delay: 0.15 }}
      >
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead>
              <tr className="border-b border-white/10 dark:border-gray-800/50 bg-white/5 dark:bg-gray-800/50">
                <th className="px-4 py-3 text-left text-xs font-semibold text-gray-500 w-10">
                  <input
                    type="checkbox"
                    checked={selectedEntries.length === entries.length && entries.length > 0}
                    onChange={toggleSelectAll}
                    className="w-4 h-4 accent-primary-500 rounded"
                  />
                </th>
                <th className="px-4 py-3 text-left text-xs font-semibold text-gray-500">Zaman</th>
                <th className="px-4 py-3 text-left text-xs font-semibold text-gray-500">İşlem</th>
                <th className="px-4 py-3 text-left text-xs font-semibold text-gray-500 hidden md:table-cell">Kategori</th>
                <th className="px-4 py-3 text-left text-xs font-semibold text-gray-500 hidden lg:table-cell">Seviye</th>
                <th className="px-4 py-3 text-left text-xs font-semibold text-gray-500">Durum</th>
                <th className="px-4 py-3 text-left text-xs font-semibold text-gray-500 hidden lg:table-cell">Süre</th>
                <th className="px-4 py-3 text-left text-xs font-semibold text-gray-500">Risk</th>
                <th className="px-4 py-3 text-right text-xs font-semibold text-gray-500 w-32">İşlemler</th>
              </tr>
            </thead>
            <tbody>
              {entries.map((entry, index) => (
                <AuditRow
                  key={entry.id}
                  entry={entry}
                  index={index}
                  expanded={expandedEntry === entry.id}
                  onToggleExpand={() => setExpandedEntry(expandedEntry === entry.id ? null : entry.id)}
                  onSelect={toggleSelectEntry}
                  selected={selectedEntries.includes(entry.id)}
                  onRollback={handleRollback}
                />
              ))}
              {entries.length === 0 && (
                <tr>
                  <td colSpan={9} className="px-4 py-12 text-center text-gray-500">
                    {loading ? 'Yükleniyor...' : 'Kayıt bulunamadı'}
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>

        {/* Pagination */}
        <div className="px-4 py-3 border-t border-white/10 dark:border-gray-800/50 flex items-center justify-between">
          <div className="text-sm text-gray-500">
            Sayfa {page} / {totalPages} • Toplam {stats?.total || 0} kayıt
          </div>
          <div className="flex items-center gap-2">
            <select
              value={pageSize}
              onChange={e => { setPageSize(parseInt(e.target.value)); setPage(1); }}
              className="input w-auto text-sm py-1"
            >
              <option value={25}>25 / sayfa</option>
              <option value={50}>50 / sayfa</option>
              <option value={100}>100 / sayfa</option>
            </select>
            <button
              onClick={() => setPage(p => Math.max(1, p - 1))}
              disabled={page === 1 || loading}
              className="btn-ghost p-2"
              whileTap={{ scale: 0.95 }}
            >
              <ChevronLeft className="w-4 h-4" />
            </button>
            <button
              onClick={() => setPage(p => Math.min(totalPages, p + 1))}
              disabled={page === totalPages || loading}
              className="btn-ghost p-2"
              whileTap={{ scale: 0.95 }}
            >
              <ChevronRight className="w-4 h-4" />
            </button>
          </div>
        </div>
      </motion.div>

      {/* Expanded Entry Detail */}
      <AnimatePresence>
        {expandedEntry && entries.find(e => e.id === expandedEntry) && (
          <EntryDetailModal
            entry={entries.find(e => e.id === expandedEntry)!}
            onClose={() => setExpandedEntry(null)}
            onRollback={handleRollback}
          />
        )}
      </AnimatePresence>

      {/* Rollback Confirmation */}
      <AnimatePresence>
        {showRollbackConfirm && (
          <RollbackConfirmModal
            entry={showRollbackConfirm}
            onConfirm={() => handleRollback(showRollbackConfirm)}
            onCancel={() => setShowRollbackConfirm(null)}
          />
        )}
      </AnimatePresence>
    </div>
  );
}

// ===== Components =====

function StatCard({ label, value, icon: Icon, color }: { label: string; value: number | string; icon: React.ComponentType<{ className?: string }>; color: string }) {
  const colorMap: Record<string, string> = {
    blue: 'bg-blue-500/20 text-blue-400',
    green: 'bg-green-500/20 text-green-400',
    yellow: 'bg-yellow-500/20 text-yellow-400',
    red: 'bg-red-500/20 text-red-400',
    purple: 'bg-purple-500/20 text-purple-400',
  };
  return (
    <div className="card p-4 text-center">
      <div className={`w-10 h-10 rounded-xl flex items-center justify-center mx-auto mb-2 ${colorMap[color] || colorMap.blue}`}>
        <Icon className="w-5 h-5" />
      </div>
      <p className="text-xl font-bold">{value}</p>
      <p className="text-sm text-gray-500">{label}</p>
    </div>
  );
}

function AuditRow({ entry, index, expanded, onToggleExpand, onSelect, selected, onRollback }: {
  entry: AuditEntry;
  index: number;
  expanded: boolean;
  onToggleExpand: () => void;
  onSelect: (id: string) => void;
  selected: boolean;
  onRollback: (entry: AuditEntry) => void;
}) {
  const StatusIcon = statusIcons[entry.status];
  const tierColor = tierColors[entry.tier];
  const statusColor = statusColors[entry.status];

  return (
    <>
      <motion.tr
        className={`border-b border-white/5 dark:border-gray-800/50 hover:bg-white/5 dark:hover:bg-gray-800/50 ${selected ? 'bg-primary-500/10' : ''}`}
        initial={{ opacity: 0, x: -20 }}
        animate={{ opacity: 1, x: 0 }}
        transition={{ delay: index * 0.02 }}
        onClick={onToggleExpand}
      >
        <td className="px-4 py-3">
          <input
            type="checkbox"
            checked={selected}
            onChange={() => onSelect(entry.id)}
            onClick={e => e.stopPropagation()}
            className="w-4 h-4 accent-primary-500 rounded"
          />
        </td>
        <td className="px-4 py-3 text-sm font-mono text-gray-400">{formatDate(entry.timestamp)}</td>
        <td className="px-4 py-3">
          <p className="font-medium truncate max-w-xs">{entry.operation}</p>
          <p className="text-xs text-gray-500 truncate max-w-xs">{entry.details?.description || ''}</p>
        </td>
        <td className="px-4 py-3 hidden md:table-cell">
          <span className="px-2 py-0.5 text-xs bg-white/5 dark:bg-gray-800/50 rounded">{entry.category}</span>
        </td>
        <td className="px-4 py-3 hidden lg:table-cell">
          <span className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium ${tierColor} border`}>
            {tierLabels[entry.tier]}
          </span>
        </td>
        <td className="px-4 py-3">
          <span className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-xs font-medium ${statusColor} border`}>
            <StatusIcon className="w-3 h-3" />
            {statusLabels[entry.status]}
          </span>
        </td>
        <td className="px-4 py-3 hidden lg:table-cell text-sm text-gray-500 font-mono">
          {(entry.durationMs / 1000).toFixed(2)}s
        </td>
        <td className="px-4 py-3">
          <div className="flex items-center gap-2">
            <div className="w-16 h-2 bg-gray-800 rounded-full overflow-hidden">
              <motion.div
                className="h-full bg-red-500"
                initial={{ width: 0 }}
                animate={{ width: `${Math.min(100, entry.riskScore)}%` }}
                transition={{ duration: 0.3 }}
              />
            </div>
            <span className="text-xs font-mono text-gray-500">{entry.riskScore}</span>
          </div>
        </td>
        <td className="px-4 py-3 text-right">
          <div className="flex items-center justify-end gap-1">
            {entry.status === 'success' && entry.rollbackId && (
              <button
                onClick={e => { e.stopPropagation(); onRollback(entry); }}
                className="btn-ghost p-1.5 text-purple-500 hover:bg-purple-500/10"
                whileTap={{ scale: 0.95 }}
                title="Geri Al"
              >
                <ChevronLeft className="w-4 h-4" />
              </button>
            )}
            <button
              onClick={e => { e.stopPropagation(); onToggleExpand(); }}
              className="btn-ghost p-1.5"
              whileTap={{ scale: 0.95 }}
              title="Detaylar"
            >
              {expanded ? <ChevronUp className="w-4 h-4" /> : <ChevronDown className="w-4 h-4" />}
            </button>
          </div>
        </td>
      </motion.tr>

      {/* Expanded Row */}
      <AnimatePresence>
        {expanded && (
          <motion.tr
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
          >
            <td colSpan={9} className="p-0">
              <div className="px-4 pb-4 bg-white/5 dark:bg-gray-800/50 border-t border-white/5 dark:border-gray-800/50">
                <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-4 p-4">
                  <DetailField label="İşlem ID" value={entry.id} />
                  <DetailField label="Kullanıcı" value={entry.user} />
                  <DetailField label="Kategori" value={entry.category} />
                  <DetailField label="Seviye" value={tierLabels[entry.tier]} />
                  <DetailField label="Durum" value={statusLabels[entry.status]} />
                  <DetailField label="Süre" value={`${(entry.durationMs / 1000).toFixed(2)}s`} />
                  <DetailField label="Risk Skoru" value={entry.riskScore.toString()} />
                  <DetailField label="Etiketler" value={entry.tags.join(', ') || '—'} />
                </div>

                <div className="border-t border-white/10 dark:border-gray-800/50 mt-4 pt-4">
                  <h4 className="font-medium mb-2">Detaylar (JSON)</h4>
                  <pre className="bg-gray-900/50 p-4 rounded-xl text-xs overflow-x-auto max-h-64">
                    {JSON.stringify(entry.details, null, 2)}
                  </pre>
                </div>

                {entry.result && (
                  <div className="border-t border-white/10 dark:border-gray-800/50 mt-4 pt-4">
                    <h4 className="font-medium mb-2">Sonuç</h4>
                    <pre className="bg-gray-900/50 p-4 rounded-xl text-xs overflow-x-auto max-h-48">
                      {entry.result}
                    </pre>
                  </div>
                )}

                {entry.error && (
                  <div className="border-t border-white/10 dark:border-gray-800/50 mt-4 pt-4">
                    <h4 className="font-medium mb-2 text-red-500">Hata</h4>
                    <pre className="bg-red-500/10 p-4 rounded-xl text-xs overflow-x-auto max-h-48 text-red-400">
                      {entry.error}
                    </pre>
                  </div>
                )}
              </div>
            </td>
          </motion.tr>
        )}
      </AnimatePresence>
    </>
  );
}

function DetailField({ label, value }: { label: string; value: string }) {
  return (
    <div>
      <p className="text-xs text-gray-500 mb-1">{label}</p>
      <p className="font-mono text-sm text-gray-200 break-all">{value}</p>
    </div>
  );
}

function EntryDetailModal({ entry, onClose, onRollback }: { entry: AuditEntry; onClose: () => void; onRollback: (entry: AuditEntry) => void }) {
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
        className="relative glass-strong rounded-2xl w-full max-w-3xl max-h-[80vh] flex flex-col"
        initial={{ opacity: 0, scale: 0.95, y: 20 }}
        animate={{ opacity: 1, scale: 1, y: 0 }}
        exit={{ opacity: 0, scale: 0.95, y: 20 }}
        onClick={e => e.stopPropagation()}
      >
        <div className="p-6 border-b border-white/10 dark:border-gray-800/50 flex items-center justify-between">
          <div>
            <h2 className="text-lg font-bold">{entry.operation}</h2>
            <p className="text-sm text-gray-500">{formatDate(entry.timestamp)} • {entry.id}</p>
          </div>
          <button onClick={onClose} className="btn-ghost p-2" whileTap={{ scale: 0.95 }}>
            <X className="w-5 h-5" />
          </button>
        </div>
        <div className="flex-1 overflow-y-auto p-6 space-y-6">
          {/* Summary Grid */}
          <div className="grid gap-4 md:grid-cols-4">
            <DetailCard label="Kategori" value={entry.category} icon={Database} />
            <DetailCard label="Seviye" value={tierLabels[entry.tier]} icon={Shield} color={Object.values(tierColors)[Object.keys(tierColors).indexOf(entry.tier)]} />
            <DetailCard label="Durum" value={statusLabels[entry.status]} icon={statusIcons[entry.status]} color={Object.values(statusColors)[Object.keys(statusColors).indexOf(entry.status)]} />
            <DetailCard label="Risk Skoru" value={entry.riskScore.toString()} icon={AlertCircle} color="bg-red-500/20 text-red-400" />
          </div>

          {/* Details JSON */}
          <div>
            <h4 className="font-medium mb-2">İşlem Detayları</h4>
            <pre className="bg-gray-900/50 p-4 rounded-xl text-xs overflow-x-auto max-h-64">
              {JSON.stringify(entry.details, null, 2)}
            </pre>
          </div>

          {entry.result && (
            <div>
              <h4 className="font-medium mb-2">Sonuç</h4>
              <pre className="bg-gray-900/50 p-4 rounded-xl text-xs overflow-x-auto max-h-48">
                {entry.result}
              </pre>
            </div>
          )}

          {entry.error && (
            <div>
              <h4 className="font-medium mb-2 text-red-500">Hata Detayı</h4>
              <pre className="bg-red-500/10 p-4 rounded-xl text-xs overflow-x-auto max-h-48 text-red-400">
                {entry.error}
              </pre>
            </div>
          )}

          {entry.rollbackId && entry.status === 'success' && (
            <div className="pt-4 border-t border-white/10 dark:border-gray-800/50 flex justify-end">
              <button
                onClick={() => onRollback(entry)}
                className="btn-danger"
                whileTap={{ scale: 0.98 }}
              >
                <ChevronLeft className="w-4 h-4 mr-2" />
                Bu İşlemi Geri Al
              </button>
            </div>
          )}
        </div>
      </motion.div>
    </motion.div>
  );
}

function DetailCard({ label, value, icon: Icon, color }: { label: string; value: string; icon: React.ComponentType<{ className?: string }>; color?: string }) {
  return (
    <div className="card p-4">
      <div className="flex items-center gap-2 mb-2">
        <div className={`w-8 h-8 rounded-lg flex items-center justify-center ${color || 'bg-primary-500/20 text-primary-500'}`}>
          <Icon className="w-4 h-4" />
        </div>
        <span className="text-xs text-gray-500">{label}</span>
      </div>
      <p className="font-medium text-sm truncate">{value}</p>
    </div>
  );
}

function RollbackConfirmModal({ entry, onConfirm, onCancel }: { entry: AuditEntry; onConfirm: () => void; onCancel: () => void }) {
  return (
    <motion.div
      className="fixed inset-0 z-50 flex items-center justify-center p-4"
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      onClick={onCancel}
    >
      <div className="absolute inset-0 bg-black/70 backdrop-blur-sm" />
      <motion.div
        className="relative glass-strong rounded-2xl w-full max-w-md"
        initial={{ opacity: 0, scale: 0.9, y: 20 }}
        animate={{ opacity: 1, scale: 1, y: 0 }}
        exit={{ opacity: 0, scale: 0.9, y: 20 }}
        onClick={e => e.stopPropagation()}
      >
        <div className="p-6 text-center">
          <AlertCircle className="w-12 h-12 mx-auto text-orange-500 mb-4" />
          <h2 className="text-xl font-bold mb-2">İşlemi Geri Al</h2>
          <p className="text-gray-400 mb-4">
            "<strong>{entry.operation}</strong>" işlemini geri almak üzeresiniz.
            Bu işlem <strong>tersine çevrilemez</strong>.
          </p>
          <div className="card p-4 text-left mb-4">
            <p className="text-sm text-gray-500 mb-1">Kategori: {entry.category}</p>
            <p className="text-sm text-gray-500 mb-1">Zaman: {formatDate(entry.timestamp)}</p>
            <p className="text-sm text-gray-500">Rollback ID: <span className="font-mono">{entry.rollbackId}</span></p>
          </div>
          <div className="flex gap-3">
            <button onClick={onCancel} className="btn-secondary flex-1" whileTap={{ scale: 0.95 }}>İptal</button>
            <button onClick={onConfirm} className="btn-danger flex-1" whileTap={{ scale: 0.95 }}>
              <AlertCircle className="w-4 h-4 mr-2" /> Evet, Geri Al
            </button>
          </div>
        </div>
      </motion.div>
    </motion.div>
  );
}

// Import missing imports at top
import { formatDate } from './utils'; // We'll inline it instead

// Inline formatDate for the components that need it
function formatDate(iso: string) {
  const date = new Date(iso);
  return date.toLocaleString('tr-TR', {
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
    hour: '2-digit',
    minute: '2-digit',
    second: '2-digit',
  });
}