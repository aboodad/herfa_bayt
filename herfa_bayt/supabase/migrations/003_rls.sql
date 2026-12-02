-- =====================================================================
-- حِرفة وبيت | 003 — سياسات أمان الصفوف (Row Level Security)
-- كل جدول مقفل افتراضيًا، والسياسات تحدد من يقرأ ومن يكتب.
-- الكتابة الحساسة (الطلبات، الاعتماد، المحادثات) تتم عبر دوال RPC فقط.
-- =====================================================================

alter table public.cities               enable row level security;
alter table public.profiles             enable row level security;
alter table public.user_devices         enable row level security;
alter table public.families             enable row level security;
alter table public.categories           enable row level security;
alter table public.products             enable row level security;
alter table public.product_images       enable row level security;
alter table public.product_variants     enable row level security;
alter table public.favorites            enable row level security;
alter table public.family_follows       enable row level security;
alter table public.addresses            enable row level security;
alter table public.offers               enable row level security;
alter table public.coupons              enable row level security;
alter table public.orders               enable row level security;
alter table public.order_items          enable row level security;
alter table public.order_status_history enable row level security;
alter table public.reviews              enable row level security;
alter table public.ads                  enable row level security;
alter table public.ad_events            enable row level security;
alter table public.notifications        enable row level security;
alter table public.broadcasts           enable row level security;
alter table public.conversations        enable row level security;
alter table public.messages             enable row level security;
alter table public.reports              enable row level security;
alter table public.app_settings         enable row level security;
alter table public.app_pages            enable row level security;
alter table public.audit_logs           enable row level security;

-- ---------- بيانات عامة: المدن، التصنيفات، الإعدادات، الصفحات ----------
create policy cities_read   on public.cities     for select to anon, authenticated using (is_active or public.is_admin());
create policy cities_admin  on public.cities     for all    to authenticated using (public.is_admin()) with check (public.is_admin());

create policy categories_read  on public.categories for select to anon, authenticated using (is_active or public.is_admin());
create policy categories_admin on public.categories for all    to authenticated using (public.is_admin()) with check (public.is_admin());

create policy settings_read  on public.app_settings for select to anon, authenticated using (true);
create policy settings_admin on public.app_settings for update to authenticated using (public.is_admin()) with check (public.is_admin());

create policy pages_read  on public.app_pages for select to anon, authenticated using (true);
create policy pages_admin on public.app_pages for all    to authenticated using (public.is_admin()) with check (public.is_admin());

-- ---------- الملفات الشخصية ----------
create policy profiles_self_read   on public.profiles for select to authenticated using (id = auth.uid() or public.is_admin());
create policy profiles_self_update on public.profiles for update to authenticated using (id = auth.uid() or public.is_admin())
                                                                     with check (id = auth.uid() or public.is_admin());

create policy devices_own on public.user_devices for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- ---------- الأسر ----------
create policy families_read on public.families for select to authenticated
  using (status = 'approved' or owner_id = auth.uid() or public.is_admin());
create policy families_insert on public.families for insert to authenticated
  with check (public.app_user_role() = 'family' and owner_id = auth.uid());
create policy families_update on public.families for update to authenticated
  using (owner_id = auth.uid() or public.is_admin()) with check (owner_id = auth.uid() or public.is_admin());
create policy families_admin_delete on public.families for delete to authenticated using (public.is_admin());

-- ---------- المنتجات وصورها وخياراتها ----------
-- العميل يرى المعتمد فقط ضمن تصنيف نشط ومتجر معتمد. الأسرة ترى منتجاتها كلها. الأدمن يرى الكل.
create policy products_read on public.products for select to authenticated using (
  (moderation_status = 'approved'
     and exists (select 1 from public.families f where f.id = family_id and f.status = 'approved')
     and exists (select 1 from public.categories c where c.id = category_id and c.is_active))
  or family_id = public.my_family_id()
  or public.is_admin());
create policy products_insert on public.products for insert to authenticated
  with check (family_id = public.my_family_id() or public.is_admin());
create policy products_update on public.products for update to authenticated
  using (family_id = public.my_family_id() or public.is_admin()) with check (family_id = public.my_family_id() or public.is_admin());
create policy products_delete on public.products for delete to authenticated
  using (family_id = public.my_family_id() or public.is_admin());

create policy product_images_read  on public.product_images for select to authenticated
  using (exists (select 1 from public.products p where p.id = product_id));
create policy product_images_write on public.product_images for all to authenticated
  using (exists (select 1 from public.products p where p.id = product_id and (p.family_id = public.my_family_id() or public.is_admin())))
  with check (exists (select 1 from public.products p where p.id = product_id and (p.family_id = public.my_family_id() or public.is_admin())));

create policy product_variants_read  on public.product_variants for select to authenticated
  using (exists (select 1 from public.products p where p.id = product_id));
