-- ===== 0000_vyzun_core_creator_safety.sql =====
CREATE TYPE public.app_role AS ENUM ('admin','moderator','user');
CREATE TYPE public.reaction_key AS ENUM ('vibe','curious','savage','lol');
CREATE TYPE public.scan_mode AS ENUM ('secrets','love','future');

CREATE OR REPLACE FUNCTION public.set_updated_at()
RETURNS TRIGGER LANGUAGE plpgsql SET search_path = public AS $$
BEGIN NEW.updated_at = now(); RETURN NEW; END; $$;

CREATE TABLE public.profiles (
  id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  username TEXT NOT NULL UNIQUE,
  display_name TEXT NOT NULL DEFAULT '',
  bio TEXT NOT NULL DEFAULT '',
  avatar_url TEXT,
  country_code TEXT,
  language TEXT NOT NULL DEFAULT 'en',
  currency TEXT NOT NULL DEFAULT 'USD',
  timezone TEXT NOT NULL DEFAULT 'UTC',
  is_private BOOLEAN NOT NULL DEFAULT false,
  is_verified BOOLEAN NOT NULL DEFAULT false,
  vibers_count INTEGER NOT NULL DEFAULT 0,
  vibing_count INTEGER NOT NULL DEFAULT 0,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX profiles_username_idx ON public.profiles (lower(username));
GRANT SELECT, INSERT, UPDATE, DELETE ON public.profiles TO authenticated;
GRANT SELECT ON public.profiles TO anon;
GRANT ALL ON public.profiles TO service_role;
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "profiles public read" ON public.profiles FOR SELECT USING (is_private = false OR auth.uid() = id);
CREATE POLICY "profiles insert own" ON public.profiles FOR INSERT TO authenticated WITH CHECK (auth.uid() = id);
CREATE POLICY "profiles update own" ON public.profiles FOR UPDATE TO authenticated USING (auth.uid() = id) WITH CHECK (auth.uid() = id);
CREATE POLICY "profiles delete own" ON public.profiles FOR DELETE TO authenticated USING (auth.uid() = id);
CREATE TRIGGER profiles_updated BEFORE UPDATE ON public.profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.user_roles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  role public.app_role NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, role)
);
GRANT SELECT ON public.user_roles TO authenticated;
GRANT ALL ON public.user_roles TO service_role;
ALTER TABLE public.user_roles ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.has_role(_user_id UUID, _role public.app_role)
RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role = _role);
$$;
CREATE OR REPLACE FUNCTION public.is_staff(_user_id UUID)
RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (SELECT 1 FROM public.user_roles WHERE user_id = _user_id AND role IN ('admin','moderator'));
$$;
CREATE POLICY "roles read own" ON public.user_roles FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.has_role(auth.uid(),'admin'));

