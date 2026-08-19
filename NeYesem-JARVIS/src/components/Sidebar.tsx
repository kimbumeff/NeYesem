import React from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import {
  MessageSquare,
  Cpu,
  Puzzle,
  Shield,
  Settings,
  ChevronLeft,
  ChevronRight,
  Mic,
  Volume2,
  Bell,
  Search,
} from 'lucide-react';
import { useJarvis } from '../lib/hooks/useJarvis';

interface SidebarProps {
  isOpen: boolean;
  onClose: () => void;
}

const navItems = [
  { id: 'chat', label: 'Sohbet', icon: MessageSquare, description: 'Jarvis ile konuş' },
  { id: 'system', label: 'Sistem', icon: Cpu, description: 'Donanım ve sistem kontrolü' },
  { id: 'plugins', label: 'Eklentiler', icon: Puzzle, description: 'Eklenti yönetimi' },
  { id: 'audit', label: 'Denetim', icon: Shield, description: 'İşlem geçmişi ve güvenlik' },
  { id: 'settings', label: 'Ayarlar', icon: Settings, description: 'Yapılandırma' },
] as const;

export function Sidebar({ isOpen, onClose }: SidebarProps) {
  const { currentView, setCurrentView, voiceEnabled, setVoiceEnabled } = useJarvis();

  return (
    <motion.aside
      className={`sidebar ${!isOpen ? 'sidebar-collapsed' : ''}`}
      initial={{ x: isOpen ? 0 : -300 }}
      animate={{ x: isOpen ? 0 : -300 }}
      transition={{ type: 'spring', stiffness: 300, damping: 30 }}
    >
      <div className="flex flex-col h-full">
        {/* Header */}
        <div className="flex items-center justify-between h-16 px-4 border-b border-white/10 dark:border-gray-800/50">
          <AnimatePresence mode="wait">
            {isOpen && (
              <motion.div
                key="logo"
                initial={{ opacity: 0, x: -20 }}
                animate={{ opacity: 1, x: 0 }}
                transition={{ duration: 0.2, delay: 0.1 }}
                className="flex items-center gap-3"
              >
                <div className="w-8 h-8 rounded-xl bg-gradient-to-br from-primary-500 to-primary-700 flex items-center justify-center">
                  <Cpu className="w-5 h-5 text-white" />
                </div>
                <span className="font-bold text-lg text-primary-600 dark:text-primary-400">NeYesem</span>
              </motion.div>
            )}
          </AnimatePresence>

          <motion.button
            onClick={onClose}
            className="p-2 rounded-xl hover:bg-white/10 dark:hover:bg-gray-800/50 transition-colors"
            whileHover={{ scale: 1.1 }}
            whileTap={{ scale: 0.9 }}
            aria-label={isOpen ? 'Kenar çubuğunu gizle' : 'Kenar çubuğunu göster'}
          >
            {isOpen ? <ChevronLeft className="w-5 h-5 text-gray-500" /> : <ChevronRight className="w-5 h-5 text-gray-500" />}
          </motion.button>
        </div>

        {/* Navigation */}
        <nav className="flex-1 py-4 px-2 overflow-y-auto" role="navigation" aria-label="Ana navigasyon">
          <AnimatePresence mode="wait">
            {isOpen && (
              <motion.div
                key="nav"
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0 }}
                transition={{ duration: 0.15 }}
              >
                <ul className="space-y-1" role="list">
                  {navItems.map((item, index) => (
                    <NavItem
                      key={item.id}
                      item={item}
                      isActive={currentView === item.id}
                      onClick={() => setCurrentView(item.id)}
                      delay={index * 0.05}
                    />
                  ))}
                </ul>
              </motion.div>
            )}
          </AnimatePresence>
        </nav>

        {/* Bottom section - Voice controls & user */}
        <div className="p-4 border-t border-white/10 dark:border-gray-800/50">
          <AnimatePresence mode="wait">
            {isOpen && (
              <>
                {/* Voice toggle */}
                <motion.button
                  key="voice"
                  onClick={() => setVoiceEnabled(!voiceEnabled)}
                  className={`w-full flex items-center gap-3 px-3 py-3 rounded-xl transition-all duration-200 ${
                    voiceEnabled
                      ? 'bg-primary-500/20 text-primary-400 dark:text-primary-300 border border-primary-500/30'
                      : 'bg-gray-800/50 text-gray-500 dark:bg-gray-700/50 dark:text-gray-600 border border-gray-700/50'
                  }`}
                  whileHover={{ scale: 1.02 }}
                  whileTap={{ scale: 0.98 }}
                  initial={{ opacity: 0, y: 10 }}
                  animate={{ opacity: 1, y: 0 }}
                  transition={{ delay: 0.3 }}
                >
                  <div className="w-10 h-10 rounded-lg flex items-center justify-center flex-shrink-0"
                    style={{
                      background: voiceEnabled
                        ? 'linear-gradient(135deg, #3b82f6, #60a5fa)'
                        : 'linear-gradient(135deg, #6b7280, #9ca3af)',
                    }}
                  >
                    {voiceEnabled ? <Mic className="w-5 h-5 text-white" /> : <Volume2 className="w-5 h-5 text-white" />}
                  </div>
                  <div className="flex-1 text-left min-w-0">
                    <p className="font-medium text-sm truncate">{voiceEnabled ? 'Ses aktif' : 'Ses kapalı'}</p>
                    <p className="text-xs opacity-75 truncate">
                      {voiceEnabled ? 'Wake word: "Hey Jarvis"' : 'Tıkla ve konuş'}
                    </p>
                  </div>
                </motion.button>

                {/* Quick actions when collapsed */}
                <motion.div
                  key="quick-actions"
                  className="mt-4 space-y-2"
                  initial={{ opacity: 0 }}
                  animate={{ opacity: 1 }}
                  transition={{ delay: 0.4 }}
                >
                  <p className="px-3 text-xs font-semibold text-gray-500 dark:text-gray-400 uppercase tracking-wider">Hızlı İşlemler</p>
                  <QuickAction
                    icon={Search}
                    label="Komut Paleti"
                    shortcut="⌘K"
                    onClick={() => window.dispatchEvent(new CustomEvent('open-command-palette'))}
                  />
                  <QuickAction
                    icon=Bell
                    label="Bildirimler"
                    shortcut="⌘N"
                    onClick={() => setCurrentView('audit')}
                  />
                </motion.div>
              </>
            )}
          </AnimatePresence>

          {/* Collapsed tooltips */}
          <AnimatePresence mode="wait">
            {!isOpen && navItems.map((item) => (
              <motion.div
                key={item.id}
                className="relative group"
                initial={{ opacity: 0 }}
                animate={{ opacity: 1 }}
                exit={{ opacity: 0 }}
              >
                <button
                  onClick={() => setCurrentView(item.id)}
                  className={`w-full flex items-center justify-center py-3 rounded-xl transition-all duration-200 ${
                    currentView === item.id
                      ? 'bg-primary-500/30 text-primary-400'
                      : 'text-gray-500 hover:text-white hover:bg-white/10 dark:hover:bg-gray-800/50'
                  }`}
                  aria-label={item.label}
                >
                  <item.icon className="w-6 h-6" />
                </button>
                <div className="tooltip">
                  {item.label}
                </div>
              </motion.div>
            ))}
          </AnimatePresence>
        </div>
      </div>
    </motion.aside>
  );
}

