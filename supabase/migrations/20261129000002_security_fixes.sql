-- ==============================================================================
-- Migration 20261129000002_security_fixes
-- NearBites RLS, Authorization, and Data Integrity Fixes (T-01)
--
-- Fixes Captain-review findings #1 through #8:
--   1. Lock down privileged columns on public.profiles (prevent self-escalation
--      to is_moderator = true or tampering with id / created_at).
--   2. Add RLS policies on restaurant_photos, meal_photos, and price_history
--      (plus server-side moderator authorization policies across tables).
--   3. Force status = 'pending' (and NULL reviewer fields) on submissions INSERT.
--   4. Stop check_report_threshold from auto-hiding meals or restaurants;
--      instead flag only the single reported item for moderator review.
--   5. Set explicit search_path = public, pg_temp on every SECURITY DEFINER
--      function.
--   6. Make price_history truly append-only: auto-log meals.current_price
--      changes and reject UPDATE/DELETE on price_history for non-service roles.
--   7. Enforce one confirmation per user per meal per UTC day and update
--      meals.last_confirmed_at on confirmation.
--   8. Escape LIKE wildcards (%, _, \) and cap p_limit (1..50) in
--      search_food_and_places (and apply LIMIT before jsonb_agg).
-- ==============================================================================

-- ------------------------------------------------------------------------------
-- 0. SERVER-SIDE MODERATOR HELPER (used across RLS policies)
-- ------------------------------------------------------------------------------
-- SECURITY DEFINER avoids RLS recursion if profiles SELECT is ever tightened;
-- explicit search_path prevents object shadowing via pg_temp.
CREATE OR REPLACE FUNCTION public.is_moderator()
RETURNS BOOLEAN
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
    SELECT COALESCE(
        (SELECT p.is_moderator FROM public.profiles p WHERE p.id = auth.uid()),
        FALSE
    );
$$;

REVOKE ALL ON FUNCTION public.is_moderator() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_moderator() TO anon, authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 1. PROBLEM 1: Prevent privilege escalation & immutable column edits on profiles
-- ------------------------------------------------------------------------------
-- Layer 1: Column-level UPDATE privileges (restrict authenticated to safe columns)
REVOKE UPDATE ON public.profiles FROM anon, authenticated;
GRANT UPDATE (username, display_name, avatar_url, updated_at) ON public.profiles TO authenticated;

-- Layer 2: BEFORE UPDATE trigger (SECURITY INVOKER so current_user is the caller)
CREATE OR REPLACE FUNCTION public.guard_profile_privileged_columns()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    -- Database owners and Supabase service_role may manage privileged profile columns
    IF current_user IN ('postgres', 'supabase_admin', 'service_role') THEN
        NEW.updated_at := NOW();
        RETURN NEW;
    END IF;

    IF NEW.id IS DISTINCT FROM OLD.id THEN
        RAISE EXCEPTION 'Modifying profiles.id is not permitted'
            USING ERRCODE = '42501';
    END IF;

    IF NEW.is_moderator IS DISTINCT FROM OLD.is_moderator THEN
        RAISE EXCEPTION 'Modifying profiles.is_moderator is not permitted'
            USING ERRCODE = '42501';
    END IF;

    IF NEW.created_at IS DISTINCT FROM OLD.created_at THEN
        RAISE EXCEPTION 'Modifying profiles.created_at is not permitted'
            USING ERRCODE = '42501';
    END IF;

    NEW.updated_at := NOW();
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_profiles_guard_privileged ON public.profiles;
CREATE TRIGGER trg_profiles_guard_privileged
    BEFORE UPDATE ON public.profiles
    FOR EACH ROW
    EXECUTE FUNCTION public.guard_profile_privileged_columns();

