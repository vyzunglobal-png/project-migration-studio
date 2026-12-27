import { isBackendConnected } from "@/lib/backend/status";
import { cn } from "@/lib/utils";

/** Says plainly what does not work yet. Disappears once the backend is connected. */
export function DemoNotice({ children, className }: { children: React.ReactNode; className?: string }) {
  if (isBackendConnected) return null;
  return (
    <p role="note" className={cn("rounded-xl border border-dashed border-glass-border px-3 py-2 text-center text-[11px] text-muted-foreground", className)}>
      {children}
    </p>
  );
}