interface NavItemProps {
  item: typeof navItems[0];
  isActive: boolean;
  onClick: () => void;
  delay: number;
}

function NavItem({ item, isActive, onClick, delay }: NavItemProps) {
  return (
    <motion.li
      initial={{ opacity: 0, x: -20 }}
      animate={{ opacity: 1, x: 0 }}
      transition={{ duration: 0.2, delay }}
    >
      <button
        onClick={onClick}
        className={`w-full flex items-center gap-3 px-3 py-3 rounded-xl transition-all duration-200 ${
          isActive
            ? 'bg-primary-500/20 text-primary-400 dark:text-primary-300 border border-primary-500/30'
            : 'text-gray-500 hover:text-white hover:bg-white/10 dark:hover:bg-gray-800/50'
        }`}
        whileHover={{ x: isActive ? 0 : 4 }}
        whileTap={{ scale: 0.98 }}
        aria-current={isActive ? 'page' : undefined}
      >
        <div className={`w-10 h-10 rounded-lg flex items-center justify-center flex-shrink-0 transition-colors ${
          isActive
            ? 'bg-primary-500 text-white'
            : 'bg-gray-800/50 text-gray-400 hover:bg-gray-700 dark:hover:bg-gray-700/50'
        }`}>
          <item.icon className="w-5 h-5" />
        </div>
        <span className="font-medium text-sm">{item.label}</span>
      </button>
      <div className="tooltip" style={{ marginTop: '-40px', marginLeft: '50px' }}>
        {item.description}
      </div>
    </motion.li>
  );
}

interface QuickActionProps {
  icon: React.ComponentType<{ className?: string }>;
  label: string;
  shortcut: string;
  onClick: () => void;
}

function QuickAction({ icon: Icon, label, shortcut, onClick }: QuickActionProps) {
  return (
    <button
      onClick={onClick}
      className="w-full flex items-center justify-between px-3 py-2.5 rounded-xl text-gray-400 hover:text-white hover:bg-white/10 dark:hover:bg-gray-800/50 transition-all duration-200"
      whileHover={{ x: 4 }}
      whileTap={{ scale: 0.98 }}
    >
      <div className="flex items-center gap-3">
        <Icon className="w-5 h-5" />
        <span className="font-medium text-sm">{label}</span>
      </div>
      <kbd className="px-2 py-0.5 bg-gray-800/50 dark:bg-gray-700/50 rounded text-xs text-gray-500 font-mono">
        {shortcut}
      </kbd>
    </button>
  );
}