import React, { useEffect, useState } from 'react';
import { Routes, Route, Navigate } from 'react-router-dom';
import { useJarvis } from './lib/hooks/useJarvis';
import { Sidebar } from './components/Sidebar';
import { JarvisOrb } from './components/JarvisOrb';
import { CommandPalette } from './components/CommandPalette';
import { ChatPanel } from './features/chat/ChatPanel';
import { SystemPanel } from './features/system-control/SystemPanel';
import { SettingsPanel } from './features/settings/SettingsPanel';
import { PluginManagerPanel } from './features/plugins/PluginManagerPanel';
import { AuditLogPanel } from './features/audit/AuditLogPanel';
import { Toaster } from 'sonner';

function AppContent() {
  const { isListening, isThinking, isSpeaking, hasError, sidebarOpen, toggleSidebar, setSidebarOpen } = useJarvis();

  return (
    <div className="min-h-screen bg-background-light dark:bg-background-dark">
      {/* Background pattern */}
      <div className="fixed inset-0 bg-food-pattern opacity-5 pointer-events-none" />

      {/* Sidebar */}
      <Sidebar
        isOpen={sidebarOpen}
        onClose={() => setSidebarOpen(false)}
      />

      {/* Main content area */}
      <main className={`transition-all duration-300 ${sidebarOpen ? 'ml-64' : 'ml-16'}`}>
        <div className="p-6 md:p-8">
          <Routes>
            <Route path="/" element={<Navigate to="/chat" replace />} />
            <Route path="/chat" element={<ChatPanel />} />
            <Route path="/system" element={<SystemPanel />} />
            <Route path="/plugins" element={<PluginManagerPanel />} />
            <Route path="/audit" element={<AuditLogPanel />} />
            <Route path="/settings" element={<SettingsPanel />} />
          </Routes>
        </div>
      </main>

      {/* Jarvis Orb - always visible */}
      <JarvisOrb
        state={hasError ? 'error' : isListening ? 'listening' : isThinking ? 'thinking' : isSpeaking ? 'speaking' : 'idle'}
        onClick={() => setSidebarOpen(!sidebarOpen)}
      />

      {/* Command Palette */}
      <CommandPalette />

      {/* Global keyboard shortcut handler */}
      <GlobalShortcuts />
    </div>
  );
}

function GlobalShortcuts() {
  const { toggleVoice, openCommandPalette } = useJarvis();

  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      // Ctrl+Space: Toggle voice
      if (e.ctrlKey && e.code === 'Space') {
        e.preventDefault();
        toggleVoice();
      }
      // Cmd/Ctrl+K: Command palette
      if ((e.metaKey || e.ctrlKey) && e.key === 'k') {
        e.preventDefault();
        openCommandPalette();
      }
      // Escape: Close sidebars/palettes
      if (e.key === 'Escape') {
        // Handled by individual components
      }
    };

    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [toggleVoice, openCommandPalette]);

  return null;
}

export default function App() {
  return (
    <AppContent />
  );
}