CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE TABLE IF NOT EXISTS users(id UUID PRIMARY KEY DEFAULT gen_random_uuid(),name TEXT NOT NULL,email TEXT NOT NULL UNIQUE,password_hash TEXT NOT NULL,created_at TIMESTAMPTZ NOT NULL DEFAULT now(),avatar_url TEXT,course_ids TEXT[] NOT NULL DEFAULT '{}');
ALTER TABLE users ADD COLUMN IF NOT EXISTS avatar_url TEXT;
ALTER TABLE users ADD COLUMN IF NOT EXISTS course_ids TEXT[] NOT NULL DEFAULT '{}';
CREATE TABLE IF NOT EXISTS refresh_tokens(id UUID PRIMARY KEY DEFAULT gen_random_uuid(),user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,token_hash TEXT NOT NULL UNIQUE,expires_at TIMESTAMPTZ NOT NULL,revoked_at TIMESTAMPTZ,created_at TIMESTAMPTZ NOT NULL DEFAULT now());
CREATE TABLE IF NOT EXISTS learning_progress(user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,lesson_id TEXT NOT NULL,completed_at TIMESTAMPTZ NOT NULL DEFAULT now(),xp INTEGER NOT NULL DEFAULT 25,PRIMARY KEY(user_id,lesson_id));
CREATE TABLE IF NOT EXISTS saved_videos(user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,video_id TEXT NOT NULL,saved_at TIMESTAMPTZ NOT NULL DEFAULT now(),PRIMARY KEY(user_id,video_id));

CREATE TABLE IF NOT EXISTS friend_requests(
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 sender_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 receiver_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','accepted','declined')),
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 UNIQUE(sender_id,receiver_id),
 CHECK(sender_id<>receiver_id)
);
CREATE TABLE IF NOT EXISTS chess_ratings(
 user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
 rating INTEGER NOT NULL DEFAULT 1000 CHECK(rating BETWEEN 100 AND 4000),
 games INTEGER NOT NULL DEFAULT 0,
 wins INTEGER NOT NULL DEFAULT 0,
 losses INTEGER NOT NULL DEFAULT 0,
 draws INTEGER NOT NULL DEFAULT 0,
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS chess_queue(
 user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
 rating INTEGER NOT NULL DEFAULT 1000,
 queued_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS chess_queue_rating_time ON chess_queue(rating,queued_at);
CREATE TABLE IF NOT EXISTS chess_matches(
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 white_id UUID NOT NULL REFERENCES users(id),
 black_id UUID NOT NULL REFERENCES users(id),
 status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','finished','abandoned')),
 result TEXT CHECK(result IN ('white','black','draw')),
 initial_fen TEXT NOT NULL DEFAULT 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
 current_fen TEXT NOT NULL DEFAULT 'rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1',
 moves JSONB NOT NULL DEFAULT '[]'::jsonb,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 finished_at TIMESTAMPTZ,
 CHECK(white_id<>black_id)
);
CREATE INDEX IF NOT EXISTS chess_matches_players ON chess_matches(white_id,black_id,created_at DESC);
CREATE TABLE IF NOT EXISTS daily_activity(
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 activity_date DATE NOT NULL DEFAULT CURRENT_DATE,
 xp_earned INTEGER NOT NULL DEFAULT 0,
 PRIMARY KEY(user_id,activity_date)
);


CREATE TABLE IF NOT EXISTS user_follows(
 follower_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 followed_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 PRIMARY KEY(follower_id,followed_id),
 CHECK(follower_id<>followed_id)
);
CREATE INDEX IF NOT EXISTS user_follows_followed ON user_follows(followed_id,created_at DESC);

CREATE TABLE IF NOT EXISTS chess_invitations(
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 sender_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 recipient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','accepted','declined','expired')),
 match_id UUID REFERENCES chess_matches(id) ON DELETE SET NULL,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 CHECK(sender_id<>recipient_id)
);
CREATE INDEX IF NOT EXISTS chess_invitations_recipient ON chess_invitations(recipient_id,status,created_at DESC);
CREATE INDEX IF NOT EXISTS chess_invitations_sender ON chess_invitations(sender_id,status,created_at DESC);


CREATE TABLE IF NOT EXISTS user_notifications(
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 actor_id UUID REFERENCES users(id) ON DELETE SET NULL,
 kind TEXT NOT NULL CHECK(kind IN ('friend_request','new_follower','chess_invite')),
 title TEXT NOT NULL,
 body TEXT NOT NULL,
 payload JSONB NOT NULL DEFAULT '{}'::jsonb,
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 read_at TIMESTAMPTZ
);
CREATE INDEX IF NOT EXISTS user_notifications_inbox ON user_notifications(user_id,created_at DESC);


CREATE TABLE IF NOT EXISTS jewel_wallets(
 user_id UUID PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
 balance INTEGER NOT NULL DEFAULT 0 CHECK(balance>=0),
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE TABLE IF NOT EXISTS jewel_transfers(
 id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
 sender_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 recipient_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 amount INTEGER NOT NULL CHECK(amount BETWEEN 1 AND 1000),
 created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
 CHECK(sender_id<>recipient_id)
);
ALTER TABLE user_notifications DROP CONSTRAINT IF EXISTS user_notifications_kind_check;
ALTER TABLE user_notifications ADD CONSTRAINT user_notifications_kind_check CHECK(kind IN ('friend_request','new_follower','chess_invite','jewel_gift'));

CREATE TABLE IF NOT EXISTS device_push_tokens(
 token TEXT PRIMARY KEY,
 user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
 updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS device_push_tokens_user ON device_push_tokens(user_id);
