import { describe, expect, it } from "vitest";
import { offlineClient } from "@/lib/backend/offline-client";

describe("Without a backend, nothing looks saved or signed in", () => {
  it("refuses writes and database actions", async () => {
    const insert = await offlineClient.from("vibe_feed").insert({} as never).select("id").single();
    expect(insert.error).not.toBeNull();
    const remove = await offlineClient.from("reels").delete().eq("id", "x");
    expect(remove.error).not.toBeNull();
    const action = await offlineClient.rpc("start_direct_chat", {} as never);
    expect(action.error).not.toBeNull();
  });
  it("accepts no password", async () => {
    const result = await offlineClient.auth.signInWithPassword({ email: "a@example.com", password: "password123" });
    expect(result.error).not.toBeNull();
    expect(result.data.session).toBeNull();
  });
});
