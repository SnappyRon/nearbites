-- ==============================================================================
-- NearBites RLS & Security Verification Suite (T-01)
--
-- Run against a local Supabase PostgreSQL instance after applying migrations:
--   psql "$DATABASE_URL" -v ON_ERROR_STOP=1 -f supabase/tests/rls_checks.sql
--
-- Wrapped in BEGIN ... ROLLBACK so all fixture data is discarded cleanly.
-- Covers all 9 Captain-review findings (problems 1-9).
-- ==============================================================================

BEGIN;

DO $$
DECLARE
    -- Deterministic fixture IDs
    v_alice       UUID := 'f0000001-0000-0000-0000-000000000001';
    v_bob         UUID := 'f0000001-0000-0000-0000-000000000002';
    v_charlie     UUID := 'f0000001-0000-0000-0000-000000000003';
    v_mod         UUID := 'f0000001-0000-0000-0000-000000000009';

    v_rest1       UUID := 'f0000002-0000-0000-0000-000000000001';
    v_meal1       UUID := 'f0000003-0000-0000-0000-000000000001';
    v_meal2       UUID := 'f0000003-0000-0000-0000-000000000002';
    v_meal_like   UUID := 'f0000003-0000-0000-0000-000000000003';

    v_mp_approved UUID := 'f0000004-0000-0000-0000-000000000001';
    v_mp_pending  UUID := 'f0000004-0000-0000-0000-000000000002';
    v_mp_rejected UUID := 'f0000004-0000-0000-0000-000000000003';

    v_rp_approved UUID := 'f0000005-0000-0000-0000-000000000001';
    v_rp_pending  UUID := 'f0000005-0000-0000-0000-000000000002';
    v_rp_rejected UUID := 'f0000005-0000-0000-0000-000000000003';

    v_sub_id      UUID;
    v_count       INTEGER;
    v_row_count   INTEGER;
    v_failed      BOOLEAN;
    v_bool        BOOLEAN;
    v_status      public.moderation_status_enum;
    v_ts          TIMESTAMPTZ;
    v_old_ts      TIMESTAMPTZ;
    v_old_price   NUMERIC(10, 2);
    v_new_price   NUMERIC(10, 2);
    v_actor       UUID;
    v_json        JSONB;
    v_text        TEXT;
    v_i           INTEGER;
