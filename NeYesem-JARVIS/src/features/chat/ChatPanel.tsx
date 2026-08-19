import React, { useEffect, useRef, useState } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { Send, Mic, MicOff, Copy, Check, Loader2, Trash2, Edit, Flag, Smile } from 'lucide-react';
import { useJarvis } from '../../lib/hooks/useJarvis';
import { invoke } from '@tauri-apps/api/core';

interface Message {
  id: string;
  role: 'user' | 'assistant' | 'system';
  content: string;
  timestamp: Date;
  isStreaming?: boolean;
  model?: string;
  tokens?: number;
}

export function ChatPanel() {
  const { isListening, isThinking, isSpeaking, hasError, setListening, setThinking, setSpeaking, setError } = useJarvis();
  const [messages, setMessages] = useState<Message[]>([]);
  const [input, setInput] = useState('');
  const [isComposing, setIsComposing] = useState(false);
  const [showEmojiPicker, setShowEmojiPicker] = useState(false);
  const messagesEndRef = useRef<HTMLDivElement>(null);
  const textareaRef = useRef<HTMLTextAreaElement>(null);
  const [abortController, setAbortController] = useState<AbortController | null>(null);

  // Auto-scroll to bottom
  useEffect(() => {
    messagesEndRef.current?.scrollIntoView({ behavior: 'smooth' });
  }, [messages]);

  // Load initial greeting
  useEffect(() => {
    if (messages.length === 0) {
      setMessages([{
        id: 'welcome',
        role: 'assistant',
        content: `Merhaba! Ben **NeYesem Jarvis**, yerel asistanınız. 🤖

Size nasıl yardımcı olabilirim?

**Yapabileceklerim:**
- 🖥️ **Sistem Kontrolü**: Windows güncelleme, NVIDIA ayarları, sürücüler, servisler, işlemler
- 🌐 **Ağ Yönetimi**: IP, DNS, firewall, bağlantı testi
- ⚡ **Güç Yönetimi**: Güç planları, uyku, hibernate, zamanlı kapanış
- 🔊 **Ses Kontrolü**: Cihazları değiştir, seviye ayarla
- 🧠 **AI Sohbet**: Yerel (LM Studio/Ollama) ve bulut modelleriyle konuş
- 🎤 **Sesli Komut**: "Hey Jarvis" wake word ile ellersiz kontrol
- 📝 **Hafıza**: Konuşma geçmişi, vektör arama, bilgi tabanı

**Hızlı Başlangıç:**
- \`⌘K\` - Komut paleti
- \`Ctrl+Space\` - Sesli kontrol aç/kapat
- Tıkla ve konuş butonuna basarak başlayın!

Ne yapmak istersiniz?`,
        timestamp: new Date(),
      }]);
    }
  }, []);

  const handleSend = async (e?: React.FormEvent) => {
    e?.preventDefault();
    if (!input.trim() && !isComposing) return;

    const userMessage: Message = {
      id: `msg-${Date.now()}`,
      role: 'user',
      content: input.trim(),
      timestamp: new Date(),
    };

    setMessages(prev => [...prev, userMessage]);
    const userInput = input.trim();
    setInput('');
    setIsComposing(false);
    setShowEmojiPicker(false);

    // Add assistant placeholder
    const assistantId = `msg-${Date.now() + 1}`;
    const assistantMessage: Message = {
      id: assistantId,
      role: 'assistant',
      content: '',
      timestamp: new Date(),
      isStreaming: true,
    };
    setMessages(prev => [...prev, assistantMessage]);

    setThinking(true);
    setError(false);

    const controller = new AbortController();
    setAbortController(controller);

    try {
      // Stream response from backend
      const response = await invoke<string>('send_message', {
        message: userInput,
        stream: true,
      });

      // For now, simulate streaming - replace with actual streaming later
      setMessages(prev => prev.map(msg =>
        msg.id === assistantId
          ? { ...msg, content: response, isStreaming: false, model: 'local', tokens: response.length / 4 }
          : msg
      ));

      // Auto-speak if voice enabled
      const { voiceEnabled } = useJarvis.getState();
      if (voiceEnabled) {
        setSpeaking(true);
        await invoke('speak_text', { text: response });
        setSpeaking(false);
      }
    } catch (err) {
      console.error('Chat error:', err);
      setError(true);
      setMessages(prev => prev.map(msg =>
        msg.id === assistantId
          ? { ...msg, content: '❌ Üzgünüm, bir hata oluştu. Lütfen tekrar deneyin.', isStreaming: false }
          : msg
      ));
    } finally {
      setThinking(false);
      setAbortController(null);
    }
  };

  const handleKeyDown = (e: React.KeyboardEvent) => {
    if (e.key === 'Enter' && !e.shiftKey && !isComposing) {
      e.preventDefault();
      handleSend();
    }
  };

  const handleCompositionStart = () => setIsComposing(true);
  const handleCompositionEnd = (e: React.CompositionEvent) => {
    setIsComposing(false);
    if ((e as any).data) {
      setInput(prev => prev + (e as any).data);
    }
  };

  const handleVoiceInput = async () => {
    setListening(true);
    try {
      const text = await invoke<string>('start_voice_input');
      if (text) {
        setInput(text);
      }
    } catch (err) {
      console.error('Voice input error:', err);
    } finally {
      setListening(false);
    }
  };

  const copyMessage = async (content: string) => {
    await navigator.clipboard.writeText(content);
    // Show toast - would use sonner
  };

  const deleteMessage = (id: string) => {
    setMessages(prev => prev.filter(msg => msg.id !== id));
  };

  const clearChat = () => {
    setMessages([]);
  };

  return (
    <div className="flex flex-col h-full max-w-4xl mx-auto">
      {/* Header */}
      <div className="flex items-center justify-between p-4 border-b border-white/10 dark:border-gray-800/50">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 rounded-xl bg-gradient-to-br from-primary-500 to-primary-700 flex items-center justify-center">
            <MessageSquare className="w-5 h-5 text-white" />
          </div>
          <div>
            <h1 className="font-bold text-lg">NeYesem Jarvis</h1>
            <p className="text-xs text-gray-500">Yerel AI Asistan</p>
          </div>
        </div>

        <div className="flex items-center gap-2">
          {/* Model indicator */}
          <div className="flex items-center gap-1.5 px-3 py-1 bg-white/5 dark:bg-gray-800/50 rounded-lg">
            <div className="w-2 h-2 rounded-full bg-green-500 animate-pulse" />
            <span className="text-xs font-medium text-gray-300">Yerel Model</span>
          </div>

          {/* Clear chat */}
          <button
            onClick={clearChat}
            className="p-2 rounded-xl hover:bg-white/10 dark:hover:bg-gray-800/50 transition-colors"
            whileHover={{ scale: 1.1 }}
            aria-label="Sohbeti temizle"
          >
            <Trash2 className="w-5 h-5 text-gray-500" />
          </button>
        </div>
      </div>

      {/* Messages */}
      <div className="flex-1 overflow-y-auto p-4 space-y-4" role="log" aria-live="polite">
        <AnimatePresence mode="popLayout">
          {messages.map((message, index) => (
            <MessageBubble
              key={message.id}
              message={message}
              index={index}
              onCopy={copyMessage}
              onDelete={deleteMessage}
            />
          ))}
          <div ref={messagesEndRef} />
        </AnimatePresence>

        {/* Typing indicator */}
        {isThinking && (
          <motion.div
            className="flex items-center gap-2 px-4 py-2"
            initial={{ opacity: 0, y: 10 }}
            animate={{ opacity: 1, y: 0 }}
          >
            <div className="w-8 h-8 rounded-full bg-gradient-to-br from-yellow-500 to-orange-500 flex items-center justify-center flex-shrink-0">
              <Loader2 className="w-4 h-4 text-white animate-spin" />
            </div>
            <div className="flex gap-1 px-3 py-2 bg-white/5 dark:bg-gray-800/50 rounded-2xl">
              <span className="w-2 h-2 rounded-full bg-gray-400 animate-bounce" style={{ animationDelay: '0ms' }} />
              <span className="w-2 h-2 rounded-full bg-gray-400 animate-bounce" style={{ animationDelay: '150ms' }} />
              <span className="w-2 h-2 rounded-full bg-gray-400 animate-bounce" style={{ animationDelay: '300ms' }} />
            </div>
            <span className="text-xs text-gray-500">Düşünüyor...</span>
          </motion.div>
        )}
      </div>

      {/* Input area */}
      <form onSubmit={handleSend} className="p-4 border-t border-white/10 dark:border-gray-800/50">
        <div className="relative">
          {/* Emoji picker */}
          <AnimatePresence>
            {showEmojiPicker && (
              <motion.div
                className="absolute bottom-full left-0 mb-2 p-3 bg-white dark:bg-gray-900 border border-white/10 dark:border-gray-800 rounded-xl shadow-2xl z-10"
                initial={{ opacity: 0, y: 10 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: 10 }}
              >
                <div className="grid grid-cols-8 gap-1">
                  {['😀', '😃', '😄', '😁', '😆', '😅', '🤣', '😂', '🙂', '😉', '😊', '😇', '🥰', '😍', '🤩', '😘', '😗', '☺️', '😚', '😙', '😋', '😛', '😜', '🤪', '🤨', '🧐', '🤓', '😎', '🤠', '🥸'].map(emoji => (
                    <button
                      key={emoji}
                      type="button"
                      onClick={() => {
                        setInput(prev => prev + emoji);
                        textareaRef.current?.focus();
                      }}
                      className="text-2xl hover:scale-125 transition-transform p-1"
                    >
                      {emoji}
                    </button>
                  ))}
                </div>
              </motion.div>
            )}
          </AnimatePresence>

          <div className="flex items-end gap-2">
            {/* Emoji button */}
            <button
              type="button"
              onClick={() => setShowEmojiPicker(!showEmojiPicker)}
              className="p-2 rounded-xl hover:bg-white/10 dark:hover:bg-gray-800/50 transition-colors flex-shrink-0"
              whileHover={{ scale: 1.1 }}
              aria-label="Emoji seçici"
            >
              <Smile className="w-5 h-5 text-gray-500" />
            </button>

            {/* Textarea */}
            <textarea
              ref={textareaRef}
              value={input}
              onChange={e => setInput(e.target.value)}
              onKeyDown={handleKeyDown}
              onCompositionStart={handleCompositionStart}
              onCompositionEnd={handleCompositionEnd}
              placeholder={isListening ? 'Dinleniyor...' : isThinking ? 'Düşünülüyor...' : 'Mesaj yazın... (Enter: Gönder, Shift+Enter: Yeni satır)'}
              disabled={isThinking}
              rows={1}
              className="flex-1 min-h-[48px] max-h-48 px-4 py-3 bg-white/5 dark:bg-gray-800/50 border border-white/10 dark:border-gray-800 rounded-2xl text-white placeholder-gray-500 focus:outline-none focus:border-primary-500 focus:ring-2 focus:ring-primary-500/20 resize-none transition-all"
              style={{ lineHeight: '1.5' }}
            />

            {/* Voice button */}
            <button
              type="button"
              onClick={handleVoiceInput}
              disabled={isThinking || isListening}
              className={`p-3 rounded-xl flex-shrink-0 transition-all ${
                isListening
                  ? 'bg-blue-500/20 text-blue-400 animate-pulse'
                  : 'hover:bg-white/10 dark:hover:bg-gray-800/50 text-gray-500'
              }`}
              whileHover={{ scale: 1.1 }}
              whileTap={{ scale: 0.95 }}
              aria-label={isListening ? 'Dinleniyor...' : 'Sesli giriş'}
            >
              {isListening ? <Mic className="w-5 h-5" /> : <MicOff className="w-5 h-5" />}
            </button>

            {/* Send button */}
            <button
              type="submit"
              disabled={!input.trim() || isThinking || isComposing}
              className="p-3 rounded-xl bg-primary-500 text-white hover:bg-primary-600 active:bg-primary-700 disabled:opacity-50 disabled:cursor-not-allowed transition-colors flex-shrink-0"
              whileHover={{ scale: 1.05 }}
              whileTap={{ scale: 0.95 }}
              aria-label="Gönder"
            >
              <Send className="w-5 h-5" />
            </button>
          </div>
        </div>

        {/* Hint */}
        <div className="flex items-center justify-between mt-2 text-xs text-gray-500">
          <span>⌘K Komut paleti · Ctrl+Space Ses · Shift+Enter Yeni satır</span>
          <span className="flex items-center gap-1">
            {isSpeaking && <Volume2 className="w-3 h-3 animate-pulse text-green-500" />}
          </span>
        </div>
      </form>
    </div>
  );
}