-- Layer 3: RLS UPDATE policy with explicit WITH CHECK
DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
CREATE POLICY "Users can update own profile"
    ON public.profiles
    FOR UPDATE
    TO authenticated
    USING (auth.uid() = id)
    WITH CHECK (
        auth.uid() = id
        AND is_moderator = public.is_moderator()
        AND created_at = (SELECT p.created_at FROM public.profiles p WHERE p.id = auth.uid())
    );

-- ------------------------------------------------------------------------------
-- 2. PROBLEM 2: RLS policies on restaurant_photos, meal_photos, price_history
--    (plus server-side moderator policies on meals, restaurants, submissions, reports)
-- ------------------------------------------------------------------------------

-- 2a. public.restaurant_photos
DROP POLICY IF EXISTS "Public can view approved restaurant photos" ON public.restaurant_photos;
CREATE POLICY "Public can view approved restaurant photos"
    ON public.restaurant_photos
    FOR SELECT
    USING (moderation_status = 'approved');

DROP POLICY IF EXISTS "Uploaders and moderators can view non-approved restaurant photos" ON public.restaurant_photos;
CREATE POLICY "Uploaders and moderators can view non-approved restaurant photos"
    ON public.restaurant_photos
    FOR SELECT
    TO authenticated
    USING (uploaded_by = auth.uid() OR public.is_moderator());

DROP POLICY IF EXISTS "Authenticated users can upload pending restaurant photos" ON public.restaurant_photos;
CREATE POLICY "Authenticated users can upload pending restaurant photos"
    ON public.restaurant_photos
    FOR INSERT
    TO authenticated
    WITH CHECK (
        uploaded_by = auth.uid()
        AND (moderation_status = 'pending' OR public.is_moderator())
    );

DROP POLICY IF EXISTS "Moderators can update restaurant photos" ON public.restaurant_photos;
CREATE POLICY "Moderators can update restaurant photos"
    ON public.restaurant_photos
    FOR UPDATE
    TO authenticated
    USING (public.is_moderator())
    WITH CHECK (public.is_moderator());

DROP POLICY IF EXISTS "Moderators or uploaders can delete pending restaurant photos" ON public.restaurant_photos;
CREATE POLICY "Moderators or uploaders can delete pending restaurant photos"
    ON public.restaurant_photos
    FOR DELETE
    TO authenticated
    USING (
        public.is_moderator()
        OR (uploaded_by = auth.uid() AND moderation_status = 'pending')
    );

-- 2b. public.meal_photos
DROP POLICY IF EXISTS "Public can view approved meal photos" ON public.meal_photos;
CREATE POLICY "Public can view approved meal photos"
    ON public.meal_photos
    FOR SELECT
    USING (moderation_status = 'approved');

DROP POLICY IF EXISTS "Uploaders and moderators can view non-approved meal photos" ON public.meal_photos;
CREATE POLICY "Uploaders and moderators can view non-approved meal photos"
    ON public.meal_photos
    FOR SELECT
    TO authenticated
    USING (uploaded_by = auth.uid() OR public.is_moderator());

DROP POLICY IF EXISTS "Authenticated users can upload pending meal photos" ON public.meal_photos;
CREATE POLICY "Authenticated users can upload pending meal photos"
    ON public.meal_photos
    FOR INSERT
    TO authenticated
    WITH CHECK (
        uploaded_by = auth.uid()
        AND (moderation_status = 'pending' OR public.is_moderator())
    );

DROP POLICY IF EXISTS "Moderators can update meal photos" ON public.meal_photos;
CREATE POLICY "Moderators can update meal photos"
    ON public.meal_photos
    FOR UPDATE
    TO authenticated
    USING (public.is_moderator())
    WITH CHECK (public.is_moderator());

DROP POLICY IF EXISTS "Moderators or uploaders can delete pending meal photos" ON public.meal_photos;
CREATE POLICY "Moderators or uploaders can delete pending meal photos"
    ON public.meal_photos
    FOR DELETE
    TO authenticated
    USING (
        public.is_moderator()
        OR (uploaded_by = auth.uid() AND moderation_status = 'pending')
    );

