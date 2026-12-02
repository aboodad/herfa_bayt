-- =====================================================================
-- حِرفة وبيت | 008 — تحقق الـ Edge Function من السر المشترك دون إعداد يدوي
-- متاحة لدور service_role فقط (الذي تعمل به الـ Edge Function)
-- =====================================================================
create or replace function public.verify_webhook_secret(p_secret text)
returns boolean language sql stable security definer set search_path = private as $$
  select exists (select 1 from private.config where key = 'webhook_secret' and value = p_secret);
$$;
revoke execute on function public.verify_webhook_secret(text) from public, anon, authenticated;
grant execute on function public.verify_webhook_secret(text) to service_role;