interface MessageBubbleProps {
  message: Message;
  index: number;
  onCopy: (content: string) => void;
  onDelete: (id: string) => void;
}

function MessageBubble({ message, index, onCopy, onDelete }: MessageBubbleProps) {
  const isUser = message.role === 'user';
  const [hovered, setHovered] = useState(false);

  return (
    <motion.div
      className={`flex gap-3 ${isUser ? 'flex-row-reverse' : ''}`}
      initial={{ opacity: 0, y: 20 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ delay: index * 0.05 }}
      onMouseEnter={() => setHovered(true)}
      onMouseLeave={() => setHovered(false)}
    >
      {/* Avatar */}
      <div className={`w-8 h-8 rounded-full flex items-center justify-center flex-shrink-0 ${isUser ? 'bg-primary-500' : 'bg-gradient-to-br from-yellow-500 to-orange-500'}`}>
        {isUser ? (
          <svg className="w-4 h-4 text-white" viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="2">
            <path d="M20 21v-2a4 4 0 0 0-4-4H8a4 4 0 0 0-4 4v2" />
            <circle cx="12" cy="7" r="4" />
          </svg>
        ) : (
          <Cpu className="w-4 h-4 text-white" />
        )}
      </div>

      {/* Message content */}
      <div className={`flex-1 min-w-0 ${isUser ? 'text-right' : ''}`}>
        <div className={`relative inline-block max-w-[85%] ${isUser ? 'text-left' : ''}`}>
          <div
            className={`px-4 py-3 rounded-2xl ${
              isUser
                ? 'bg-primary-500 text-white rounded-tr-sm'
                : 'bg-white/5 dark:bg-gray-800/50 border border-white/10 dark:border-gray-800 rounded-tl-sm'
            }`}
          >
            <div className={`prose prose-sm dark:prose-invert max-w-none ${isUser ? 'text-white' : ''}`}>
              <p className="whitespace-pre-wrap break-words">{message.content}</p>
            </div>

            {/* Streaming indicator */}
            {message.isStreaming && (
              <span className="absolute bottom-2 right-2 text-xs opacity-50 animate-pulse">▌</span>
            )}
          </div>

          {/* Metadata & actions */}
          <div className={`flex items-center gap-2 mt-1.5 opacity-0 transition-opacity ${hovered ? 'opacity-100' : ''}`}>
            <span className="text-xs text-gray-500">
              {message.timestamp.toLocaleTimeString('tr-TR', { hour: '2-digit', minute: '2-digit' })}
            </span>
            {message.model && (
              <span className="px-2 py-0.5 text-xs bg-white/5 dark:bg-gray-800/50 rounded-full text-gray-400">
                {message.model}
              </span>
            )}
            {message.tokens && (
              <span className="px-2 py-0.5 text-xs bg-white/5 dark:bg-gray-800/50 rounded-full text-gray-400">
                ~{message.tokens} token
              </span>
            )}

            {!isUser && (
              <>
                <button
                  onClick={() => onCopy(message.content)}
                  className="p-1.5 rounded-lg hover:bg-white/10 dark:hover:bg-gray-800/50 transition-colors"
                  aria-label="Kopyala"
                >
                  <Copy className="w-3.5 h-3.5 text-gray-500" />
                </button>
                <button
                  onClick={() => onDelete(message.id)}
                  className="p-1.5 rounded-lg hover:bg-white/10 dark:hover:bg-gray-800/50 transition-colors text-red-500"
                  aria-label="Sil"
                >
                  <Trash2 className="w-3.5 h-3.5" />
                </button>
              </>
            )}
          </div>
        </div>
      </div>
    </motion.div>
  );
}

// Import icons used in MessageBubble
import { Cpu, Copy, Trash2 } from 'lucide-react';
import { useState } from 'react';