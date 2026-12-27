/**
 * Temporary stand-in used until Lovable Cloud is connected.
 * Reads return nothing (plus a few sample Vibe Feed posts); every write and sign-in fails
 * with a "not connected" message, so nothing ever looks saved or sent when it was not.
 */
import type { SupabaseClient } from "@supabase/supabase-js";
import type { Database } from "./database.types";

export const NOT_SAVED = "Saving isn't connected yet.";
export const NO_SIGN_IN = "Sign-in isn't connected yet. Continue as Guest for now.";

const saveError = { message: NOT_SAVED, code: "OFFLINE", details: "", hint: "" };
const signInError = { name: "AuthError", message: NO_SIGN_IN, status: 503 };

const minutesAgo = (minutes: number) => new Date(Date.now() - minutes * 60_000).toISOString();
const samplePost = (n: number, body: string, age: number) => ({
  id: `00000000-0000-4000-8000-00000000000${n}`,
  public_author_id: null,
  body,
  image_url: null,
  video_url: null,
  media_path: null,
  media_bucket: null,
  is_anonymous: true,
  moderation_state: "clean",
  created_at: minutesAgo(age),
});

function sampleRows(table: string): Record<string, unknown>[] {
  if (table !== "vibe_feed") return [];
  return [
    samplePost(1, "Sample post: the library's third floor is the best study spot and nobody talks about it.", 18),
    samplePost(2, "Sample post: whoever played guitar outside the canteen today, you made my week.", 95),
    samplePost(3, "Sample post: joined a club alone, left with four new friends. Go to the thing.", 260),
  ];
}

/** Totals-only and list functions. Every other database function changes data, so it is refused. */
const READ_FUNCTIONS = new Set([
  "reel_like_counts", "reel_comment_counts", "reel_engagement_counts", "feed_reaction_counts",
  "my_feed_post_ids", "profile_posts", "reveal_hints", "my_entitlements", "public_perks",
  "vibe_list", "my_pin_analytics",
]);
const WRITE_METHODS = new Set(["insert", "update", "upsert", "delete"]);

function query(table: string) {
  let writes = false;
  let single = false;
  let countOnly = false;
  let id: unknown;
  const settle = () => {
    if (writes) return { data: null, error: saveError, count: null };
    const rows = sampleRows(table).filter((row) => id === undefined || row["id"] === id);
    if (countOnly) return { data: null, error: null, count: 0 };
    return { data: single ? (rows[0] ?? null) : rows, error: null, count: rows.length };
  };
  const chain: object = new Proxy(
    {},
    {
      get(_target, prop) {
        if (prop === "then") {
          return (resolve: (value: unknown) => unknown, reject?: (reason: unknown) => unknown) =>
            Promise.resolve(settle()).then(resolve, reject);
        }
        return (...args: unknown[]) => {
          const name = String(prop);
          if (WRITE_METHODS.has(name)) writes = true;
          if (name === "single" || name === "maybeSingle") single = true;
          if (name === "eq" && args[0] === "id") id = args[1];
          if (name === "select" && (args[1] as { head?: boolean } | undefined)?.head) countOnly = true;
          return chain;
        };
      },
    },
  );
  return chain;
}

const refuseSignIn = async () => ({ data: { user: null, session: null }, error: signInError });
const refuseSave = async () => ({ data: null, error: saveError });

const auth = {
  getSession: async () => ({ data: { session: null }, error: null }),
  getUser: async () => ({ data: { user: null }, error: signInError }),
  onAuthStateChange: () => ({ data: { subscription: { unsubscribe: () => {} } } }),
  signInWithPassword: refuseSignIn,
  signUp: refuseSignIn,
  signInWithOtp: refuseSignIn,
  verifyOtp: refuseSignIn,
  updateUser: refuseSignIn,
  setSession: refuseSignIn,
  resetPasswordForEmail: refuseSignIn,
  signOut: async () => ({ error: null }),
  mfa: {
    getAuthenticatorAssuranceLevel: async () => ({ data: { currentLevel: null, nextLevel: null }, error: null }),
    listFactors: async () => ({ data: { totp: [], all: [] }, error: null }),
    enroll: refuseSave,
    unenroll: refuseSave,
    challengeAndVerify: refuseSave,
  },
};

const storageBucket = {
  createSignedUrls: async () => ({ data: [], error: null }),
  createSignedUrl: refuseSave,
  createSignedUploadUrl: refuseSave,
  upload: refuseSave,
  remove: refuseSave,
  download: refuseSave,
  getPublicUrl: () => ({ data: { publicUrl: "" } }),
};

const channel = () => {
  const self = { on: () => self, subscribe: () => self, unsubscribe: async () => "ok", send: async () => "error", track: async () => "error" };
  return self;
};

export const offlineClient = {
  from: (table: string) => query(table),
  rpc: (name: string) => {
    if (!READ_FUNCTIONS.has(name)) return Promise.resolve({ data: null, error: saveError });
    const data =
      name === "feed_reaction_counts"
        ? sampleRows("vibe_feed").map((post, index) => ({ post_id: post["id"], reaction: "vibe", total: [42, 27, 13][index] ?? 0 }))
        : [];
    return Promise.resolve({ data, error: null });
  },
  auth,
  storage: { from: () => storageBucket },
  channel,
  removeChannel: async () => "ok",
} as unknown as SupabaseClient<Database>;
