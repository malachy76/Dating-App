-- ============================================================
-- MatchQuest PostgreSQL Schema
-- Version: 1.0.0
-- PostgreSQL 15+
-- ============================================================

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS "postgis";

-- ============================================================
-- ENUMS
-- ============================================================

CREATE TYPE gender_type AS ENUM ('male', 'female', 'non_binary', 'other', 'prefer_not_to_say');
CREATE TYPE auth_provider AS ENUM ('email', 'google');
CREATE TYPE like_action AS ENUM ('like', 'pass', 'super_like');
CREATE TYPE match_status AS ENUM ('active', 'unmatched', 'blocked');
CREATE TYPE game_type AS ENUM ('this_or_that', 'guess_my_answer', 'compatibility_quiz', 'emoji_challenge', 'icebreaker');
CREATE TYPE game_room_status AS ENUM ('waiting', 'active', 'completed', 'abandoned');
CREATE TYPE game_session_status AS ENUM ('waiting', 'active', 'completed');
CREATE TYPE message_status AS ENUM ('sent', 'delivered', 'read');
CREATE TYPE notification_type AS ENUM ('new_match', 'game_invitation', 'unlock_progress', 'new_message', 'game_complete');
CREATE TYPE report_reason AS ENUM ('spam', 'harassment', 'fake_profile', 'inappropriate_content', 'other');
CREATE TYPE subscription_plan AS ENUM ('free', 'premium', 'gold');
CREATE TYPE subscription_status AS ENUM ('active', 'cancelled', 'expired');
CREATE TYPE user_status AS ENUM ('active', 'suspended', 'banned', 'deactivated');
CREATE TYPE photo_status AS ENUM ('pending', 'approved', 'rejected');

-- ============================================================
-- USERS
-- ============================================================

CREATE TABLE users (
    id                    UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    email                 VARCHAR(255) UNIQUE NOT NULL,
    phone                 VARCHAR(20),
    password_hash         VARCHAR(255),
    auth_provider         auth_provider NOT NULL DEFAULT 'email',
    google_id             VARCHAR(255) UNIQUE,

    first_name            VARCHAR(50) NOT NULL,
    last_name             VARCHAR(50),
    display_name          VARCHAR(50),
    date_of_birth         DATE NOT NULL,
    gender                gender_type NOT NULL,
    bio                   TEXT CHECK (char_length(bio) <= 500),
    interests             TEXT[] DEFAULT '{}',

    location              GEOMETRY(POINT, 4326),
    city                  VARCHAR(100),
    country               VARCHAR(100),

    max_distance_km       INTEGER DEFAULT 50 CHECK (max_distance_km BETWEEN 1 AND 500),
    min_age_pref          INTEGER DEFAULT 18 CHECK (min_age_pref >= 18),
    max_age_pref          INTEGER DEFAULT 99 CHECK (max_age_pref <= 99),
    gender_pref           gender_type[],

    status                user_status NOT NULL DEFAULT 'active',
    is_verified           BOOLEAN NOT NULL DEFAULT FALSE,
    is_admin              BOOLEAN NOT NULL DEFAULT FALSE,
    is_online             BOOLEAN NOT NULL DEFAULT FALSE,
    last_active_at        TIMESTAMPTZ,

    daily_likes_used      INTEGER NOT NULL DEFAULT 0,
    daily_likes_reset_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    fcm_token             VARCHAR(255),

    created_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at            TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    deleted_at            TIMESTAMPTZ
);

CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_google_id ON users(google_id) WHERE google_id IS NOT NULL;
CREATE INDEX idx_users_location ON users USING GIST(location) WHERE location IS NOT NULL;
CREATE INDEX idx_users_status ON users(status) WHERE deleted_at IS NULL;
CREATE INDEX idx_users_active ON users(last_active_at) WHERE status = 'active';

-- ============================================================
-- PHOTOS
-- ============================================================

