// Temporary stand-in until Lovable Cloud is enabled; the generated middleware replaces this file.
// It refuses every caller, so no protected server function can run without real sign-in.
import { createMiddleware } from "@tanstack/react-start";
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Database } from "@/lib/backend/database.types";

type AuthContext = { supabase: SupabaseClient<Database>; userId: string; claims: Record<string, unknown> };

function refuse(): AuthContext {
  throw new Error("Accounts aren't connected yet.");
}

export const requireSupabaseAuth = createMiddleware({ type: "function" }).server(async ({ next }) =>
  next({ context: refuse() }),
);
