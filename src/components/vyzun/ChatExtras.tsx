import { useEffect, useRef, useState } from "react";
import { useQuery } from "@tanstack/react-query";
import { Link } from "@tanstack/react-router";
import { Mic, MicOff, PhoneOff, Video, VideoOff } from "lucide-react";
import { Button } from "@/components/ui/button";
import { supabase } from "@/integrations/supabase/client";
import { SURPRISE_PACK, productPrice } from "@/lib/pricing";
import type { AuraAttachment } from "@/lib/chat-attachments";
import { ActionDialog } from "./ActionDialog";

export type CallKind = "audio" | "video";

/**
 * Camera and microphone check before a call. Ringing the other person isn't built yet, so the
 * screen says so and offers a real message asking for a call instead.
 */
export function CallSheet({ kind, name, onClose, onAsk }: { kind: CallKind | null; name: string; onClose: () => void; onAsk: (text: string) => void }) {
  const video = useRef<HTMLVideoElement>(null);
  const stream = useRef<MediaStream | null>(null);
  const [muted, setMuted] = useState(false);
  const [cameraOff, setCameraOff] = useState(false);
  const [error, setError] = useState<string | null>(null);

  useEffect(() => {
    if (!kind) return;
    let alive = true;
    setMuted(false); setCameraOff(false); setError(null);
    if (!navigator.mediaDevices?.getUserMedia) { setError("This browser can't use the microphone or camera."); return; }
    navigator.mediaDevices.getUserMedia({ audio: true, video: kind === "video" })
      .then(media => {
        if (!alive) { media.getTracks().forEach(track => track.stop()); return; }
        stream.current = media;
        if (video.current) { video.current.srcObject = media; void video.current.play().catch(() => undefined); }
      })
      .catch(() => { if (alive) setError("Allow microphone and camera access to check them."); });
    return () => { alive = false; stream.current?.getTracks().forEach(track => track.stop()); stream.current = null; };
  }, [kind]);

  if (!kind) return null;
  function toggle(which: "audio" | "video", off: boolean) {
    const tracks = which === "audio" ? stream.current?.getAudioTracks() : stream.current?.getVideoTracks();
    tracks?.forEach(track => { track.enabled = !off; });
  }
  return (
    <div role="dialog" aria-modal="true" aria-label={kind === "video" ? "Video call" : "Audio call"} className="vz-dark-scope fixed inset-0 z-[75] flex flex-col items-center justify-between gap-4 bg-background p-6 pb-[max(1.5rem,env(safe-area-inset-bottom))] pt-10">
      <div className="text-center">
        <h2 className="font-display text-xl font-semibold">{name}</h2>
        <p role="status" className="mt-1 max-w-xs text-sm text-muted-foreground">Live calls aren't switched on yet, so {name} isn't being rung. You can check your {kind === "video" ? "camera and mic" : "mic"} here.</p>
      </div>
      {kind === "video"
        ? <video ref={video} muted playsInline autoPlay className="aspect-[3/4] max-h-[50dvh] w-full max-w-xs -scale-x-100 rounded-3xl border border-glass-border bg-muted object-cover" />
        : <div className="grid h-32 w-32 place-items-center rounded-full border-2 border-cyan"><Mic className="h-12 w-12 text-cyan" /></div>}
      {error && <p role="alert" className="text-center text-xs text-destructive">{error}</p>}
      <div className="w-full max-w-xs space-y-3">
        <div className="flex justify-center gap-4">
          <Button variant="outline" size="icon" aria-pressed={muted} aria-label={muted ? "Unmute microphone" : "Mute microphone"} className="h-14 w-14 rounded-full" onClick={() => { toggle("audio", !muted); setMuted(!muted); }}>{muted ? <MicOff /> : <Mic />}</Button>
          {kind === "video" && <Button variant="outline" size="icon" aria-pressed={cameraOff} aria-label={cameraOff ? "Turn camera on" : "Turn camera off"} className="h-14 w-14 rounded-full" onClick={() => { toggle("video", !cameraOff); setCameraOff(!cameraOff); }}>{cameraOff ? <VideoOff /> : <Video />}</Button>}
          <Button variant="destructive" size="icon" aria-label="End" className="h-14 w-14 rounded-full" onClick={onClose}><PhoneOff /></Button>
        </div>
        <Button className="w-full bg-gradient-vyzun" onClick={() => { onAsk(kind === "video" ? "📹 Can we do a video call?" : "📞 Can we do a voice call?"); onClose(); }}>Send “call me” message</Button>
      </div>
    </div>
  );
}

const GIFTS = [["🌹", "rose"], ["💎", "gem"], ["🎧", "playlist"], ["🍕", "pizza slice"], ["🔥", "fire vibe"], ["🧸", "teddy"]] as const;

/** Free vibe gifts send straight into the chat; the paid sticker pack opens its checkout. */
export function GiftDialog({ open, onClose, onSend, onPack }: { open: boolean; onClose: () => void; onSend: (text: string) => void; onPack: () => void }) {
  return (
    <ActionDialog title={open ? "Send a gift" : null} description="Vibe gifts are free and appear in the chat right away." onClose={onClose}>
      <div className="grid grid-cols-3 gap-2">
        {GIFTS.map(([emoji, label]) => (
          <Button key={label} variant="outline" className="h-20 flex-col gap-1" onClick={() => { onSend(`🎁 ${emoji} Sent you a ${label}!`); onClose(); }}>
            <span className="text-2xl" aria-hidden>{emoji}</span><span className="text-[11px] capitalize">{label}</span>
          </Button>
        ))}
      </div>
      <Button variant="outline" className="border-gold/60" onClick={() => { onClose(); onPack(); }}>{SURPRISE_PACK.name} · {productPrice(SURPRISE_PACK)}</Button>
    </ActionDialog>
  );
}

/** Aura Battle: sends my latest Aura Card into the chat as a challenge. */
export function BattleDialog({ open, userId, onClose, onSend }: { open: boolean; userId: string | undefined; onClose: () => void; onSend: (aura: AuraAttachment) => void }) {
  const card = useQuery({
    queryKey: ["my-aura-cards", "battle", userId], enabled: open && !!userId,
    queryFn: async () => {
      const { data, error } = await supabase.from("aura_cards").select("score,headline").eq("user_id", userId ?? "").order("created_at", { ascending: false }).limit(1).maybeSingle();
      if (error) throw error;
      return data;
    },
  });
  const latest = card.data;
  return (
    <ActionDialog title={open ? "Aura Battle" : null} description="Challenge them to beat your Aura score." onClose={onClose}>
      {card.isLoading && <p role="status" className="text-sm text-muted-foreground">Finding your Aura Card…</p>}
      {latest && <>
        <p className="rounded-2xl border border-glass-border p-4 text-center"><span className="block font-display text-3xl font-bold">{latest.score}%</span><span className="text-sm">{latest.headline}</span></p>
        <Button className="bg-gradient-vyzun" onClick={() => { const s = latest.score; onSend({ type: "aura", score: s, title: latest.headline, colors: ["var(--aura-violet)", "var(--aura-cyan)"], creativity: s, depth: Math.max(0, s - 4), confidence: Math.min(100, s + 3), energy: s }); onClose(); }}>Send challenge</Button>
      </>}
      {!card.isLoading && !latest && <><p className="text-sm text-muted-foreground">Scan your Aura first, then challenge them.</p><Button asChild className="bg-gradient-vyzun"><Link to="/">Scan now</Link></Button></>}
    </ActionDialog>
  );
}
