-- ==============================================================================
-- NearBites Idempotent Manila Seed Script (T-01)
-- Populates 10 Authentic Manila Eateries & 25 Budget Dishes
--
-- Note: Davao City is the NearBites pilot area; see supabase/seed_davao.sql for
-- the Davao pilot dataset (which is also idempotent via deterministic UUIDs).
--
-- Idempotency: Both restaurants (a0000001-...) and meals (a0000002-...) use
-- stable deterministic UUIDs with ON CONFLICT (id) DO NOTHING, so running this
-- script multiple times raises no errors and creates zero duplicate rows.
-- ==============================================================================

-- 1. MANILA RESTAURANTS
INSERT INTO public.restaurants (id, name, address, location, is_verified) VALUES
('a0000001-0000-0000-0000-000000000001', 'Ate Fe''s Lutong Bahay', '1248 Concepcion St, Ermita, Manila', ST_SetSRID(ST_MakePoint(120.9842, 14.5995), 4326), true),
('a0000001-0000-0000-0000-000000000002', 'Mang Larry''s Isawan U-Belt', '924 P. Noval St, Sampaloc, Manila', ST_SetSRID(ST_MakePoint(120.9880, 14.6060), 4326), true),
('a0000001-0000-0000-0000-000000000003', 'Dapitan Tapsi Express', '1402 Dapitan St, Sampaloc, Manila', ST_SetSRID(ST_MakePoint(120.9912, 14.6110), 4326), true),
('a0000001-0000-0000-0000-000000000004', 'Aling Tinay Siomai Rice', '710 España Blvd, Sampaloc, Manila', ST_SetSRID(ST_MakePoint(120.9901, 14.6085), 4326), true),
('a0000001-0000-0000-0000-000000000005', 'Jonas Pares Mami House', '520 Mayhaligue St, Santa Cruz, Manila', ST_SetSRID(ST_MakePoint(120.9785, 14.6130), 4326), true),
('a0000001-0000-0000-0000-000000000006', 'Kanto Silog Point', '84 East Capitol Dr, Kapitolyo, Pasig', ST_SetSRID(ST_MakePoint(121.0585, 14.5712), 4326), true),
('a0000001-0000-0000-0000-000000000007', 'Lola Nena''s Merienda Corner', '12 West Capitol Dr, Kapitolyo, Pasig', ST_SetSRID(ST_MakePoint(121.0560, 14.5730), 4326), true),
('a0000001-0000-0000-0000-000000000008', 'Nanay''s Lugawan & Tokwa', '45 San Rafael St, Kapitolyo, Pasig', ST_SetSRID(ST_MakePoint(121.0592, 14.5745), 4326), true),
('a0000001-0000-0000-0000-000000000009', 'Ilocos Empanada Hub', '101 Pioneer St, Pasig', ST_SetSRID(ST_MakePoint(121.0540, 14.5680), 4326), true),
('a0000001-0000-0000-0000-000000000010', 'Bicol Express Eatery', '32 United St, Kapitolyo, Pasig', ST_SetSRID(ST_MakePoint(121.0570, 14.5725), 4326), true)
ON CONFLICT (id) DO NOTHING;

