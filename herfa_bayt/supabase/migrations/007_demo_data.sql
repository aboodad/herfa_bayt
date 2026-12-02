-- =====================================================================
-- حِرفة وبيت | 007 — بيانات تجريبية للعرض في المناقشة
-- كلمة المرور لكل الحسابات: Herfa@2026
--   admin@herfa.app      الأدمن
--   umsalem@herfa.app    أسرة: مطبخ أم سالم (معتمدة)
--   darbakhoor@herfa.app أسرة: دار البخور والحِنّاء (معتمدة)
--   newfamily@herfa.app  أسرة: بيت السعف (بانتظار الاعتماد)
--   customer@herfa.app   عميل
-- يمكن حذف هذا الملف قبل الإطلاق الحقيقي.
-- =====================================================================

-- إنشاء مستخدم مصادقة جاهز ومؤكد البريد
create or replace function private.create_demo_user(p_id uuid, p_email text, p_name text, p_role text, p_phone text)
returns void language plpgsql security definer set search_path = public, auth, extensions as $$
begin
  if exists (select 1 from auth.users where id = p_id) then return; end if;
  insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                          raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
                          confirmation_token, email_change, email_change_token_new, recovery_token)
  values ('00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated', p_email,
          extensions.crypt('Herfa@2026', extensions.gen_salt('bf')), now(),
          '{"provider": "email", "providers": ["email"]}',
          jsonb_build_object('full_name', p_name, 'role', p_role, 'phone', p_phone), now(), now(), '', '', '', '');
  insert into auth.identities (id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  values (gen_random_uuid(), p_id, p_id::text, jsonb_build_object('sub', p_id::text, 'email', p_email, 'email_verified', true),
          'email', now(), now(), now());
end $$;

-- تشغيل الأوامر التالية "باسم" مستخدم معين (لتطبيق قواعد الصلاحيات كما في التطبيق)
create or replace function private.act_as(p_id uuid)
returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', p_id, 'role', 'authenticated')::text, true);
  select set_config('request.jwt.claim.sub', p_id::text, true);
$$;

select private.create_demo_user('11111111-1111-4111-8111-111111111111', 'admin@herfa.app',      'مدير المنصة',   'customer', '+967700000001');
select private.create_demo_user('22222222-2222-4222-8222-222222222222', 'umsalem@herfa.app',    'أم سالم',       'family',   '+967711111111');
select private.create_demo_user('33333333-3333-4333-8333-333333333333', 'darbakhoor@herfa.app', 'نورة باحميد',   'family',   '+967722222222');
select private.create_demo_user('55555555-5555-4555-8555-555555555555', 'newfamily@herfa.app',  'خديجة',         'family',   '+967733333333');
select private.create_demo_user('44444444-4444-4444-8444-444444444444', 'customer@herfa.app',   'سارة أحمد',     'customer', '+967777777777');

-- ترقية حساب الأدمن
select public.enable_guard_bypass();
update public.profiles set role = 'admin' where id = '11111111-1111-4111-8111-111111111111';

-- كل ما يلي باسم الأدمن
select private.act_as('11111111-1111-4111-8111-111111111111');

insert into public.families (id, owner_id, store_name, bio, story, whatsapp_number, city_id, status, delivery_fee) values
  ('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', '22222222-2222-4222-8222-222222222222', 'مطبخ أم سالم',
   'بنت الصحن والكعك والمعصوب كما في بيوت صنعاء القديمة',
   'بدأت أم سالم بالخَبز لجيرانها في حارة القاع، واليوم تجهّز طلبات المناسبات بنفس وصفة جدتها.',
   '967711111111', (select id from public.cities where name = 'صنعاء'), 'approved', 1000),
  ('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', '33333333-3333-4333-8333-333333333333', 'دار البخور والحِنّاء',
   'بخور عدني، مخمريات، ومباخر فخار منقوشة باليد',
   'ورثت نورة خلطات البخور من والدتها في كريتر، وتعمل مع حرفيات فخار من لحج.',
   '967722222222', (select id from public.cities where name = 'عدن'), 'approved', 1500),
  ('cccccccc-cccc-4ccc-8ccc-cccccccccccc', '55555555-5555-4555-8555-555555555555', 'بيت السعف',
   'سلال ومفارش من خوص النخيل', null,
   '967733333333', (select id from public.cities where name = 'المكلا'), 'pending', 0);

insert into public.products (id, family_id, category_id, name, description, price, prep_time_text, moderation_status) values
  ('d0000001-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.categories where icon = 'sweets'),
   'بنت الصحن بالعسل', 'طبقات رقيقة من العجين بالسمن البلدي، تُقدم مع عسل سدر وحبة سوداء.', 6000, 'يوم واحد', 'approved'),
  ('d0000001-0000-4000-8000-000000000002', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.categories where icon = 'sweets'),
   'كعك العيد بالتمر', 'كعك محشو بعجوة التمر ومعطر بالهيل، علبة ٢٤ حبة.', 4500, 'يومان', 'approved'),
  ('d0000001-0000-4000-8000-000000000003', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', (select id from public.categories where icon = 'food'),
   'معصوب بالموز والقشطة', 'خبز ملوح مفتت مع الموز والقشطة والعسل، يكفي شخصين.', 3500, '٣ ساعات', 'approved'),
  ('d0000001-0000-4000-8000-000000000004', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', (select id from public.categories where icon = 'perfume'),
   'بخور عدني فاخر', 'خلطة عود وصندل ومسك بالطريقة العدنية، علبة ٢٥٠ جرام.', 7000, null, 'approved'),
  ('d0000001-0000-4000-8000-000000000005', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', (select id from public.categories where icon = 'pottery'),
   'مبخرة فخار منقوشة', 'مبخرة من فخار لحج منقوشة يدويًا بزخارف هندسية.', 5000, null, 'approved'),
  ('d0000001-0000-4000-8000-000000000006', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', (select id from public.categories where icon = 'perfume'),
   'مخمرية ورد طائفي', 'مخمرية عطرية للشعر والملابس، ٥٠ مل.', 8500, null, 'approved'),
  ('d0000001-0000-4000-8000-000000000007', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', (select id from public.categories where icon = 'embroidery'),
   'شال مطرز بخيوط الفضة', 'شال قطني مطرز يدويًا، يستغرق تطريزه أسبوعًا.', 15000, '٧ أيام', 'approved'),
  ('d0000001-0000-4000-8000-000000000008', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', (select id from public.categories where icon = 'pottery'),
   'مبخرة خشب سيسم', 'مبخرة من خشب السيسم مع غطاء نحاسي.', 9000, null, 'pending_review');