-- 2c. public.price_history (SELECT for anon/authenticated on approved meals; moderators see all)
DROP POLICY IF EXISTS "Public can view price history of approved meals" ON public.price_history;
CREATE POLICY "Public can view price history of approved meals"
    ON public.price_history
    FOR SELECT
    USING (
        EXISTS (
            SELECT 1
            FROM public.meals m
            WHERE m.id = price_history.meal_id
              AND m.moderation_status = 'approved'
        )
        OR public.is_moderator()
    );

DROP POLICY IF EXISTS "Moderators can append price history" ON public.price_history;
CREATE POLICY "Moderators can append price history"
    ON public.price_history
    FOR INSERT
    TO authenticated
    WITH CHECK (public.is_moderator());

-- 2d. Server-side moderator policies on meals, restaurants, submissions, reports
DROP POLICY IF EXISTS "Moderators can view all meals" ON public.meals;
CREATE POLICY "Moderators can view all meals"
    ON public.meals
    FOR SELECT
    TO authenticated
    USING (public.is_moderator());

DROP POLICY IF EXISTS "Moderators can insert meals" ON public.meals;
CREATE POLICY "Moderators can insert meals"
    ON public.meals
    FOR INSERT
    TO authenticated
    WITH CHECK (public.is_moderator());

DROP POLICY IF EXISTS "Moderators can update meals" ON public.meals;
CREATE POLICY "Moderators can update meals"
    ON public.meals
    FOR UPDATE
    TO authenticated
    USING (public.is_moderator())
    WITH CHECK (public.is_moderator());

DROP POLICY IF EXISTS "Moderators can insert restaurants" ON public.restaurants;
CREATE POLICY "Moderators can insert restaurants"
    ON public.restaurants
    FOR INSERT
    TO authenticated
    WITH CHECK (public.is_moderator());

DROP POLICY IF EXISTS "Moderators can update restaurants" ON public.restaurants;
CREATE POLICY "Moderators can update restaurants"
    ON public.restaurants
    FOR UPDATE
    TO authenticated
    USING (public.is_moderator())
    WITH CHECK (public.is_moderator());

DROP POLICY IF EXISTS "Moderators can view all submissions" ON public.submissions;
CREATE POLICY "Moderators can view all submissions"
    ON public.submissions
    FOR SELECT
    TO authenticated
    USING (public.is_moderator());

DROP POLICY IF EXISTS "Moderators can review submissions" ON public.submissions;
CREATE POLICY "Moderators can review submissions"
    ON public.submissions
    FOR UPDATE
    TO authenticated
    USING (public.is_moderator())
    WITH CHECK (public.is_moderator());

DROP POLICY IF EXISTS "Authenticated users can submit reports" ON public.reports;
CREATE POLICY "Authenticated users can submit reports"
    ON public.reports
    FOR INSERT
    TO authenticated
    WITH CHECK (auth.uid() = user_id);

DROP POLICY IF EXISTS "Users can view own reports" ON public.reports;
CREATE POLICY "Users can view own reports"
    ON public.reports
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

DROP POLICY IF EXISTS "Moderators can view all reports" ON public.reports;
CREATE POLICY "Moderators can view all reports"
    ON public.reports
    FOR SELECT
    TO authenticated
    USING (public.is_moderator());

-- ------------------------------------------------------------------------------
-- 3. PROBLEM 3: Enforce status = 'pending' and clean review fields on submissions INSERT
-- ------------------------------------------------------------------------------
DROP POLICY IF EXISTS "Users can create submissions" ON public.submissions;
CREATE POLICY "Users can create submissions"
    ON public.submissions
    FOR INSERT
    TO authenticated
    WITH CHECK (
        auth.uid() = user_id
        AND status = 'pending'
        AND reviewer_notes IS NULL
        AND reviewed_at IS NULL
    );

