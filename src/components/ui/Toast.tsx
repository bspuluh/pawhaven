"use client";

import { createContext, useCallback, useContext, useEffect, useState } from "react";
import { useStore } from "@/lib/store";

type Tone = "success" | "error" | "info";
interface ToastItem { id: number; text: string; tone: Tone }

const ToastContext = createContext<(text: string, tone?: Tone) => void>(() => {});

export function ToastProvider({ children }: { children: React.ReactNode }) {
  const [items, setItems] = useState<ToastItem[]>([]);
  const push = useCallback((text: string, tone: Tone = "success") => {
    const id = Date.now() + Math.random();
    setItems((xs) => [...xs, { id, text, tone }]);
    setTimeout(() => setItems((xs) => xs.filter((x) => x.id !== id)), 3200);
  }, []);
  return (
    <ToastContext.Provider value={push}>
      {children}
      <SyncErrorToaster push={push} />
      <div aria-live="polite" className="pointer-events-none fixed inset-x-0 bottom-6 z-[100] flex flex-col items-center gap-2 px-4">
        {items.map((t) => (
          <div
            key={t.id}
            role="status"
            className={`pointer-events-auto rounded-full px-5 py-3 text-sm font-medium shadow-float ${
              t.tone === "error" ? "bg-danger text-white" : t.tone === "info" ? "bg-white text-ink border border-line" : "bg-brand text-white"
            }`}
          >
            {t.text}
          </div>
        ))}
      </div>
    </ToastContext.Provider>
  );
}

export const useToast = () => useContext(ToastContext);

/** Shows a toast when a background save to the database fails (Supabase mode). */
function SyncErrorToaster({ push }: { push: (text: string, tone?: Tone) => void }) {
  const { syncError, clearSyncError } = useStore();
  useEffect(() => {
    if (!syncError) return;
    push(syncError, "error");
    clearSyncError();
  }, [syncError, clearSyncError, push]);
  return null;
}
