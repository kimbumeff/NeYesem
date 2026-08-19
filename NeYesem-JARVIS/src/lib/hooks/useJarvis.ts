import { create } from 'zustand';
import { persist } from 'zustand/middleware';
import { invoke } from '@tauri-apps/api/core';

export interface JarvisState {
  // Voice state
  isListening: boolean;
  isThinking: boolean;
  isSpeaking: boolean;
  hasError: boolean;
  voiceEnabled: boolean;

  // UI state
  sidebarOpen: boolean;
  commandPaletteOpen: boolean;
  currentView: 'chat' | 'system' | 'plugins' | 'audit' | 'settings';

  // System state
  systemInfo: SystemInfo | null;
  hardwareSnapshot: HardwareSnapshot | null;

  // Actions
  setListening: (listening: boolean) => void;
  setThinking: (thinking: boolean) => void;
  setSpeaking: (speaking: boolean) => void;
  setError: (error: boolean) => void;
  toggleVoice: () => void;
  setVoiceEnabled: (enabled: boolean) => void;
  toggleSidebar: () => void;
  setSidebarOpen: (open: boolean) => void;
  openCommandPalette: () => void;
  closeCommandPalette: () => void;
  setCurrentView: (view: JarvisState['currentView']) => void;
  setSystemInfo: (info: SystemInfo) => void;
  setHardwareSnapshot: (snapshot: HardwareSnapshot) => void;
  refreshSystemInfo: () => Promise<void>;
}

export interface SystemInfo {
  hostname: string;
  os: string;
  version: string;
  uptime: number;
}

export interface HardwareSnapshot {
  system: SystemInfo;
  cpus: CpuInfo[];
  memory: MemoryInfo;
  disks: DiskInfo[];
  networks: NetworkInfo[];
  gpus: GpuInfo[];
}

export interface CpuInfo {
  name: string;
  usage: number;
  temperature?: number;
}

export interface MemoryInfo {
  total: number;
  used: number;
  available: number;
  usagePercent: number;
}

export interface DiskInfo {
  name: string;
  mountPoint: string;
  total: number;
  used: number;
  available: number;
  usagePercent: number;
}

export interface NetworkInfo {
  name: string;
  ip: string;
  rx: number;
  tx: number;
}

export interface GpuInfo {
  name: string;
  usage: number;
  memoryUsed: number;
  memoryTotal: number;
  temperature: number;
}

export const useJarvis = create<JarvisState>()(
  persist(
    (set, get) => ({
      // Initial state
      isListening: false,
      isThinking: false,
      isSpeaking: false,
      hasError: false,
      voiceEnabled: true,
      sidebarOpen: true,
      commandPaletteOpen: false,
      currentView: 'chat',
      systemInfo: null,
      hardwareSnapshot: null,

      // Voice actions
      setListening: (isListening) => set({ isListening }),
      setThinking: (isThinking) => set({ isThinking }),
      setSpeaking: (isSpeaking) => set({ isSpeaking }),
      setError: (hasError) => set({ hasError }),
      toggleVoice: () => set((state) => ({ voiceEnabled: !state.voiceEnabled })),
      setVoiceEnabled: (voiceEnabled) => set({ voiceEnabled }),

      // UI actions
      toggleSidebar: () => set((state) => ({ sidebarOpen: !state.sidebarOpen })),
      setSidebarOpen: (sidebarOpen) => set({ sidebarOpen }),
      openCommandPalette: () => set({ commandPaletteOpen: true }),
      closeCommandPalette: () => set({ commandPaletteOpen: false }),
      setCurrentView: (currentView) => set({ currentView }),

      // System actions
      setSystemInfo: (systemInfo) => set({ systemInfo }),
      setHardwareSnapshot: (hardwareSnapshot) => set({ hardwareSnapshot }),

      refreshSystemInfo: async () => {
        try {
          const [systemInfo, hardwareSnapshot] = await Promise.all([
            invoke<SystemInfo>('get_system_info'),
            invoke<HardwareSnapshot>('get_hardware_snapshot'),
          ]);
          set({ systemInfo, hardwareSnapshot });
        } catch (error) {
          console.error('Failed to refresh system info:', error);
        }
      },
    }),
    {
      name: 'jarvis-store',
      partialize: (state) => ({
        voiceEnabled: state.voiceEnabled,
        sidebarOpen: state.sidebarOpen,
        currentView: state.currentView,
      }),
    }
  )
);

// Separate hook for audio visualization
export const useAudioVisualizer = () => {
  const [audioData, setAudioData] = React.useState<Float32Array | null>(null);

  React.useEffect(() => {
    // Would connect to Web Audio API for real-time visualization
    // For now, generate mock data for orb animation
    const interval = setInterval(() => {
      const data = new Float32Array(64);
      for (let i = 0; i < 64; i++) {
        data[i] = Math.random() * 0.5 + 0.1;
      }
      setAudioData(data);
    }, 100);

    return () => clearInterval(interval);
  }, []);

  return audioData;
};

// Need to import React for the hook above
import React from 'react';