CREATE TABLE photos (
    id              UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id         UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    cloudinary_id   VARCHAR(255) NOT NULL UNIQUE,
    url             VARCHAR(500) NOT NULL,
    thumbnail_url   VARCHAR(500),
    is_primary      BOOLEAN NOT NULL DEFAULT FALSE,
    sort_order      SMALLINT NOT NULL DEFAULT 0,
    status          photo_status NOT NULL DEFAULT 'pending',
    rejected_reason TEXT,
    moderated_by    UUID REFERENCES users(id),
    moderated_at    TIMESTAMPTZ,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at      TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_photos_user_id ON photos(user_id);
CREATE UNIQUE INDEX idx_photos_one_primary ON photos(user_id) WHERE is_primary = TRUE AND status = 'approved';

-- ============================================================
-- LIKES
-- ============================================================

CREATE TABLE likes (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    liker_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    liked_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    action      like_action NOT NULL DEFAULT 'like',
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT likes_no_self_like CHECK (liker_id != liked_id),
    CONSTRAINT likes_unique UNIQUE (liker_id, liked_id)
);

CREATE INDEX idx_likes_liker_id ON likes(liker_id);
CREATE INDEX idx_likes_liked_id ON likes(liked_id);

-- ============================================================
-- MATCHES
-- ============================================================

CREATE TABLE matches (
    id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_a_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    user_b_id    UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    status       match_status NOT NULL DEFAULT 'active',
    actioned_by  UUID REFERENCES users(id),
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT matches_no_self_match CHECK (user_a_id != user_b_id)
);

CREATE INDEX idx_matches_user_a ON matches(user_a_id);
CREATE INDEX idx_matches_user_b ON matches(user_b_id);
CREATE INDEX idx_matches_active ON matches(user_a_id, user_b_id) WHERE status = 'active';

-- ============================================================
-- UNLOCK PROGRESS
-- ============================================================

CREATE TABLE unlock_progress (
    id            UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    match_id      UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE UNIQUE,
    unlock_level  SMALLINT NOT NULL DEFAULT 0 CHECK (unlock_level BETWEEN 0 AND 5),
    total_xp      INTEGER NOT NULL DEFAULT 0,
    chat_enabled  BOOLEAN NOT NULL DEFAULT FALSE,
    created_at    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_unlock_match_id ON unlock_progress(match_id);

-- ============================================================
-- GAME ROOMS
-- ============================================================

CREATE TABLE game_rooms (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    match_id         UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
    status           game_room_status NOT NULL DEFAULT 'waiting',
    user_a_score     INTEGER NOT NULL DEFAULT 0,
    user_b_score     INTEGER NOT NULL DEFAULT 0,
    games_played     INTEGER NOT NULL DEFAULT 0,
    games_completed  INTEGER NOT NULL DEFAULT 0,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_game_rooms_match_id ON game_rooms(match_id);

-- ============================================================
-- GAME SESSIONS
-- ============================================================

CREATE TABLE game_sessions (
    id                      UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    game_room_id            UUID NOT NULL REFERENCES game_rooms(id) ON DELETE CASCADE,
    game_type               game_type NOT NULL,
    status                  game_session_status NOT NULL DEFAULT 'waiting',
    initiated_by            UUID NOT NULL REFERENCES users(id),
    user_a_score            INTEGER NOT NULL DEFAULT 0,
    user_b_score            INTEGER NOT NULL DEFAULT 0,
    xp_awarded              INTEGER NOT NULL DEFAULT 0,
    game_state              JSONB NOT NULL DEFAULT '{}',
    question_ids            UUID[],
    current_question_index  SMALLINT NOT NULL DEFAULT 0,
    started_at              TIMESTAMPTZ,
    completed_at            TIMESTAMPTZ,
    created_at              TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_game_sessions_room_id ON game_sessions(game_room_id);
CREATE INDEX idx_game_sessions_status ON game_sessions(status);

-- ============================================================
-- QUESTIONS
-- ============================================================

CREATE TABLE questions (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    game_type   game_type NOT NULL,
    content     TEXT NOT NULL,
    options     JSONB,
    difficulty  SMALLINT NOT NULL DEFAULT 1 CHECK (difficulty BETWEEN 1 AND 3),
    is_active   BOOLEAN NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_questions_game_type ON questions(game_type) WHERE is_active = TRUE;

-- ============================================================
-- ANSWERS
-- ============================================================

CREATE TABLE answers (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    game_session_id  UUID NOT NULL REFERENCES game_sessions(id) ON DELETE CASCADE,
    question_id      UUID NOT NULL REFERENCES questions(id),
    user_id          UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    answer_value     JSONB NOT NULL,
    is_correct       BOOLEAN,
    points_earned    INTEGER NOT NULL DEFAULT 0,
    answered_at      TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT answers_unique UNIQUE (game_session_id, question_id, user_id)
);

CREATE INDEX idx_answers_session_id ON answers(game_session_id);

-- ============================================================
-- MESSAGES
-- ============================================================

CREATE TABLE messages (
    id          UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    match_id    UUID NOT NULL REFERENCES matches(id) ON DELETE CASCADE,
    sender_id   UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    content     TEXT NOT NULL CHECK (char_length(content) <= 2000),
    status      message_status NOT NULL DEFAULT 'sent',
    media_url   VARCHAR(500),
    media_type  VARCHAR(50),
    delivered_at TIMESTAMPTZ,
    read_at     TIMESTAMPTZ,
    deleted_at  TIMESTAMPTZ,
    created_at  TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_messages_match_id ON messages(match_id, created_at DESC);
CREATE INDEX idx_messages_sender ON messages(sender_id);

-- ============================================================
-- NOTIFICATIONS
-- ============================================================

CREATE TABLE notifications (
    id                   UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id              UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    type                 notification_type NOT NULL,
    title                VARCHAR(100) NOT NULL,
    body                 TEXT NOT NULL,
    related_match_id     UUID REFERENCES matches(id) ON DELETE SET NULL,
    related_message_id   UUID REFERENCES messages(id) ON DELETE SET NULL,
    related_game_id      UUID REFERENCES game_sessions(id) ON DELETE SET NULL,
    is_read              BOOLEAN NOT NULL DEFAULT FALSE,
    push_sent            BOOLEAN NOT NULL DEFAULT FALSE,
    push_sent_at         TIMESTAMPTZ,
    created_at           TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_notifications_user_id ON notifications(user_id, created_at DESC);
CREATE INDEX idx_notifications_unread ON notifications(user_id, is_read) WHERE is_read = FALSE;

-- ============================================================
-- SUBSCRIPTIONS
-- ============================================================

CREATE TABLE subscriptions (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id          UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    plan             subscription_plan NOT NULL DEFAULT 'free',
    status           subscription_status NOT NULL DEFAULT 'active',
    provider         VARCHAR(50),
    provider_sub_id  VARCHAR(255),
    started_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at       TIMESTAMPTZ,
    cancelled_at     TIMESTAMPTZ,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at       TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_subscriptions_user_id ON subscriptions(user_id);

-- ============================================================
-- REPORTS
-- ============================================================

CREATE TABLE reports (
    id               UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    reporter_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    reported_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    reason           report_reason NOT NULL,
    description      TEXT CHECK (char_length(description) <= 1000),
    is_resolved      BOOLEAN NOT NULL DEFAULT FALSE,
    resolved_by      UUID REFERENCES users(id),
    resolved_at      TIMESTAMPTZ,
    resolution_note  TEXT,
    created_at       TIMESTAMPTZ NOT NULL DEFAULT NOW(),

    CONSTRAINT reports_no_self_report CHECK (reporter_id != reported_id),
    CONSTRAINT reports_unique UNIQUE (reporter_id, reported_id)
);

CREATE INDEX idx_reports_reported_id ON reports(reported_id);
CREATE INDEX idx_reports_unresolved ON reports(is_resolved) WHERE is_resolved = FALSE;

-- ============================================================
-- REFRESH TOKENS
-- ============================================================

CREATE TABLE refresh_tokens (
    id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id      UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash   VARCHAR(255) NOT NULL UNIQUE,
    device_info  VARCHAR(255),
    ip_address   INET,
    is_revoked   BOOLEAN NOT NULL DEFAULT FALSE,
    expires_at   TIMESTAMPTZ NOT NULL,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_used_at TIMESTAMPTZ
);

CREATE INDEX idx_refresh_tokens_user_id ON refresh_tokens(user_id);
CREATE INDEX idx_refresh_tokens_hash ON refresh_tokens(token_hash) WHERE is_revoked = FALSE;

-- ============================================================
-- AUDIT LOG
-- ============================================================

CREATE TABLE audit_logs (
    id           UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    admin_id     UUID NOT NULL REFERENCES users(id),
    action       VARCHAR(100) NOT NULL,
    target_type  VARCHAR(50),
    target_id    UUID,
    details      JSONB,
    ip_address   INET,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX idx_audit_logs_admin_id ON audit_logs(admin_id, created_at DESC);

-- ============================================================
-- TRIGGERS
-- ============================================================

CREATE OR REPLACE FUNCTION update_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_users_updated_at
    BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_matches_updated_at
    BEFORE UPDATE ON matches FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_unlock_progress_updated_at
    BEFORE UPDATE ON unlock_progress FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_game_rooms_updated_at
    BEFORE UPDATE ON game_rooms FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_game_sessions_updated_at
    BEFORE UPDATE ON game_sessions FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_subscriptions_updated_at
    BEFORE UPDATE ON subscriptions FOR EACH ROW EXECUTE FUNCTION update_updated_at();
CREATE TRIGGER trg_photos_updated_at
    BEFORE UPDATE ON photos FOR EACH ROW EXECUTE FUNCTION update_updated_at();

-- Auto-create game room + unlock progress when match is created
CREATE OR REPLACE FUNCTION on_match_created()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO game_rooms (match_id) VALUES (NEW.id);
    INSERT INTO unlock_progress (match_id) VALUES (NEW.id);
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_match_created
    AFTER INSERT ON matches FOR EACH ROW EXECUTE FUNCTION on_match_created();

-- ============================================================
-- VIEWS
-- ============================================================

CREATE VIEW unlock_level_status AS
SELECT
    up.id,
    up.match_id,
    up.total_xp,
    up.unlock_level,
    up.chat_enabled,
    CASE
        WHEN up.total_xp < 100  THEN 100  - up.total_xp
        WHEN up.total_xp < 250  THEN 250  - up.total_xp
        WHEN up.total_xp < 500  THEN 500  - up.total_xp
        WHEN up.total_xp < 800  THEN 800  - up.total_xp
        WHEN up.total_xp < 1200 THEN 1200 - up.total_xp
        ELSE 0
    END AS xp_to_next_level,
    CASE up.unlock_level
        WHEN 0 THEN 'Locked'
        WHEN 1 THEN 'First Name Revealed'
        WHEN 2 THEN 'Interests Revealed'
        WHEN 3 THEN 'Bio Revealed'
        WHEN 4 THEN 'Photos Revealed'
        WHEN 5 THEN 'Full Profile + Chat'
    END AS level_description
FROM unlock_progress up;

-- ============================================================
-- SEED: Question bank
-- ============================================================

INSERT INTO questions (game_type, content, options, difficulty) VALUES
('this_or_that', 'Coffee or Tea?', '{"option_a": "Coffee", "option_b": "Tea"}', 1),
('this_or_that', 'Beach or Mountains?', '{"option_a": "Beach", "option_b": "Mountains"}', 1),
('this_or_that', 'Night out or Night in?', '{"option_a": "Night out", "option_b": "Night in"}', 1),
('this_or_that', 'Early bird or Night owl?', '{"option_a": "Early bird", "option_b": "Night owl"}', 1),
('this_or_that', 'Text or Call?', '{"option_a": "Text", "option_b": "Call"}', 1),
('this_or_that', 'City life or Countryside?', '{"option_a": "City life", "option_b": "Countryside"}', 1),
('this_or_that', 'Cooking at home or Eating out?', '{"option_a": "Cooking at home", "option_b": "Eating out"}', 1),
('this_or_that', 'Introvert or Extrovert?', '{"option_a": "Introvert", "option_b": "Extrovert"}', 1),
('icebreaker', 'What is one thing you could never give up?', NULL, 1),
('icebreaker', 'What does your perfect Sunday look like?', NULL, 1),
('icebreaker', 'What skill do you wish you had?', NULL, 1),
('icebreaker', 'What is the best trip you have ever taken?', NULL, 1),
('icebreaker', 'What are you currently binge-watching?', NULL, 1),
('icebreaker', 'What is your go-to comfort food?', NULL, 1),
('icebreaker', 'If you could have dinner with anyone, who would it be?', NULL, 2),
('icebreaker', 'What is something most people don''t know about you?', NULL, 2),
('compatibility_quiz', 'How important is physical fitness to you?',
 '{"choices": ["Not important", "Somewhat important", "Very important", "It is a priority"]}', 2),
('compatibility_quiz', 'How often do you like to go out socially?',
 '{"choices": ["Rarely", "A few times a month", "Weekly", "Multiple times a week"]}', 1),
('compatibility_quiz', 'What is your ideal relationship pace?',
 '{"choices": ["Take it slow", "Medium pace", "Move fast when it feels right", "No preference"]}', 2),
('compatibility_quiz', 'How do you handle conflict?',
 '{"choices": ["Talk it out immediately", "Need time to cool down first", "Prefer to avoid conflict", "Depends on the situation"]}', 2),
('emoji_challenge', 'Express your current mood using only emojis', NULL, 1),
('emoji_challenge', 'Describe your ideal date in 3 emojis', NULL, 1),
('emoji_challenge', 'What emoji best represents you?', NULL, 1),
('guess_my_answer', 'What is my favourite type of music?', NULL, 2),
('guess_my_answer', 'What city would I most like to visit?', NULL, 2),
('guess_my_answer', 'What is my biggest pet peeve?', NULL, 2),
('guess_my_answer', 'What am I most proud of?', NULL, 3);
