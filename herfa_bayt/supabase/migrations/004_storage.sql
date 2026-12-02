-- =====================================================================
-- حِرفة وبيت | 004 — مجلدات التخزين (Supabase Storage) وسياساتها
-- كل مستخدم يرفع داخل مجلد باسم معرفه: <user_id>/<file>
-- صور المحادثات خاصة: <conversation_id>/<user_id>/<file>
-- =====================================================================

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values
  ('product-images', 'product-images', true,  5242880,  array['image/jpeg', 'image/png', 'image/webp']),
  ('family-media',   'family-media',   true,  5242880,  array['image/jpeg', 'image/png', 'image/webp']),
  ('ad-images',      'ad-images',      true,  5242880,  array['image/jpeg', 'image/png', 'image/webp']),
  ('review-images',  'review-images',  true,  5242880,  array['image/jpeg', 'image/png', 'image/webp']),
  ('avatars',        'avatars',        true,  2097152,  array['image/jpeg', 'image/png', 'image/webp']),
  ('chat-media',     'chat-media',     false, 10485760, array['image/jpeg', 'image/png', 'image/webp', 'audio/mp4', 'audio/aac', 'audio/mpeg', 'audio/m4a'])
on conflict (id) do nothing;

-- الرفع العام: داخل مجلد المستخدم نفسه فقط
create policy storage_public_insert on storage.objects for insert to authenticated with check (
  bucket_id in ('product-images', 'family-media', 'ad-images', 'review-images', 'avatars')
  and (storage.foldername(name))[1] = auth.uid()::text);

create policy storage_public_update on storage.objects for update to authenticated using (
  bucket_id in ('product-images', 'family-media', 'ad-images', 'review-images', 'avatars')
  and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));

create policy storage_public_delete on storage.objects for delete to authenticated using (
  bucket_id in ('product-images', 'family-media', 'ad-images', 'review-images', 'avatars')
  and ((storage.foldername(name))[1] = auth.uid()::text or public.is_admin()));

create policy storage_public_read on storage.objects for select to anon, authenticated using (
  bucket_id in ('product-images', 'family-media', 'ad-images', 'review-images', 'avatars'));

-- صور ورسائل المحادثات: للمشاركين في المحادثة فقط
create policy storage_chat_insert on storage.objects for insert to authenticated with check (
  bucket_id = 'chat-media'
  and (storage.foldername(name))[2] = auth.uid()::text
  and public.can_access_conversation(((storage.foldername(name))[1])::uuid));

create policy storage_chat_read on storage.objects for select to authenticated using (
  bucket_id = 'chat-media'
  and public.can_access_conversation(((storage.foldername(name))[1])::uuid));
