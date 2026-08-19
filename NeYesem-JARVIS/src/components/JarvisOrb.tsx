import React, { useEffect, useRef } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { Mic, Brain, Volume2, AlertCircle, ChevronLeft, ChevronRight } from 'lucide-react';
import { useJarvis } from '../lib/hooks/useJarvis';

type OrbState = 'idle' | 'listening' | 'thinking' | 'speaking' | 'error';

interface JarvisOrbProps {
  state: OrbState;
  onClick: () => void;
}

export function JarvisOrb({ state, onClick }: JarvisOrbProps) {
  const { sidebarOpen } = useJarvis();
  const orbRef = useRef<HTMLDivElement>(null);
  const [ringPhase, setRingPhase] = React.useState(0);

  // Animate ring phase
  useEffect(() => {
    if (state === 'listening' || state === 'speaking') {
      const interval = setInterval(() => {
        setRingPhase((prev) => (prev + 0.1) % (Math.PI * 2));
      }, 50);
      return () => clearInterval(interval);
    }
  }, [state]);

  const getOrbClasses = () => {
    const base = 'jarvis-orb relative';
    switch (state) {
      case 'listening': return `${base} jarvis-orb-listening`;
      case 'thinking': return `${base} jarvis-orb-thinking`;
      case 'speaking': return `${base} jarvis-orb-speaking`;
      case 'error': return `${base} jarvis-orb-error`;
      default: return `${base} jarvis-orb-idle`;
    }
  };

  const getIcon = () => {
    switch (state) {
      case 'listening': return <Mic className="w-8 h-8 text-white" />;
      case 'thinking': return <Brain className="w-8 h-8 text-white animate-spin-slow" />;
      case 'speaking': return <Volume2 className="w-8 h-8 text-white" />;
      case 'error': return <AlertCircle className="w-8 h-8 text-white" />;
      default: return (
        <svg className="w-8 h-8 text-white" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
          <circle cx="12" cy="12" r="10" />
          <path d="M12 6v6l4 2" />
        </svg>
      );
    }
  };

  const getStateLabel = () => {
    switch (state) {
      case 'listening': return 'Dinliyor...';
      case 'thinking': return 'Düşünüyor...';
      case 'speaking': return 'Konuşuyor...';
      case 'error': return 'Hata';
      default: return 'Hazır';
    }
  };

  return (
    <motion.div
      ref={orbRef}
      className={getOrbClasses()}
      onClick={onClick}
      whileHover={{ scale: state === 'idle' ? 1.05 : 1 }}
      whileTap={{ scale: 0.95 }}
      animate={{
        rotate: state === 'thinking' ? 360 : 0,
      }}
      transition={{
        rotate: { duration: 2, repeat: Infinity, ease: 'linear' },
      }}
      style={{ cursor: 'pointer' }}
    >
      {/* Outer glow rings for listening/speaking */}
      <AnimatePresence mode="wait">
        {(state === 'listening' || state === 'speaking') && (
          <>
            <motion.div
              className="absolute inset-0 rounded-full border-2"
              style={{
                borderColor: state === 'listening' ? 'rgba(59, 130, 246, 0.6)' : 'rgba(34, 197, 94, 0.6)',
              }}
              initial={{ scale: 1, opacity: 0.6 }}
              animate={{ scale: 1.5, opacity: 0 }}
              transition={{ duration: 1.5, repeat: Infinity, ease: 'easeOut' }}
            />
            <motion.div
              className="absolute inset-0 rounded-full border-2"
              style={{
                borderColor: state === 'listening' ? 'rgba(59, 130, 246, 0.4)' : 'rgba(34, 197, 94, 0.4)',
              }}
              initial={{ scale: 1.2, opacity: 0.4 }}
              animate={{ scale: 1.8, opacity: 0 }}
              transition={{ duration: 1.5, repeat: Infinity, delay: 0.3, ease: 'easeOut' }}
            />
            <motion.div
              className="absolute inset-0 rounded-full border-2"
              style={{
                borderColor: state === 'listening' ? 'rgba(59, 130, 246, 0.2)' : 'rgba(34, 197, 94, 0.2)',
              }}
              initial={{ scale: 1.4, opacity: 0.2 }}
              animate={{ scale: 2.2, opacity: 0 }}
              transition={{ duration: 1.5, repeat: Infinity, delay: 0.6, ease: 'easeOut' }}
            />
          </>
        )}
      </AnimatePresence>

      {/* Main orb content */}
      <div className="absolute inset-0 flex items-center justify-center">
        {getIcon()}
      </div>

      {/* State indicator dot */}
      <motion.div
        className="absolute -bottom-1 -right-1 w-5 h-5 rounded-full border-4 border-background-light dark:border-background-dark"
        style={{
          backgroundColor:
            state === 'listening' ? '#3b82f6' :
            state === 'speaking' ? '#22c55e' :
            state === 'thinking' ? '#f59e0b' :
            state === 'error' ? '#ef4444' :
            '#22c55e',
        }}
        animate={{
          scale: ['idle', 'speaking'].includes(state) ? [1, 1.2, 1] : 1,
        }}
        transition={{ duration: 1, repeat: ['idle', 'speaking'].includes(state) ? Infinity : 0 }}
      />

      {/* Tooltip / State label */}
      <div className="absolute bottom-full left-1/2 -translate-x-1/2 mb-3 px-3 py-1.5 bg-gray-900 dark:bg-gray-100 text-white dark:text-gray-900 text-sm font-medium rounded-lg whitespace-nowrap opacity-0 group-hover:opacity-100 transition-opacity duration-200 pointer-events-none">
        {getStateLabel()}
        <div className="absolute top-full left-1/2 -translate-x-1/2 w-0 h-0 border-4 border-transparent border-t-gray-900 dark:border-t-gray-100" />
      </div>

      {/* Sidebar toggle hint */}
      <div className={`absolute ${sidebarOpen ? 'right-full' : 'left-full'} top-1/2 -translate-y-1/2 mx-3 px-3 py-1.5 bg-primary-500 text-white text-sm font-medium rounded-lg opacity-0 group-hover:opacity-100 transition-all duration-200 pointer-events-none whitespace-nowrap`}>
        {sidebarOpen ? (
          <>
            <ChevronLeft className="inline w-4 h-4 mr-1" /> Gizle
          </>
        ) : (
          <>
            Aç <ChevronRight className="inline w-4 h-4 ml-1" />
          </>
        )}
        <div
          className={`absolute top-1/2 -translate-y-1/2 ${sidebarOpen ? 'left-full' : 'right-full'} w-0 h-0 border-4 border-transparent`}
          style={{
            borderColor: sidebarOpen ? 'transparent transparent transparent #dc6821' : 'transparent #dc6821 transparent transparent',
          }}
        />
      </div>

      {/* Ring visualization when listening/speaking */}
      {state === 'listening' && (
        <svg className="absolute inset-0 -m-2" viewBox="0 0 160 160">
          <defs>
            <filter id="glow">
              <feGaussianBlur stdDeviation="3" result="coloredBlur" />
              <feMerge>
                <feMergeNode in="coloredBlur" />
                <feMergeNode in="SourceGraphic" />
              </feMerge>
            </filter>
          </defs>
          <circle
            cx="80"
            cy="80"
            r="70"
            fill="none"
            stroke="url(#listeningGradient)"
            strokeWidth="3"
            strokeDasharray="100, 100"
            strokeDashoffset={ringPhase * 100}
            style={{ filter: 'url(#glow)' }}
          >
            <animateTransform
              attributeName="transform"
              type="rotate"
              from="0 80 80"
              to="360 80 80"
              dur="4s"
              repeatCount="indefinite"
            />
          </circle>
          <defs>
            <linearGradient id="listeningGradient" x1="0%" y1="0%" x2="100%" y2="0%">
              <stop offset="0%" stopColor="#3b82f6" stopOpacity="0.8" />
              <stop offset="50%" stopColor="#60a5fa" stopOpacity="0.4" />
              <stop offset="100%" stopColor="#3b82f6" stopOpacity="0" />
            </linearGradient>
          </defs>
        </svg>
      )}

      {state === 'speaking' && (
        <svg className="absolute inset-0 -m-2" viewBox="0 0 160 160">
          <defs>
            <filter id="speakGlow">
              <feGaussianBlur stdDeviation="4" result="coloredBlur" />
              <feMerge>
                <feMergeNode in="coloredBlur" />
                <feMergeNode in="SourceGraphic" />
              </feMerge>
            </filter>
          </defs>
          <circle
            cx="80"
            cy="80"
            r="65"
            fill="none"
            stroke="url(#speakGradient)"
            strokeWidth="4"
            strokeDasharray="80, 40"
            strokeDashoffset={ringPhase * 80}
            style={{ filter: 'url(#speakGlow)' }}
          >
            <animateTransform
              attributeName="transform"
              type="rotate"
              from="0 80 80"
              to="360 80 80"
              dur="1s"
              repeatCount="indefinite"
            />
          </circle>
          <defs>
            <linearGradient id="speakGradient" x1="0%" y1="0%" x2="100%" y2="0%">
              <stop offset="0%" stopColor="#22c55e" stopOpacity="0.9" />
              <stop offset="50%" stopColor="#4ade80" stopOpacity="0.5" />
              <stop offset="100%" stopColor="#22c55e" stopOpacity="0" />
            </linearGradient>
          </defs>
        </svg>
      )}
    </motion.div>
  );
}