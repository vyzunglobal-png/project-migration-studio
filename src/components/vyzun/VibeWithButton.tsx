import { memo } from "react";
import { Check, Plus } from "lucide-react";
import { Button } from "@/components/ui/button";
import { useT, useVyzun } from "@/lib/vyzun-store";
import { useVyzunSession } from "@/hooks/use-vyzun-session";
import { usePublicProfile, useVibeState } from "@/lib/social";
import { cn } from "@/lib/utils";

/**
 * Primary social action on another user's profile.
 * Default: "+ Vibe With" (cyan → purple → pink gradient)
 * Active: "Vibing"  ·  Removing: "Unvibing"
 * VYZUN terminology: Vibers = followers, Vibing = following.
 * Signed in: real Cloud connection with an instant (optimistic) toggle. Guests: device-only list.
 */
export const VibeWithButton = memo(function VibeWithButton({
  username,
  className,
}: {
  username: string;
  className?: string;
}) {
  const { state, update } = useVyzun();
  const t = useT();
  const { session } = useVyzunSession();
  const target = usePublicProfile(session ? username : undefined);
  const live = useVibeState(session?.user.id, target.data?.id);
  const isLive = !!session && !!target.data;
  const isVibing = isLive ? live.vibing : state.vibingWith.includes(username);

  function toggle() {
    if (isLive) {
      live.toggle.mutate(!isVibing);
      return;
    }
    if (session && target.isSuccess && !target.data) return;
    update((s) => ({
      vibingWith: isVibing ? s.vibingWith.filter((u) => u !== username) : [...s.vibingWith, username],
    }));
  }

  // Following is a calm, flat button matching "Message"; not following is the filled gradient pill.
  return (
    <Button
      variant={isVibing ? "outline" : "default"}
      onClick={toggle}
      aria-pressed={isVibing}
      className={cn(
        "flex shrink-0 items-center justify-center gap-1.5 whitespace-nowrap rounded-xl px-3 text-sm font-semibold",
        isVibing ? "text-foreground" : "rv-vibe rounded-full text-primary-foreground",
        className,
      )}
    >
      {isVibing ? <Check className="h-4 w-4 shrink-0" /> : <Plus className="h-4 w-4 shrink-0" />}
      <span>{isVibing ? t("profile.vibing") : t("social.vibeWith")}</span>
    </Button>
  );
});
