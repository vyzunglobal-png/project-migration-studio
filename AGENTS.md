<!-- LOVABLE:BEGIN -->
> [!IMPORTANT]
> This project is connected to [Lovable](https://lovable.dev). Avoid rewriting
> published git history — force pushing, or rebasing/amending/squashing commits
> that are already pushed — as it rewrites history on Lovable's side and the
> user will likely lose their project history.
>
> Commits you push to the connected branch sync back to Lovable and show up in
> the editor, so keep the branch in a working state.

## What Lovable manages

Rules outside this block are the project's own. Change the pieces below in
Lovable, not by hand. With the [Lovable MCP](https://mcp.lovable.dev)
connected, `send_message` asks Lovable to do it; otherwise ask the user to
use the editor.

- **Database.** Do not add or edit `supabase/migrations/` or `drizzle/`.
  Ask Lovable to change the schema.
- **Generated files.** Do not edit a file whose header says it is automatically
  generated.
- **AI gateway.** Keep model calls on Lovable's gateway, and keep
  `LOVABLE_API_KEY` out of browser code.
- **Connectors.** Lovable provides native connectors. `list_connectors` shows
  which are enabled; `get_connector_setup_url` only returns the dashboard link. When a
  connector is enabled, calls go through the connector gateway and need
  `LOVABLE_API_KEY`. When Lovable does not provide one, users can bring their
  own key and store it in Secrets.
- **Secrets.** Lovable manages them. Do not put secret values in the repo.
<!-- LOVABLE:END -->

## Project rules
- Until Lovable Cloud is enabled, `src/integrations/*` are stand-ins over `src/lib/backend/`; after enabling, point type imports back at the generated types and delete `src/lib/backend/`. Why: the app runs without a backend and never fakes a save.
- Apply the source schema from `.lovable/migrate-external-project/source-schema/*.sql` in order, through the migration tool. Why: it is the previous project's database definition.
- Storage buckets `avatars`, `reel-media`, `reels`, `posts` are private and read via signed URLs; persist bucket/path pairs, never expiring links. Why: links expire and public buckets are blocked.
- Feeds use ten-row `(created_at,id)` keyset pages, prefetch at item seven and mount video only for the active item and neighbours. Why: stable paging and bounded mobile memory.
- Never persist private messages or infinite feed pages to browser-wide caches. Why: they must not leak across accounts.
- Anonymity: clients read `public_author_id`, never `author_id`; private chat creation goes only through the direct-chat RPC; anonymous media goes under `anon/`. Why: must hold against network inspection.
- Hints, plans, paid pins and spots are written only by server-side SQL or server payment code; perks gate via `perksFor` and `active_plan()`. Why: paid features must not be forgeable.
- Files over 6 MiB upload in 6 MiB TUS chunks, smaller ones by signed PUT; raw video must decode a frame and is not transcoded. Why: memory use and no black players.
- DM shares use `chat_messages.attachment` parsed by `parseAttachment`; per-person chat state lives in `chat_preferences`. Why: safe cards and private state.
- Prices live in `src/lib/pricing.ts`; support entry points use `openSupport()`/`supportMailto()`. Why: one source each.
- The Vibe Map is plain Leaflet with one OpenStreetMap layer, imperative markers, pins clustered below zoom 17; runtime classes go on the wrapper. Why: SSR safety and performance.
- "Near Me" location stays rounded in component state only. Why: live GPS must not reach others.
