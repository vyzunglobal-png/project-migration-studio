/** False until Lovable Cloud is connected; screens use it to say what is demo-only. */
export const isBackendConnected = Boolean(
  import.meta.env["VITE_SUPABASE_URL"] && import.meta.env["VITE_SUPABASE_PUBLISHABLE_KEY"],
);