-- 2. MANILA DISHES (25 items with deterministic UUIDs)
INSERT INTO public.meals (id, restaurant_id, title, description, current_price, category, hero_photo_url, moderation_status, last_confirmed_at) VALUES
('a0000002-0000-0000-0000-000000000001', 'a0000001-0000-0000-0000-000000000001', 'Crispy Pork Sisig w/ Rice', 'Sizzling diced pork with egg and garlic rice', 99.00, 'Rice Meals', 'https://images.unsplash.com/photo-1626777552726-4a6b54c97e46?w=600&q=80', 'approved', NOW() - INTERVAL '3 days'),
('a0000002-0000-0000-0000-000000000002', 'a0000001-0000-0000-0000-000000000001', 'Tokwa''t Baboy Rice Meal', 'Crispy fried tofu and pork belly in soy-vinegar dressing', 65.00, 'Rice Meals', 'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=600&q=80', 'approved', NOW() - INTERVAL '12 days'),
('a0000002-0000-0000-0000-000000000003', 'a0000001-0000-0000-0000-000000000001', 'Sinigang na Baboy Soup Bowl', 'Tamarind pork ribs soup with kangkong and radish', 85.00, 'Noodles & Soup', 'https://images.unsplash.com/photo-1569718212165-3a8278d5f624?w=600&q=80', 'approved', NOW() - INTERVAL '40 days'),
('a0000002-0000-0000-0000-000000000004', 'a0000001-0000-0000-0000-000000000002', 'Special Isaw Platter (5 sticks)', 'Grilled chicken intestine marinated in sweet spicy sauce', 60.00, 'Street Food & BBQ', 'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?w=600&q=80', 'approved', NOW() - INTERVAL '2 days'),
('a0000002-0000-0000-0000-000000000005', 'a0000001-0000-0000-0000-000000000002', 'Pork BBQ Sticks (3pcs) w/ Rice', 'Caramelized grilled pork skewers with atchara', 75.00, 'Street Food & BBQ', 'https://images.unsplash.com/photo-1529193591184-b1d58069ecdd?w=600&q=80', 'approved', NOW() - INTERVAL '5 days'),
('a0000002-0000-0000-0000-000000000006', 'a0000001-0000-0000-0000-000000000002', 'Betamax & Tenga Combo', 'Grilled blood cubes and pork ears with spiced vinegar', 50.00, 'Street Food & BBQ', 'https://images.unsplash.com/photo-1504674900247-0877df9cc836?w=600&q=80', 'approved', NOW() - INTERVAL '95 days'),
('a0000002-0000-0000-0000-000000000007', 'a0000001-0000-0000-0000-000000000003', 'Original Beef Tapsilog', 'Tender cured beef slices with sunny egg and sinangag', 110.00, 'Silog', 'https://images.unsplash.com/photo-1600891964599-f61ba0e24092?w=600&q=80', 'approved', NOW() - INTERVAL '8 days'),
('a0000002-0000-0000-0000-000000000008', 'a0000001-0000-0000-0000-000000000003', 'Tocilog Special', 'Sweet cured pork belly with fried egg and garlic rice', 95.00, 'Silog', 'https://images.unsplash.com/photo-1598515214211-89d3c73ae83b?w=600&q=80', 'approved', NOW() - INTERVAL '15 days'),
('a0000002-0000-0000-0000-000000000009', 'a0000001-0000-0000-0000-000000000003', 'Bangsilog (Fried Daing)', 'Marinated milkfish belly with garlic rice and egg', 120.00, 'Silog', 'https://images.unsplash.com/photo-1534422298391-e4f8c172dddb?w=600&q=80', 'approved', NOW() - INTERVAL '60 days'),
('a0000002-0000-0000-0000-000000000010', 'a0000001-0000-0000-0000-000000000004', 'Fried Siomai Rice w/ Chili Garlic', '4 pieces fried pork siomai, garlic rice, soy chili dip', 45.00, 'Rice Meals', 'https://images.unsplash.com/photo-1496116218417-1a781b1c416c?w=600&q=80', 'approved', NOW() - INTERVAL '1 day'),
('a0000002-0000-0000-0000-000000000011', 'a0000001-0000-0000-0000-000000000004', 'Shanghai Rice Meal (5pcs)', 'Crispy lumpiang shanghai with sweet sour sauce', 55.00, 'Rice Meals', 'https://images.unsplash.com/photo-1541544741938-0af808871cc0?w=600&q=80', 'approved', NOW() - INTERVAL '18 days'),
('a0000002-0000-0000-0000-000000000012', 'a0000001-0000-0000-0000-000000000005', 'Original Beef Pares w/ Rice & Soup', 'Braised sweet soy beef brisket with scallion fried rice', 85.00, 'Rice Meals', 'https://images.unsplash.com/photo-1544025162-d76694265947?w=600&q=80', 'approved', NOW() - INTERVAL '4 days'),
('a0000002-0000-0000-0000-000000000013', 'a0000001-0000-0000-0000-000000000005', 'Beef Mami Special w/ Egg', 'Egg noodles in rich bone broth with boiled egg and beef', 70.00, 'Noodles & Soup', 'https://images.unsplash.com/photo-1552611052-33e04de081de?w=600&q=80', 'approved', NOW() - INTERVAL '10 days'),
('a0000002-0000-0000-0000-000000000014', 'a0000001-0000-0000-0000-000000000006', 'Crispy Bacon Bagnet Silog', 'Crispy pork belly slices with fried garlic rice and egg', 145.00, 'Silog', 'https://images.unsplash.com/photo-1565299585323-38d6b0865b47?w=600&q=80', 'approved', NOW() - INTERVAL '7 days'),
('a0000002-0000-0000-0000-000000000015', 'a0000001-0000-0000-0000-000000000006', 'Longsilog (Lucban Style)', 'Garlicky pork sausages with salted egg and garlic rice', 105.00, 'Silog', 'https://images.unsplash.com/photo-1555396273-367ea4eb4db5?w=600&q=80', 'approved', NOW() - INTERVAL '22 days'),
('a0000002-0000-0000-0000-000000000016', 'a0000001-0000-0000-0000-000000000007', 'Toasted Siopao Asado', 'Freshly baked savory pork asado siopao bun', 25.00, 'Snacks & Merienda', 'https://images.unsplash.com/photo-1509722747041-616f39b57569?w=600&q=80', 'approved', NOW() - INTERVAL '6 days'),
('a0000002-0000-0000-0000-000000000017', 'a0000001-0000-0000-0000-000000000007', 'Pancit Palabok Solo Plate', 'Rice noodles in shrimp sauce with crushed chicharon and egg', 70.00, 'Noodles & Soup', 'https://images.unsplash.com/photo-1585032226651-759b368d7246?w=600&q=80', 'approved', NOW() - INTERVAL '14 days'),
('a0000002-0000-0000-0000-000000000018', 'a0000001-0000-0000-0000-000000000008', 'Lugaw w/ Hard Boiled Egg', 'Ginger rice porridge topped with garlic chips and scallions', 40.00, 'Noodles & Soup', 'https://images.unsplash.com/photo-1547592180-85f173990554?w=600&q=80', 'approved', NOW() - INTERVAL '2 days'),
('a0000002-0000-0000-0000-000000000019', 'a0000001-0000-0000-0000-000000000008', 'Crispy Tofu Tokwa Side Plate', 'Deep-fried bean curd with sweet spicy soy dip', 35.00, 'Snacks & Merienda', 'https://images.unsplash.com/photo-1512621776951-a57141f2eefd?w=600&q=80', 'approved', NOW() - INTERVAL '29 days'),
('a0000002-0000-0000-0000-000000000020', 'a0000001-0000-0000-0000-000000000009', 'Special Ilocos Empanada', 'Crispy orange rice flour crust filled with longganisa & egg', 75.00, 'Snacks & Merienda', 'https://images.unsplash.com/photo-1601050690597-df0568f70950?w=600&q=80', 'approved', NOW() - INTERVAL '9 days'),
('a0000002-0000-0000-0000-000000000021', 'a0000001-0000-0000-0000-000000000009', 'Bagnet Rice Bowl w/ Atchara', 'Deep fried pork belly chunks with pickled papaya and rice', 135.00, 'Rice Meals', 'https://images.unsplash.com/photo-1596797038530-2c107229654b?w=600&q=80', 'approved', NOW() - INTERVAL '11 days'),
('a0000002-0000-0000-0000-000000000022', 'a0000001-0000-0000-0000-000000000010', 'Bicol Express Solo Bowl', 'Spicy pork cooked in coconut milk with green finger chilies', 80.00, 'Rice Meals', 'https://images.unsplash.com/photo-1543353071-873f17a7a088?w=600&q=80', 'approved', NOW() - INTERVAL '5 days'),
('a0000002-0000-0000-0000-000000000023', 'a0000001-0000-0000-0000-000000000010', 'Laing w/ Rice & Daing Tinapa', 'Taro leaves stewed in thick coconut cream with smoked fish', 70.00, 'Rice Meals', 'https://images.unsplash.com/photo-1540420773420-3366772f4999?w=600&q=80', 'approved', NOW() - INTERVAL '19 days'),
('a0000002-0000-0000-0000-000000000024', 'a0000001-0000-0000-0000-000000000010', 'Bicol Chicken Curry w/ Rice', 'Rich yellow curry chicken with potatoes and coconut milk', 90.00, 'Rice Meals', 'https://images.unsplash.com/photo-1589301760014-d929f3979dbc?w=600&q=80', 'approved', NOW() - INTERVAL '110 days'),
('a0000002-0000-0000-0000-000000000025', 'a0000001-0000-0000-0000-000000000001', 'Ginisang Munggo w/ Chicharon', 'Savory savory mung bean stew with pork rinds and malunggay', 50.00, 'Rice Meals', 'https://images.unsplash.com/photo-1546549032-9571cd6b27df?w=600&q=80', 'approved', NOW() - INTERVAL '80 days')
ON CONFLICT (id) DO NOTHING;