-- ------------------------------------------------------------------------------
-- 4. PROBLEM 4 & 5: Replace auto-hiding report trigger with moderator review flag
--    (and set explicit search_path on SECURITY DEFINER functions)
-- ------------------------------------------------------------------------------
-- Review-queue flags keep reported items visible until a moderator decides.
ALTER TABLE public.meals
    ADD COLUMN IF NOT EXISTS needs_review BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS flagged_for_review_at TIMESTAMPTZ;

ALTER TABLE public.restaurants
    ADD COLUMN IF NOT EXISTS needs_review BOOLEAN NOT NULL DEFAULT FALSE,
    ADD COLUMN IF NOT EXISTS flagged_for_review_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_meals_needs_review
    ON public.meals (flagged_for_review_at)
    WHERE needs_review = TRUE;

CREATE INDEX IF NOT EXISTS idx_restaurants_needs_review
    ON public.restaurants (flagged_for_review_at)
    WHERE needs_review = TRUE;

CREATE OR REPLACE FUNCTION public.check_report_threshold()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    distinct_flags INTEGER;
BEGIN
    SELECT COUNT(DISTINCT r.user_id)
    INTO distinct_flags
    FROM public.reports r
    WHERE r.target_id = NEW.target_id
      AND r.target_type = NEW.target_type
      AND r.created_at >= (NOW() - INTERVAL '30 days');

    -- Never auto-hide content without a moderator.
    -- Only flag the single reported item for moderator review.
    IF distinct_flags >= 3 THEN
        IF NEW.target_type = 'meal' THEN
            UPDATE public.meals
            SET needs_review = TRUE,
                flagged_for_review_at = COALESCE(flagged_for_review_at, NOW()),
                updated_at = NOW()
            WHERE id = NEW.target_id;
        ELSIF NEW.target_type = 'restaurant' THEN
            UPDATE public.restaurants
            SET needs_review = TRUE,
                flagged_for_review_at = COALESCE(flagged_for_review_at, NOW()),
                updated_at = NOW()
            WHERE id = NEW.target_id;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS on_report_inserted ON public.reports;
CREATE TRIGGER on_report_inserted
    AFTER INSERT ON public.reports
    FOR EACH ROW
    EXECUTE FUNCTION public.check_report_threshold();

-- ------------------------------------------------------------------------------
-- 5. PROBLEM 5: Harden handle_new_user() SECURITY DEFINER search_path
--    (also handles phone-OTP signups where NEW.email may be NULL)
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_handle_base TEXT;
    v_display_name TEXT;
BEGIN
    v_handle_base := COALESCE(
        NULLIF(LOWER(SPLIT_PART(COALESCE(NEW.email, ''), '@', 1)), ''),
        'user'
    );
    v_display_name := COALESCE(
        NULLIF(NEW.raw_user_meta_data->>'full_name', ''),
        NULLIF(SPLIT_PART(COALESCE(NEW.email, ''), '@', 1), ''),
        'NearBites User'
    );

    INSERT INTO public.profiles (id, username, display_name, avatar_url)
    VALUES (
        NEW.id,
        LEFT(v_handle_base, 24) || '_' || SUBSTRING(NEW.id::text, 1, 5),
        LEFT(v_display_name, 60),
        NEW.raw_user_meta_data->>'avatar_url'
    )
    ON CONFLICT (id) DO NOTHING;

    RETURN NEW;
END;
$$;

-- ------------------------------------------------------------------------------
-- 6. PROBLEM 6: Append-only price_history & automatic logging of price changes
-- ------------------------------------------------------------------------------
-- 6a. Auto-insert a price_history row whenever meals.current_price changes
CREATE OR REPLACE FUNCTION public.log_meal_price_change()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
DECLARE
    v_actor UUID;
    v_source public.price_source_enum;
    v_explicit_source TEXT;
    v_receipt_url TEXT;
