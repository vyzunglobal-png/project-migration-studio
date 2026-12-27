import { useEffect, useLayoutEffect, useRef, useState } from "react";
import { Camera, Gift, ImagePlus, Mic, Plus, Send, Smile, Square, Swords, Trash2 } from "lucide-react";
import { toast } from "sonner";
import { Button } from "@/components/ui/button";
import { ActionDialog } from "./ActionDialog";
import { validChatPreview } from "@/lib/chat-media";

/** Tallest the text box grows before it scrolls inside itself. */
const MAX_INPUT_HEIGHT = 130;

export function ChatComposer({ onBattle, onGift, onSend, onSendMedia }: {
  onBattle: () => void;
  onGift: () => void;
  onSend?: (text: string) => Promise<boolean>;
  onSendMedia?: (file: File) => Promise<boolean>;
}) {
  const [draft, setDraft] = useState("");
  const [picker, setPicker] = useState(false);
  const [tray, setTray] = useState(false);
  const [recording, setRecording] = useState(false);
  const [media, setMedia] = useState<{ url: string; file: File } | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const input = useRef<HTMLTextAreaElement>(null);
  const upload = useRef<HTMLInputElement>(null);
  const camera = useRef<HTMLInputElement>(null);
  const recorder = useRef<MediaRecorder | null>(null);
  const stream = useRef<MediaStream | null>(null);
  const alive = useRef(true);
  useEffect(() => { alive.current = true; return () => { alive.current = false; if (recorder.current?.state === "recording") recorder.current.stop(); stream.current?.getTracks().forEach(track => track.stop()); }; }, []);
  useEffect(() => () => { if (media) URL.revokeObjectURL(media.url); }, [media]);
  // Grow upward with the text, then scroll inside; back to one row once cleared.
  useLayoutEffect(() => {
    const el = input.current;
    if (!el) return;
    el.style.height = "auto";
    el.style.height = `${Math.min(el.scrollHeight, MAX_INPUT_HEIGHT)}px`;
    el.style.overflowY = el.scrollHeight > MAX_INPUT_HEIGHT ? "auto" : "hidden";
  }, [draft]);

  function preview(file?: File) {
    if (!file) return;
    if (!validChatPreview(file)) { setNotice("Choose a nonempty photo, video or audio file up to 20 MB."); return; }
    setMedia({ url: URL.createObjectURL(file), file });
  }
  async function record() {
    if (recording) { recorder.current?.stop(); return; }
    try {
      if (!navigator.mediaDevices?.getUserMedia || typeof MediaRecorder === "undefined") { setNotice("Voice recording is unavailable in this browser."); return; }
      const audio = await navigator.mediaDevices.getUserMedia({ audio: true });
      if (!alive.current) { audio.getTracks().forEach(track => track.stop()); return; }
      stream.current = audio;
      const next = new MediaRecorder(audio); recorder.current = next;
      const parts: BlobPart[] = [];
      next.ondataavailable = event => { if (event.data.size) parts.push(event.data); };
      next.onstop = () => { audio.getTracks().forEach(track => track.stop()); if (!alive.current) return; setRecording(false); const type = next.mimeType || "audio/webm"; preview(new File(parts, type.includes("mp4") ? "voice-note.m4a" : "voice-note.webm", { type })); };
      next.start(); setRecording(true);
    } catch { setNotice("Microphone access was denied. Your draft is still here."); }
  }

  /** Clears the box at once and keeps the keyboard open; sending carries on in the background. */
  function submit() {
    const text = draft.trim();
    if (media) {
      if (!onSendMedia) { setNotice("Sign in and open a chat to send files. Nothing was sent."); return; }
      const file = media.file;
      setMedia(null);
      const id = toast.loading("Sending…");
      void onSendMedia(file).then(ok => { if (ok) toast.success("Sent", { id }); else toast.error("That file couldn't be sent. Try again.", { id }); });
      if (!text) return;
    }
    if (!onSend) { setNotice("Sign in and open a chat to send messages. Nothing was sent."); return; }
    if (!text) return;
    setDraft("");
    void onSend(text.slice(0, 2000));
    requestAnimationFrame(() => input.current?.focus({ preventScroll: true }));
  }

  const canSend = !!draft.trim() || !!media;
  return <div className="space-y-2 pt-2">
    {media && <div className="relative rounded-2xl border border-cyan/30 p-3"><p className="mb-2 truncate pr-8 text-xs text-muted-foreground">Ready to send · {media.file.name}</p>{media.file.type.startsWith("image/") ? <img src={media.url} alt="Attachment preview" className="max-h-40 w-full object-contain" /> : media.file.type.startsWith("video/") ? <video src={media.url} controls playsInline className="max-h-40 w-full" /> : <audio src={media.url} controls className="w-full" />}<Button variant="ghost" size="icon" className="absolute right-1 top-1" aria-label="Remove attachment" onClick={() => setMedia(null)}><Trash2 /></Button></div>}
    {recording && <div role="status" className="flex h-10 items-center justify-center gap-1" aria-label="Recording voice note">{Array.from({ length: 18 }, (_, i) => <span key={i} className="voice-wave h-5 w-1 rounded-full bg-cyan" />)}</div>}
    {picker && <div className="flex flex-wrap gap-1 rounded-2xl border border-glass-border p-2">{["✨", "🔥", "💜", "😂", "👀", "🫶", "🎉", "💎", "😍", "🥲", "🙏", "💀"].map(emoji => <Button variant="ghost" size="icon" key={emoji} aria-label={`Add ${emoji}`} onPointerDown={event => event.preventDefault()} onClick={() => setDraft(text => text + emoji)}>{emoji}</Button>)}</div>}
    {tray && <div className="vz-tray flex justify-around rounded-2xl p-2" role="menu" aria-label="Attach">{[
      { label: "Camera", icon: Camera, action: () => camera.current?.click() },
      { label: "Gallery", icon: ImagePlus, action: () => upload.current?.click() },
      { label: recording ? "Stop" : "Voice", icon: recording ? Square : Mic, action: () => void record() },
      { label: "Battle", icon: Swords, action: onBattle },
      { label: "Gift", icon: Gift, action: onGift },
    ].map(({ label, icon: Icon, action }) => <button key={label} type="button" role="menuitem" onClick={() => { action(); setTray(false); }} className="flex flex-col items-center gap-1 text-[10px]"><span className="vz-share-circle !h-10 !w-10"><Icon className="h-4 w-4" /></span>{label}</button>)}</div>}
    <form onSubmit={event => { event.preventDefault(); submit(); }}>
      <div className="vz-capsule flex items-end gap-1.5 rounded-3xl p-1.5">
        <button type="button" aria-label="Attach" aria-expanded={tray} onClick={() => { setTray(v => !v); setPicker(false); }} className={`vz-share-circle !h-9 !w-9 shrink-0 transition-transform ${tray ? "rotate-45" : ""}`}><Plus className="h-4 w-4" /></button>
        <button type="button" aria-label="Emoji" aria-expanded={picker} onPointerDown={event => event.preventDefault()} onClick={() => { setPicker(v => !v); setTray(false); }} className="grid h-9 w-9 shrink-0 place-items-center text-muted-foreground"><Smile className="h-5 w-5" /></button>
        <textarea
          ref={input}
          rows={1}
          maxLength={2000}
          value={draft}
          onChange={event => setDraft(event.target.value)}
          onKeyDown={event => {
            // A physical keyboard sends with Enter; touch keyboards keep Enter for new lines.
            if (event.key === "Enter" && !event.shiftKey && !event.nativeEvent.isComposing && window.matchMedia("(pointer: fine)").matches) { event.preventDefault(); submit(); }
          }}
          aria-label="Message"
          placeholder="Message..."
          className="vz-composer-input min-h-9 min-w-0 flex-1 resize-none bg-transparent px-1 py-2 text-base leading-5 outline-hidden placeholder:text-muted-foreground sm:text-sm"
        />
        {canSend
          ? <button type="submit" aria-label="Send private message" onPointerDown={event => event.preventDefault()} className="vz-share-circle !h-9 !w-9 shrink-0"><Send className="h-4 w-4" /></button>
          : <button type="button" aria-label={recording ? "Stop recording" : "Record voice note"} onClick={() => void record()} className="grid h-9 w-9 shrink-0 place-items-center rounded-full text-foreground">{recording ? <Square className="h-4 w-4" /> : <Mic className="h-5 w-5" />}</button>}
      </div>
    </form>
    <input ref={upload} type="file" accept="image/*,video/*,audio/*" className="hidden" aria-label="Choose from gallery" onChange={event => { preview(event.target.files?.[0]); event.target.value = ""; }} />
    <input ref={camera} type="file" accept="image/*,video/*" capture="user" className="hidden" aria-label="Take a photo" onChange={event => { preview(event.target.files?.[0]); event.target.value = ""; }} />
    <ActionDialog title={notice ? "Chat status" : null} description={notice ?? undefined} onClose={() => setNotice(null)} />
  </div>;
}