create policy product_variants_write on public.product_variants for all to authenticated
  using (exists (select 1 from public.products p where p.id = product_id and (p.family_id = public.my_family_id() or public.is_admin())))
  with check (exists (select 1 from public.products p where p.id = product_id and (p.family_id = public.my_family_id() or public.is_admin())));

-- ---------- بيانات شخصية للعميل ----------
create policy favorites_own on public.favorites      for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy follows_own   on public.family_follows for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy addresses_own on public.addresses      for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- ---------- العروض والكوبونات ----------
create policy offers_read on public.offers for select to authenticated using (
  (is_active and now() between start_at and end_at) or family_id = public.my_family_id() or public.is_admin());
create policy offers_write on public.offers for all to authenticated
  using (family_id = public.my_family_id() or public.is_admin())
  with check ((family_id = public.my_family_id()
               and exists (select 1 from public.products p where p.id = product_id and p.family_id = public.my_family_id()))
              or public.is_admin());

create policy coupons_owner on public.coupons for all to authenticated
  using ((family_id is not null and family_id = public.my_family_id()) or public.is_admin())
  with check ((family_id is not null and family_id = public.my_family_id()) or public.is_admin());

-- ---------- الطلبات (قراءة فقط؛ الكتابة عبر place_order / update_order_status) ----------
create policy orders_read on public.orders for select to authenticated
  using (customer_id = auth.uid() or family_id = public.my_family_id() or public.is_admin());
create policy order_items_read on public.order_items for select to authenticated
  using (exists (select 1 from public.orders o where o.id = order_id));
create policy order_history_read on public.order_status_history for select to authenticated
  using (exists (select 1 from public.orders o where o.id = order_id));

-- ---------- التقييمات ----------
create policy reviews_read on public.reviews for select to authenticated
  using (is_visible or customer_id = auth.uid() or family_id = public.my_family_id() or public.is_admin());
create policy reviews_admin on public.reviews for update to authenticated using (public.is_admin()) with check (public.is_admin());

-- ---------- الإعلانات ----------
create policy ads_read on public.ads for select to authenticated using (
  (status = 'approved' and now() between start_at and end_at)
  or (owner_family_id is not null and owner_family_id = public.my_family_id())
  or public.is_admin());
create policy ads_insert on public.ads for insert to authenticated
  with check (public.is_admin() or public.my_family_id() is not null);
create policy ads_update on public.ads for update to authenticated
  using (public.is_admin() or (owner_family_id = public.my_family_id() and status <> 'approved'))
  with check (public.is_admin() or owner_family_id = public.my_family_id());
create policy ads_delete on public.ads for delete to authenticated
  using (public.is_admin() or (owner_family_id = public.my_family_id() and status <> 'approved'));
create policy ad_events_admin on public.ad_events for select to authenticated using (public.is_admin());

-- ---------- الإشعارات والبث ----------
create policy notifications_own on public.notifications for select to authenticated using (user_id = auth.uid());
create policy notifications_mark on public.notifications for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy notifications_delete on public.notifications for delete to authenticated using (user_id = auth.uid());

create policy broadcasts_read on public.broadcasts for select to authenticated using (
  audience = 'all_users'
  or (audience = 'all_customers' and public.app_user_role() = 'customer')
  or (audience = 'all_families' and public.app_user_role() = 'family')
  or public.is_admin());
create policy broadcasts_admin on public.broadcasts for insert to authenticated with check (public.is_admin());

-- ---------- المحادثات والرسائل ----------
create policy conversations_read on public.conversations for select to authenticated
  using (public.can_access_conversation(id));
create policy messages_read on public.messages for select to authenticated
  using (public.can_access_conversation(conversation_id));
create policy messages_insert on public.messages for insert to authenticated
  with check (sender_id = auth.uid() and public.can_access_conversation(conversation_id));

-- ---------- البلاغات وسجل التدقيق ----------
create policy reports_insert on public.reports for insert to authenticated with check (reporter_id = auth.uid());
create policy reports_read   on public.reports for select to authenticated using (reporter_id = auth.uid() or public.is_admin());

create policy audit_admin on public.audit_logs for select to authenticated using (public.is_admin());

-- ---------- إغلاق الدوال الداخلية عن الاستدعاء المباشر من التطبيق ----------
revoke execute on function public.notify_user(uuid, text, text, text, jsonb)   from public, anon, authenticated;
revoke execute on function public.notify_admins(text, text, text, jsonb)       from public, anon, authenticated;
revoke execute on function public.log_audit(text, text, text, jsonb)           from public, anon, authenticated;
revoke execute on function public.enable_guard_bypass()                         from public, anon, authenticated;
revoke execute on function public.run_maintenance()                             from public, anon, authenticated;
revoke execute on function public.handle_new_user()                             from public, anon, authenticated;
revoke execute on function public.handle_user_updated()                         from public, anon, authenticated;