insert into public.product_variants (product_id, name, price, sort_order) values
  ('d0000001-0000-4000-8000-000000000001', 'صحن وسط (٤ أشخاص)', 6000, 1),
  ('d0000001-0000-4000-8000-000000000001', 'صحن كبير (٨ أشخاص)', 11000, 2),
  ('d0000001-0000-4000-8000-000000000004', '٢٥٠ جرام', 7000, 1),
  ('d0000001-0000-4000-8000-000000000004', '٥٠٠ جرام', 13000, 2);

insert into public.offers (product_id, family_id, discount_type, discount_value, end_at, max_qty) values
  ('d0000001-0000-4000-8000-000000000001', 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa', 'percent', 15, now() + interval '5 days', 30),
  ('d0000001-0000-4000-8000-000000000004', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', 'fixed', 1000, now() + interval '3 days', null);

insert into public.coupons (code, family_id, discount_type, value, min_order, usage_limit) values
  ('HERFA10', null, 'percent', 10, 3000, 100);

insert into public.ads (title, subtitle, badge_text, ad_type, target_id, start_at, end_at, show_countdown, sort_order, status) values
  ('موسم الشتاء في البيت', 'خصومات على الحلويات والبخور لفترة محدودة', 'خصم حتى ١٥٪', 'offers', null,
   now() - interval '1 hour', now() + interval '3 days', true, 1, 'approved'),
  ('دار البخور والحِنّاء', 'خلطات عدنية تُعد في البيت', 'جديد', 'family', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
   now() - interval '1 hour', now() + interval '10 days', false, 2, 'approved'),
  ('حلويات المناسبات', 'اطلب قبل يومين واستلم طازجًا', null, 'category', (select id::text from public.categories where icon = 'sweets'),
   now() - interval '1 hour', now() + interval '10 days', false, 3, 'approved');

-- طلب كامل للعرض: العميل يطلب ← الأسرة تجهز وتسلم ← العميل يقيّم
select private.act_as('44444444-4444-4444-8444-444444444444');
select public.place_order('aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa',
  '[{"product_id": "d0000001-0000-4000-8000-000000000002", "quantity": 2, "notes": "بدون سمسم"},
    {"product_id": "d0000001-0000-4000-8000-000000000003", "quantity": 1}]',
  'cash', 'delivery', 'سارة أحمد', '+967777777777', 'صنعاء - حدة - جوار جامع النور', 'الاستلام بعد العصر');
select public.mark_whatsapp_opened(id) from public.orders where customer_id = '44444444-4444-4444-8444-444444444444';

select private.act_as('22222222-2222-4222-8222-222222222222');
select public.update_order_status(id, 'preparing') from public.orders where family_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select public.update_order_status(id, 'ready')     from public.orders where family_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select public.update_order_status(id, 'completed') from public.orders where family_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
select public.confirm_order_payment(id)            from public.orders where family_id = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

select private.act_as('44444444-4444-4444-8444-444444444444');
select public.submit_review(o.id, 'd0000001-0000-4000-8000-000000000002', 5, 'الكعك طري وريحة الهيل واضحة، تسلم يدينها')
  from public.orders o where o.customer_id = '44444444-4444-4444-8444-444444444444';

-- طلب ثانٍ جديد لدار البخور لتظهر في لوحة الأسرة
select public.place_order('bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
  '[{"product_id": "d0000001-0000-4000-8000-000000000004", "variant_id": null, "quantity": 1},
    {"product_id": "d0000001-0000-4000-8000-000000000005", "quantity": 1}]',
  'transfer', 'pickup', 'سارة أحمد', '+967777777777', null, null, null, 'HERFA10');

