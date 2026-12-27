// Temporary stand-in until Lovable Cloud is enabled; the generated sign-in helper replaces this file.
import { NO_SIGN_IN } from "@/lib/backend/offline-client";

export const lovable = {
  auth: {
    signInWithOAuth: async (_provider: "google" | "apple", _options?: { redirect_uri?: string }) => ({
      redirected: false as boolean,
      error: new Error(NO_SIGN_IN) as Error | null,
    }),
  },
};