BEGIN
    -- ==========================================================================
    -- FIXTURE SETUP (running as privileged migration/owner role)
    -- ==========================================================================
    INSERT INTO auth.users (
        id, instance_id, aud, role, email, encrypted_password,
        email_confirmed_at, raw_user_meta_data, created_at, updated_at
    ) VALUES
        (v_alice,   '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'alice.t01@nearbites.test',   '', NOW(), '{"full_name":"Alice Tester"}'::jsonb,   NOW(), NOW()),
        (v_bob,     '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'bob.t01@nearbites.test',     '', NOW(), '{"full_name":"Bob Tester"}'::jsonb,     NOW(), NOW()),
        (v_charlie, '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'charlie.t01@nearbites.test', '', NOW(), '{"full_name":"Charlie Tester"}'::jsonb, NOW(), NOW()),
        (v_mod,     '00000000-0000-0000-0000-000000000000', 'authenticated', 'authenticated', 'mod.t01@nearbites.test',     '', NOW(), '{"full_name":"Mod Tester"}'::jsonb,     NOW(), NOW())
    ON CONFLICT (id) DO NOTHING;

    -- Verify handle_new_user() populated all 4 profiles with is_moderator = FALSE
    SELECT COUNT(*) INTO v_count
    FROM public.profiles
    WHERE id IN (v_alice, v_bob, v_charlie, v_mod)
      AND is_moderator = FALSE;
    IF v_count != 4 THEN
        RAISE EXCEPTION 'SETUP FAILED: expected 4 non-moderator profiles from handle_new_user, got %', v_count;
    END IF;

    -- Promote v_mod as database owner (privileged role)
    UPDATE public.profiles SET is_moderator = TRUE WHERE id = v_mod;

    -- Create fixture restaurant & meals (Davao coordinates)
    INSERT INTO public.restaurants (id, name, address, location, is_verified)
    VALUES (
        v_rest1,
        'RLS Test Carinderia',
        '100 Test St, Poblacion, Davao City',
        ST_SetSRID(ST_MakePoint(125.6087, 7.0707), 4326),
        TRUE
    );

    INSERT INTO public.meals (id, restaurant_id, title, description, current_price, category, hero_photo_url, moderation_status, last_confirmed_at) VALUES
        (v_meal1,     v_rest1, 'RLS Test Meal One',     'First test dish',  100.00, 'Rice Meals', 'https://example.com/hero1.jpg', 'approved', NOW() - INTERVAL '45 days'),
        (v_meal2,     v_rest1, 'RLS Test Meal Two',     'Second test dish',  80.00, 'Rice Meals', 'https://example.com/hero2.jpg', 'approved', NOW() - INTERVAL '10 days'),
        (v_meal_like, v_rest1, '50% Off_Special Dish',  'Wildcard test',     75.00, 'Snacks & Merienda', 'https://example.com/hero3.jpg', 'approved', NOW() - INTERVAL '1 day');

    -- Create approved, pending, and rejected photos uploaded by Alice
    INSERT INTO public.meal_photos (id, meal_id, photo_url, uploaded_by, moderation_status) VALUES
        (v_mp_approved, v_meal1, 'https://example.com/mp_approved.jpg', v_alice, 'approved'),
        (v_mp_pending,  v_meal1, 'https://example.com/mp_pending.jpg',  v_alice, 'pending'),
        (v_mp_rejected, v_meal1, 'https://example.com/mp_rejected.jpg', v_alice, 'rejected');

    INSERT INTO public.restaurant_photos (id, restaurant_id, photo_url, uploaded_by, moderation_status) VALUES
        (v_rp_approved, v_rest1, 'https://example.com/rp_approved.jpg', v_alice, 'approved'),
        (v_rp_pending,  v_rest1, 'https://example.com/rp_pending.jpg',  v_alice, 'pending'),
        (v_rp_rejected, v_rest1, 'https://example.com/rp_rejected.jpg', v_alice, 'rejected');

    -- Seed an initial price_history row for v_meal1
    INSERT INTO public.price_history (meal_id, old_price, new_price, submitted_by, source)
    VALUES (v_meal1, 95.00, 100.00, v_mod, 'admin_audit');

    -- ==========================================================================
    -- TEST 1 (Problem 1): Non-moderator cannot escalate is_moderator or alter id/created_at
    -- ==========================================================================
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_alice::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_alice::text, true);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
    SET LOCAL ROLE authenticated;

    -- 1a. Allowed self-update of safe columns
    UPDATE public.profiles SET display_name = 'Alice Updated' WHERE id = v_alice;
    SELECT display_name INTO v_text FROM public.profiles WHERE id = v_alice;
    IF v_text != 'Alice Updated' THEN
        RAISE EXCEPTION 'TEST 1a FAILED: user could not update own display_name';
    END IF;

    -- 1b. Self-escalation to is_moderator = TRUE MUST fail
    v_failed := FALSE;
    BEGIN
        UPDATE public.profiles SET is_moderator = TRUE WHERE id = v_alice;
    EXCEPTION WHEN insufficient_privilege THEN
        v_failed := TRUE;
    END;
    IF NOT v_failed THEN
        RAISE EXCEPTION 'TEST 1b FAILED: non-moderator was able to set is_moderator = TRUE';
    END IF;

    -- 1c. Changing profiles.id MUST fail
    v_failed := FALSE;
    BEGIN
        UPDATE public.profiles SET id = v_bob WHERE id = v_alice;
    EXCEPTION WHEN insufficient_privilege THEN
        v_failed := TRUE;
    END;
    IF NOT v_failed THEN
        RAISE EXCEPTION 'TEST 1c FAILED: non-moderator was able to modify profiles.id';
    END IF;

    -- 1d. Changing profiles.created_at MUST fail
    v_failed := FALSE;
    BEGIN
        UPDATE public.profiles SET created_at = '2020-01-01T00:00:00Z'::timestamptz WHERE id = v_alice;
    EXCEPTION WHEN insufficient_privilege THEN
        v_failed := TRUE;
    END;
    IF NOT v_failed THEN
        RAISE EXCEPTION 'TEST 1d FAILED: non-moderator was able to modify profiles.created_at';
    END IF;

    -- 1e. Updating another user's profile MUST affect 0 rows
    UPDATE public.profiles SET display_name = 'Hijacked' WHERE id = v_bob;
    GET DIAGNOSTICS v_row_count = ROW_COUNT;
    IF v_row_count != 0 THEN
        RAISE EXCEPTION 'TEST 1e FAILED: Alice modified Bob''s profile (% rows)', v_row_count;
    END IF;

    SELECT is_moderator INTO v_bool FROM public.profiles WHERE id = v_alice;
    IF v_bool IS NOT FALSE THEN
        RAISE EXCEPTION 'TEST 1 FAILED: Alice is_moderator changed unexpectedly';
    END IF;

    RESET ROLE;

    -- ==========================================================================
    -- TEST 2 (Problem 2): Photos & price_history visibility + get_meal_details
    -- ==========================================================================
    -- 2a. Anonymous user sees ONLY approved photos, CAN read price_history, and get_meal_details returns approved extra photos
    PERFORM set_config('request.jwt.claims', '{"role":"anon"}'::text, true);
    PERFORM set_config('request.jwt.claim.sub', '', true);
    PERFORM set_config('request.jwt.claim.role', 'anon', true);
    SET LOCAL ROLE anon;

    SELECT COUNT(*) INTO v_count FROM public.meal_photos WHERE meal_id = v_meal1;
    IF v_count != 1 THEN
        RAISE EXCEPTION 'TEST 2a FAILED: anon expected 1 approved meal_photo, saw %', v_count;
    END IF;

    SELECT COUNT(*) INTO v_count FROM public.restaurant_photos WHERE restaurant_id = v_rest1;
    IF v_count != 1 THEN
        RAISE EXCEPTION 'TEST 2a FAILED: anon expected 1 approved restaurant_photo, saw %', v_count;
    END IF;

    SELECT COUNT(*) INTO v_count FROM public.price_history WHERE meal_id = v_meal1;
    IF v_count < 1 THEN
        RAISE EXCEPTION 'TEST 2a FAILED: anon could not read price_history for approved meal';
    END IF;

    v_json := public.get_meal_details(v_meal1, 7.0707, 125.6087);
    IF jsonb_array_length(v_json->'meal'->'additional_photos') != 1
       OR (v_json->'meal'->'additional_photos'->>0) != 'https://example.com/mp_approved.jpg' THEN
        RAISE EXCEPTION 'TEST 2a FAILED: get_meal_details did not return approved additional_photos: %', v_json->'meal'->'additional_photos';
    END IF;

    RESET ROLE;

    -- 2b. Non-uploader authenticated user (Bob) sees ONLY approved photos
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_bob::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_bob::text, true);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
    SET LOCAL ROLE authenticated;

    SELECT COUNT(*) INTO v_count FROM public.meal_photos WHERE meal_id = v_meal1;
    IF v_count != 1 THEN
        RAISE EXCEPTION 'TEST 2b FAILED: Bob expected 1 approved meal_photo, saw %', v_count;
    END IF;

    SELECT COUNT(*) INTO v_count FROM public.restaurant_photos WHERE restaurant_id = v_rest1;
    IF v_count != 1 THEN
        RAISE EXCEPTION 'TEST 2b FAILED: Bob expected 1 approved restaurant_photo, saw %', v_count;
    END IF;

    RESET ROLE;

    -- 2c. Uploader (Alice) sees approved + her own pending & rejected photos, and cannot self-approve an upload
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_alice::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_alice::text, true);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
    SET LOCAL ROLE authenticated;

    SELECT COUNT(*) INTO v_count FROM public.meal_photos WHERE meal_id = v_meal1;
    IF v_count != 3 THEN
        RAISE EXCEPTION 'TEST 2c FAILED: uploader Alice expected 3 meal_photos, saw %', v_count;
    END IF;

    SELECT COUNT(*) INTO v_count FROM public.restaurant_photos WHERE restaurant_id = v_rest1;
    IF v_count != 3 THEN
        RAISE EXCEPTION 'TEST 2c FAILED: uploader Alice expected 3 restaurant_photos, saw %', v_count;
    END IF;

    v_failed := FALSE;
    BEGIN
        INSERT INTO public.meal_photos (meal_id, photo_url, uploaded_by, moderation_status)
        VALUES (v_meal1, 'https://example.com/bypass.jpg', v_alice, 'approved');
    EXCEPTION WHEN insufficient_privilege THEN
        v_failed := TRUE;
    END;
    IF NOT v_failed THEN
        RAISE EXCEPTION 'TEST 2c FAILED: non-moderator inserted approved meal_photo';
    END IF;

    RESET ROLE;

    -- 2d. Moderator sees all photos (approved, pending, rejected)
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_mod::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_mod::text, true);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
    SET LOCAL ROLE authenticated;

    SELECT COUNT(*) INTO v_count FROM public.meal_photos WHERE meal_id = v_meal1;
    IF v_count != 3 THEN
        RAISE EXCEPTION 'TEST 2d FAILED: moderator expected 3 meal_photos, saw %', v_count;
    END IF;

    SELECT COUNT(*) INTO v_count FROM public.restaurant_photos WHERE restaurant_id = v_rest1;
    IF v_count != 3 THEN
        RAISE EXCEPTION 'TEST 2d FAILED: moderator expected 3 restaurant_photos, saw %', v_count;
    END IF;

    RESET ROLE;

    -- ==========================================================================
    -- TEST 3 (Problem 3): Submissions INSERT must enforce status='pending' & user_id=auth.uid()
    -- ==========================================================================
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_alice::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_alice::text, true);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
    SET LOCAL ROLE authenticated;

    -- 3a. Inserting with status = 'approved' MUST fail
    v_failed := FALSE;
    BEGIN
        INSERT INTO public.submissions (user_id, submission_type, payload, status)
        VALUES (v_alice, 'new_meal', '{"title":"Sneaky"}'::jsonb, 'approved');
    EXCEPTION WHEN insufficient_privilege THEN
        v_failed := TRUE;
    END;
    IF NOT v_failed THEN
        RAISE EXCEPTION 'TEST 3a FAILED: user inserted submission with status=approved';
    END IF;

    -- 3b. Inserting on behalf of another user MUST fail
    v_failed := FALSE;
    BEGIN
        INSERT INTO public.submissions (user_id, submission_type, payload, status)
        VALUES (v_bob, 'new_meal', '{"title":"Impersonated"}'::jsonb, 'pending');
    EXCEPTION WHEN insufficient_privilege THEN
        v_failed := TRUE;
    END;
    IF NOT v_failed THEN
        RAISE EXCEPTION 'TEST 3b FAILED: user inserted submission for another user_id';
    END IF;

    -- 3c. Inserting pre-populated reviewer_notes MUST fail
    v_failed := FALSE;
    BEGIN
        INSERT INTO public.submissions (user_id, submission_type, payload, status, reviewer_notes)
        VALUES (v_alice, 'new_meal', '{"title":"FakeReview"}'::jsonb, 'pending', 'Auto-approved');
    EXCEPTION WHEN insufficient_privilege THEN
        v_failed := TRUE;
    END;
    IF NOT v_failed THEN
        RAISE EXCEPTION 'TEST 3c FAILED: user inserted submission with non-null reviewer_notes';
    END IF;

    -- 3d. Legit pending submission succeeds
    INSERT INTO public.submissions (user_id, submission_type, payload)
    VALUES (v_alice, 'new_meal', '{"title":"Valid Dish"}'::jsonb)
    RETURNING id, status INTO v_sub_id, v_status;
    IF v_sub_id IS NULL OR v_status != 'pending' THEN
        RAISE EXCEPTION 'TEST 3d FAILED: legit submission did not get status=pending';
    END IF;

    RESET ROLE;

    -- ==========================================================================
    -- TEST 4 (Problem 4): 3 reports flag single target for review, NEVER auto-hide
    -- ==========================================================================
    -- 4a. Three distinct users report v_meal1
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_alice::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_alice::text, true);
    SET LOCAL ROLE authenticated;
    INSERT INTO public.reports (user_id, target_type, target_id, reason) VALUES (v_alice, 'meal', v_meal1, 'wrong_price');
    RESET ROLE;

    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_bob::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_bob::text, true);
    SET LOCAL ROLE authenticated;
    INSERT INTO public.reports (user_id, target_type, target_id, reason) VALUES (v_bob, 'meal', v_meal1, 'wrong_price');
    RESET ROLE;

    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_charlie::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_charlie::text, true);
    SET LOCAL ROLE authenticated;
    INSERT INTO public.reports (user_id, target_type, target_id, reason) VALUES (v_charlie, 'meal', v_meal1, 'wrong_price');
    RESET ROLE;

    -- Assert v_meal1 is flagged for review but STILL approved (not hidden)
    SELECT moderation_status, needs_review, flagged_for_review_at
    INTO v_status, v_bool, v_ts
    FROM public.meals WHERE id = v_meal1;
    IF v_status != 'approved' OR v_bool IS NOT TRUE OR v_ts IS NULL THEN
        RAISE EXCEPTION 'TEST 4a FAILED: meal1 expected approved + needs_review=true, got status=%, needs_review=%, ts=%', v_status, v_bool, v_ts;
    END IF;

    -- Assert sibling v_meal2 is completely unaffected
    SELECT moderation_status, needs_review INTO v_status, v_bool FROM public.meals WHERE id = v_meal2;
    IF v_status != 'approved' OR v_bool IS NOT FALSE THEN
        RAISE EXCEPTION 'TEST 4a FAILED: sibling meal2 was affected by meal1 reports';
    END IF;

    -- 4b. Three distinct users report v_rest1
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_alice::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_alice::text, true);
    SET LOCAL ROLE authenticated;
    INSERT INTO public.reports (user_id, target_type, target_id, reason) VALUES (v_alice, 'restaurant', v_rest1, 'closed');
    RESET ROLE;

    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_bob::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_bob::text, true);
    SET LOCAL ROLE authenticated;
    INSERT INTO public.reports (user_id, target_type, target_id, reason) VALUES (v_bob, 'restaurant', v_rest1, 'closed');
    RESET ROLE;

    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_charlie::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_charlie::text, true);
    SET LOCAL ROLE authenticated;
    INSERT INTO public.reports (user_id, target_type, target_id, reason) VALUES (v_charlie, 'restaurant', v_rest1, 'closed');
    RESET ROLE;

    -- Assert v_rest1 is flagged for review, and NONE of its meals were hidden
    SELECT needs_review, flagged_for_review_at INTO v_bool, v_ts FROM public.restaurants WHERE id = v_rest1;
    IF v_bool IS NOT TRUE OR v_ts IS NULL THEN
        RAISE EXCEPTION 'TEST 4b FAILED: restaurant was not flagged for review';
    END IF;

    SELECT moderation_status, needs_review INTO v_status, v_bool FROM public.meals WHERE id = v_meal2;
    IF v_status != 'approved' OR v_bool IS NOT FALSE THEN
        RAISE EXCEPTION 'TEST 4b FAILED: restaurant reports hid or flagged meal2 (status=%, needs_review=%)', v_status, v_bool;
    END IF;

    -- Verify anon still sees both meals in viewport RPC
    PERFORM set_config('request.jwt.claims', '{"role":"anon"}'::text, true);
    PERFORM set_config('request.jwt.claim.sub', '', true);
    PERFORM set_config('request.jwt.claim.role', 'anon', true);
    SET LOCAL ROLE anon;

    SELECT COUNT(*) INTO v_count
    FROM public.get_viewport_meals(7.00, 125.50, 7.15, 125.70, 1000, NULL)
    WHERE meal_id IN (v_meal1, v_meal2);
    IF v_count != 2 THEN
        RAISE EXCEPTION 'TEST 4b FAILED: reported meals disappeared from get_viewport_meals for anon (saw %)', v_count;
    END IF;

    RESET ROLE;

    -- ==========================================================================
    -- TEST 5 (Problem 5): Every SECURITY DEFINER function in public has SET search_path
    -- ==========================================================================
    SELECT COUNT(*) INTO v_count
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE n.nspname = 'public'
      AND p.prosecdef = TRUE
      AND NOT EXISTS (
          SELECT 1
          FROM unnest(COALESCE(p.proconfig, ARRAY[]::text[])) AS cfg
          WHERE cfg LIKE 'search_path=%'
      );
    IF v_count != 0 THEN
        RAISE EXCEPTION 'TEST 5 FAILED: found % SECURITY DEFINER function(s) in public without SET search_path', v_count;
    END IF;

    -- ==========================================================================
    -- TEST 6 (Problem 6): Append-only price_history & auto-logging price changes
    -- ==========================================================================
    SELECT COUNT(*) INTO v_count FROM public.price_history WHERE meal_id = v_meal1;

    -- 6a. Moderator changes current_price -> price_history automatically records old & new price
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_mod::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_mod::text, true);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
    SET LOCAL ROLE authenticated;

    UPDATE public.meals SET current_price = 115.00 WHERE id = v_meal1;

    SELECT COUNT(*) INTO v_row_count FROM public.price_history WHERE meal_id = v_meal1;
    IF v_row_count != v_count + 1 THEN
        RAISE EXCEPTION 'TEST 6a FAILED: expected price_history count %, got %', v_count + 1, v_row_count;
    END IF;

    SELECT old_price, new_price, submitted_by
    INTO v_old_price, v_new_price, v_actor
    FROM public.price_history
    WHERE meal_id = v_meal1
    ORDER BY created_at DESC, id DESC
    LIMIT 1;
    IF v_old_price != 100.00 OR v_new_price != 115.00 OR v_actor != v_mod THEN
        RAISE EXCEPTION 'TEST 6a FAILED: unexpected price_history record (old=%, new=%, actor=%)', v_old_price, v_new_price, v_actor;
    END IF;

    -- 6b. Non-price update must NOT append a spurious price_history row
    UPDATE public.meals SET description = 'Updated description only' WHERE id = v_meal1;
    SELECT COUNT(*) INTO v_count FROM public.price_history WHERE meal_id = v_meal1;
    IF v_count != v_row_count THEN
        RAISE EXCEPTION 'TEST 6b FAILED: non-price meal update inserted spurious price_history row';
    END IF;

    -- 6c. Even a moderator (non-service role) CANNOT UPDATE or DELETE price_history
    v_failed := FALSE;
    BEGIN
        UPDATE public.price_history SET new_price = 1.00 WHERE meal_id = v_meal1;
    EXCEPTION WHEN insufficient_privilege THEN
        v_failed := TRUE;
    END;
    IF NOT v_failed THEN
        RAISE EXCEPTION 'TEST 6c FAILED: moderator was able to UPDATE price_history';
    END IF;

    v_failed := FALSE;
    BEGIN
        DELETE FROM public.price_history WHERE meal_id = v_meal1;
    EXCEPTION WHEN insufficient_privilege THEN
        v_failed := TRUE;
    END;
    IF NOT v_failed THEN
        RAISE EXCEPTION 'TEST 6c FAILED: moderator was able to DELETE price_history';
    END IF;

    RESET ROLE;

    -- 6d. Regular authenticated user CANNOT UPDATE or DELETE price_history
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_alice::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_alice::text, true);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
    SET LOCAL ROLE authenticated;

    v_failed := FALSE;
    BEGIN
        UPDATE public.price_history SET new_price = 1.00 WHERE meal_id = v_meal1;
    EXCEPTION WHEN insufficient_privilege THEN
        v_failed := TRUE;
    END;
    IF NOT v_failed THEN
        RAISE EXCEPTION 'TEST 6d FAILED: regular user was able to UPDATE price_history';
    END IF;

    v_failed := FALSE;
    BEGIN
        DELETE FROM public.price_history WHERE meal_id = v_meal1;
    EXCEPTION WHEN insufficient_privilege THEN
        v_failed := TRUE;
    END;
    IF NOT v_failed THEN
        RAISE EXCEPTION 'TEST 6d FAILED: regular user was able to DELETE price_history';
    END IF;

    RESET ROLE;

    -- ==========================================================================
    -- TEST 7 (Problem 7): One confirmation per user/meal/day + sync last_confirmed_at
    -- ==========================================================================
    SELECT last_confirmed_at INTO v_old_ts FROM public.meals WHERE id = v_meal1;

    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_alice::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_alice::text, true);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
    SET LOCAL ROLE authenticated;

    -- 7a. First confirmation succeeds, pins server time (ignores forged 2099), and updates meals.last_confirmed_at
    INSERT INTO public.price_confirmations (meal_id, user_id, confirmed_at)
    VALUES (v_meal1, v_alice, '2099-01-01T00:00:00Z'::timestamptz);

    SELECT last_confirmed_at INTO v_ts FROM public.meals WHERE id = v_meal1;
    IF v_ts <= v_old_ts OR v_ts > (NOW() + INTERVAL '5 minutes') THEN
        RAISE EXCEPTION 'TEST 7a FAILED: last_confirmed_at not synced to current server time (old=%, new=%)', v_old_ts, v_ts;
    END IF;

    -- 7b. Second confirmation by same user for same meal on same UTC day MUST fail
    v_failed := FALSE;
    BEGIN
        INSERT INTO public.price_confirmations (meal_id, user_id)
        VALUES (v_meal1, v_alice);
    EXCEPTION WHEN unique_violation THEN
        v_failed := TRUE;
    END;
    IF NOT v_failed THEN
        RAISE EXCEPTION 'TEST 7b FAILED: duplicate same-day confirmation by same user succeeded';
    END IF;

    RESET ROLE;

    -- 7c. Different user (Bob) CAN confirm the same meal on the same day
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_bob::text, 'role', 'authenticated')::text, true);
    PERFORM set_config('request.jwt.claim.sub', v_bob::text, true);
    PERFORM set_config('request.jwt.claim.role', 'authenticated', true);
    SET LOCAL ROLE authenticated;

    INSERT INTO public.price_confirmations (meal_id, user_id)
    VALUES (v_meal1, v_bob);

    RESET ROLE;

    -- ==========================================================================
    -- TEST 8 (Problem 8): search_food_and_places wildcard escaping & p_limit cap
    -- ==========================================================================
    -- Insert 55 extra approved meals to verify the hard cap of 50 even on an unseeded DB
    FOR v_i IN 1..55 LOOP
        INSERT INTO public.meals (restaurant_id, title, description, current_price, category, hero_photo_url, moderation_status)
        VALUES (v_rest1, 'Bulk Search Dish ' || v_i, 'Cap test', 50.00 + v_i, 'Rice Meals', 'https://example.com/bulk.jpg', 'approved');
    END LOOP;

    PERFORM set_config('request.jwt.claims', '{"role":"anon"}'::text, true);
    PERFORM set_config('request.jwt.claim.sub', '', true);
    PERFORM set_config('request.jwt.claim.role', 'anon', true);
    SET LOCAL ROLE anon;

    -- 8a. Literal '%' must match '50% Off_Special Dish' and NOT match 'RLS Test Meal One'
    v_json := public.search_food_and_places('%', NULL, NULL, 50);
    IF NOT EXISTS (
        SELECT 1 FROM jsonb_array_elements(v_json->'dishes') d
        WHERE d->>'id' = v_meal_like::text
    ) OR EXISTS (
        SELECT 1 FROM jsonb_array_elements(v_json->'dishes') d
        WHERE d->>'id' = v_meal1::text
    ) THEN
        RAISE EXCEPTION 'TEST 8a FAILED: %% wildcard was not escaped properly: %', v_json->'dishes';
    END IF;

    -- 8b. Literal '_' must match '50% Off_Special Dish' and NOT match 'RLS Test Meal One'
    v_json := public.search_food_and_places('_', NULL, NULL, 50);
    IF NOT EXISTS (
        SELECT 1 FROM jsonb_array_elements(v_json->'dishes') d
        WHERE d->>'id' = v_meal_like::text
    ) OR EXISTS (
        SELECT 1 FROM jsonb_array_elements(v_json->'dishes') d
        WHERE d->>'id' = v_meal1::text
    ) THEN
        RAISE EXCEPTION 'TEST 8b FAILED: _ wildcard was not escaped properly: %', v_json->'dishes';
    END IF;

    -- 8c. Backslash query must not error
    v_json := public.search_food_and_places('\', NULL, NULL, 10);
    IF jsonb_typeof(v_json->'dishes') != 'array' THEN
        RAISE EXCEPTION 'TEST 8c FAILED: backslash search returned invalid shape';
    END IF;

    -- 8d. p_limit = 9999 MUST be capped at 50
    v_json := public.search_food_and_places('Bulk Search Dish', NULL, NULL, 9999);
    IF jsonb_array_length(v_json->'dishes') != 50 THEN
        RAISE EXCEPTION 'TEST 8d FAILED: expected p_limit cap of 50, got %', jsonb_array_length(v_json->'dishes');
    END IF;

    -- 8e. p_limit = 2 MUST return exactly 2 rows (applied before jsonb_agg)
    v_json := public.search_food_and_places('Bulk Search Dish', NULL, NULL, 2);
    IF jsonb_array_length(v_json->'dishes') != 2 THEN
        RAISE EXCEPTION 'TEST 8e FAILED: expected p_limit=2 to return 2 rows, got %', jsonb_array_length(v_json->'dishes');
    END IF;

    RESET ROLE;

    -- ==========================================================================
    -- TEST 9 (Problem 9): Deterministic-ID seed idempotency pattern
    -- ==========================================================================
    FOR v_i IN 1..2 LOOP
        INSERT INTO public.restaurants (id, name, address, location, is_verified)
        VALUES ('f0000009-0000-0000-0000-000000000001', 'Idempotent Eatery', 'Manila', ST_SetSRID(ST_MakePoint(120.9842, 14.5995), 4326), TRUE)
        ON CONFLICT (id) DO NOTHING;

        INSERT INTO public.meals (id, restaurant_id, title, description, current_price, category, hero_photo_url, moderation_status)
        VALUES ('f0000009-0000-0000-0000-000000000002', 'f0000009-0000-0000-0000-000000000001', 'Idempotent Sisig', 'Test', 99.00, 'Rice Meals', 'https://example.com/sisig.jpg', 'approved')
        ON CONFLICT (id) DO NOTHING;
    END LOOP;

    SELECT COUNT(*) INTO v_count
    FROM public.meals
    WHERE restaurant_id = 'f0000009-0000-0000-0000-000000000001';
    IF v_count != 1 THEN
        RAISE EXCEPTION 'TEST 9 FAILED: expected 1 meal after 2 seed runs, got %', v_count;
    END IF;

    RAISE NOTICE 'ALL T-01 RLS & SECURITY CHECKS PASSED (Tests 1-9)';
END;
$$;

ROLLBACK;