BEGIN
    IF NEW.current_price IS DISTINCT FROM OLD.current_price THEN
        SELECT p.id
        INTO v_actor
        FROM public.profiles p
        WHERE p.id = auth.uid();

        v_explicit_source := NULLIF(current_setting('nearbites.price_source', true), '');
        v_receipt_url := NULLIF(current_setting('nearbites.receipt_photo_url', true), '');

        IF v_explicit_source IN ('community_confirmation', 'community_correction', 'merchant_update', 'admin_audit') THEN
            v_source := v_explicit_source::public.price_source_enum;
        ELSIF v_actor IS NOT NULL THEN
            v_source := 'community_correction';
        ELSE
            v_source := 'admin_audit';
        END IF;

        INSERT INTO public.price_history (
            meal_id,
            old_price,
            new_price,
            submitted_by,
            source,
            receipt_photo_url
        ) VALUES (
            NEW.id,
            OLD.current_price,
            NEW.current_price,
            v_actor,
            v_source,
            v_receipt_url
        );
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_meals_log_price_change ON public.meals;
CREATE TRIGGER trg_meals_log_price_change
    AFTER UPDATE OF current_price ON public.meals
    FOR EACH ROW
    WHEN (OLD.current_price IS DISTINCT FROM NEW.current_price)
    EXECUTE FUNCTION public.log_meal_price_change();

-- 6b. Reject UPDATE / DELETE / TRUNCATE on price_history for non-service roles
REVOKE UPDATE, DELETE, TRUNCATE ON public.price_history FROM anon, authenticated;

CREATE OR REPLACE FUNCTION public.prevent_price_history_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF current_user IN ('postgres', 'supabase_admin', 'service_role') THEN
        IF TG_OP = 'DELETE' THEN
            RETURN OLD;
        END IF;
        RETURN NEW;
    END IF;

    RAISE EXCEPTION 'price_history is append-only: % is not permitted for role %', TG_OP, current_user
        USING ERRCODE = '42501';
END;
$$;

DROP TRIGGER IF EXISTS trg_price_history_append_only ON public.price_history;
CREATE TRIGGER trg_price_history_append_only
    BEFORE UPDATE OR DELETE ON public.price_history
    FOR EACH ROW
    EXECUTE FUNCTION public.prevent_price_history_mutation();

-- ------------------------------------------------------------------------------
-- 7. PROBLEM 7: Deduplicate price_confirmations (1 per user/meal/UTC day) &
--    sync meals.last_confirmed_at
-- ------------------------------------------------------------------------------
-- Rationale for per-UTC-day uniqueness:
-- NearBites tracks 30-day ('fresh') and 90-day ('aging') price freshness tiers.
-- A permanent (user_id, meal_id) lock would stop repeat diners from re-confirming
-- a venue's price months later, whereas 1 confirmation per (user_id, meal_id, UTC day)
-- blocks spam/double-taps while keeping long-term freshness signals working.
CREATE UNIQUE INDEX IF NOT EXISTS uq_price_confirmations_user_meal_day
    ON public.price_confirmations (user_id, meal_id, ((confirmed_at AT TIME ZONE 'UTC')::date));

-- Restrict INSERT to approved meals owned by auth.uid()
DROP POLICY IF EXISTS "Authenticated users can insert confirmations" ON public.price_confirmations;
CREATE POLICY "Authenticated users can insert confirmations"
    ON public.price_confirmations
    FOR INSERT
    TO authenticated
    WITH CHECK (
        auth.uid() = user_id
        AND EXISTS (
            SELECT 1
            FROM public.meals m
            WHERE m.id = price_confirmations.meal_id
              AND m.moderation_status = 'approved'
        )
    );

-- Pin confirmed_at to server UTC time for non-service roles so clients cannot
-- forge future timestamps or bypass the daily uniqueness index.
CREATE OR REPLACE FUNCTION public.enforce_price_confirmation_defaults()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF current_user NOT IN ('postgres', 'supabase_admin', 'service_role') THEN
        NEW.confirmed_at := NOW();
    ELSIF NEW.confirmed_at IS NULL THEN
        NEW.confirmed_at := NOW();
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_price_confirmations_pin_time ON public.price_confirmations;
CREATE TRIGGER trg_price_confirmations_pin_time
    BEFORE INSERT ON public.price_confirmations
    FOR EACH ROW
    EXECUTE FUNCTION public.enforce_price_confirmation_defaults();

