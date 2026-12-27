import { useQuery } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";
import { CHAT_MEDIA_BUCKET } from "@/lib/chat-media";
import type { MediaAttachment } from "@/lib/chat-attachments";
import { cn } from "@/lib/utils";

/** A private link for one chat file, refreshed before it expires. */
function useChatMediaUrl(path: string) {
  return useQuery({
    queryKey: ["chat-media", path],
    staleTime: 50 * 60_000,
    queryFn: async () => {
      const { data, error } = await supabase.storage.from(CHAT_MEDIA_BUCKET).createSignedUrl(path, 3600);
      if (error) throw error;
      return data.signedUrl;
    },
  });
}

export function ChatMediaCard({ media, thumb = false }: { media: MediaAttachment; thumb?: boolean }) {
  const url = useChatMediaUrl(media.path);
  const box = thumb ? "aspect-square w-full" : "w-56 max-w-full";
  if (url.isError) return <p className="rounded-2xl border border-glass-border px-3 py-2 text-xs text-muted-foreground">This file couldn't load.</p>;
  if (!url.data) return <span className={cn("vz-shimmer block rounded-2xl", box, !thumb && "h-40")} />;
  if (media.kind === "image") {
    return <a href={url.data} target="_blank" rel="noreferrer" className="block"><img src={url.data} alt="Shared photo" loading="lazy" decoding="async" className={cn("rounded-2xl border border-glass-border object-cover", box, !thumb && "max-h-72")} /></a>;
  }
  if (media.kind === "video") {
    return <video src={`${url.data}#t=0.1`} controls={!thumb} playsInline preload="metadata" className={cn("rounded-2xl border border-glass-border bg-muted object-cover", box, !thumb && "max-h-72")} />;
  }
  return <audio src={url.data} controls preload="metadata" className="h-10 w-56 max-w-full" />;
}