-- محادثة عميل ↔ أسرة، وتذكرة دعم أسرة ↔ إدارة
select private.act_as('44444444-4444-4444-8444-444444444444');
insert into public.messages (conversation_id, sender_id, body)
select public.start_conversation('customer_family', 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb', null, 'd0000001-0000-4000-8000-000000000007', null),
       '44444444-4444-4444-8444-444444444444', 'السلام عليكم، هل يمكن تطريز الشال باللون الذهبي بدل الفضي؟';

select private.act_as('33333333-3333-4333-8333-333333333333');
insert into public.messages (conversation_id, sender_id, body)
select id, '33333333-3333-4333-8333-333333333333', 'وعليكم السلام، نعم ممكن، ويحتاج يومين إضافيين.'
  from public.conversations where type = 'customer_family' and family_id = 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb';
insert into public.messages (conversation_id, sender_id, body)
select public.start_conversation('family_admin', null, null, 'd0000001-0000-4000-8000-000000000008', 'متى تتم مراجعة المبخرة الخشب؟'),
       '33333333-3333-4333-8333-333333333333', 'أضفت منتجًا جديدًا منذ أمس، متى تتم مراجعته؟';

-- إعادة الجلسة لوضعها الطبيعي
select set_config('request.jwt.claims', '', true);
select set_config('request.jwt.claim.sub', '', true);
