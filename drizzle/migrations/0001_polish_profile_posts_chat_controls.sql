-- "Show on my profile" for Vibe Feed posts
ALTER TABLE public.vibe_feed ADD COLUMN show_on_profile boolean NOT NULL DEFAULT false;
UPDATE public.vibe_feed SET show_on_profile = true WHERE NOT is_anonymous;
CREATE INDEX vibe_feed_profile_idx ON public.vibe_feed (author_id, created_at DESC) WHERE show_on_profile;

-- Anonymous posts are only ever listed to their writer, so a profile never unmasks them.
DROP FUNCTION public.profile_posts(uuid);
CREATE FUNCTION public.profile_posts(_user_id uuid)
RETURNS TABLE(id uuid, body text, image_url text, video_url text, media_path text, media_bucket text, is_anonymous boolean, created_at timestamptz)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT p.id, p.body, p.image_url, p.video_url, p.media_path, p.media_bucket, p.is_anonymous, p.created_at
  FROM public.vibe_feed p
  WHERE p.author_id = _user_id AND p.show_on_profile AND p.moderation_state <> 'removed'
    AND (NOT p.is_anonymous OR _user_id = auth.uid())
    AND NOT EXISTS (SELECT 1 FROM public.user_restrictions r WHERE r.kind = 'block' AND ((r.user_id = auth.uid() AND r.target_id = _user_id) OR (r.user_id = _user_id AND r.target_id = auth.uid())))
  ORDER BY p.created_at DESC LIMIT 60
$$;
REVOKE ALL ON FUNCTION public.profile_posts(uuid) FROM public;
GRANT EXECUTE ON FUNCTION public.profile_posts(uuid) TO anon, authenticated, service_role;

-- "Delete entire chat" hides the row from my list until a new message arrives
ALTER TABLE public.chat_preferences ADD COLUMN hidden boolean NOT NULL DEFAULT false;

-- Disappearing messages, shared by both people in the chat
ALTER TABLE public.chats ADD COLUMN disappear_seconds integer CHECK (disappear_seconds IN (86400, 604800));
ALTER TABLE public.chat_messages ADD COLUMN expires_at timestamptz;
CREATE FUNCTION public.set_message_expiry() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  SELECT now() + make_interval(secs => c.disappear_seconds) INTO NEW.expires_at FROM public.chats c WHERE c.id = NEW.chat_id;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.set_message_expiry() FROM public, anon, authenticated;
CREATE TRIGGER chat_messages_expiry BEFORE INSERT ON public.chat_messages FOR EACH ROW EXECUTE FUNCTION public.set_message_expiry();
DROP POLICY "messages member read" ON public.chat_messages;
CREATE POLICY "messages member read" ON public.chat_messages FOR SELECT TO authenticated
  USING (public.is_chat_member(chat_id, (select auth.uid())) AND (expires_at IS NULL OR expires_at > now()));

-- Only the sender can change a message (read receipts go through mark_chat_read)
DROP POLICY "messages update own" ON public.chat_messages;
CREATE POLICY "messages update own" ON public.chat_messages FOR UPDATE TO authenticated
  USING (sender_id = (select auth.uid())) WITH CHECK (sender_id = (select auth.uid()) AND public.is_chat_member(chat_id, (select auth.uid())));

-- Muting or restricting a person also silences their alerts
CREATE OR REPLACE FUNCTION public.skip_muted_chat_notifications()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.category = 'message' AND EXISTS (SELECT 1 FROM public.chat_preferences c WHERE c.user_id = NEW.user_id AND c.muted AND c.chat_id::text = NEW.payload->>'chat_id') THEN RETURN NULL; END IF;
  IF NEW.actor_id IS NOT NULL AND EXISTS (SELECT 1 FROM public.user_restrictions r WHERE r.user_id = NEW.user_id AND r.target_id = NEW.actor_id AND r.kind IN ('mute','restrict','block')) THEN RETURN NULL; END IF;
  RETURN NEW;
END $$;

-- Private chat photos, videos and voice notes: path is <chat id>/<sender id>/<file>
CREATE POLICY "chat media read members" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'chat-media' AND EXISTS (SELECT 1 FROM public.chat_participants p WHERE p.chat_id::text = (storage.foldername(name))[1] AND p.user_id = (select auth.uid())));
CREATE POLICY "chat media upload members" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'chat-media' AND (storage.foldername(name))[2] = (select auth.uid())::text AND EXISTS (SELECT 1 FROM public.chat_participants p WHERE p.chat_id::text = (storage.foldername(name))[1] AND p.user_id = (select auth.uid())));
CREATE POLICY "chat media delete own" ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'chat-media' AND (storage.foldername(name))[2] = (select auth.uid())::text);

-- Live chat delivery
DO $$ BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication_tables WHERE pubname = 'supabase_realtime' AND schemaname = 'public' AND tablename = 'chat_messages') THEN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.chat_messages;
  END IF;
END $$;