-- Sync meals.last_confirmed_at whenever a confirmation is recorded
CREATE OR REPLACE FUNCTION public.sync_meal_last_confirmed_at()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp
AS $$
BEGIN
    UPDATE public.meals
    SET last_confirmed_at = GREATEST(last_confirmed_at, NEW.confirmed_at),
        updated_at = NOW()
    WHERE id = NEW.meal_id;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_price_confirmations_sync_meal ON public.price_confirmations;
CREATE TRIGGER trg_price_confirmations_sync_meal
    AFTER INSERT ON public.price_confirmations
    FOR EACH ROW
    EXECUTE FUNCTION public.sync_meal_last_confirmed_at();

-- ------------------------------------------------------------------------------
-- 8. PROBLEM 8: Escape LIKE wildcards and cap p_limit in search_food_and_places
--    (keeps exact signature & JSONB return shape expected by SupabaseMapService.ts)
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.search_food_and_places(
    p_query TEXT,
    p_user_lat DOUBLE PRECISION DEFAULT NULL,
    p_user_lng DOUBLE PRECISION DEFAULT NULL,
    p_limit INTEGER DEFAULT 10
)
RETURNS JSONB
LANGUAGE plpgsql
STABLE
AS $$
DECLARE
    v_escaped TEXT;
    v_pattern TEXT;
    v_limit INTEGER;
BEGIN
    IF p_query IS NULL THEN
        RETURN jsonb_build_object(
            'dishes', '[]'::jsonb,
            'venues', '[]'::jsonb
        );
    END IF;

    -- Cap client-supplied limit to [1, 50]
    v_limit := LEAST(GREATEST(COALESCE(p_limit, 10), 1), 50);

    -- Escape backslash first, then '%' and '_' for ILIKE ... ESCAPE '\'
    v_escaped := REPLACE(
        REPLACE(
            REPLACE(BTRIM(p_query), '\', '\\'),
            '%', '\%'
        ),
        '_', '\_'
    );
    v_pattern := '%' || v_escaped || '%';

    RETURN jsonb_build_object(
        'dishes', COALESCE((
            SELECT jsonb_agg(dish_row)
            FROM (
                SELECT jsonb_build_object(
                    'id', m.id,
                    'title', m.title,
                    'price', m.current_price,
                    'category', m.category,
                    'venue_name', r.name,
                    'latitude', ST_Y(r.location::geometry),
                    'longitude', ST_X(r.location::geometry)
                ) AS dish_row
                FROM public.meals m
                JOIN public.restaurants r ON m.restaurant_id = r.id
                WHERE m.moderation_status = 'approved'
                  AND (
                      m.title ILIKE v_pattern ESCAPE '\'
                      OR m.category ILIKE v_pattern ESCAPE '\'
                  )
                ORDER BY m.current_price ASC, m.title ASC
                LIMIT v_limit
            ) AS limited_dishes
        ), '[]'::jsonb),
        'venues', COALESCE((
            SELECT jsonb_agg(venue_row)
            FROM (
                SELECT jsonb_build_object(
                    'id', r.id,
                    'name', r.name,
                    'address', r.address,
                    'latitude', ST_Y(r.location::geometry),
                    'longitude', ST_X(r.location::geometry)
                ) AS venue_row
                FROM public.restaurants r
                WHERE r.name ILIKE v_pattern ESCAPE '\'
                   OR r.address ILIKE v_pattern ESCAPE '\'
                ORDER BY r.name ASC
                LIMIT v_limit
            ) AS limited_venues
        ), '[]'::jsonb)
    );
END;
$$;