CREATE TABLE public.user_preferences (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  theme TEXT NOT NULL DEFAULT 'dark-neon',
  neon_intensity SMALLINT NOT NULL DEFAULT 2,
  animation_level TEXT NOT NULL DEFAULT 'full',
  reduced_motion BOOLEAN NOT NULL DEFAULT false,
  font_scale NUMERIC(3,2) NOT NULL DEFAULT 1.0,
  app_language TEXT NOT NULL DEFAULT 'en',
  content_languages TEXT[] NOT NULL DEFAULT ARRAY['en'],
  translation_language TEXT,
  region TEXT,
  currency_display TEXT,
  data_saver BOOLEAN NOT NULL DEFAULT false,
  wifi_only_downloads BOOLEAN NOT NULL DEFAULT true,
  reel_autoplay BOOLEAN NOT NULL DEFAULT true,
  video_quality TEXT NOT NULL DEFAULT 'auto',
  captions_enabled BOOLEAN NOT NULL DEFAULT false,
  muted_words TEXT[] NOT NULL DEFAULT '{}',
  sensitive_content TEXT NOT NULL DEFAULT 'standard',
  who_can_message TEXT NOT NULL DEFAULT 'everyone',
  who_can_call TEXT NOT NULL DEFAULT 'vibers',
  who_can_send_secrets TEXT NOT NULL DEFAULT 'everyone',
  who_can_comment TEXT NOT NULL DEFAULT 'everyone',
  who_can_tag TEXT NOT NULL DEFAULT 'everyone',
  searchable BOOLEAN NOT NULL DEFAULT true,
  contact_discovery BOOLEAN NOT NULL DEFAULT false,
  show_online_status BOOLEAN NOT NULL DEFAULT true,
  read_receipts BOOLEAN NOT NULL DEFAULT true,
  typing_indicators BOOLEAN NOT NULL DEFAULT true,
  push_enabled BOOLEAN NOT NULL DEFAULT true,
  email_enabled BOOLEAN NOT NULL DEFAULT true,
  in_app_enabled BOOLEAN NOT NULL DEFAULT true,
  quiet_hours_start SMALLINT,
  quiet_hours_end SMALLINT,
  personalization BOOLEAN NOT NULL DEFAULT true,
  extras JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.user_preferences TO authenticated;
GRANT ALL ON public.user_preferences TO service_role;
ALTER TABLE public.user_preferences ENABLE ROW LEVEL SECURITY;
CREATE POLICY "prefs own" ON public.user_preferences FOR ALL TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE TRIGGER prefs_updated BEFORE UPDATE ON public.user_preferences FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.scans (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  mode public.scan_mode NOT NULL,
  source TEXT NOT NULL DEFAULT 'camera',
  result JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX scans_user_idx ON public.scans (user_id, created_at DESC);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.scans TO authenticated;
GRANT ALL ON public.scans TO service_role;
ALTER TABLE public.scans ENABLE ROW LEVEL SECURITY;
CREATE POLICY "scans own" ON public.scans FOR ALL TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());

CREATE TABLE public.aura_cards (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  scan_id UUID REFERENCES public.scans(id) ON DELETE SET NULL,
  public_id TEXT NOT NULL UNIQUE DEFAULT encode(extensions.gen_random_bytes(8),'hex'),
  mode public.scan_mode NOT NULL,
  score INTEGER NOT NULL,
  aura_type TEXT NOT NULL,
  rarity TEXT NOT NULL,
  percentile NUMERIC(5,2) NOT NULL,
  headline TEXT NOT NULL,
  lines JSONB NOT NULL DEFAULT '[]'::jsonb,
  visual JSONB NOT NULL DEFAULT '{}'::jsonb,
  image_url TEXT,
  is_public BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX aura_cards_user_idx ON public.aura_cards (user_id, created_at DESC);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.aura_cards TO authenticated;
GRANT SELECT ON public.aura_cards TO anon;
GRANT ALL ON public.aura_cards TO service_role;
ALTER TABLE public.aura_cards ENABLE ROW LEVEL SECURITY;
CREATE POLICY "aura public read" ON public.aura_cards FOR SELECT USING (is_public = true OR user_id = auth.uid());
CREATE POLICY "aura write own" ON public.aura_cards FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "aura update own" ON public.aura_cards FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "aura delete own" ON public.aura_cards FOR DELETE TO authenticated USING (user_id = auth.uid());

CREATE TABLE public.secret_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  recipient_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  sender_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  body TEXT NOT NULL,
  hint TEXT NOT NULL DEFAULT '',
  is_read BOOLEAN NOT NULL DEFAULT false,
  is_hidden BOOLEAN NOT NULL DEFAULT false,
  moderation_state TEXT NOT NULL DEFAULT 'clean',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX secret_messages_recipient_idx ON public.secret_messages (recipient_id, created_at DESC);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.secret_messages TO authenticated;
GRANT ALL ON public.secret_messages TO service_role;
ALTER TABLE public.secret_messages ENABLE ROW LEVEL SECURITY;
CREATE POLICY "secrets recipient read" ON public.secret_messages FOR SELECT TO authenticated USING (recipient_id = auth.uid() OR public.is_staff(auth.uid()));
CREATE POLICY "secrets send" ON public.secret_messages FOR INSERT TO authenticated WITH CHECK (sender_id = auth.uid() AND recipient_id <> auth.uid());
CREATE POLICY "secrets recipient update" ON public.secret_messages FOR UPDATE TO authenticated USING (recipient_id = auth.uid()) WITH CHECK (recipient_id = auth.uid());
CREATE POLICY "secrets recipient delete" ON public.secret_messages FOR DELETE TO authenticated USING (recipient_id = auth.uid());

CREATE TABLE public.secret_replies (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  message_id UUID NOT NULL REFERENCES public.secret_messages(id) ON DELETE CASCADE,
  author_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  body TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.secret_replies TO authenticated;
GRANT ALL ON public.secret_replies TO service_role;
ALTER TABLE public.secret_replies ENABLE ROW LEVEL SECURITY;
CREATE POLICY "secret replies read" ON public.secret_replies FOR SELECT TO authenticated USING (
  author_id = auth.uid() OR EXISTS (SELECT 1 FROM public.secret_messages m WHERE m.id = message_id AND (m.sender_id = auth.uid() OR m.recipient_id = auth.uid()))
);
CREATE POLICY "secret replies write" ON public.secret_replies FOR INSERT TO authenticated WITH CHECK (author_id = auth.uid());

CREATE TABLE public.crush_selections (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  crush_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, crush_id)
);
GRANT SELECT, INSERT, DELETE ON public.crush_selections TO authenticated;
GRANT ALL ON public.crush_selections TO service_role;
ALTER TABLE public.crush_selections ENABLE ROW LEVEL SECURITY;
CREATE POLICY "crush own only" ON public.crush_selections FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "crush insert own" ON public.crush_selections FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid() AND crush_id <> auth.uid());
CREATE POLICY "crush delete own" ON public.crush_selections FOR DELETE TO authenticated USING (user_id = auth.uid());

CREATE TABLE public.reels (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  creator_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  video_url TEXT,
  thumbnail_url TEXT,
  caption TEXT NOT NULL DEFAULT '',
  hashtags TEXT[] NOT NULL DEFAULT '{}',
  audio_label TEXT,
  category TEXT NOT NULL DEFAULT 'for-you',
  duration_seconds NUMERIC(6,2),
  views_count BIGINT NOT NULL DEFAULT 0,
  watch_seconds BIGINT NOT NULL DEFAULT 0,
  is_published BOOLEAN NOT NULL DEFAULT true,
  is_sponsored BOOLEAN NOT NULL DEFAULT false,
  moderation_state TEXT NOT NULL DEFAULT 'clean',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX reels_feed_idx ON public.reels (category, created_at DESC) WHERE is_published;
CREATE INDEX reels_creator_idx ON public.reels (creator_id, created_at DESC);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.reels TO authenticated;
GRANT SELECT ON public.reels TO anon;
GRANT ALL ON public.reels TO service_role;
ALTER TABLE public.reels ENABLE ROW LEVEL SECURITY;
CREATE POLICY "reels public read" ON public.reels FOR SELECT USING ((is_published = true AND moderation_state <> 'removed') OR creator_id = auth.uid() OR public.is_staff(auth.uid()));
CREATE POLICY "reels insert own" ON public.reels FOR INSERT TO authenticated WITH CHECK (creator_id = auth.uid());
CREATE POLICY "reels update own" ON public.reels FOR UPDATE TO authenticated USING (creator_id = auth.uid() OR public.is_staff(auth.uid())) WITH CHECK (true);
CREATE POLICY "reels delete own" ON public.reels FOR DELETE TO authenticated USING (creator_id = auth.uid() OR public.is_staff(auth.uid()));
CREATE TRIGGER reels_updated BEFORE UPDATE ON public.reels FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.reel_reactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reel_id UUID NOT NULL REFERENCES public.reels(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  reaction public.reaction_key NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (reel_id, user_id)
);
CREATE INDEX reel_reactions_reel_idx ON public.reel_reactions (reel_id);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.reel_reactions TO authenticated;
GRANT SELECT ON public.reel_reactions TO anon;
GRANT ALL ON public.reel_reactions TO service_role;
ALTER TABLE public.reel_reactions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "reel reactions read" ON public.reel_reactions FOR SELECT USING (true);
CREATE POLICY "reel reactions own write" ON public.reel_reactions FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "reel reactions own update" ON public.reel_reactions FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "reel reactions own delete" ON public.reel_reactions FOR DELETE TO authenticated USING (user_id = auth.uid());

CREATE TABLE public.vibe_feed (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  author_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  is_anonymous BOOLEAN NOT NULL DEFAULT false,
  body TEXT NOT NULL,
  image_url TEXT,
  moderation_state TEXT NOT NULL DEFAULT 'clean',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX vibe_feed_created_idx ON public.vibe_feed (created_at DESC);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.vibe_feed TO authenticated;
GRANT SELECT ON public.vibe_feed TO anon;
GRANT ALL ON public.vibe_feed TO service_role;
ALTER TABLE public.vibe_feed ENABLE ROW LEVEL SECURITY;
CREATE POLICY "vibe feed read" ON public.vibe_feed FOR SELECT USING (moderation_state <> 'removed' OR author_id = auth.uid() OR public.is_staff(auth.uid()));
CREATE POLICY "vibe feed insert own" ON public.vibe_feed FOR INSERT TO authenticated WITH CHECK (author_id = auth.uid());
CREATE POLICY "vibe feed update own" ON public.vibe_feed FOR UPDATE TO authenticated USING (author_id = auth.uid() OR public.is_staff(auth.uid())) WITH CHECK (true);
CREATE POLICY "vibe feed delete own" ON public.vibe_feed FOR DELETE TO authenticated USING (author_id = auth.uid() OR public.is_staff(auth.uid()));

CREATE TABLE public.feed_reactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id UUID NOT NULL REFERENCES public.vibe_feed(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  reaction public.reaction_key NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (post_id, user_id)
);
CREATE INDEX feed_reactions_post_idx ON public.feed_reactions (post_id);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.feed_reactions TO authenticated;
GRANT SELECT ON public.feed_reactions TO anon;
GRANT ALL ON public.feed_reactions TO service_role;
ALTER TABLE public.feed_reactions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "feed reactions read" ON public.feed_reactions FOR SELECT USING (true);
CREATE POLICY "feed reactions own write" ON public.feed_reactions FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "feed reactions own update" ON public.feed_reactions FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "feed reactions own delete" ON public.feed_reactions FOR DELETE TO authenticated USING (user_id = auth.uid());

CREATE TABLE public.social_connections (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  follower_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  following_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  state TEXT NOT NULL DEFAULT 'active',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (follower_id, following_id)
);
CREATE INDEX social_following_idx ON public.social_connections (following_id);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.social_connections TO authenticated;
GRANT SELECT ON public.social_connections TO anon;
GRANT ALL ON public.social_connections TO service_role;
ALTER TABLE public.social_connections ENABLE ROW LEVEL SECURITY;
CREATE POLICY "social read" ON public.social_connections FOR SELECT USING (true);
CREATE POLICY "social insert own" ON public.social_connections FOR INSERT TO authenticated WITH CHECK (follower_id = auth.uid() AND following_id <> auth.uid());
CREATE POLICY "social delete own" ON public.social_connections FOR DELETE TO authenticated USING (follower_id = auth.uid());

CREATE TABLE public.user_restrictions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  target_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  kind TEXT NOT NULL CHECK (kind IN ('block','mute','restrict')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (user_id, target_id, kind)
);
GRANT SELECT, INSERT, DELETE ON public.user_restrictions TO authenticated;
GRANT ALL ON public.user_restrictions TO service_role;
ALTER TABLE public.user_restrictions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "restrictions own" ON public.user_restrictions FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "restrictions insert own" ON public.user_restrictions FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "restrictions delete own" ON public.user_restrictions FOR DELETE TO authenticated USING (user_id = auth.uid());

CREATE TABLE public.chats (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  kind TEXT NOT NULL DEFAULT 'direct',
  created_by UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  last_message_at TIMESTAMPTZ
);
CREATE TABLE public.chat_participants (
  chat_id UUID NOT NULL REFERENCES public.chats(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  joined_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (chat_id, user_id)
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.chats TO authenticated;
GRANT SELECT, INSERT, DELETE ON public.chat_participants TO authenticated;
GRANT ALL ON public.chats, public.chat_participants TO service_role;
ALTER TABLE public.chats ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.chat_participants ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.is_chat_member(_chat_id UUID, _user_id UUID)
RETURNS BOOLEAN LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT EXISTS (SELECT 1 FROM public.chat_participants WHERE chat_id = _chat_id AND user_id = _user_id);
$$;
CREATE POLICY "chats member read" ON public.chats FOR SELECT TO authenticated USING (public.is_chat_member(id, auth.uid()));
CREATE POLICY "chats create" ON public.chats FOR INSERT TO authenticated WITH CHECK (created_by = auth.uid());
CREATE POLICY "chats member update" ON public.chats FOR UPDATE TO authenticated USING (public.is_chat_member(id, auth.uid())) WITH CHECK (true);
CREATE POLICY "participants read" ON public.chat_participants FOR SELECT TO authenticated USING (public.is_chat_member(chat_id, auth.uid()));
CREATE POLICY "participants add" ON public.chat_participants FOR INSERT TO authenticated WITH CHECK (
  user_id = auth.uid() OR EXISTS (SELECT 1 FROM public.chats c WHERE c.id = chat_id AND c.created_by = auth.uid())
);
CREATE POLICY "participants leave" ON public.chat_participants FOR DELETE TO authenticated USING (user_id = auth.uid());

CREATE TABLE public.chat_messages (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id UUID NOT NULL REFERENCES public.chats(id) ON DELETE CASCADE,
  sender_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  body TEXT,
  media_url TEXT,
  reply_to UUID REFERENCES public.chat_messages(id) ON DELETE SET NULL,
  reaction public.reaction_key,
  read_at TIMESTAMPTZ,
  deleted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX chat_messages_chat_idx ON public.chat_messages (chat_id, created_at DESC);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.chat_messages TO authenticated;
GRANT ALL ON public.chat_messages TO service_role;
ALTER TABLE public.chat_messages ENABLE ROW LEVEL SECURITY;
CREATE POLICY "messages member read" ON public.chat_messages FOR SELECT TO authenticated USING (public.is_chat_member(chat_id, auth.uid()));
CREATE POLICY "messages send" ON public.chat_messages FOR INSERT TO authenticated WITH CHECK (sender_id = auth.uid() AND public.is_chat_member(chat_id, auth.uid()));
CREATE POLICY "messages update own" ON public.chat_messages FOR UPDATE TO authenticated USING (sender_id = auth.uid() OR public.is_chat_member(chat_id, auth.uid())) WITH CHECK (true);
CREATE POLICY "messages delete own" ON public.chat_messages FOR DELETE TO authenticated USING (sender_id = auth.uid());

CREATE TABLE public.calls (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  chat_id UUID REFERENCES public.chats(id) ON DELETE SET NULL,
  caller_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  callee_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  kind TEXT NOT NULL CHECK (kind IN ('audio','video')),
  state TEXT NOT NULL DEFAULT 'ringing',
  started_at TIMESTAMPTZ,
  ended_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE ON public.calls TO authenticated;
GRANT ALL ON public.calls TO service_role;
ALTER TABLE public.calls ENABLE ROW LEVEL SECURITY;
CREATE POLICY "calls participants read" ON public.calls FOR SELECT TO authenticated USING (caller_id = auth.uid() OR callee_id = auth.uid());
CREATE POLICY "calls start" ON public.calls FOR INSERT TO authenticated WITH CHECK (caller_id = auth.uid());
CREATE POLICY "calls participants update" ON public.calls FOR UPDATE TO authenticated USING (caller_id = auth.uid() OR callee_id = auth.uid()) WITH CHECK (true);

CREATE TABLE public.notifications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  category TEXT NOT NULL,
  title TEXT NOT NULL,
  body TEXT,
  payload JSONB NOT NULL DEFAULT '{}'::jsonb,
  is_read BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX notifications_user_idx ON public.notifications (user_id, created_at DESC);
GRANT SELECT, UPDATE, DELETE ON public.notifications TO authenticated;
GRANT ALL ON public.notifications TO service_role;
ALTER TABLE public.notifications ENABLE ROW LEVEL SECURITY;
CREATE POLICY "notifications own read" ON public.notifications FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "notifications own update" ON public.notifications FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "notifications own delete" ON public.notifications FOR DELETE TO authenticated USING (user_id = auth.uid());

CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE base_name TEXT; final_name TEXT; n INT := 0;
BEGIN
  base_name := lower(regexp_replace(coalesce(NEW.raw_user_meta_data->>'username', split_part(coalesce(NEW.email,'vyzuner'),'@',1)), '[^a-z0-9_]', '', 'g'));
  IF base_name = '' OR base_name IS NULL THEN base_name := 'vyzuner'; END IF;
  final_name := base_name;
  WHILE EXISTS (SELECT 1 FROM public.profiles WHERE username = final_name) LOOP
    n := n + 1; final_name := base_name || n::text;
  END LOOP;
  INSERT INTO public.profiles (id, username, display_name)
  VALUES (NEW.id, final_name, coalesce(NEW.raw_user_meta_data->>'display_name', final_name));
  INSERT INTO public.user_preferences (user_id) VALUES (NEW.id);
  INSERT INTO public.user_roles (user_id, role) VALUES (NEW.id, 'user');
  RETURN NEW;
END; $$;
CREATE TRIGGER on_auth_user_created AFTER INSERT ON auth.users FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

REVOKE ALL ON FUNCTION public.handle_new_user() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.set_updated_at() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.has_role(uuid, public.app_role) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.is_staff(uuid) FROM PUBLIC, anon;
REVOKE ALL ON FUNCTION public.is_chat_member(uuid, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.has_role(uuid, public.app_role) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.is_staff(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.is_chat_member(uuid, uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.handle_new_user() TO service_role, supabase_auth_admin;
GRANT EXECUTE ON FUNCTION public.set_updated_at() TO service_role;
CREATE TYPE public.earning_state AS ENUM ('pending','available','paid','failed','reversed');
CREATE TYPE public.earning_source AS ENUM ('reel_revenue_share','brand_mission','affiliate','fan_subscription','paid_interaction','challenge','sponsored');
CREATE TYPE public.payout_state AS ENUM ('requested','processing','paid','failed','cancelled');

CREATE TABLE public.creator_profiles (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  is_monetization_enabled BOOLEAN NOT NULL DEFAULT false,
  eligibility_state TEXT NOT NULL DEFAULT 'not_applied',
  payout_country TEXT,
  payout_currency TEXT,
  payout_method_state TEXT NOT NULL DEFAULT 'not_configured',
  tax_status TEXT NOT NULL DEFAULT 'not_provided',
  fraud_state TEXT NOT NULL DEFAULT 'clear',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE ON public.creator_profiles TO authenticated;
GRANT ALL ON public.creator_profiles TO service_role;
ALTER TABLE public.creator_profiles ENABLE ROW LEVEL SECURITY;
CREATE POLICY "creator profile own" ON public.creator_profiles FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.has_role(auth.uid(),'admin'));
CREATE POLICY "creator profile insert own" ON public.creator_profiles FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "creator profile update own" ON public.creator_profiles FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE TRIGGER creator_profiles_updated BEFORE UPDATE ON public.creator_profiles FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.creator_earnings (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  source public.earning_source NOT NULL,
  reference_id UUID,
  gross_amount NUMERIC(14,2) NOT NULL,
  platform_fee NUMERIC(14,2) NOT NULL DEFAULT 0,
  tax_amount NUMERIC(14,2) NOT NULL DEFAULT 0,
  net_amount NUMERIC(14,2) NOT NULL,
  currency TEXT NOT NULL,
  state public.earning_state NOT NULL DEFAULT 'pending',
  external_transaction_id TEXT,
  available_at TIMESTAMPTZ,
  notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX creator_earnings_user_idx ON public.creator_earnings (user_id, created_at DESC);
CREATE INDEX creator_earnings_state_idx ON public.creator_earnings (user_id, state);
GRANT SELECT ON public.creator_earnings TO authenticated;
GRANT ALL ON public.creator_earnings TO service_role;
ALTER TABLE public.creator_earnings ENABLE ROW LEVEL SECURITY;
CREATE POLICY "earnings own read" ON public.creator_earnings FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.has_role(auth.uid(),'admin'));
CREATE TRIGGER creator_earnings_updated BEFORE UPDATE ON public.creator_earnings FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.creator_payouts (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  amount NUMERIC(14,2) NOT NULL,
  currency TEXT NOT NULL,
  provider TEXT,
  provider_reference TEXT,
  state public.payout_state NOT NULL DEFAULT 'requested',
  failure_reason TEXT,
  requested_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  settled_at TIMESTAMPTZ,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX creator_payouts_user_idx ON public.creator_payouts (user_id, requested_at DESC);
GRANT SELECT ON public.creator_payouts TO authenticated;
GRANT ALL ON public.creator_payouts TO service_role;
ALTER TABLE public.creator_payouts ENABLE ROW LEVEL SECURITY;
CREATE POLICY "payouts own read" ON public.creator_payouts FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.has_role(auth.uid(),'admin'));
CREATE TRIGGER creator_payouts_updated BEFORE UPDATE ON public.creator_payouts FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.subscriptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  plan TEXT NOT NULL CHECK (plan IN ('prime','prime_creator')),
  period TEXT NOT NULL CHECK (period IN ('monthly','yearly')),
  price NUMERIC(12,2) NOT NULL,
  currency TEXT NOT NULL,
  state TEXT NOT NULL DEFAULT 'inactive',
  provider TEXT,
  provider_subscription_id TEXT,
  current_period_end TIMESTAMPTZ,
  cancel_at_period_end BOOLEAN NOT NULL DEFAULT false,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX subscriptions_user_idx ON public.subscriptions (user_id, state);
GRANT SELECT ON public.subscriptions TO authenticated;
GRANT ALL ON public.subscriptions TO service_role;
ALTER TABLE public.subscriptions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "subscriptions own read" ON public.subscriptions FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.has_role(auth.uid(),'admin'));
CREATE TRIGGER subscriptions_updated BEFORE UPDATE ON public.subscriptions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.payments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  purpose TEXT NOT NULL,
  reference_id UUID,
  amount NUMERIC(14,2) NOT NULL,
  currency TEXT NOT NULL,
  provider TEXT,
  provider_payment_id TEXT,
  status TEXT NOT NULL DEFAULT 'created',
  failure_reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX payments_user_idx ON public.payments (user_id, created_at DESC);
GRANT SELECT ON public.payments TO authenticated;
GRANT ALL ON public.payments TO service_role;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY;
CREATE POLICY "payments own read" ON public.payments FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.has_role(auth.uid(),'admin'));
CREATE TRIGGER payments_updated BEFORE UPDATE ON public.payments FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.fan_subscriptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  fan_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  creator_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  tier_name TEXT NOT NULL,
  price NUMERIC(12,2) NOT NULL,
  currency TEXT NOT NULL,
  state TEXT NOT NULL DEFAULT 'inactive',
  provider_subscription_id TEXT,
  current_period_end TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (fan_id, creator_id)
);
GRANT SELECT ON public.fan_subscriptions TO authenticated;
GRANT ALL ON public.fan_subscriptions TO service_role;
ALTER TABLE public.fan_subscriptions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "fan subs visible to parties" ON public.fan_subscriptions FOR SELECT TO authenticated USING (fan_id = auth.uid() OR creator_id = auth.uid());
CREATE TRIGGER fan_subscriptions_updated BEFORE UPDATE ON public.fan_subscriptions FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.creator_tiers (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  creator_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  price NUMERIC(12,2) NOT NULL,
  currency TEXT NOT NULL,
  benefits JSONB NOT NULL DEFAULT '[]'::jsonb,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.creator_tiers TO authenticated;
GRANT SELECT ON public.creator_tiers TO anon;
GRANT ALL ON public.creator_tiers TO service_role;
ALTER TABLE public.creator_tiers ENABLE ROW LEVEL SECURITY;
CREATE POLICY "tiers public read" ON public.creator_tiers FOR SELECT USING (is_active = true OR creator_id = auth.uid());
CREATE POLICY "tiers own write" ON public.creator_tiers FOR INSERT TO authenticated WITH CHECK (creator_id = auth.uid());
CREATE POLICY "tiers own update" ON public.creator_tiers FOR UPDATE TO authenticated USING (creator_id = auth.uid()) WITH CHECK (creator_id = auth.uid());
CREATE POLICY "tiers own delete" ON public.creator_tiers FOR DELETE TO authenticated USING (creator_id = auth.uid());

CREATE TABLE public.paid_interactions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  creator_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  buyer_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  kind TEXT NOT NULL CHECK (kind IN ('audio_session','video_session','live_experience','exclusive_content')),
  price NUMERIC(12,2) NOT NULL,
  currency TEXT NOT NULL,
  scheduled_at TIMESTAMPTZ,
  state TEXT NOT NULL DEFAULT 'listed',
  payment_id UUID REFERENCES public.payments(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE ON public.paid_interactions TO authenticated;
GRANT ALL ON public.paid_interactions TO service_role;
ALTER TABLE public.paid_interactions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "paid interactions read" ON public.paid_interactions FOR SELECT TO authenticated USING (creator_id = auth.uid() OR buyer_id = auth.uid() OR state = 'listed');
CREATE POLICY "paid interactions creator write" ON public.paid_interactions FOR INSERT TO authenticated WITH CHECK (creator_id = auth.uid());
CREATE POLICY "paid interactions creator update" ON public.paid_interactions FOR UPDATE TO authenticated USING (creator_id = auth.uid()) WITH CHECK (creator_id = auth.uid());

CREATE TABLE public.brand_campaigns (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_owner_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  brand_name TEXT NOT NULL,
  title TEXT NOT NULL,
  brief TEXT NOT NULL DEFAULT '',
  requirements JSONB NOT NULL DEFAULT '{}'::jsonb,
  budget_total NUMERIC(14,2) NOT NULL,
  payout_per_creator NUMERIC(14,2) NOT NULL,
  currency TEXT NOT NULL,
  countries TEXT[] NOT NULL DEFAULT '{}',
  deadline TIMESTAMPTZ,
  state TEXT NOT NULL DEFAULT 'draft',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX brand_campaigns_state_idx ON public.brand_campaigns (state, created_at DESC);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.brand_campaigns TO authenticated;
GRANT ALL ON public.brand_campaigns TO service_role;
ALTER TABLE public.brand_campaigns ENABLE ROW LEVEL SECURITY;
CREATE POLICY "campaigns read" ON public.brand_campaigns FOR SELECT TO authenticated USING (state = 'active' OR brand_owner_id = auth.uid() OR public.is_staff(auth.uid()));
CREATE POLICY "campaigns own write" ON public.brand_campaigns FOR INSERT TO authenticated WITH CHECK (brand_owner_id = auth.uid());
CREATE POLICY "campaigns own update" ON public.brand_campaigns FOR UPDATE TO authenticated USING (brand_owner_id = auth.uid() OR public.has_role(auth.uid(),'admin')) WITH CHECK (true);
CREATE POLICY "campaigns own delete" ON public.brand_campaigns FOR DELETE TO authenticated USING (brand_owner_id = auth.uid());
CREATE TRIGGER brand_campaigns_updated BEFORE UPDATE ON public.brand_campaigns FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.campaign_applications (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  campaign_id UUID NOT NULL REFERENCES public.brand_campaigns(id) ON DELETE CASCADE,
  creator_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  pitch TEXT NOT NULL DEFAULT '',
  submission_url TEXT,
  submission_reel_id UUID REFERENCES public.reels(id) ON DELETE SET NULL,
  state TEXT NOT NULL DEFAULT 'applied',
  review_notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (campaign_id, creator_id)
);
GRANT SELECT, INSERT, UPDATE ON public.campaign_applications TO authenticated;
GRANT ALL ON public.campaign_applications TO service_role;
ALTER TABLE public.campaign_applications ENABLE ROW LEVEL SECURITY;
CREATE POLICY "applications read" ON public.campaign_applications FOR SELECT TO authenticated USING (
  creator_id = auth.uid()
  OR EXISTS (SELECT 1 FROM public.brand_campaigns c WHERE c.id = campaign_id AND c.brand_owner_id = auth.uid())
  OR public.is_staff(auth.uid())
);
CREATE POLICY "applications creator write" ON public.campaign_applications FOR INSERT TO authenticated WITH CHECK (creator_id = auth.uid());
CREATE POLICY "applications update" ON public.campaign_applications FOR UPDATE TO authenticated USING (
  creator_id = auth.uid() OR EXISTS (SELECT 1 FROM public.brand_campaigns c WHERE c.id = campaign_id AND c.brand_owner_id = auth.uid())
) WITH CHECK (true);
CREATE TRIGGER campaign_applications_updated BEFORE UPDATE ON public.campaign_applications FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.affiliate_products (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  creator_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  product_url TEXT NOT NULL,
  image_url TEXT,
  merchant TEXT,
  commission_rate NUMERIC(5,2),
  currency TEXT NOT NULL DEFAULT 'USD',
  clicks_count BIGINT NOT NULL DEFAULT 0,
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.affiliate_products TO authenticated;
GRANT SELECT ON public.affiliate_products TO anon;
GRANT ALL ON public.affiliate_products TO service_role;
ALTER TABLE public.affiliate_products ENABLE ROW LEVEL SECURITY;
CREATE POLICY "affiliate public read" ON public.affiliate_products FOR SELECT USING (is_active = true OR creator_id = auth.uid());
CREATE POLICY "affiliate own write" ON public.affiliate_products FOR INSERT TO authenticated WITH CHECK (creator_id = auth.uid());
CREATE POLICY "affiliate own update" ON public.affiliate_products FOR UPDATE TO authenticated USING (creator_id = auth.uid()) WITH CHECK (creator_id = auth.uid());
CREATE POLICY "affiliate own delete" ON public.affiliate_products FOR DELETE TO authenticated USING (creator_id = auth.uid());

CREATE TABLE public.affiliate_conversions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  product_id UUID NOT NULL REFERENCES public.affiliate_products(id) ON DELETE CASCADE,
  creator_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  order_reference TEXT,
  order_amount NUMERIC(14,2),
  commission_amount NUMERIC(14,2),
  currency TEXT NOT NULL,
  state TEXT NOT NULL DEFAULT 'pending',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX affiliate_conversions_creator_idx ON public.affiliate_conversions (creator_id, created_at DESC);
GRANT SELECT ON public.affiliate_conversions TO authenticated;
GRANT ALL ON public.affiliate_conversions TO service_role;
ALTER TABLE public.affiliate_conversions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "affiliate conversions own read" ON public.affiliate_conversions FOR SELECT TO authenticated USING (creator_id = auth.uid() OR public.has_role(auth.uid(),'admin'));

CREATE TABLE public.creator_challenges (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  created_by UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  rules TEXT NOT NULL DEFAULT '',
  prize_pool NUMERIC(14,2) NOT NULL DEFAULT 0,
  currency TEXT NOT NULL,
  is_funded BOOLEAN NOT NULL DEFAULT false,
  deadline TIMESTAMPTZ,
  state TEXT NOT NULL DEFAULT 'draft',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT, UPDATE ON public.creator_challenges TO authenticated;
GRANT SELECT ON public.creator_challenges TO anon;
GRANT ALL ON public.creator_challenges TO service_role;
ALTER TABLE public.creator_challenges ENABLE ROW LEVEL SECURITY;
CREATE POLICY "challenges read" ON public.creator_challenges FOR SELECT USING (state IN ('active','closed') OR created_by = auth.uid());
CREATE POLICY "challenges own write" ON public.creator_challenges FOR INSERT TO authenticated WITH CHECK (created_by = auth.uid());
CREATE POLICY "challenges own update" ON public.creator_challenges FOR UPDATE TO authenticated USING (created_by = auth.uid() OR public.has_role(auth.uid(),'admin')) WITH CHECK (true);

CREATE TABLE public.challenge_submissions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  challenge_id UUID NOT NULL REFERENCES public.creator_challenges(id) ON DELETE CASCADE,
  creator_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  reel_id UUID REFERENCES public.reels(id) ON DELETE SET NULL,
  notes TEXT,
  state TEXT NOT NULL DEFAULT 'submitted',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (challenge_id, creator_id)
);
GRANT SELECT, INSERT, UPDATE ON public.challenge_submissions TO authenticated;
GRANT ALL ON public.challenge_submissions TO service_role;
ALTER TABLE public.challenge_submissions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "submissions read" ON public.challenge_submissions FOR SELECT TO authenticated USING (
  creator_id = auth.uid() OR EXISTS (SELECT 1 FROM public.creator_challenges c WHERE c.id = challenge_id AND c.created_by = auth.uid()) OR public.is_staff(auth.uid())
);
CREATE POLICY "submissions own write" ON public.challenge_submissions FOR INSERT TO authenticated WITH CHECK (creator_id = auth.uid());
CREATE POLICY "submissions own update" ON public.challenge_submissions FOR UPDATE TO authenticated USING (creator_id = auth.uid()) WITH CHECK (creator_id = auth.uid());

CREATE TABLE public.sponsored_content (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  campaign_id UUID REFERENCES public.brand_campaigns(id) ON DELETE SET NULL,
  reel_id UUID REFERENCES public.reels(id) ON DELETE CASCADE,
  advertiser_name TEXT NOT NULL,
  label TEXT NOT NULL DEFAULT 'Sponsored',
  target_countries TEXT[] NOT NULL DEFAULT '{}',
  is_active BOOLEAN NOT NULL DEFAULT true,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT ON public.sponsored_content TO authenticated, anon;
GRANT ALL ON public.sponsored_content TO service_role;
ALTER TABLE public.sponsored_content ENABLE ROW LEVEL SECURITY;
CREATE POLICY "sponsored read active" ON public.sponsored_content FOR SELECT USING (is_active = true);

CREATE TABLE public.verification_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  legal_name TEXT,
  document_kind TEXT,
  document_url TEXT,
  state TEXT NOT NULL DEFAULT 'submitted',
  review_notes TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT ON public.verification_requests TO authenticated;
GRANT ALL ON public.verification_requests TO service_role;
ALTER TABLE public.verification_requests ENABLE ROW LEVEL SECURITY;
CREATE POLICY "verification own read" ON public.verification_requests FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.is_staff(auth.uid()));
CREATE POLICY "verification own write" ON public.verification_requests FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE TRIGGER verification_requests_updated BEFORE UPDATE ON public.verification_requests FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE TABLE public.reports (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  reporter_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  target_kind TEXT NOT NULL,
  target_id UUID,
  reason TEXT NOT NULL,
  details TEXT,
  state TEXT NOT NULL DEFAULT 'open',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX reports_state_idx ON public.reports (state, created_at DESC);
GRANT SELECT, INSERT ON public.reports TO authenticated;
GRANT ALL ON public.reports TO service_role;
ALTER TABLE public.reports ENABLE ROW LEVEL SECURITY;
CREATE POLICY "reports own read" ON public.reports FOR SELECT TO authenticated USING (reporter_id = auth.uid() OR public.is_staff(auth.uid()));
CREATE POLICY "reports create" ON public.reports FOR INSERT TO authenticated WITH CHECK (reporter_id = auth.uid());

CREATE TABLE public.moderation_actions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  report_id UUID REFERENCES public.reports(id) ON DELETE SET NULL,
  moderator_id UUID REFERENCES auth.users(id) ON DELETE SET NULL,
  affected_user_id UUID REFERENCES auth.users(id) ON DELETE CASCADE,
  action TEXT NOT NULL,
  reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT ON public.moderation_actions TO authenticated;
GRANT ALL ON public.moderation_actions TO service_role;
ALTER TABLE public.moderation_actions ENABLE ROW LEVEL SECURITY;
CREATE POLICY "moderation read" ON public.moderation_actions FOR SELECT TO authenticated USING (affected_user_id = auth.uid() OR public.is_staff(auth.uid()));

CREATE TABLE public.appeals (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  action_id UUID REFERENCES public.moderation_actions(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  message TEXT NOT NULL,
  state TEXT NOT NULL DEFAULT 'open',
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT ON public.appeals TO authenticated;
GRANT ALL ON public.appeals TO service_role;
ALTER TABLE public.appeals ENABLE ROW LEVEL SECURITY;
CREATE POLICY "appeals own read" ON public.appeals FOR SELECT TO authenticated USING (user_id = auth.uid() OR public.is_staff(auth.uid()));
CREATE POLICY "appeals own write" ON public.appeals FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());

CREATE TABLE public.country_config (
  country_code TEXT PRIMARY KEY,
  is_enabled BOOLEAN NOT NULL DEFAULT true,
  supported_languages TEXT[] NOT NULL DEFAULT ARRAY['en'],
  currencies TEXT[] NOT NULL DEFAULT ARRAY['USD'],
  default_currency TEXT NOT NULL DEFAULT 'USD',
  payment_providers TEXT[] NOT NULL DEFAULT '{}',
  payout_providers TEXT[] NOT NULL DEFAULT '{}',
  tax_rules JSONB NOT NULL DEFAULT '{}'::jsonb,
  min_age SMALLINT NOT NULL DEFAULT 13,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT ON public.country_config TO authenticated, anon;
GRANT ALL ON public.country_config TO service_role;
ALTER TABLE public.country_config ENABLE ROW LEVEL SECURITY;
CREATE POLICY "country config read" ON public.country_config FOR SELECT USING (true);
CREATE POLICY "country config admin write" ON public.country_config FOR ALL TO authenticated USING (public.has_role(auth.uid(),'admin')) WITH CHECK (public.has_role(auth.uid(),'admin'));

CREATE TABLE public.feature_flags (
  key TEXT PRIMARY KEY,
  description TEXT,
  is_enabled BOOLEAN NOT NULL DEFAULT false,
  rollout_percentage SMALLINT NOT NULL DEFAULT 0,
  countries TEXT[] NOT NULL DEFAULT '{}',
  config JSONB NOT NULL DEFAULT '{}'::jsonb,
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
GRANT SELECT ON public.feature_flags TO authenticated, anon;
GRANT ALL ON public.feature_flags TO service_role;
ALTER TABLE public.feature_flags ENABLE ROW LEVEL SECURITY;
CREATE POLICY "flags read" ON public.feature_flags FOR SELECT USING (true);
CREATE POLICY "flags admin write" ON public.feature_flags FOR ALL TO authenticated USING (public.has_role(auth.uid(),'admin')) WITH CHECK (public.has_role(auth.uid(),'admin'));

INSERT INTO public.country_config (country_code, supported_languages, currencies, default_currency, payment_providers, payout_providers, tax_rules)
VALUES
  ('IN', ARRAY['en','hi','bn','ta','te','mr'], ARRAY['INR'], 'INR', '{}', '{}', '{"gst":"configurable"}'),
  ('US', ARRAY['en','es'], ARRAY['USD'], 'USD', '{}', '{}', '{"1099":"configurable"}'),
  ('GB', ARRAY['en'], ARRAY['GBP'], 'GBP', '{}', '{}', '{}'),
  ('AE', ARRAY['en','ar'], ARRAY['AED'], 'AED', '{}', '{}', '{}'),
  ('DE', ARRAY['de','en'], ARRAY['EUR'], 'EUR', '{}', '{}', '{"vat":"configurable"}');

INSERT INTO public.feature_flags (key, description, is_enabled, rollout_percentage) VALUES
  ('reels_upload','Creator reel uploads', false, 0),
  ('monetization','Real-money creator monetization', false, 0),
  ('payments','Server-verified payment checkout', false, 0),
  ('brand_marketplace','Brand missions marketplace', false, 0),
  ('calls','Audio and video calls', false, 0),
  ('ai_aura','AI-powered aura readings', true, 100);
CREATE OR REPLACE FUNCTION public.block_secret_sender(_message_id uuid) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$ DECLARE _sender uuid; BEGIN IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Unauthorized'; END IF; SELECT sender_id INTO _sender FROM public.secret_messages WHERE id = _message_id AND recipient_id = auth.uid(); IF _sender IS NULL THEN RAISE EXCEPTION 'Sender unavailable'; END IF; INSERT INTO public.user_restrictions(user_id,target_id,kind) VALUES(auth.uid(),_sender,'block') ON CONFLICT(user_id,target_id,kind) DO NOTHING; UPDATE public.secret_messages SET is_hidden = true WHERE recipient_id = auth.uid() AND sender_id = _sender; END; $$;
REVOKE ALL ON FUNCTION public.block_secret_sender(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.block_secret_sender(uuid) TO authenticated;
REVOKE INSERT ON public.secret_messages FROM authenticated;
GRANT ALL ON public.secret_messages TO service_role;
COMMENT ON FUNCTION public.block_secret_sender(uuid) IS 'Blocks an anonymous sender without returning their identity. Verifies current user owns the message.';
COMMENT ON TABLE public.secret_messages IS 'New messages are written only by server-side moderated delivery; authenticated clients cannot bypass moderation with direct inserts.';

DROP POLICY IF EXISTS "reels public read" ON public.reels;
CREATE POLICY "reels public read" ON public.reels FOR SELECT TO anon, authenticated USING (is_published = true AND moderation_state <> 'removed');
CREATE POLICY "reels owner or staff read" ON public.reels FOR SELECT TO authenticated USING (creator_id = auth.uid() OR public.is_staff(auth.uid()));

DROP POLICY IF EXISTS "vibe feed read" ON public.vibe_feed;
CREATE POLICY "vibe feed public read" ON public.vibe_feed FOR SELECT TO anon, authenticated USING (moderation_state <> 'removed');
CREATE POLICY "vibe feed owner or staff read" ON public.vibe_feed FOR SELECT TO authenticated USING (author_id = auth.uid() OR public.is_staff(auth.uid()));

ALTER TABLE public.reels
  ADD COLUMN visibility TEXT NOT NULL DEFAULT 'public' CHECK (visibility IN ('public','secret_drop','friends')),
  ADD COLUMN tagged_usernames TEXT[] NOT NULL DEFAULT '{}',
  ADD COLUMN video_path TEXT,
  ADD COLUMN cover_path TEXT;

CREATE OR REPLACE FUNCTION public.guard_reel_moderation()
RETURNS TRIGGER LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF auth.uid() IS NULL OR public.is_staff(auth.uid()) THEN RETURN NEW; END IF;
  IF TG_OP = 'INSERT' THEN
    NEW.moderation_state := 'pending';
    NEW.is_sponsored := false;
    NEW.views_count := 0;
    NEW.watch_seconds := 0;
  ELSE
    NEW.moderation_state := OLD.moderation_state;
    NEW.is_sponsored := OLD.is_sponsored;
    NEW.views_count := OLD.views_count;
    NEW.watch_seconds := OLD.watch_seconds;
    NEW.creator_id := OLD.creator_id;
  END IF;
  RETURN NEW;
END; $$;
REVOKE ALL ON FUNCTION public.guard_reel_moderation() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER reels_guard_moderation BEFORE INSERT OR UPDATE ON public.reels FOR EACH ROW EXECUTE FUNCTION public.guard_reel_moderation();

DROP POLICY IF EXISTS "reels public read" ON public.reels;
CREATE POLICY "reels public read" ON public.reels FOR SELECT TO anon, authenticated
  USING (is_published = true AND moderation_state <> 'removed' AND visibility = 'public');
CREATE POLICY "reels friends read" ON public.reels FOR SELECT TO authenticated
  USING (is_published = true AND moderation_state <> 'removed' AND visibility = 'friends'
    AND EXISTS (SELECT 1 FROM public.social_connections c WHERE c.follower_id = auth.uid() AND c.following_id = reels.creator_id AND c.state = 'active'));

CREATE POLICY "reel media upload own" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'reel-media' AND (storage.foldername(name))[1] = auth.uid()::text);
CREATE POLICY "reel media read own" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'reel-media' AND (storage.foldername(name))[1] = auth.uid()::text);
CREATE POLICY "reel media delete own" ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'reel-media' AND (storage.foldername(name))[1] = auth.uid()::text);
CREATE POLICY "reel media read published" ON storage.objects FOR SELECT TO anon, authenticated
  USING (bucket_id = 'reel-media' AND EXISTS (
    SELECT 1 FROM public.reels r
    WHERE (r.video_path = storage.objects.name OR r.cover_path = storage.objects.name)
      AND r.is_published = true AND r.moderation_state = 'approved' AND r.visibility = 'public'));
CREATE POLICY "reel media read friends" ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'reel-media' AND EXISTS (
    SELECT 1 FROM public.reels r
    JOIN public.social_connections c ON c.following_id = r.creator_id AND c.follower_id = auth.uid() AND c.state = 'active'
    WHERE (r.video_path = storage.objects.name OR r.cover_path = storage.objects.name)
      AND r.is_published = true AND r.moderation_state = 'approved' AND r.visibility = 'friends'));

ALTER POLICY "campaigns own update" ON public.brand_campaigns
  WITH CHECK ((brand_owner_id = auth.uid()) OR public.has_role(auth.uid(), 'admin'::public.app_role));
ALTER POLICY "calls participants update" ON public.calls
  WITH CHECK ((caller_id = auth.uid()) OR (callee_id = auth.uid()));
ALTER POLICY "applications update" ON public.campaign_applications
  WITH CHECK ((creator_id = auth.uid()) OR (EXISTS (SELECT 1 FROM public.brand_campaigns c WHERE c.id = campaign_applications.campaign_id AND c.brand_owner_id = auth.uid())));
ALTER POLICY "messages update own" ON public.chat_messages
  USING (sender_id = auth.uid())
  WITH CHECK ((sender_id = auth.uid()) AND public.is_chat_member(chat_id, auth.uid()));
ALTER POLICY "chats member update" ON public.chats
  WITH CHECK (public.is_chat_member(id, auth.uid()));
ALTER POLICY "challenges own update" ON public.creator_challenges
  WITH CHECK ((created_by = auth.uid()) OR public.has_role(auth.uid(), 'admin'::public.app_role));
ALTER POLICY "reels update own" ON public.reels
  WITH CHECK ((creator_id = auth.uid()) OR public.is_staff(auth.uid()));
ALTER POLICY "vibe feed update own" ON public.vibe_feed
  WITH CHECK ((author_id = auth.uid()) OR public.is_staff(auth.uid()));

DROP POLICY IF EXISTS "social read" ON public.social_connections;
CREATE POLICY "social read own" ON public.social_connections
  FOR SELECT TO authenticated
  USING ((follower_id = auth.uid()) OR (following_id = auth.uid()));

DROP POLICY IF EXISTS "reel reactions read" ON public.reel_reactions;
CREATE POLICY "reel reactions read own" ON public.reel_reactions
  FOR SELECT TO authenticated USING (user_id = auth.uid());

DROP POLICY IF EXISTS "feed reactions read" ON public.feed_reactions;
CREATE POLICY "feed reactions read own" ON public.feed_reactions
  FOR SELECT TO authenticated USING (user_id = auth.uid());

CREATE OR REPLACE FUNCTION public.reel_like_counts(_reel_ids uuid[])
RETURNS TABLE (reel_id uuid, likes bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public
AS $$
  SELECT rr.reel_id, count(*)::bigint AS likes
  FROM public.reel_reactions rr
  JOIN public.reels r ON r.id = rr.reel_id
  WHERE rr.reel_id = ANY (_reel_ids[1:100])
    AND r.is_published = true
    AND r.moderation_state <> 'removed'
  GROUP BY rr.reel_id
$$;
REVOKE ALL ON FUNCTION public.reel_like_counts(uuid[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.reel_like_counts(uuid[]) TO anon, authenticated;
-- ===== 0001_vyzun_live_features.sql =====
ALTER TABLE public.secret_messages ADD COLUMN IF NOT EXISTS expires_at timestamptz NOT NULL DEFAULT (now() + interval '24 hours');
UPDATE public.secret_messages SET expires_at = created_at + interval '24 hours';
DROP POLICY IF EXISTS "secrets recipient read" ON public.secret_messages;
CREATE POLICY "secrets recipient read" ON public.secret_messages FOR SELECT TO authenticated
  USING ((recipient_id = auth.uid() AND expires_at > now()) OR public.is_staff(auth.uid()));
CREATE INDEX IF NOT EXISTS secret_messages_recipient_expiry_idx ON public.secret_messages (recipient_id, expires_at DESC);
CREATE INDEX IF NOT EXISTS secret_messages_sender_idx ON public.secret_messages (sender_id);
CREATE INDEX IF NOT EXISTS secret_replies_message_idx ON public.secret_replies (message_id, created_at);
CREATE INDEX IF NOT EXISTS secret_replies_author_idx ON public.secret_replies (author_id);

CREATE TABLE public.reel_comments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reel_id uuid NOT NULL REFERENCES public.reels(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  body text NOT NULL CHECK (char_length(btrim(body)) BETWEEN 1 AND 300),
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.reel_comments TO anon;
GRANT SELECT, INSERT, DELETE ON public.reel_comments TO authenticated;
GRANT ALL ON public.reel_comments TO service_role;
ALTER TABLE public.reel_comments ENABLE ROW LEVEL SECURITY;
CREATE POLICY "comments read visible reels" ON public.reel_comments FOR SELECT TO anon, authenticated
  USING (EXISTS (SELECT 1 FROM public.reels r WHERE r.id = reel_id));
CREATE POLICY "comments insert own" ON public.reel_comments FOR INSERT TO authenticated
  WITH CHECK (
    user_id = auth.uid()
    AND EXISTS (SELECT 1 FROM public.reels r WHERE r.id = reel_id AND r.is_published AND r.moderation_state = 'approved')
    AND NOT EXISTS (
      SELECT 1 FROM public.reels r JOIN public.user_restrictions ur ON ur.user_id = r.creator_id
      WHERE r.id = reel_id AND ur.target_id = auth.uid() AND ur.kind = 'block'
    )
  );
CREATE POLICY "comments delete own or creator" ON public.reel_comments FOR DELETE TO authenticated
  USING (user_id = auth.uid() OR EXISTS (SELECT 1 FROM public.reels r WHERE r.id = reel_id AND r.creator_id = auth.uid()));
CREATE INDEX reel_comments_reel_idx ON public.reel_comments (reel_id, created_at DESC);
CREATE INDEX reel_comments_user_idx ON public.reel_comments (user_id, created_at DESC);

CREATE OR REPLACE FUNCTION public.reel_comment_counts(_reel_ids uuid[])
RETURNS TABLE(reel_id uuid, comments bigint)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = public
AS $$ SELECT c.reel_id, count(*)::bigint FROM public.reel_comments c WHERE c.reel_id = ANY(_reel_ids) GROUP BY c.reel_id $$;
GRANT EXECUTE ON FUNCTION public.reel_comment_counts(uuid[]) TO anon, authenticated;

CREATE TABLE public.campus_pins (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL UNIQUE,
  emoji text NOT NULL DEFAULT '📍' CHECK (char_length(emoji) BETWEEN 1 AND 8),
  note text NOT NULL DEFAULT '' CHECK (char_length(note) <= 80),
  x numeric(5,2) NOT NULL CHECK (x BETWEEN 4 AND 96),
  y numeric(5,2) NOT NULL CHECK (y BETWEEN 4 AND 96),
  expires_at timestamptz NOT NULL DEFAULT (now() + interval '24 hours'),
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.campus_pins TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.campus_pins TO authenticated;
GRANT ALL ON public.campus_pins TO service_role;
ALTER TABLE public.campus_pins ENABLE ROW LEVEL SECURITY;
CREATE POLICY "pins read active" ON public.campus_pins FOR SELECT TO anon, authenticated
  USING (expires_at > now() OR user_id = auth.uid());
CREATE POLICY "pins insert own" ON public.campus_pins FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "pins update own" ON public.campus_pins FOR UPDATE TO authenticated USING (user_id = auth.uid()) WITH CHECK (user_id = auth.uid());
CREATE POLICY "pins delete own" ON public.campus_pins FOR DELETE TO authenticated USING (user_id = auth.uid());
CREATE INDEX campus_pins_expiry_idx ON public.campus_pins (expires_at DESC);

CREATE OR REPLACE FUNCTION public.campus_pin_window()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  NEW.created_at := now();
  NEW.expires_at := now() + interval '24 hours';
  RETURN NEW;
END $$;
CREATE TRIGGER campus_pins_window BEFORE INSERT OR UPDATE ON public.campus_pins
  FOR EACH ROW EXECUTE FUNCTION public.campus_pin_window();

CREATE OR REPLACE FUNCTION public.start_direct_chat(_username text)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE
  _me uuid := auth.uid();
  _other uuid;
  _pref text;
  _chat uuid;
BEGIN
  IF _me IS NULL THEN RAISE EXCEPTION 'not_signed_in'; END IF;
  SELECT id INTO _other FROM public.profiles WHERE lower(username) = lower(btrim(_username)) LIMIT 1;
  IF _other IS NULL THEN RAISE EXCEPTION 'user_not_found'; END IF;
  IF _other = _me THEN RAISE EXCEPTION 'cannot_message_self'; END IF;
  IF EXISTS (SELECT 1 FROM public.user_restrictions WHERE kind = 'block'
             AND ((user_id = _other AND target_id = _me) OR (user_id = _me AND target_id = _other))) THEN
    RAISE EXCEPTION 'not_accepting';
  END IF;
  SELECT c.id INTO _chat FROM public.chats c
    JOIN public.chat_participants a ON a.chat_id = c.id AND a.user_id = _me
    JOIN public.chat_participants b ON b.chat_id = c.id AND b.user_id = _other
    WHERE c.kind = 'direct' LIMIT 1;
  IF _chat IS NOT NULL THEN RETURN _chat; END IF;
  SELECT who_can_message INTO _pref FROM public.user_preferences WHERE user_id = _other;
  IF _pref = 'nobody' THEN RAISE EXCEPTION 'not_accepting'; END IF;
  IF _pref = 'vibers' AND NOT EXISTS (SELECT 1 FROM public.social_connections
       WHERE follower_id = _other AND following_id = _me AND state = 'active') THEN
    RAISE EXCEPTION 'vibers_only';
  END IF;
  INSERT INTO public.chats (kind, created_by) VALUES ('direct', _me) RETURNING id INTO _chat;
  INSERT INTO public.chat_participants (chat_id, user_id) VALUES (_chat, _me), (_chat, _other);
  RETURN _chat;
END $$;
REVOKE ALL ON FUNCTION public.start_direct_chat(text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.start_direct_chat(text) TO authenticated;

CREATE OR REPLACE FUNCTION public.bump_chat_activity()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  UPDATE public.chats SET last_message_at = NEW.created_at WHERE id = NEW.chat_id;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.bump_chat_activity() FROM public, anon, authenticated;
CREATE TRIGGER chat_messages_bump AFTER INSERT ON public.chat_messages
  FOR EACH ROW EXECUTE FUNCTION public.bump_chat_activity();

ALTER PUBLICATION supabase_realtime ADD TABLE public.chat_messages;
ALTER PUBLICATION supabase_realtime ADD TABLE public.campus_pins;

CREATE INDEX IF NOT EXISTS chat_participants_user_idx ON public.chat_participants (user_id, chat_id);
CREATE INDEX IF NOT EXISTS chats_activity_idx ON public.chats (last_message_at DESC NULLS LAST);
CREATE INDEX IF NOT EXISTS chats_created_by_idx ON public.chats (created_by);
CREATE INDEX IF NOT EXISTS chat_messages_sender_idx ON public.chat_messages (sender_id, created_at DESC);
CREATE INDEX IF NOT EXISTS chat_messages_unread_idx ON public.chat_messages (chat_id) WHERE read_at IS NULL;
CREATE INDEX IF NOT EXISTS chat_messages_reply_idx ON public.chat_messages (reply_to) WHERE reply_to IS NOT NULL;
CREATE INDEX IF NOT EXISTS reel_reactions_user_idx ON public.reel_reactions (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS reels_live_feed_idx ON public.reels (created_at DESC) WHERE is_published AND moderation_state = 'approved';
CREATE INDEX IF NOT EXISTS reels_trending_idx ON public.reels (views_count DESC) WHERE is_published AND moderation_state = 'approved';
CREATE INDEX IF NOT EXISTS social_follower_idx ON public.social_connections (follower_id, state);
CREATE INDEX IF NOT EXISTS user_restrictions_pair_idx ON public.user_restrictions (user_id, target_id, kind);
CREATE INDEX IF NOT EXISTS user_restrictions_target_idx ON public.user_restrictions (target_id, kind);
CREATE INDEX IF NOT EXISTS notifications_unread_idx ON public.notifications (user_id) WHERE NOT is_read;
CREATE INDEX IF NOT EXISTS vibe_feed_created_idx ON public.vibe_feed (created_at DESC);
CREATE INDEX IF NOT EXISTS vibe_feed_author_idx ON public.vibe_feed (author_id, created_at DESC);
CREATE INDEX IF NOT EXISTS feed_reactions_user_idx ON public.feed_reactions (user_id);
CREATE INDEX IF NOT EXISTS crush_selections_crush_idx ON public.crush_selections (crush_id);
CREATE INDEX IF NOT EXISTS calls_caller_idx ON public.calls (caller_id, created_at DESC);
CREATE INDEX IF NOT EXISTS calls_callee_idx ON public.calls (callee_id, created_at DESC);
CREATE INDEX IF NOT EXISTS aura_cards_scan_idx ON public.aura_cards (scan_id);
CREATE INDEX IF NOT EXISTS reports_reporter_idx ON public.reports (reporter_id);
CREATE INDEX IF NOT EXISTS profiles_created_idx ON public.profiles (created_at DESC);

CREATE POLICY "avatars read all" ON storage.objects FOR SELECT TO anon, authenticated
  USING (bucket_id = 'avatars');
CREATE POLICY "avatars upload own" ON storage.objects FOR INSERT TO authenticated
  WITH CHECK (bucket_id = 'avatars' AND (storage.foldername(name))[1] = auth.uid()::text);
CREATE POLICY "avatars update own" ON storage.objects FOR UPDATE TO authenticated
  USING (bucket_id = 'avatars' AND (storage.foldername(name))[1] = auth.uid()::text)
  WITH CHECK (bucket_id = 'avatars' AND (storage.foldername(name))[1] = auth.uid()::text);
CREATE POLICY "avatars delete own" ON storage.objects FOR DELETE TO authenticated
  USING (bucket_id = 'avatars' AND (storage.foldername(name))[1] = auth.uid()::text);

CREATE OR REPLACE FUNCTION public.sync_vibe_counts()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _ids uuid[];
BEGIN
  IF TG_OP = 'DELETE' THEN _ids := ARRAY[OLD.follower_id, OLD.following_id];
  ELSIF TG_OP = 'INSERT' THEN _ids := ARRAY[NEW.follower_id, NEW.following_id];
  ELSE _ids := ARRAY[NEW.follower_id, NEW.following_id, OLD.follower_id, OLD.following_id];
  END IF;
  UPDATE public.profiles p SET
    vibers_count = (SELECT count(*) FROM public.social_connections c WHERE c.following_id = p.id AND c.state = 'active'),
    vibing_count = (SELECT count(*) FROM public.social_connections c WHERE c.follower_id = p.id AND c.state = 'active')
  WHERE p.id = ANY(_ids);
  RETURN NULL;
END $$;
REVOKE ALL ON FUNCTION public.sync_vibe_counts() FROM public, anon, authenticated;
CREATE TRIGGER social_connections_counts AFTER INSERT OR UPDATE OR DELETE ON public.social_connections
  FOR EACH ROW EXECUTE FUNCTION public.sync_vibe_counts();
UPDATE public.profiles p SET
  vibers_count = (SELECT count(*) FROM public.social_connections c WHERE c.following_id = p.id AND c.state = 'active'),
  vibing_count = (SELECT count(*) FROM public.social_connections c WHERE c.follower_id = p.id AND c.state = 'active');

CREATE OR REPLACE FUNCTION public.mark_chat_read(_chat_id uuid)
RETURNS void LANGUAGE sql SECURITY DEFINER SET search_path = public AS $$
  UPDATE public.chat_messages SET read_at = now()
  WHERE chat_id = _chat_id AND read_at IS NULL AND sender_id <> auth.uid()
    AND public.is_chat_member(_chat_id, auth.uid());
$$;
REVOKE ALL ON FUNCTION public.mark_chat_read(uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.mark_chat_read(uuid) TO authenticated;
-- ===== 0002_vyzun_safety_engagement_notifications.sql =====
CREATE OR REPLACE FUNCTION public.contains_blocked_words(_text text)
RETURNS boolean
LANGUAGE sql
IMMUTABLE
SET search_path = public
AS $$
  SELECT coalesce(translate(lower(_text), '013457@$!', 'oieastasi'), '') ~*
    ('\m(f+u+c+k+\w*|motherf\w*|sh+i+t+(s|ty|tier|ting|head\w*|hole\w*)?|bullshit\w*|b+i+t+c+h+(es|y|ing)?|cunts?|dick(s|head\w*)?|cocks?|puss(y|ies)|assholes?|bastards?|whores?|sluts?|slutty|porn\w*|nudes?|nudity|blowjobs?|handjobs?|dildos?|rape|raped|rapes|raping|rapists?|nigg\w*|nigas?|fags?|faggots?|retard\w*|kys|chinks?|spics?|kikes?|trann(y|ies)|wetbacks?)\M'
     || '|kill\s+(yo)?ur\s*self')
$$;

CREATE OR REPLACE FUNCTION public.guard_blocked_words()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = public
AS $$
DECLARE
  col text;
  val text;
BEGIN
  FOREACH col IN ARRAY TG_ARGV LOOP
    val := to_jsonb(NEW) ->> col;
    IF val IS NULL THEN CONTINUE; END IF;
    IF TG_OP = 'UPDATE' AND (to_jsonb(OLD) ->> col) IS NOT DISTINCT FROM val THEN CONTINUE; END IF;
    IF public.contains_blocked_words(val) THEN
      RAISE EXCEPTION 'profanity_blocked' USING ERRCODE = 'P0001', HINT = 'Please keep it clean.';
    END IF;
  END LOOP;
  RETURN NEW;
END
$$;

CREATE OR REPLACE FUNCTION public.enforce_rate_limit()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  uid uuid;
  n integer;
  lim integer := TG_ARGV[1]::integer;
  secs integer := TG_ARGV[2]::integer;
BEGIN
  uid := nullif(to_jsonb(NEW) ->> TG_ARGV[0], '')::uuid;
  IF uid IS NULL THEN RETURN NEW; END IF;
  EXECUTE format('SELECT count(*) FROM %I.%I WHERE %I = $1 AND created_at > now() - make_interval(secs => $2)', TG_TABLE_SCHEMA, TG_TABLE_NAME, TG_ARGV[0])
    INTO n USING uid, secs;
  IF n >= lim THEN
    RAISE EXCEPTION 'rate_limited' USING ERRCODE = 'P0001', HINT = 'Slow down and try again in a minute.';
  END IF;
  RETURN NEW;
END
$$;

CREATE OR REPLACE FUNCTION public.guard_chat_block()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF EXISTS (
    SELECT 1 FROM public.chat_participants p
    JOIN public.user_restrictions r ON r.kind = 'block'
      AND ((r.user_id = p.user_id AND r.target_id = NEW.sender_id) OR (r.user_id = NEW.sender_id AND r.target_id = p.user_id))
    WHERE p.chat_id = NEW.chat_id AND p.user_id <> NEW.sender_id
  ) THEN
    RAISE EXCEPTION 'blocked' USING ERRCODE = 'P0001';
  END IF;
  RETURN NEW;
END
$$;

DROP TRIGGER IF EXISTS profiles_blocked_words ON public.profiles;
CREATE TRIGGER profiles_blocked_words BEFORE UPDATE OF bio, display_name, username ON public.profiles
  FOR EACH ROW EXECUTE FUNCTION public.guard_blocked_words('bio', 'display_name', 'username');
DROP TRIGGER IF EXISTS reel_comments_blocked_words ON public.reel_comments;
CREATE TRIGGER reel_comments_blocked_words BEFORE INSERT OR UPDATE OF body ON public.reel_comments
  FOR EACH ROW EXECUTE FUNCTION public.guard_blocked_words('body');
DROP TRIGGER IF EXISTS secret_messages_blocked_words ON public.secret_messages;
CREATE TRIGGER secret_messages_blocked_words BEFORE INSERT ON public.secret_messages
  FOR EACH ROW EXECUTE FUNCTION public.guard_blocked_words('body');
DROP TRIGGER IF EXISTS secret_replies_blocked_words ON public.secret_replies;
CREATE TRIGGER secret_replies_blocked_words BEFORE INSERT ON public.secret_replies
  FOR EACH ROW EXECUTE FUNCTION public.guard_blocked_words('body');
DROP TRIGGER IF EXISTS vibe_feed_blocked_words ON public.vibe_feed;
CREATE TRIGGER vibe_feed_blocked_words BEFORE INSERT ON public.vibe_feed
  FOR EACH ROW EXECUTE FUNCTION public.guard_blocked_words('body');

DROP TRIGGER IF EXISTS chat_messages_rate_limit ON public.chat_messages;
CREATE TRIGGER chat_messages_rate_limit BEFORE INSERT ON public.chat_messages
  FOR EACH ROW EXECUTE FUNCTION public.enforce_rate_limit('sender_id', '30', '60');
DROP TRIGGER IF EXISTS reel_comments_rate_limit ON public.reel_comments;
CREATE TRIGGER reel_comments_rate_limit BEFORE INSERT ON public.reel_comments
  FOR EACH ROW EXECUTE FUNCTION public.enforce_rate_limit('user_id', '10', '60');
DROP TRIGGER IF EXISTS secret_messages_rate_limit ON public.secret_messages;
CREATE TRIGGER secret_messages_rate_limit BEFORE INSERT ON public.secret_messages
  FOR EACH ROW EXECUTE FUNCTION public.enforce_rate_limit('sender_id', '5', '60');
DROP TRIGGER IF EXISTS reports_rate_limit ON public.reports;
CREATE TRIGGER reports_rate_limit BEFORE INSERT ON public.reports
  FOR EACH ROW EXECUTE FUNCTION public.enforce_rate_limit('reporter_id', '5', '60');

DROP TRIGGER IF EXISTS chat_messages_block_guard ON public.chat_messages;
CREATE TRIGGER chat_messages_block_guard BEFORE INSERT ON public.chat_messages
  FOR EACH ROW EXECUTE FUNCTION public.guard_chat_block();

CREATE INDEX IF NOT EXISTS reports_reporter_time_idx ON public.reports (reporter_id, created_at DESC);
CREATE INDEX IF NOT EXISTS secret_messages_sender_time_idx ON public.secret_messages (sender_id, created_at DESC);
CREATE INDEX IF NOT EXISTS creator_challenges_created_by_idx ON public.creator_challenges (created_by);
CREATE INDEX IF NOT EXISTS calls_chat_idx ON public.calls (chat_id);
CREATE INDEX IF NOT EXISTS affiliate_conversions_product_idx ON public.affiliate_conversions (product_id);
CREATE INDEX IF NOT EXISTS fan_subscriptions_creator_idx ON public.fan_subscriptions (creator_id);
CREATE INDEX IF NOT EXISTS creator_tiers_creator_idx ON public.creator_tiers (creator_id);
CREATE INDEX IF NOT EXISTS paid_interactions_creator_idx ON public.paid_interactions (creator_id);
CREATE INDEX IF NOT EXISTS paid_interactions_buyer_idx ON public.paid_interactions (buyer_id);
CREATE INDEX IF NOT EXISTS paid_interactions_payment_idx ON public.paid_interactions (payment_id);
CREATE INDEX IF NOT EXISTS brand_campaigns_owner_idx ON public.brand_campaigns (brand_owner_id);
CREATE INDEX IF NOT EXISTS campaign_applications_creator_idx ON public.campaign_applications (creator_id);
CREATE INDEX IF NOT EXISTS campaign_applications_reel_idx ON public.campaign_applications (submission_reel_id);
CREATE INDEX IF NOT EXISTS affiliate_products_creator_idx ON public.affiliate_products (creator_id);
CREATE INDEX IF NOT EXISTS challenge_submissions_creator_idx ON public.challenge_submissions (creator_id);
CREATE INDEX IF NOT EXISTS challenge_submissions_reel_idx ON public.challenge_submissions (reel_id);
CREATE INDEX IF NOT EXISTS sponsored_content_campaign_idx ON public.sponsored_content (campaign_id);
CREATE INDEX IF NOT EXISTS sponsored_content_reel_idx ON public.sponsored_content (reel_id);
CREATE INDEX IF NOT EXISTS verification_requests_user_idx ON public.verification_requests (user_id);
CREATE INDEX IF NOT EXISTS moderation_actions_report_idx ON public.moderation_actions (report_id);
CREATE INDEX IF NOT EXISTS moderation_actions_moderator_idx ON public.moderation_actions (moderator_id);
CREATE INDEX IF NOT EXISTS moderation_actions_affected_idx ON public.moderation_actions (affected_user_id);
CREATE INDEX IF NOT EXISTS appeals_action_idx ON public.appeals (action_id);
CREATE INDEX IF NOT EXISTS appeals_user_idx ON public.appeals (user_id);

ALTER PUBLICATION supabase_realtime ADD TABLE public.notifications;

CREATE TABLE public.reel_fires (
  reel_id uuid NOT NULL REFERENCES public.reels(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (reel_id, user_id)
);
GRANT SELECT, INSERT, DELETE ON public.reel_fires TO authenticated;
GRANT ALL ON public.reel_fires TO service_role;
ALTER TABLE public.reel_fires ENABLE ROW LEVEL SECURITY;
CREATE POLICY "fires read own" ON public.reel_fires FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "fires add own" ON public.reel_fires FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE POLICY "fires remove own" ON public.reel_fires FOR DELETE TO authenticated USING (user_id = auth.uid());
CREATE INDEX reel_fires_user_idx ON public.reel_fires (user_id);

CREATE TABLE public.reel_shares (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  reel_id uuid NOT NULL REFERENCES public.reels(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  channel text NOT NULL DEFAULT 'link' CHECK (char_length(channel) <= 20),
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT, INSERT ON public.reel_shares TO authenticated;
GRANT ALL ON public.reel_shares TO service_role;
ALTER TABLE public.reel_shares ENABLE ROW LEVEL SECURITY;
CREATE POLICY "shares read own" ON public.reel_shares FOR SELECT TO authenticated USING (user_id = auth.uid());
CREATE POLICY "shares add own" ON public.reel_shares FOR INSERT TO authenticated WITH CHECK (user_id = auth.uid());
CREATE INDEX reel_shares_reel_idx ON public.reel_shares (reel_id);
CREATE INDEX reel_shares_user_time_idx ON public.reel_shares (user_id, created_at DESC);
CREATE TRIGGER reel_shares_rate_limit BEFORE INSERT ON public.reel_shares
  FOR EACH ROW EXECUTE FUNCTION public.enforce_rate_limit('user_id', '30', '60');

CREATE OR REPLACE FUNCTION public.reel_engagement_counts(_reel_ids uuid[])
RETURNS TABLE (reel_id uuid, fires bigint, shares bigint)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT r.id,
    (SELECT count(*) FROM public.reel_fires f WHERE f.reel_id = r.id),
    (SELECT count(*) FROM public.reel_shares s WHERE s.reel_id = r.id)
  FROM public.reels r
  WHERE r.id = ANY (_reel_ids[1:100]) AND r.is_published = true AND r.moderation_state <> 'removed'
$$;
REVOKE ALL ON FUNCTION public.reel_engagement_counts(uuid[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.reel_engagement_counts(uuid[]) TO anon, authenticated;

ALTER TABLE public.notifications ADD COLUMN IF NOT EXISTS actor_id uuid;

CREATE OR REPLACE FUNCTION public.notify_activity()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _actor text; _owner uuid;
BEGIN
  IF TG_TABLE_NAME = 'social_connections' THEN
    IF NEW.state <> 'active' THEN RETURN NEW; END IF;
    SELECT username INTO _actor FROM public.profiles WHERE id = NEW.follower_id;
    INSERT INTO public.notifications(user_id, actor_id, category, title, body, payload)
    VALUES (NEW.following_id, NEW.follower_id, 'viber', 'New Viber ✨', '@' || coalesce(_actor,'someone') || ' started vibing with you', jsonb_build_object('username', _actor));
  ELSIF TG_TABLE_NAME = 'chat_messages' THEN
    SELECT username INTO _actor FROM public.profiles WHERE id = NEW.sender_id;
    INSERT INTO public.notifications(user_id, actor_id, category, title, body, payload)
    SELECT p.user_id, NEW.sender_id, 'message', 'New message 💬', '@' || coalesce(_actor,'someone') || ': ' || left(coalesce(NEW.body,'sent a message'), 80), jsonb_build_object('chat_id', NEW.chat_id, 'username', _actor)
    FROM public.chat_participants p WHERE p.chat_id = NEW.chat_id AND p.user_id <> NEW.sender_id;
  ELSIF TG_TABLE_NAME = 'reel_reactions' THEN
    SELECT creator_id INTO _owner FROM public.reels WHERE id = NEW.reel_id;
    IF _owner IS NULL OR _owner = NEW.user_id THEN RETURN NEW; END IF;
    SELECT username INTO _actor FROM public.profiles WHERE id = NEW.user_id;
    INSERT INTO public.notifications(user_id, actor_id, category, title, body, payload)
    VALUES (_owner, NEW.user_id, 'reel_like', 'Reel liked ❤️', '@' || coalesce(_actor,'someone') || ' liked your Reel', jsonb_build_object('reel_id', NEW.reel_id, 'username', _actor));
  ELSIF TG_TABLE_NAME = 'reel_comments' THEN
    SELECT creator_id INTO _owner FROM public.reels WHERE id = NEW.reel_id;
    IF _owner IS NULL OR _owner = NEW.user_id THEN RETURN NEW; END IF;
    SELECT username INTO _actor FROM public.profiles WHERE id = NEW.user_id;
    INSERT INTO public.notifications(user_id, actor_id, category, title, body, payload)
    VALUES (_owner, NEW.user_id, 'reel_comment', 'New comment 💭', '@' || coalesce(_actor,'someone') || ': ' || left(NEW.body, 80), jsonb_build_object('reel_id', NEW.reel_id, 'username', _actor));
  ELSIF TG_TABLE_NAME = 'secret_messages' THEN
    INSERT INTO public.notifications(user_id, category, title, body, payload)
    VALUES (NEW.recipient_id, 'secret', 'New Secret drop 👻', 'Someone sent you an anonymous secret', '{}'::jsonb);
  END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.notify_activity() FROM PUBLIC, anon, authenticated;

CREATE TRIGGER social_connections_notify AFTER INSERT ON public.social_connections FOR EACH ROW EXECUTE FUNCTION public.notify_activity();
CREATE TRIGGER chat_messages_notify AFTER INSERT ON public.chat_messages FOR EACH ROW EXECUTE FUNCTION public.notify_activity();
CREATE TRIGGER reel_reactions_notify AFTER INSERT ON public.reel_reactions FOR EACH ROW EXECUTE FUNCTION public.notify_activity();
CREATE TRIGGER reel_comments_notify AFTER INSERT ON public.reel_comments FOR EACH ROW EXECUTE FUNCTION public.notify_activity();
CREATE TRIGGER secret_messages_notify AFTER INSERT ON public.secret_messages FOR EACH ROW EXECUTE FUNCTION public.notify_activity();

CREATE OR REPLACE FUNCTION public.vibe_list(_user_id uuid, _kind text)
RETURNS TABLE(id uuid, username text, display_name text, avatar_url text, is_verified boolean)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT p.id, p.username, p.display_name, p.avatar_url, p.is_verified
  FROM public.social_connections c
  JOIN public.profiles p ON p.id = CASE WHEN _kind = 'vibers' THEN c.follower_id ELSE c.following_id END
  JOIN public.profiles owner ON owner.id = _user_id
  WHERE c.state = 'active'
    AND (CASE WHEN _kind = 'vibers' THEN c.following_id ELSE c.follower_id END) = _user_id
    AND (owner.is_private = false OR owner.id = auth.uid())
    AND NOT EXISTS (SELECT 1 FROM public.user_restrictions r WHERE r.kind = 'block' AND ((r.user_id = auth.uid() AND r.target_id = p.id) OR (r.user_id = p.id AND r.target_id = auth.uid())))
  ORDER BY c.created_at DESC
  LIMIT 500
$$;
REVOKE ALL ON FUNCTION public.vibe_list(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.vibe_list(uuid, text) TO anon, authenticated;

CREATE INDEX IF NOT EXISTS notifications_actor_idx ON public.notifications (actor_id);

REVOKE ALL ON FUNCTION public.enforce_rate_limit() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.guard_chat_block() FROM PUBLIC, anon, authenticated;

ALTER TABLE public.reels
  ADD COLUMN IF NOT EXISTS song_title TEXT,
  ADD COLUMN IF NOT EXISTS artist_name TEXT,
  ADD COLUMN IF NOT EXISTS cover_art TEXT,
  ADD COLUMN IF NOT EXISTS audio_preview_url TEXT;

CREATE INDEX IF NOT EXISTS idx_reels_song_title
  ON public.reels (lower(song_title))
  WHERE song_title IS NOT NULL;

GRANT SELECT, INSERT, DELETE ON public.social_connections TO authenticated;
GRANT ALL ON public.social_connections TO service_role;
GRANT SELECT, UPDATE, DELETE ON public.notifications TO authenticated;
GRANT ALL ON public.notifications TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.reels TO authenticated;
GRANT SELECT ON public.reels TO anon;
GRANT ALL ON public.reels TO service_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.profiles TO authenticated;
GRANT SELECT ON public.profiles TO anon;
GRANT ALL ON public.profiles TO service_role;
-- ===== 0003_production_feeds_media_privacy.sql =====
ALTER TABLE public.reels ADD COLUMN IF NOT EXISTS media_bucket text NOT NULL DEFAULT 'reel-media', ADD COLUMN IF NOT EXISTS cover_bucket text NOT NULL DEFAULT 'reel-media';
ALTER TABLE public.vibe_feed ADD COLUMN IF NOT EXISTS video_url text, ADD COLUMN IF NOT EXISTS media_path text, ADD COLUMN IF NOT EXISTS media_bucket text;
CREATE INDEX IF NOT EXISTS reels_cursor_idx ON public.reels (created_at DESC, id DESC) WHERE is_published = true AND moderation_state = 'approved';
CREATE INDEX IF NOT EXISTS reels_creator_cursor_idx ON public.reels (creator_id, created_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS vibe_feed_cursor_idx ON public.vibe_feed (created_at DESC, id DESC) WHERE moderation_state <> 'removed';
CREATE INDEX IF NOT EXISTS vibe_feed_author_cursor_idx ON public.vibe_feed (author_id, created_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS reels_video_path_idx ON public.reels (media_bucket, video_path);
CREATE INDEX IF NOT EXISTS reels_cover_path_idx ON public.reels (cover_bucket, cover_path);
CREATE INDEX IF NOT EXISTS vibe_feed_media_path_idx ON public.vibe_feed (media_bucket, media_path);
CREATE OR REPLACE VIEW public.vibing_reels WITH (security_invoker = true) AS SELECT r.* FROM public.reels r JOIN public.social_connections c ON c.following_id = r.creator_id WHERE c.follower_id = (select auth.uid()) AND c.state = 'active';
GRANT SELECT ON public.vibing_reels TO authenticated, service_role;
CREATE POLICY "new media upload own" ON storage.objects FOR INSERT TO authenticated WITH CHECK (bucket_id IN ('reels','posts') AND (storage.foldername(name))[1] = (select auth.uid())::text);
CREATE POLICY "new media delete own" ON storage.objects FOR DELETE TO authenticated USING (bucket_id IN ('reels','posts') AND (storage.foldername(name))[1] = (select auth.uid())::text);
CREATE POLICY "new media read visible" ON storage.objects FOR SELECT TO anon, authenticated USING (bucket_id IN ('reels','posts') AND ((storage.foldername(name))[1] = (select auth.uid())::text OR EXISTS (SELECT 1 FROM public.reels r WHERE (r.media_bucket = bucket_id AND r.video_path = name) OR (r.cover_bucket = bucket_id AND r.cover_path = name)) OR EXISTS (SELECT 1 FROM public.vibe_feed p WHERE p.media_bucket = bucket_id AND p.media_path = name)));
ALTER POLICY "reel media read published" ON storage.objects USING (bucket_id = 'reel-media' AND EXISTS (SELECT 1 FROM public.reels r WHERE r.media_bucket = bucket_id AND (r.video_path = name OR r.cover_path = name) AND r.is_published = true AND r.moderation_state = 'approved' AND r.visibility = 'public'));
CREATE POLICY "legacy post media read" ON storage.objects FOR SELECT TO anon, authenticated USING (bucket_id = 'reel-media' AND EXISTS (SELECT 1 FROM public.vibe_feed p WHERE p.media_bucket = bucket_id AND p.media_path = name));
ALTER POLICY "avatars read all" ON storage.objects USING (bucket_id = 'avatars' AND ((storage.foldername(name))[1] = (select auth.uid())::text OR EXISTS (SELECT 1 FROM public.profiles p WHERE p.id::text = (storage.foldername(name))[1])));
ALTER POLICY "participants add" ON public.chat_participants WITH CHECK (EXISTS (SELECT 1 FROM public.chats c WHERE c.id = chat_id AND c.created_by = (select auth.uid())));
REVOKE UPDATE ON public.chats FROM authenticated;
REVOKE UPDATE ON public.profiles FROM authenticated;
GRANT UPDATE (username, display_name, bio, avatar_url, country_code, language, currency, timezone, is_private, metadata) ON public.profiles TO authenticated;
REVOKE SELECT, UPDATE ON public.secret_messages FROM authenticated;
GRANT SELECT (id, recipient_id, body, hint, is_read, is_hidden, moderation_state, created_at, expires_at) ON public.secret_messages TO authenticated;
GRANT UPDATE (is_read, is_hidden) ON public.secret_messages TO authenticated;
CREATE OR REPLACE FUNCTION public.can_read_secret_reply(_message_id uuid) RETURNS boolean LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$ SELECT EXISTS (SELECT 1 FROM public.secret_messages m WHERE m.id = _message_id AND (m.sender_id = (select auth.uid()) OR m.recipient_id = (select auth.uid())) AND m.expires_at > now() AND m.is_hidden = false) $$;
REVOKE ALL ON FUNCTION public.can_read_secret_reply(uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.can_read_secret_reply(uuid) TO authenticated, service_role;
ALTER POLICY "secret replies read" ON public.secret_replies USING (public.can_read_secret_reply(message_id));
ALTER POLICY "secret replies write" ON public.secret_replies WITH CHECK (author_id = (select auth.uid()) AND public.can_read_secret_reply(message_id));
CREATE OR REPLACE FUNCTION public.visible_reel_ids(_ids uuid[]) RETURNS SETOF uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$ SELECT r.id FROM public.reels r WHERE r.id = ANY(_ids[1:100]) AND ((r.creator_id = (select auth.uid())) OR (r.is_published AND r.moderation_state = 'approved' AND (r.visibility = 'public' OR (r.visibility = 'friends' AND r.creator_id IN (SELECT c.following_id FROM public.social_connections c WHERE c.follower_id = (select auth.uid()) AND c.state = 'active'))))) AND NOT EXISTS (SELECT 1 FROM public.user_restrictions b WHERE b.kind = 'block' AND ((b.user_id = (select auth.uid()) AND b.target_id = r.creator_id) OR (b.target_id = (select auth.uid()) AND b.user_id = r.creator_id))) $$;
REVOKE ALL ON FUNCTION public.visible_reel_ids(uuid[]) FROM public;
GRANT EXECUTE ON FUNCTION public.visible_reel_ids(uuid[]) TO anon, authenticated, service_role;
CREATE OR REPLACE FUNCTION public.reel_like_counts(_reel_ids uuid[]) RETURNS TABLE(reel_id uuid, likes bigint) LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$ SELECT rr.reel_id, count(*)::bigint FROM public.reel_reactions rr WHERE rr.reel_id IN (SELECT public.visible_reel_ids(_reel_ids)) GROUP BY rr.reel_id $$;
CREATE OR REPLACE FUNCTION public.reel_engagement_counts(_reel_ids uuid[]) RETURNS TABLE(reel_id uuid, fires bigint, shares bigint) LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$ SELECT r.id, (SELECT count(*) FROM public.reel_fires f WHERE f.reel_id = r.id), (SELECT count(*) FROM public.reel_shares s WHERE s.reel_id = r.id) FROM public.reels r WHERE r.id IN (SELECT public.visible_reel_ids(_reel_ids)) $$;
ALTER POLICY "reels public read" ON public.reels USING (is_published = true AND moderation_state = 'approved' AND visibility = 'public');
ALTER POLICY "reels friends read" ON public.reels USING (is_published = true AND moderation_state = 'approved' AND visibility = 'friends' AND creator_id IN (SELECT following_id FROM public.social_connections WHERE follower_id = (select auth.uid()) AND state = 'active'));
CREATE OR REPLACE FUNCTION public.redact_chat_notification() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$ BEGIN IF NEW.category = 'message' THEN NEW.body := 'You received a private message.'; END IF; RETURN NEW; END $$;
CREATE TRIGGER notifications_private_message_redaction BEFORE INSERT OR UPDATE ON public.notifications FOR EACH ROW EXECUTE FUNCTION public.redact_chat_notification();
UPDATE public.notifications SET body = 'You received a private message.' WHERE category = 'message';

-- ===== 0004_authoritative_scores_and_text_validation.sql =====
REVOKE INSERT, UPDATE ON public.scans FROM authenticated;
REVOKE INSERT, UPDATE ON public.aura_cards FROM authenticated;
GRANT UPDATE (is_public) ON public.aura_cards TO authenticated;
CREATE OR REPLACE FUNCTION public.sanitize_user_text() RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$ DECLARE col text; val text; patch jsonb := '{}'::jsonb; BEGIN FOREACH col IN ARRAY TG_ARGV LOOP val := to_jsonb(NEW)->>col; IF val IS NULL THEN CONTINUE; END IF; val := regexp_replace(val, '<[^>]*>', '', 'g'); val := regexp_replace(val, '(javascript|vbscript)\s*:', '', 'gi'); val := replace(val, chr(0+1), ''); patch := patch || jsonb_build_object(col, val); END LOOP; NEW := jsonb_populate_record(NEW, patch); RETURN NEW; END $$;
DO $$ DECLARE t record; args text; BEGIN FOR t IN SELECT table_name, array_agg(column_name::text ORDER BY ordinal_position) cols FROM information_schema.columns WHERE table_schema='public' AND data_type='text' AND table_name IN ('profiles','reels','vibe_feed','chat_messages','secret_messages','secret_replies','reel_comments','campus_pins','reports','appeals','brand_campaigns','campaign_applications','creator_challenges','challenge_submissions') AND column_name IN ('body','caption','bio','display_name','note','title','brief','pitch','message','details','reason','review_notes','rules','notes','hint') GROUP BY table_name LOOP SELECT string_agg(quote_literal(c), ',') INTO args FROM unnest(t.cols) c; EXECUTE format('CREATE TRIGGER sanitize_user_text BEFORE INSERT OR UPDATE ON public.%I FOR EACH ROW EXECUTE FUNCTION public.sanitize_user_text(%s)',t.table_name,args); END LOOP; END $$;
CREATE INDEX IF NOT EXISTS chat_participants_user_chat_idx ON public.chat_participants (user_id, chat_id);

-- ===== 0005_private_chat_admission_and_feed_totals.sql =====
REVOKE INSERT ON public.chats, public.chat_participants FROM authenticated;
CREATE OR REPLACE FUNCTION public.feed_reaction_counts(_post_ids uuid[]) RETURNS TABLE(post_id uuid, reaction public.reaction_key, total bigint) LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$ SELECT f.post_id, f.reaction, count(*)::bigint FROM public.feed_reactions f JOIN public.vibe_feed p ON p.id = f.post_id WHERE f.post_id = ANY(_post_ids[1:10]) AND (p.moderation_state <> 'removed' OR p.author_id = (select auth.uid())) GROUP BY f.post_id, f.reaction $$;
REVOKE ALL ON FUNCTION public.feed_reaction_counts(uuid[]) FROM public;
GRANT EXECUTE ON FUNCTION public.feed_reaction_counts(uuid[]) TO anon, authenticated, service_role;

-- ===== 0006_hints_chat_prefs_sponsored_streaks.sql =====
-- 1. Hide anonymous authors
ALTER TABLE public.vibe_feed ADD COLUMN public_author_id uuid GENERATED ALWAYS AS (CASE WHEN is_anonymous THEN NULL ELSE author_id END) STORED;
CREATE INDEX vibe_feed_public_author_idx ON public.vibe_feed (public_author_id, created_at DESC) WHERE public_author_id IS NOT NULL;
REVOKE SELECT ON public.vibe_feed FROM anon, authenticated;
GRANT SELECT (id, public_author_id, is_anonymous, body, image_url, video_url, media_path, media_bucket, moderation_state, created_at) ON public.vibe_feed TO anon, authenticated;

-- Anonymous uploads go to an anon/ folder so the file path never contains the uploader id
CREATE POLICY "anon media upload" ON storage.objects FOR INSERT TO authenticated WITH CHECK (bucket_id IN ('posts','reel-media') AND (storage.foldername(name))[1] = 'anon' AND owner_id = (select auth.uid())::text);
CREATE POLICY "anon media delete own" ON storage.objects FOR DELETE TO authenticated USING (bucket_id IN ('posts','reel-media') AND (storage.foldername(name))[1] = 'anon' AND owner_id = (select auth.uid())::text);

-- 2. Unlocked hints
CREATE TABLE public.unlocked_hints (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  viewer_id uuid NOT NULL,
  target_kind text NOT NULL CHECK (target_kind IN ('secret','post')),
  target_id uuid NOT NULL,
  tier smallint NOT NULL CHECK (tier BETWEEN 1 AND 3),
  source text NOT NULL CHECK (source IN ('ad','payment')),
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (viewer_id, target_kind, target_id, tier)
);
GRANT SELECT ON public.unlocked_hints TO authenticated;
GRANT ALL ON public.unlocked_hints TO service_role;
ALTER TABLE public.unlocked_hints ENABLE ROW LEVEL SECURITY;
CREATE POLICY "hints own read" ON public.unlocked_hints FOR SELECT TO authenticated USING (viewer_id = (select auth.uid()));

CREATE TABLE public.rewarded_ad_views (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  viewer_id uuid NOT NULL,
  target_kind text NOT NULL,
  target_id uuid NOT NULL,
  tier smallint NOT NULL,
  started_at timestamptz NOT NULL DEFAULT now(),
  claimed_at timestamptz
);
CREATE INDEX rewarded_ad_views_viewer_idx ON public.rewarded_ad_views (viewer_id, started_at DESC);
GRANT ALL ON public.rewarded_ad_views TO service_role;
ALTER TABLE public.rewarded_ad_views ENABLE ROW LEVEL SECURITY;

CREATE OR REPLACE FUNCTION public.hint_sender(_kind text, _target uuid)
RETURNS uuid LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT CASE
    WHEN _kind = 'secret' THEN (SELECT m.sender_id FROM public.secret_messages m WHERE m.id = _target AND m.recipient_id = (select auth.uid()) AND m.is_hidden = false)
    WHEN _kind = 'post' THEN (SELECT p.author_id FROM public.vibe_feed p WHERE p.id = _target AND p.is_anonymous AND p.moderation_state <> 'removed' AND p.author_id <> (select auth.uid()))
  END
$$;
REVOKE ALL ON FUNCTION public.hint_sender(text, uuid) FROM public, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.hint_sender(text, uuid) TO service_role;

CREATE OR REPLACE FUNCTION public.start_rewarded_ad(_kind text, _target uuid, _tier smallint)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _id uuid; _uid uuid := auth.uid();
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'Sign in to unlock hints'; END IF;
  IF _tier NOT BETWEEN 1 AND 3 OR _kind NOT IN ('secret','post') THEN RAISE EXCEPTION 'Invalid hint'; END IF;
  IF public.hint_sender(_kind, _target) IS NULL THEN RAISE EXCEPTION 'Hints are not available for this message'; END IF;
  IF (SELECT count(*) FROM public.rewarded_ad_views WHERE viewer_id = _uid AND started_at > now() - interval '1 hour') >= 20 THEN RAISE EXCEPTION 'Reward video limit reached. Try again later.'; END IF;
  INSERT INTO public.rewarded_ad_views (viewer_id, target_kind, target_id, tier) VALUES (_uid, _kind, _target, _tier) RETURNING id INTO _id;
  RETURN _id;
END $$;

CREATE OR REPLACE FUNCTION public.claim_rewarded_ad(_view uuid)
RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE v public.rewarded_ad_views;
BEGIN
  SELECT * INTO v FROM public.rewarded_ad_views WHERE id = _view AND viewer_id = auth.uid() FOR UPDATE;
  IF v.id IS NULL THEN RAISE EXCEPTION 'Video not found'; END IF;
  IF v.claimed_at IS NOT NULL THEN RETURN; END IF;
  IF now() - v.started_at < interval '15 seconds' THEN RAISE EXCEPTION 'Watch the full video to unlock'; END IF;
  UPDATE public.rewarded_ad_views SET claimed_at = now() WHERE id = v.id;
  INSERT INTO public.unlocked_hints (viewer_id, target_kind, target_id, tier, source) VALUES (v.viewer_id, v.target_kind, v.target_id, v.tier, 'ad') ON CONFLICT DO NOTHING;
END $$;

CREATE OR REPLACE FUNCTION public.reveal_hints(_kind text, _target uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE _uid uuid := auth.uid(); _sender uuid; _tiers smallint[]; p public.profiles; _ig text; _mutual text[]; _out jsonb := '{}'::jsonb;
BEGIN
  IF _uid IS NULL THEN RETURN jsonb_build_object('available', false, 'tiers', '[]'::jsonb); END IF;
  _sender := public.hint_sender(_kind, _target);
  IF _sender IS NULL THEN RETURN jsonb_build_object('available', false, 'tiers', '[]'::jsonb); END IF;
  SELECT coalesce(array_agg(tier ORDER BY tier), '{}') INTO _tiers FROM public.unlocked_hints WHERE viewer_id = _uid AND target_kind = _kind AND target_id = _target;
  SELECT * INTO p FROM public.profiles WHERE id = _sender;
  IF 1 = ANY(_tiers) THEN
    _out := _out || jsonb_build_object('major', nullif(p.metadata->>'major',''), 'zodiac', nullif(p.metadata->>'zodiac',''));
  END IF;
  IF 2 = ANY(_tiers) THEN
    SELECT coalesce(array_agg(pr.username ORDER BY pr.username), '{}') INTO _mutual FROM public.social_connections a
      JOIN public.social_connections b ON b.following_id = a.following_id AND b.follower_id = _sender AND b.state = 'active'
      JOIN public.profiles pr ON pr.id = a.following_id
      WHERE a.follower_id = _uid AND a.state = 'active';
    _ig := nullif(regexp_replace(coalesce(p.metadata->>'instagram',''), '^@', ''), '');
    _out := _out || jsonb_build_object('mutual_count', coalesce(array_length(_mutual,1),0), 'mutual_names', to_jsonb(_mutual[1:3]),
      'instagram', CASE WHEN _ig IS NULL THEN NULL WHEN length(_ig) <= 2 THEN '@' || left(_ig,1) || '****' ELSE '@' || left(_ig,1) || '****' || right(_ig,1) END);
  END IF;
  IF 3 = ANY(_tiers) THEN
    _out := _out || jsonb_build_object('zone', nullif(coalesce(p.metadata->>'campus_zone', p.metadata->>'city'),''), 'avatar_url', p.avatar_url);
  END IF;
  RETURN jsonb_build_object('available', true, 'tiers', to_jsonb(_tiers), 'data', _out);
END $$;
REVOKE ALL ON FUNCTION public.start_rewarded_ad(text, uuid, smallint) FROM public, anon;
REVOKE ALL ON FUNCTION public.claim_rewarded_ad(uuid) FROM public, anon;
REVOKE ALL ON FUNCTION public.reveal_hints(text, uuid) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.start_rewarded_ad(text, uuid, smallint) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.claim_rewarded_ad(uuid) TO authenticated, service_role;
GRANT EXECUTE ON FUNCTION public.reveal_hints(text, uuid) TO authenticated, service_role;

-- 3. Profile posts (public ones only)
CREATE OR REPLACE FUNCTION public.profile_posts(_user_id uuid)
RETURNS TABLE(id uuid, body text, image_url text, video_url text, media_path text, media_bucket text, created_at timestamptz)
LANGUAGE sql STABLE SECURITY INVOKER SET search_path = public AS $$
  SELECT p.id, p.body, p.image_url, p.video_url, p.media_path, p.media_bucket, p.created_at FROM public.vibe_feed p
  WHERE p.public_author_id = _user_id AND p.moderation_state <> 'removed' ORDER BY p.created_at DESC LIMIT 60
$$;
GRANT EXECUTE ON FUNCTION public.profile_posts(uuid) TO anon, authenticated, service_role;

-- 4. Per-person chat settings
CREATE TABLE public.chat_preferences (
  user_id uuid NOT NULL,
  chat_id uuid NOT NULL REFERENCES public.chats(id) ON DELETE CASCADE,
  muted boolean NOT NULL DEFAULT false,
  pinned_at timestamptz,
  archived boolean NOT NULL DEFAULT false,
  cleared_at timestamptz,
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, chat_id)
);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.chat_preferences TO authenticated;
GRANT ALL ON public.chat_preferences TO service_role;
ALTER TABLE public.chat_preferences ENABLE ROW LEVEL SECURITY;
CREATE POLICY "chat prefs own" ON public.chat_preferences FOR ALL TO authenticated USING (user_id = (select auth.uid())) WITH CHECK (user_id = (select auth.uid()) AND public.is_chat_member(chat_id, (select auth.uid())));
CREATE TRIGGER chat_preferences_updated BEFORE UPDATE ON public.chat_preferences FOR EACH ROW EXECUTE FUNCTION public.set_updated_at();

CREATE OR REPLACE FUNCTION public.skip_muted_chat_notifications()
RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
BEGIN
  IF NEW.category = 'message' AND EXISTS (SELECT 1 FROM public.chat_preferences c WHERE c.user_id = NEW.user_id AND c.muted AND c.chat_id::text = NEW.payload->>'chat_id') THEN RETURN NULL; END IF;
  RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION public.skip_muted_chat_notifications() FROM public, anon, authenticated;
CREATE TRIGGER notifications_skip_muted BEFORE INSERT ON public.notifications FOR EACH ROW EXECUTE FUNCTION public.skip_muted_chat_notifications();

-- 5. Chat attachments (Reel / Aura cards)
ALTER TABLE public.chat_messages ADD COLUMN attachment jsonb;

-- 6. Sponsored vibes
CREATE TABLE public.sponsored_vibes (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  brand_name text NOT NULL,
  brand_avatar_url text,
  body text NOT NULL,
  image_url text,
  cta_label text,
  cta_url text,
  is_active boolean NOT NULL DEFAULT true,
  starts_at timestamptz,
  ends_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.sponsored_vibes TO anon, authenticated;
GRANT INSERT, UPDATE, DELETE ON public.sponsored_vibes TO authenticated;
GRANT ALL ON public.sponsored_vibes TO service_role;
ALTER TABLE public.sponsored_vibes ENABLE ROW LEVEL SECURITY;
CREATE POLICY "sponsored vibes read" ON public.sponsored_vibes FOR SELECT USING (is_active);
CREATE POLICY "sponsored vibes admin" ON public.sponsored_vibes FOR ALL TO authenticated USING (public.has_role((select auth.uid()),'admin')) WITH CHECK (public.has_role((select auth.uid()),'admin'));

-- 7. Aura streaks
CREATE TABLE public.aura_streaks (
  user_id uuid PRIMARY KEY,
  streak integer NOT NULL DEFAULT 0,
  last_day date,
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.aura_streaks TO authenticated;
GRANT ALL ON public.aura_streaks TO service_role;
ALTER TABLE public.aura_streaks ENABLE ROW LEVEL SECURITY;
CREATE POLICY "streak own read" ON public.aura_streaks FOR SELECT TO authenticated USING (user_id = (select auth.uid()));

CREATE OR REPLACE FUNCTION public.bump_aura_streak(_day date)
RETURNS integer LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _uid uuid := auth.uid(); s public.aura_streaks;
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'Sign in required'; END IF;
  IF _day NOT BETWEEN (now() AT TIME ZONE 'UTC')::date - 1 AND (now() AT TIME ZONE 'UTC')::date + 1 THEN RAISE EXCEPTION 'Invalid day'; END IF;
  SELECT * INTO s FROM public.aura_streaks WHERE user_id = _uid FOR UPDATE;
  IF s.user_id IS NULL THEN INSERT INTO public.aura_streaks (user_id, streak, last_day) VALUES (_uid, 1, _day); RETURN 1; END IF;
  IF s.last_day IS NOT NULL AND _day <= s.last_day THEN RETURN s.streak; END IF;
  UPDATE public.aura_streaks SET streak = CASE WHEN s.last_day = _day - 1 THEN s.streak + 1 ELSE 1 END, last_day = _day, updated_at = now() WHERE user_id = _uid RETURNING streak INTO s.streak;
  RETURN s.streak;
END $$;
REVOKE ALL ON FUNCTION public.bump_aura_streak(date) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.bump_aura_streak(date) TO authenticated, service_role;
-- ===== 0007_post_comments.sql =====
CREATE TABLE public.post_comments (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  post_id uuid NOT NULL REFERENCES public.vibe_feed(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  body text NOT NULL CHECK (length(body) BETWEEN 1 AND 300),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX post_comments_post_idx ON public.post_comments (post_id, created_at);
GRANT SELECT ON public.post_comments TO anon;
GRANT SELECT, INSERT, DELETE ON public.post_comments TO authenticated;
GRANT ALL ON public.post_comments TO service_role;
ALTER TABLE public.post_comments ENABLE ROW LEVEL SECURITY;
CREATE POLICY "post comments read" ON public.post_comments FOR SELECT USING (EXISTS (SELECT 1 FROM public.vibe_feed p WHERE p.id = post_id AND p.moderation_state <> 'removed'));
CREATE POLICY "post comments insert own" ON public.post_comments FOR INSERT TO authenticated WITH CHECK (user_id = (select auth.uid()) AND EXISTS (SELECT 1 FROM public.vibe_feed p WHERE p.id = post_id AND p.moderation_state <> 'removed'));
CREATE POLICY "post comments delete own" ON public.post_comments FOR DELETE TO authenticated USING (user_id = (select auth.uid()));
CREATE TRIGGER post_comments_blocked_words BEFORE INSERT ON public.post_comments FOR EACH ROW EXECUTE FUNCTION public.guard_blocked_words('body');
CREATE TRIGGER post_comments_rate_limit BEFORE INSERT ON public.post_comments FOR EACH ROW EXECUTE FUNCTION public.enforce_rate_limit('user_id', '10', '60');
-- ===== 0008_feed_post_save_hide_block.sql =====
CREATE TABLE public.saved_feed_posts (
  user_id uuid NOT NULL DEFAULT auth.uid(),
  post_id uuid NOT NULL REFERENCES public.vibe_feed(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, post_id)
);
CREATE INDEX saved_feed_posts_post_idx ON public.saved_feed_posts (post_id);
GRANT SELECT, INSERT, DELETE ON public.saved_feed_posts TO authenticated;
GRANT ALL ON public.saved_feed_posts TO service_role;
ALTER TABLE public.saved_feed_posts ENABLE ROW LEVEL SECURITY;
CREATE POLICY "saved posts own read" ON public.saved_feed_posts FOR SELECT TO authenticated USING (user_id = (select auth.uid()));
CREATE POLICY "saved posts own insert" ON public.saved_feed_posts FOR INSERT TO authenticated WITH CHECK (user_id = (select auth.uid()));
CREATE POLICY "saved posts own delete" ON public.saved_feed_posts FOR DELETE TO authenticated USING (user_id = (select auth.uid()));

CREATE TABLE public.hidden_feed_posts (
  user_id uuid NOT NULL DEFAULT auth.uid(),
  post_id uuid NOT NULL REFERENCES public.vibe_feed(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, post_id)
);
CREATE INDEX hidden_feed_posts_post_idx ON public.hidden_feed_posts (post_id);
GRANT SELECT, INSERT, DELETE ON public.hidden_feed_posts TO authenticated;
GRANT ALL ON public.hidden_feed_posts TO service_role;
ALTER TABLE public.hidden_feed_posts ENABLE ROW LEVEL SECURITY;
CREATE POLICY "hidden posts own read" ON public.hidden_feed_posts FOR SELECT TO authenticated USING (user_id = (select auth.uid()));
CREATE POLICY "hidden posts own insert" ON public.hidden_feed_posts FOR INSERT TO authenticated WITH CHECK (user_id = (select auth.uid()));
CREATE POLICY "hidden posts own delete" ON public.hidden_feed_posts FOR DELETE TO authenticated USING (user_id = (select auth.uid()));

-- Tells the caller which of the given posts are their own (anonymous ones included); never returns anyone else's authorship.
CREATE OR REPLACE FUNCTION public.my_feed_post_ids(_post_ids uuid[]) RETURNS SETOF uuid
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT p.id FROM public.vibe_feed p WHERE p.id = ANY(_post_ids) AND p.author_id = auth.uid()
$$;
REVOKE ALL ON FUNCTION public.my_feed_post_ids(uuid[]) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_feed_post_ids(uuid[]) TO authenticated, service_role;

-- Signed-in readers no longer see posts from senders they blocked.
DROP POLICY IF EXISTS "vibe feed public read" ON public.vibe_feed;
CREATE POLICY "vibe feed anon read" ON public.vibe_feed FOR SELECT TO anon USING (moderation_state <> 'removed');
CREATE POLICY "vibe feed member read" ON public.vibe_feed FOR SELECT TO authenticated USING (
  moderation_state <> 'removed'
  AND NOT EXISTS (SELECT 1 FROM public.user_restrictions ur WHERE ur.user_id = (select auth.uid()) AND ur.target_id = author_id AND ur.kind = 'block')
);
-- ===== 0009_restore_untracked_schema.sql =====
ALTER TABLE public.user_preferences
  ADD COLUMN IF NOT EXISTS crush_matcher boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS haptics boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS ui_sounds boolean NOT NULL DEFAULT true,
  ADD COLUMN IF NOT EXISTS notification_preferences jsonb NOT NULL DEFAULT '{}'::jsonb;

CREATE OR REPLACE FUNCTION public.creator_usd_summary()
RETURNS jsonb
LANGUAGE sql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
  WITH mine AS (
    SELECT source, state, net_amount, currency, created_at
    FROM public.creator_earnings
    WHERE user_id = (select auth.uid())
  ),
  usd AS (
    SELECT * FROM mine WHERE currency = 'USD' AND state IN ('pending','available','paid')
  )
  SELECT jsonb_build_object(
    'currency', 'USD',
    'totals', jsonb_build_object(
      'total', COALESCE((SELECT sum(net_amount) FROM usd), 0),
      'thisMonth', COALESCE((SELECT sum(net_amount) FROM usd WHERE created_at >= date_trunc('month', now())), 0),
      'pending', COALESCE((SELECT sum(net_amount) FROM usd WHERE state = 'pending'), 0),
      'available', COALESCE((SELECT sum(net_amount) FROM usd WHERE state = 'available'), 0),
      'paid', COALESCE((SELECT sum(net_amount) FROM usd WHERE state = 'paid'), 0)
    ),
    'bySource', COALESCE((SELECT jsonb_object_agg(source, total) FROM (SELECT source::text AS source, sum(net_amount) AS total FROM usd GROUP BY source) s), '{}'::jsonb),
    'nonUsdCount', (SELECT count(*) FROM mine WHERE currency <> 'USD')
  );
$$;

REVOKE ALL ON FUNCTION public.creator_usd_summary() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.creator_usd_summary() TO authenticated, service_role;
-- ===== 0010_campus_pins_real_map.sql =====
ALTER TABLE public.campus_pins
  ADD COLUMN lat double precision CHECK (lat BETWEEN -85 AND 85),
  ADD COLUMN lng double precision CHECK (lng BETWEEN -180 AND 180),
  ADD COLUMN hint_price_cents integer CHECK (hint_price_cents IN (10, 25, 50, 99)),
  ADD COLUMN glow boolean NOT NULL DEFAULT false;
ALTER TABLE public.campus_pins ALTER COLUMN x SET DEFAULT 50;
ALTER TABLE public.campus_pins ALTER COLUMN y SET DEFAULT 50;
COMMENT ON COLUMN public.campus_pins.x IS 'DEPRECATED: replaced by lng';
COMMENT ON COLUMN public.campus_pins.y IS 'DEPRECATED: replaced by lat';

-- glow is a paid boost: only server-side code (no end-user session) may change it.
CREATE OR REPLACE FUNCTION public.campus_pin_window()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
BEGIN
  NEW.created_at := now();
  NEW.expires_at := now() + interval '24 hours';
  IF auth.uid() IS NOT NULL THEN
    IF TG_OP = 'INSERT' THEN NEW.glow := false; ELSE NEW.glow := OLD.glow; END IF;
  END IF;
  RETURN NEW;
END $$;

CREATE TABLE public.campus_pin_hints (
  pin_id uuid PRIMARY KEY REFERENCES public.campus_pins(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  hint text NOT NULL CHECK (char_length(hint) BETWEEN 1 AND 120),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX campus_pin_hints_user_idx ON public.campus_pin_hints (user_id);
GRANT SELECT, INSERT, UPDATE, DELETE ON public.campus_pin_hints TO authenticated;
GRANT ALL ON public.campus_pin_hints TO service_role;
ALTER TABLE public.campus_pin_hints ENABLE ROW LEVEL SECURITY;
CREATE POLICY "pin hints owner read" ON public.campus_pin_hints FOR SELECT TO authenticated USING (user_id = (select auth.uid()));
CREATE POLICY "pin hints owner insert" ON public.campus_pin_hints FOR INSERT TO authenticated
  WITH CHECK (user_id = (select auth.uid()) AND EXISTS (SELECT 1 FROM public.campus_pins p WHERE p.id = pin_id AND p.user_id = (select auth.uid())));
CREATE POLICY "pin hints owner update" ON public.campus_pin_hints FOR UPDATE TO authenticated
  USING (user_id = (select auth.uid())) WITH CHECK (user_id = (select auth.uid()));
CREATE POLICY "pin hints owner delete" ON public.campus_pin_hints FOR DELETE TO authenticated USING (user_id = (select auth.uid()));
-- ===== 0011_save_campus_pin_rpc.sql =====
CREATE OR REPLACE FUNCTION public.save_campus_pin(_emoji text, _note text, _lat double precision, _lng double precision, _hint_price_cents integer DEFAULT NULL, _hint text DEFAULT NULL)
RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path = public AS $$
DECLARE
  _me uuid := auth.uid();
  _pin uuid;
  _text text := nullif(btrim(coalesce(_hint, '')), '');
  _price integer := CASE WHEN nullif(btrim(coalesce(_hint, '')), '') IS NULL THEN NULL ELSE _hint_price_cents END;
BEGIN
  IF _me IS NULL THEN RAISE EXCEPTION 'not_signed_in'; END IF;
  INSERT INTO public.campus_pins (user_id, emoji, note, lat, lng, hint_price_cents)
  VALUES (_me, _emoji, left(coalesce(_note, ''), 80), _lat, _lng, _price)
  ON CONFLICT (user_id) DO UPDATE SET emoji = EXCLUDED.emoji, note = EXCLUDED.note, lat = EXCLUDED.lat, lng = EXCLUDED.lng, hint_price_cents = EXCLUDED.hint_price_cents
  RETURNING id INTO _pin;
  IF _price IS NULL THEN
    DELETE FROM public.campus_pin_hints WHERE pin_id = _pin;
  ELSE
    INSERT INTO public.campus_pin_hints (pin_id, user_id, hint) VALUES (_pin, _me, left(_text, 120))
    ON CONFLICT (pin_id) DO UPDATE SET hint = EXCLUDED.hint, updated_at = now();
  END IF;
  RETURN _pin;
END $$;
REVOKE ALL ON FUNCTION public.save_campus_pin(text, text, double precision, double precision, integer, text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_campus_pin(text, text, double precision, double precision, integer, text) TO authenticated;
-- ===== 0012_sponsored_spots.sql =====
CREATE TABLE public.sponsored_spots (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  owner_id uuid NOT NULL UNIQUE,
  name text NOT NULL CHECK (char_length(name) BETWEEN 2 AND 60),
  offer text NOT NULL DEFAULT '' CHECK (char_length(offer) <= 120),
  place_label text NOT NULL DEFAULT '' CHECK (char_length(place_label) <= 160),
  lat double precision NOT NULL CHECK (lat BETWEEN -85 AND 85),
  lng double precision NOT NULL CHECK (lng BETWEEN -180 AND 180),
  status text NOT NULL DEFAULT 'preview' CHECK (status IN ('preview','active')),
  active_until timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX sponsored_spots_live_idx ON public.sponsored_spots (status, active_until);
GRANT SELECT ON public.sponsored_spots TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.sponsored_spots TO authenticated;
GRANT ALL ON public.sponsored_spots TO service_role;
ALTER TABLE public.sponsored_spots ENABLE ROW LEVEL SECURITY;
CREATE POLICY "live sponsored spots are public" ON public.sponsored_spots FOR SELECT TO anon, authenticated USING (status = 'active' AND active_until > now());
CREATE POLICY "owners read their sponsored spot" ON public.sponsored_spots FOR SELECT TO authenticated USING (owner_id = (select auth.uid()));
CREATE POLICY "owners remove their sponsored spot" ON public.sponsored_spots FOR DELETE TO authenticated USING (owner_id = (select auth.uid()));
CREATE POLICY "admins manage sponsored spots" ON public.sponsored_spots FOR ALL TO authenticated USING (public.has_role((select auth.uid()),'admin')) WITH CHECK (public.has_role((select auth.uid()),'admin'));

CREATE FUNCTION public.save_sponsored_spot(_name text, _offer text, _place_label text, _lat double precision, _lng double precision)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _me uuid := auth.uid(); _id uuid;
BEGIN
  IF _me IS NULL THEN RAISE EXCEPTION 'not_signed_in'; END IF;
  INSERT INTO public.sponsored_spots (owner_id, name, offer, place_label, lat, lng)
  VALUES (_me, btrim(_name), btrim(coalesce(_offer,'')), btrim(coalesce(_place_label,'')), _lat, _lng)
  ON CONFLICT (owner_id) DO UPDATE SET name = excluded.name, offer = excluded.offer, place_label = excluded.place_label, lat = excluded.lat, lng = excluded.lng, updated_at = now()
  RETURNING id INTO _id;
  RETURN _id;
END $$;
REVOKE ALL ON FUNCTION public.save_sponsored_spot(text,text,text,double precision,double precision) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_sponsored_spot(text,text,text,double precision,double precision) TO authenticated;
-- ===== 0013_sponsored_spots_policy_merge.sql =====
DROP POLICY "live sponsored spots are public" ON public.sponsored_spots;
DROP POLICY "owners read their sponsored spot" ON public.sponsored_spots;
DROP POLICY "owners remove their sponsored spot" ON public.sponsored_spots;
DROP POLICY "admins manage sponsored spots" ON public.sponsored_spots;
CREATE POLICY "visitors see live sponsored spots" ON public.sponsored_spots FOR SELECT TO anon USING (status = 'active' AND active_until > now());
CREATE POLICY "members see live, own and admin spots" ON public.sponsored_spots FOR SELECT TO authenticated USING ((status = 'active' AND active_until > now()) OR owner_id = (select auth.uid()) OR (select public.has_role((select auth.uid()),'admin')));
CREATE POLICY "owners and admins remove spots" ON public.sponsored_spots FOR DELETE TO authenticated USING (owner_id = (select auth.uid()) OR (select public.has_role((select auth.uid()),'admin')));
CREATE POLICY "admins add spots" ON public.sponsored_spots FOR INSERT TO authenticated WITH CHECK ((select public.has_role((select auth.uid()),'admin')));
CREATE POLICY "admins edit spots" ON public.sponsored_spots FOR UPDATE TO authenticated USING ((select public.has_role((select auth.uid()),'admin'))) WITH CHECK ((select public.has_role((select auth.uid()),'admin')));
-- ===== 0014_entitlements_and_platinum_perks.sql =====
CREATE OR REPLACE FUNCTION public.active_plan(_user uuid) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT s.plan FROM public.subscriptions s
  WHERE s.user_id = _user AND s.state IN ('active', 'trialing') AND (s.current_period_end IS NULL OR s.current_period_end > now())
  ORDER BY (s.plan = 'prime_creator') DESC LIMIT 1
$$;
REVOKE ALL ON FUNCTION public.active_plan(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.active_plan(uuid) TO authenticated, service_role;
CREATE INDEX IF NOT EXISTS subscriptions_user_state_idx ON public.subscriptions (user_id, state);

CREATE TABLE public.creator_frames (
  user_id uuid PRIMARY KEY,
  frame text NOT NULL CHECK (frame IN ('aurora', 'gold', 'neon')),
  updated_at timestamptz NOT NULL DEFAULT now()
);
GRANT SELECT ON public.creator_frames TO authenticated;
GRANT ALL ON public.creator_frames TO service_role;
ALTER TABLE public.creator_frames ENABLE ROW LEVEL SECURITY;
CREATE POLICY "creator frame owner read" ON public.creator_frames FOR SELECT TO authenticated USING (user_id = (select auth.uid()));

CREATE FUNCTION public.set_creator_frame(_frame text) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _me uuid := auth.uid();
BEGIN
  IF _me IS NULL THEN RAISE EXCEPTION 'not_signed_in'; END IF;
  IF public.active_plan(_me) IS DISTINCT FROM 'prime_creator' THEN RAISE EXCEPTION 'creator_plan_required'; END IF;
  IF coalesce(_frame, '') = '' THEN
    DELETE FROM public.creator_frames WHERE user_id = _me;
  ELSE
    INSERT INTO public.creator_frames (user_id, frame) VALUES (_me, _frame)
    ON CONFLICT (user_id) DO UPDATE SET frame = EXCLUDED.frame, updated_at = now();
  END IF;
END $$;
REVOKE ALL ON FUNCTION public.set_creator_frame(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.set_creator_frame(text) TO authenticated;

CREATE FUNCTION public.public_perks(_ids uuid[]) RETURNS TABLE (user_id uuid, plan text, frame text)
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT u.id, a.plan, CASE WHEN a.plan = 'prime_creator' THEN f.frame END
  FROM (SELECT DISTINCT id FROM unnest(_ids[1:200]) AS t(id)) u
  CROSS JOIN LATERAL (SELECT public.active_plan(u.id) AS plan) a
  LEFT JOIN public.creator_frames f ON f.user_id = u.id
  WHERE a.plan IS NOT NULL
$$;
REVOKE ALL ON FUNCTION public.public_perks(uuid[]) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.public_perks(uuid[]) TO anon, authenticated, service_role;

CREATE TABLE public.spotlight_credit_uses (
  user_id uuid NOT NULL,
  month date NOT NULL,
  pin_id uuid,
  used_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (user_id, month)
);
GRANT SELECT ON public.spotlight_credit_uses TO authenticated;
GRANT ALL ON public.spotlight_credit_uses TO service_role;
ALTER TABLE public.spotlight_credit_uses ENABLE ROW LEVEL SECURITY;
CREATE POLICY "spotlight credit owner read" ON public.spotlight_credit_uses FOR SELECT TO authenticated USING (user_id = (select auth.uid()));

CREATE TABLE public.campus_spotlights (
  pin_id uuid PRIMARY KEY REFERENCES public.campus_pins(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  tier text NOT NULL DEFAULT 'credit' CHECK (tier IN ('credit', 'standard', 'pro', 'takeover')),
  ends_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX campus_spotlights_user_idx ON public.campus_spotlights (user_id);
CREATE INDEX campus_spotlights_ends_idx ON public.campus_spotlights (ends_at);
GRANT SELECT ON public.campus_spotlights TO anon, authenticated;
GRANT ALL ON public.campus_spotlights TO service_role;
ALTER TABLE public.campus_spotlights ENABLE ROW LEVEL SECURITY;
CREATE POLICY "spotlights read active" ON public.campus_spotlights FOR SELECT TO anon, authenticated USING (ends_at > now());

CREATE TABLE public.campus_pin_stats (
  pin_id uuid PRIMARY KEY REFERENCES public.campus_pins(id) ON DELETE CASCADE,
  user_id uuid NOT NULL,
  views integer NOT NULL DEFAULT 0,
  taps integer NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX campus_pin_stats_user_idx ON public.campus_pin_stats (user_id);
GRANT ALL ON public.campus_pin_stats TO service_role;
ALTER TABLE public.campus_pin_stats ENABLE ROW LEVEL SECURITY;

ALTER TABLE public.campus_pins DROP CONSTRAINT campus_pins_user_id_key;
CREATE INDEX campus_pins_user_idx ON public.campus_pins (user_id, expires_at DESC);

CREATE OR REPLACE FUNCTION public.campus_pin_window()
RETURNS trigger LANGUAGE plpgsql SET search_path = public AS $$
DECLARE
  _plan text := public.active_plan(NEW.user_id);
  _limit integer := CASE WHEN _plan = 'prime_creator' THEN 3 ELSE 1 END;
BEGIN
  NEW.created_at := now();
  NEW.expires_at := now() + CASE WHEN _plan IS NULL THEN interval '24 hours' ELSE interval '48 hours' END;
  IF auth.uid() IS NOT NULL THEN
    IF TG_OP = 'INSERT' THEN NEW.glow := false; ELSE NEW.glow := OLD.glow; END IF;
  END IF;
  IF TG_OP = 'INSERT' THEN
    PERFORM pg_advisory_xact_lock(hashtextextended(NEW.user_id::text, 42));
    IF (SELECT count(*) FROM public.campus_pins WHERE user_id = NEW.user_id AND expires_at > now()) >= _limit THEN
      RAISE EXCEPTION 'pin_limit';
    END IF;
  END IF;
  RETURN NEW;
END $$;

DROP FUNCTION public.save_campus_pin(text, text, double precision, double precision, integer, text);
CREATE FUNCTION public.save_campus_pin(_emoji text, _note text, _lat double precision, _lng double precision, _hint_price_cents integer DEFAULT NULL, _hint text DEFAULT NULL, _pin_id uuid DEFAULT NULL)
RETURNS uuid LANGUAGE plpgsql SECURITY INVOKER SET search_path = public AS $$
DECLARE
  _me uuid := auth.uid();
  _pin uuid;
  _live integer;
  _limit integer;
  _text text := nullif(btrim(coalesce(_hint, '')), '');
  _price integer := CASE WHEN nullif(btrim(coalesce(_hint, '')), '') IS NULL THEN NULL ELSE _hint_price_cents END;
BEGIN
  IF _me IS NULL THEN RAISE EXCEPTION 'not_signed_in'; END IF;
  PERFORM pg_advisory_xact_lock(hashtextextended(_me::text, 42));
  DELETE FROM public.campus_pins WHERE user_id = _me AND expires_at <= now();
  _limit := CASE WHEN public.active_plan(_me) = 'prime_creator' THEN 3 ELSE 1 END;
  IF _pin_id IS NOT NULL THEN
    SELECT id INTO _pin FROM public.campus_pins WHERE id = _pin_id AND user_id = _me;
    IF _pin IS NULL THEN RAISE EXCEPTION 'pin_not_found'; END IF;
  ELSE
    SELECT count(*) INTO _live FROM public.campus_pins WHERE user_id = _me;
    IF _live >= _limit THEN
      IF _limit > 1 THEN RAISE EXCEPTION 'pin_limit'; END IF;
      SELECT id INTO _pin FROM public.campus_pins WHERE user_id = _me ORDER BY created_at DESC LIMIT 1;
    END IF;
  END IF;
  IF _pin IS NULL THEN
    INSERT INTO public.campus_pins (user_id, emoji, note, lat, lng, hint_price_cents)
    VALUES (_me, _emoji, left(coalesce(_note, ''), 80), _lat, _lng, _price)
    RETURNING id INTO _pin;
  ELSE
    UPDATE public.campus_pins SET emoji = _emoji, note = left(coalesce(_note, ''), 80), lat = _lat, lng = _lng, hint_price_cents = _price WHERE id = _pin;
  END IF;
  IF _price IS NULL THEN
    DELETE FROM public.campus_pin_hints WHERE pin_id = _pin;
  ELSE
    INSERT INTO public.campus_pin_hints (pin_id, user_id, hint) VALUES (_pin, _me, left(_text, 120))
    ON CONFLICT (pin_id) DO UPDATE SET hint = EXCLUDED.hint, updated_at = now();
  END IF;
  RETURN _pin;
END $$;
REVOKE ALL ON FUNCTION public.save_campus_pin(text, text, double precision, double precision, integer, text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_campus_pin(text, text, double precision, double precision, integer, text, uuid) TO authenticated;

CREATE FUNCTION public.use_spotlight_credit(_pin uuid) RETURNS timestamptz
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _me uuid := auth.uid(); _ends timestamptz := now() + interval '24 hours';
BEGIN
  IF _me IS NULL THEN RAISE EXCEPTION 'not_signed_in'; END IF;
  IF public.active_plan(_me) IS DISTINCT FROM 'prime_creator' THEN RAISE EXCEPTION 'creator_plan_required'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.campus_pins WHERE id = _pin AND user_id = _me AND expires_at > now()) THEN RAISE EXCEPTION 'pin_not_found'; END IF;
  INSERT INTO public.spotlight_credit_uses (user_id, month, pin_id)
  VALUES (_me, date_trunc('month', now() AT TIME ZONE 'utc')::date, _pin) ON CONFLICT DO NOTHING;
  IF NOT FOUND THEN RAISE EXCEPTION 'credit_used'; END IF;
  INSERT INTO public.campus_spotlights (pin_id, user_id, tier, ends_at) VALUES (_pin, _me, 'credit', _ends)
  ON CONFLICT (pin_id) DO UPDATE SET ends_at = greatest(public.campus_spotlights.ends_at, now()) + interval '24 hours'
  RETURNING ends_at INTO _ends;
  RETURN _ends;
END $$;
REVOKE ALL ON FUNCTION public.use_spotlight_credit(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.use_spotlight_credit(uuid) TO authenticated;

CREATE FUNCTION public.track_pin_events(_views uuid[] DEFAULT '{}', _tap uuid DEFAULT NULL) RETURNS void
LANGUAGE sql SECURITY DEFINER SET search_path = public AS $$
  INSERT INTO public.campus_pin_stats (pin_id, user_id, views, taps)
  SELECT p.id, p.user_id, (p.id = ANY (_views[1:50]))::int, (p.id IS NOT DISTINCT FROM _tap)::int
  FROM public.campus_pins p
  WHERE (p.id = ANY (_views[1:50]) OR p.id = _tap) AND p.user_id IS DISTINCT FROM (select auth.uid()) AND p.expires_at > now()
  ON CONFLICT (pin_id) DO UPDATE SET views = public.campus_pin_stats.views + EXCLUDED.views, taps = public.campus_pin_stats.taps + EXCLUDED.taps, updated_at = now()
$$;
REVOKE ALL ON FUNCTION public.track_pin_events(uuid[], uuid) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.track_pin_events(uuid[], uuid) TO anon, authenticated;

CREATE FUNCTION public.my_pin_analytics() RETURNS TABLE (pin_id uuid, emoji text, note text, views integer, taps integer, expires_at timestamptz)
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE _me uuid := auth.uid();
BEGIN
  IF _me IS NULL THEN RAISE EXCEPTION 'not_signed_in'; END IF;
  IF public.active_plan(_me) IS DISTINCT FROM 'prime_creator' THEN RAISE EXCEPTION 'creator_plan_required'; END IF;
  RETURN QUERY SELECT p.id, p.emoji, p.note, coalesce(s.views, 0), coalesce(s.taps, 0), p.expires_at
    FROM public.campus_pins p LEFT JOIN public.campus_pin_stats s ON s.pin_id = p.id
    WHERE p.user_id = _me ORDER BY p.created_at DESC;
END $$;
REVOKE ALL ON FUNCTION public.my_pin_analytics() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_pin_analytics() TO authenticated;

CREATE FUNCTION public.my_entitlements() RETURNS jsonb
LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE _me uuid := auth.uid(); s public.subscriptions; _plan text;
BEGIN
  IF _me IS NULL THEN RETURN jsonb_build_object('plan', NULL); END IF;
  _plan := public.active_plan(_me);
  IF _plan IS NULL THEN RETURN jsonb_build_object('plan', NULL); END IF;
  SELECT * INTO s FROM public.subscriptions x WHERE x.user_id = _me AND x.plan = _plan AND x.state IN ('active', 'trialing')
    AND (x.current_period_end IS NULL OR x.current_period_end > now()) ORDER BY x.current_period_end DESC NULLS FIRST LIMIT 1;
  RETURN jsonb_build_object(
    'plan', _plan,
    'period_end', s.current_period_end,
    'cancel_at_period_end', coalesce(s.cancel_at_period_end, false),
    'frame', CASE WHEN _plan = 'prime_creator' THEN (SELECT f.frame FROM public.creator_frames f WHERE f.user_id = _me) END,
    'spotlight_used', EXISTS (SELECT 1 FROM public.spotlight_credit_uses u WHERE u.user_id = _me AND u.month = date_trunc('month', now() AT TIME ZONE 'utc')::date)
  );
END $$;
REVOKE ALL ON FUNCTION public.my_entitlements() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_entitlements() TO authenticated;

ALTER TABLE public.unlocked_hints DROP CONSTRAINT unlocked_hints_source_check;
ALTER TABLE public.unlocked_hints ADD CONSTRAINT unlocked_hints_source_check CHECK (source IN ('ad', 'payment', 'plan'));
ALTER TABLE public.unlocked_hints DROP CONSTRAINT unlocked_hints_target_kind_check;
ALTER TABLE public.unlocked_hints ADD CONSTRAINT unlocked_hints_target_kind_check CHECK (target_kind IN ('secret', 'post', 'pin'));

CREATE OR REPLACE FUNCTION public.start_rewarded_ad(_kind text, _target uuid, _tier smallint)
RETURNS uuid LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _id uuid; _uid uuid := auth.uid();
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'Sign in to unlock hints'; END IF;
  IF _tier NOT BETWEEN 1 AND 3 OR _kind NOT IN ('secret', 'post', 'pin') THEN RAISE EXCEPTION 'Invalid hint'; END IF;
  IF _kind = 'pin' THEN
    IF _tier <> 1 OR NOT EXISTS (SELECT 1 FROM public.campus_pins p WHERE p.id = _target AND p.user_id <> _uid AND p.expires_at > now() AND p.hint_price_cents < 99) THEN
      RAISE EXCEPTION 'This hint is not a free teaser';
    END IF;
  ELSIF public.hint_sender(_kind, _target) IS NULL THEN RAISE EXCEPTION 'Hints are not available for this message';
  END IF;
  IF (SELECT count(*) FROM public.rewarded_ad_views WHERE viewer_id = _uid AND started_at > now() - interval '1 hour') >= 20 THEN RAISE EXCEPTION 'Reward video limit reached. Try again later.'; END IF;
  INSERT INTO public.rewarded_ad_views (viewer_id, target_kind, target_id, tier) VALUES (_uid, _kind, _target, _tier) RETURNING id INTO _id;
  RETURN _id;
END $$;

CREATE FUNCTION public.claim_plan_hint(_kind text, _target uuid) RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = public AS $$
DECLARE _uid uuid := auth.uid();
BEGIN
  IF _uid IS NULL THEN RAISE EXCEPTION 'not_signed_in'; END IF;
  IF public.active_plan(_uid) IS NULL THEN RAISE EXCEPTION 'plan_required'; END IF;
  IF _kind = 'pin' THEN
    IF NOT EXISTS (SELECT 1 FROM public.campus_pins p WHERE p.id = _target AND p.user_id <> _uid AND p.expires_at > now() AND p.hint_price_cents < 99) THEN RAISE EXCEPTION 'hint_unavailable'; END IF;
  ELSIF _kind IN ('secret', 'post') THEN
    IF public.hint_sender(_kind, _target) IS NULL THEN RAISE EXCEPTION 'hint_unavailable'; END IF;
  ELSE RAISE EXCEPTION 'hint_unavailable';
  END IF;
  INSERT INTO public.unlocked_hints (viewer_id, target_kind, target_id, tier, source) VALUES (_uid, _kind, _target, 1, 'plan') ON CONFLICT DO NOTHING;
END $$;
REVOKE ALL ON FUNCTION public.claim_plan_hint(text, uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.claim_plan_hint(text, uuid) TO authenticated;

CREATE FUNCTION public.reveal_pin_hint(_pin uuid) RETURNS text
LANGUAGE sql STABLE SECURITY DEFINER SET search_path = public AS $$
  SELECT h.hint FROM public.campus_pin_hints h JOIN public.campus_pins p ON p.id = h.pin_id
  WHERE h.pin_id = _pin AND p.expires_at > now()
    AND EXISTS (SELECT 1 FROM public.unlocked_hints u WHERE u.viewer_id = (select auth.uid()) AND u.target_kind = 'pin' AND u.target_id = _pin
      AND (u.source = 'payment' OR p.hint_price_cents < 99))
$$;
REVOKE ALL ON FUNCTION public.reveal_pin_hint(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.reveal_pin_hint(uuid) TO authenticated;

CREATE OR REPLACE FUNCTION public.reveal_hints(_kind text, _target uuid)
RETURNS jsonb LANGUAGE plpgsql STABLE SECURITY DEFINER SET search_path = public AS $$
DECLARE _uid uuid := auth.uid(); _sender uuid; _tiers smallint[]; _full smallint[]; _previews smallint[]; p public.profiles; _ig text; _mutual text[]; _out jsonb := '{}'::jsonb;
BEGIN
  IF _uid IS NULL THEN RETURN jsonb_build_object('available', false, 'tiers', '[]'::jsonb); END IF;
  _sender := public.hint_sender(_kind, _target);
  IF _sender IS NULL THEN RETURN jsonb_build_object('available', false, 'tiers', '[]'::jsonb); END IF;
  SELECT coalesce(array_agg(DISTINCT tier ORDER BY tier), '{}'), coalesce(array_agg(DISTINCT tier ORDER BY tier) FILTER (WHERE tier = 1 OR source <> 'ad'), '{}')
    INTO _tiers, _full FROM public.unlocked_hints WHERE viewer_id = _uid AND target_kind = _kind AND target_id = _target;
  SELECT coalesce(array_agg(t ORDER BY t), '{}') INTO _previews FROM unnest(_tiers) AS t WHERE NOT (t = ANY (_full));
  SELECT * INTO p FROM public.profiles WHERE id = _sender;
  IF 1 = ANY(_tiers) THEN
    _out := _out || jsonb_build_object('major', nullif(p.metadata->>'major',''), 'zodiac', nullif(p.metadata->>'zodiac',''));
  END IF;
  IF 2 = ANY(_tiers) THEN
    SELECT coalesce(array_agg(pr.username ORDER BY pr.username), '{}') INTO _mutual FROM public.social_connections a
      JOIN public.social_connections b ON b.following_id = a.following_id AND b.follower_id = _sender AND b.state = 'active'
      JOIN public.profiles pr ON pr.id = a.following_id
      WHERE a.follower_id = _uid AND a.state = 'active';
    _out := _out || jsonb_build_object('mutual_count', coalesce(array_length(_mutual,1),0));
    IF 2 = ANY(_full) THEN
      _ig := nullif(regexp_replace(coalesce(p.metadata->>'instagram',''), '^@', ''), '');
      _out := _out || jsonb_build_object('mutual_names', to_jsonb(_mutual[1:3]),
        'instagram', CASE WHEN _ig IS NULL THEN NULL WHEN length(_ig) <= 2 THEN '@' || left(_ig,1) || '****' ELSE '@' || left(_ig,1) || '****' || right(_ig,1) END);
    END IF;
  END IF;
  IF 3 = ANY(_tiers) THEN
    _out := _out || jsonb_build_object('zone', nullif(coalesce(p.metadata->>'campus_zone', p.metadata->>'city'),''));
    IF 3 = ANY(_full) THEN _out := _out || jsonb_build_object('avatar_url', p.avatar_url); END IF;
  END IF;
  RETURN jsonb_build_object('available', true, 'tiers', to_jsonb(_tiers), 'previews', to_jsonb(_previews), 'data', _out);
END $$;
