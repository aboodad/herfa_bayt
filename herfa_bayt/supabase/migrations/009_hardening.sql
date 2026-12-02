-- =====================================================================
-- حِرفة وبيت | 009 — تقوية الأمان بعد فحص Supabase Security Advisor
--  1) الزائر غير المسجل (anon) لا يستدعي أي دالة، عدا is_admin التي تحتاجها سياسات القراءة العامة
--  2) دوال المشغلات والدوال الداخلية لا تُستدعى مباشرة من التطبيق
--  3) تثبيت search_path لكل الدوال المساعدة
-- =====================================================================

revoke execute on all functions in schema public from anon, public;
grant execute on all functions in schema public to authenticated, service_role;
grant execute on function public.is_admin() to anon;

-- دوال المشغلات (Triggers): تُنفذ تلقائيًا فقط
revoke execute on function public.after_message_insert()   from authenticated;
revoke execute on function public.before_message_insert()  from authenticated;
revoke execute on function public.audit_settings()         from authenticated;
revoke execute on function public.guard_ad_write()         from authenticated;
revoke execute on function public.guard_family_insert()    from authenticated;
revoke execute on function public.guard_family_update()    from authenticated;
revoke execute on function public.guard_product_insert()   from authenticated;
revoke execute on function public.guard_product_update()   from authenticated;
revoke execute on function public.guard_profile_update()   from authenticated;
revoke execute on function public.notify_ad_request()      from authenticated;
revoke execute on function public.notify_family_changes()  from authenticated;
revoke execute on function public.notify_order_changes()   from authenticated;
revoke execute on function public.notify_product_changes() from authenticated;
revoke execute on function public.notify_report()          from authenticated;
revoke execute on function public.refresh_ratings()        from authenticated;
revoke execute on function public.touch_updated_at()       from authenticated;
revoke execute on function public.get_setting(text)        from authenticated;

-- إعادة إغلاق الدوال الداخلية (المنح الشامل أعلاه أعاد فتحها)
revoke execute on function public.notify_user(uuid, text, text, text, jsonb) from authenticated;
revoke execute on function public.notify_admins(text, text, text, jsonb)     from authenticated;
revoke execute on function public.log_audit(text, text, text, jsonb)         from authenticated;
revoke execute on function public.enable_guard_bypass()                       from authenticated;
revoke execute on function public.run_maintenance()                           from authenticated;
revoke execute on function public.handle_new_user()                           from authenticated;
revoke execute on function public.handle_user_updated()                       from authenticated;
revoke execute on function public.push_notification()                         from authenticated;
revoke execute on function public.push_broadcast()                            from authenticated;
revoke execute on function public.verify_webhook_secret(text)                 from authenticated;

-- تثبيت مسار البحث
alter function public.guard_bypassed()      set search_path = public;
alter function public.enable_guard_bypass() set search_path = public;
alter function public.touch_updated_at()    set search_path = public;
alter function public.apply_discount(numeric, public.discount_type, numeric) set search_path = public;
alter function private.act_as(uuid)         set search_path = public;
