-- =====================================================================
-- حِرفة وبيت | 006 — الإشعارات الفورية (FCM) + التحديث اللحظي + المهام المجدولة
-- مسار الإشعار: صف جديد في notifications ← مشغل ← pg_net ← Edge Function ← Firebase
-- =====================================================================

create extension if not exists pg_net;
create extension if not exists pg_cron;

-- سر مشترك بين قاعدة البيانات والـ Edge Function (يُخزن في مخطط خاص غير مكشوف)
insert into private.config (key, value) values
  ('functions_url', 'https://xhkhehlakvrpqaacntax.supabase.co/functions/v1'),
  ('webhook_secret', md5(random()::text || clock_timestamp()::text) || md5(random()::text))
on conflict (key) do nothing;

-- إرسال طلب HTTP للدالة send-fcm-notification (لا يوقف العملية الأصلية إذا فشل)
create or replace function private.call_push(p_payload jsonb)
returns void language plpgsql security definer set search_path = public, private as $$
declare v_url text; v_secret text;
begin
  select value into v_url from private.config where key = 'functions_url';
  select value into v_secret from private.config where key = 'webhook_secret';
  perform net.http_post(
    url := v_url || '/send-fcm-notification',
    body := p_payload,
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-webhook-secret', v_secret));
exception when others then
  raise warning 'push failed: %', sqlerrm;
end $$;

create or replace function public.push_notification()
returns trigger language plpgsql security definer set search_path = public, private as $$
begin
  perform private.call_push(jsonb_build_object(
    'user_id', new.user_id, 'title', new.title, 'body', new.body,
    'data', new.data || jsonb_build_object('type', new.type, 'notification_id', new.id)));
  return new;
end $$;
create trigger notifications_push after insert on public.notifications for each row execute function public.push_notification();

create or replace function public.push_broadcast()
returns trigger language plpgsql security definer set search_path = public, private as $$
begin
  perform private.call_push(jsonb_build_object(
    'topic', new.audience::text, 'title', new.title, 'body', new.body,
    'data', jsonb_build_object('type', 'broadcast', 'broadcast_id', new.id)));
  perform public.log_audit('broadcast', 'broadcasts', new.id::text, jsonb_build_object('audience', new.audience));
  return new;
end $$;
create trigger broadcasts_push after insert on public.broadcasts for each row execute function public.push_broadcast();

revoke execute on function public.push_notification() from public, anon, authenticated;
revoke execute on function public.push_broadcast()    from public, anon, authenticated;

-- التحديث اللحظي (Realtime) للمحادثات والطلبات والإشعارات
alter publication supabase_realtime add table public.messages, public.notifications, public.orders, public.conversations;

-- مهمة صيانة كل ساعة
select cron.schedule('herfa-maintenance', '7 * * * *', 'select public.run_maintenance()');
