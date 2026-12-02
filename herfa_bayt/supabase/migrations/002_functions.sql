-- =====================================================================
-- حِرفة وبيت | 002 — الدوال المساعدة والمشغلات (Triggers) وقواعد العمل
-- =====================================================================

-- ---------- دوال مساعدة للصلاحيات (تُستخدم داخل سياسات RLS) ----------

-- يعيد دور المستخدم الحالي (customer / family / admin)
create or replace function public.app_user_role()
returns public.user_role language sql stable security definer set search_path = public as $$
  select role from public.profiles where id = auth.uid();
$$;

-- هل المستخدم الحالي أدمن؟
create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce((select role = 'admin' and status = 'active' from public.profiles where id = auth.uid()), false);
$$;

-- معرف متجر الأسرة التي يملكها المستخدم الحالي (أو null)
create or replace function public.my_family_id()
returns uuid language sql stable security definer set search_path = public as $$
  select id from public.families where owner_id = auth.uid();
$$;

-- قراءة إعداد من جدول app_settings
create or replace function public.get_setting(p_key text)
returns jsonb language sql stable security definer set search_path = public as $$
  select value from public.app_settings where key = p_key;
$$;

-- هل نحن داخل دالة نظام تتجاوز حراسة الحقول؟ (مثل تحديث التقييمات)
create or replace function public.guard_bypassed()
returns boolean language sql stable as $$
  select coalesce(current_setting('herfa.bypass_guard', true), '') = 'on';
$$;

-- تفعيل التجاوز داخل المعاملة الحالية فقط
create or replace function public.enable_guard_bypass()
returns void language sql as $$
  select set_config('herfa.bypass_guard', 'on', true);
$$;

-- ---------- الإشعارات وسجل التدقيق ----------

-- إنشاء إشعار لمستخدم واحد (يُرسل كـ Push تلقائيًا عبر مشغل في 006)
create or replace function public.notify_user(p_user uuid, p_title text, p_body text, p_type text, p_data jsonb default '{}')
returns void language plpgsql security definer set search_path = public as $$
begin
  if p_user is null then return; end if;
  insert into public.notifications (user_id, title, body, type, data)
  values (p_user, p_title, p_body, p_type, coalesce(p_data, '{}'));
end $$;

-- إشعار لكل الأدمن
create or replace function public.notify_admins(p_title text, p_body text, p_type text, p_data jsonb default '{}')
returns void language plpgsql security definer set search_path = public as $$
declare r record;
begin
  for r in select id from public.profiles where role = 'admin' and status = 'active' loop
    perform public.notify_user(r.id, p_title, p_body, p_type, p_data);
  end loop;
end $$;

-- تسجيل قرار إداري في سجل التدقيق
create or replace function public.log_audit(p_action text, p_entity text, p_entity_id text, p_details jsonb default '{}')
returns void language plpgsql security definer set search_path = public as $$
begin
  insert into public.audit_logs (actor_id, action, entity, entity_id, details)
  values (auth.uid(), p_action, p_entity, p_entity_id, coalesce(p_details, '{}'));
end $$;

-- تطبيق خصم على سعر
create or replace function public.apply_discount(p_price numeric, p_type public.discount_type, p_value numeric)
returns numeric language sql immutable as $$
  select greatest(0, round(case when p_type = 'percent' then p_price * (1 - least(p_value, 100) / 100.0)
                                else p_price - p_value end, 2));
$$;

-- ---------- updated_at تلقائي ----------
create or replace function public.touch_updated_at()
returns trigger language plpgsql as $$
begin new.updated_at := now(); return new; end $$;

create trigger products_touch before update on public.products for each row execute function public.touch_updated_at();
create trigger orders_touch   before update on public.orders   for each row execute function public.touch_updated_at();

-- =====================================================================
-- التسجيل: إنشاء profile تلقائيًا عند إنشاء حساب في auth.users
-- يقرأ الدور من بيانات التسجيل، ويتحقق من إعدادات الأدمن (فتح/إغلاق التسجيل)
-- =====================================================================
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_role     public.user_role;
  v_settings jsonb := coalesce(public.get_setting('auth'), '{}');
  v_meta     jsonb := coalesce(new.raw_user_meta_data, '{}');
begin
  v_role := case when v_meta->>'role' = 'family' then 'family'::public.user_role else 'customer'::public.user_role end;
  if coalesce(new.is_anonymous, false) then
    v_role := 'customer';
    if not coalesce((v_settings->'customer'->>'guest_browsing')::boolean, true)
       and coalesce(v_settings->'customer'->>'method', 'email') <> 'none' then
      raise exception 'GUEST_DISABLED';
    end if;
  end if;

  if not coalesce((v_settings->v_role::text->>'registration_open')::boolean, true) then
    raise exception 'REGISTRATION_CLOSED';
  end if;

  insert into public.profiles (id, role, full_name, phone, is_anonymous)
  values (new.id, v_role, nullif(v_meta->>'full_name', ''),
          coalesce(nullif(v_meta->>'phone', ''), new.phone), coalesce(new.is_anonymous, false));
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users for each row execute function public.handle_new_user();

-- مزامنة حالة الحساب الضيف عند ترقيته لحساب موثق
create or replace function public.handle_user_updated()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.is_anonymous is distinct from old.is_anonymous or new.phone is distinct from old.phone then
    perform public.enable_guard_bypass();
    update public.profiles
       set is_anonymous = coalesce(new.is_anonymous, false),
           phone = coalesce(nullif(new.phone, ''), phone)
     where id = new.id;
  end if;
  return new;
end $$;

create trigger on_auth_user_updated
  after update on auth.users for each row execute function public.handle_user_updated();

-- ---------- حراسة حقول الملف الشخصي: المستخدم لا يغيّر دوره أو حالته ----------
create or replace function public.guard_profile_update()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if public.guard_bypassed() or public.is_admin() then return new; end if;
  new.role := old.role;
  new.status := old.status;
  new.is_anonymous := old.is_anonymous;
  return new;
end $$;
create trigger profiles_guard before update on public.profiles for each row execute function public.guard_profile_update();

-- =====================================================================
-- الأسر المنتجة: التسجيل والاعتماد
-- =====================================================================
create or replace function public.guard_family_insert()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_need_approval boolean := coalesce((public.get_setting('auth')->'family'->>'require_admin_approval')::boolean, true);
begin
  if public.is_admin() then return new; end if;
  new.owner_id := auth.uid();
  new.status := case when v_need_approval then 'pending'::public.family_status else 'approved'::public.family_status end;
  new.rejection_reason := null;
  new.rating_avg := 0; new.rating_count := 0; new.orders_count := 0;
  return new;
end $$;
create trigger families_guard_insert before insert on public.families for each row execute function public.guard_family_insert();

create or replace function public.guard_family_update()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if public.guard_bypassed() or public.is_admin() then return new; end if;
  new.owner_id := old.owner_id;
  new.rating_avg := old.rating_avg; new.rating_count := old.rating_count; new.orders_count := old.orders_count;
  -- إعادة الإرسال بعد الرفض تعيد المتجر لطابور المراجعة
  if old.status = 'rejected' then
    new.status := 'pending'; new.rejection_reason := null;
  else
    new.status := old.status; new.rejection_reason := old.rejection_reason;
  end if;
  return new;
end $$;
create trigger families_guard_update before update on public.families for each row execute function public.guard_family_update();

-- إشعارات الأسر: طلب تسجيل جديد للأدمن، ونتيجة القرار للأسرة
create or replace function public.notify_family_changes()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'INSERT' and new.status = 'pending' then
    perform public.notify_admins('طلب انضمام أسرة جديدة', new.store_name || ' تنتظر الاعتماد', 'family', jsonb_build_object('family_id', new.id));
  elsif tg_op = 'UPDATE' and new.status is distinct from old.status then
    if new.status = 'pending' then
      perform public.notify_admins('إعادة إرسال طلب أسرة', new.store_name || ' عدّلت بياناتها', 'family', jsonb_build_object('family_id', new.id));
    elsif new.status = 'approved' then
      perform public.notify_user(new.owner_id, 'تم اعتماد متجرك', 'أهلًا بك في حِرفة وبيت، يمكنك الآن إضافة منتجاتك', 'family', jsonb_build_object('family_id', new.id));
    elsif new.status = 'rejected' then
      perform public.notify_user(new.owner_id, 'لم يُعتمد متجرك', coalesce(new.rejection_reason, 'راجع بيانات المتجر وأعد الإرسال'), 'family', jsonb_build_object('family_id', new.id));
    end if;
  end if;
  return new;
end $$;
create trigger families_notify after insert or update on public.families for each row execute function public.notify_family_changes();

-- قرار الأدمن على متجر أسرة
create or replace function public.moderate_family(p_family_id uuid, p_approve boolean, p_reason text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'FORBIDDEN'; end if;
  update public.families
     set status = case when p_approve then 'approved'::public.family_status else 'rejected'::public.family_status end,
         rejection_reason = case when p_approve then null else p_reason end
   where id = p_family_id;
  perform public.log_audit(case when p_approve then 'approve' else 'reject' end, 'family', p_family_id::text, jsonb_build_object('reason', p_reason));
end $$;

-- =====================================================================
-- المنتجات: المراجعة الإلزامية + بقاء النسخة المعتمدة أثناء مراجعة التعديل
-- =====================================================================
create or replace function public.guard_product_insert()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if public.is_admin() then return new; end if;
  if new.family_id is distinct from public.my_family_id() then raise exception 'FORBIDDEN'; end if;
  new.moderation_status := 'pending_review';
  new.rejection_reason := null; new.pending_changes := null;
  new.rating_avg := 0; new.rating_count := 0;
  return new;
end $$;
create trigger products_guard_insert before insert on public.products for each row execute function public.guard_product_insert();

create or replace function public.guard_product_update()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if public.guard_bypassed() or public.is_admin() then return new; end if;
  new.family_id := old.family_id;
  new.rating_avg := old.rating_avg; new.rating_count := old.rating_count;
  new.moderation_status := old.moderation_status; new.rejection_reason := old.rejection_reason;

  if old.moderation_status = 'approved' then
    -- تعديل جوهري على منتج معتمد: يُحفظ في pending_changes وتبقى النسخة الحالية ظاهرة
    if (new.name, new.description, new.price, new.category_id, new.prep_time_text)
       is distinct from (old.name, old.description, old.price, old.category_id, old.prep_time_text) then
      new.pending_changes := jsonb_build_object(
        'name', new.name, 'description', new.description, 'price', new.price,
        'category_id', new.category_id, 'prep_time_text', new.prep_time_text);
      new.name := old.name; new.description := old.description; new.price := old.price;
      new.category_id := old.category_id; new.prep_time_text := old.prep_time_text;
    else
      new.pending_changes := old.pending_changes;
    end if;
  elsif old.moderation_status = 'rejected' then
    new.moderation_status := 'pending_review'; new.rejection_reason := null;
  end if;
  return new;
end $$;
create trigger products_guard_update before update on public.products for each row execute function public.guard_product_update();

create or replace function public.notify_product_changes()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if (tg_op = 'INSERT' and new.moderation_status = 'pending_review')
     or (tg_op = 'UPDATE' and new.moderation_status = 'pending_review' and old.moderation_status = 'rejected')
     or (tg_op = 'UPDATE' and new.pending_changes is not null and old.pending_changes is null) then
    perform public.notify_admins('منتج بانتظار المراجعة', new.name, 'product', jsonb_build_object('product_id', new.id));
  end if;
  return new;
end $$;
create trigger products_notify after insert or update on public.products for each row execute function public.notify_product_changes();

-- قرار الأدمن على منتج (جديد أو تعديل معلق)
create or replace function public.moderate_product(p_product_id uuid, p_approve boolean, p_reason text default null)
returns void language plpgsql security definer set search_path = public as $$
declare v public.products%rowtype; v_owner uuid;
begin
  if not public.is_admin() then raise exception 'FORBIDDEN'; end if;
  select * into v from public.products where id = p_product_id for update;
  if not found then raise exception 'NOT_FOUND'; end if;
  select owner_id into v_owner from public.families where id = v.family_id;

  if v.pending_changes is not null then
    if p_approve then
      update public.products set
        name = v.pending_changes->>'name',
        description = v.pending_changes->>'description',
        price = (v.pending_changes->>'price')::numeric,
        category_id = (v.pending_changes->>'category_id')::int,
        prep_time_text = v.pending_changes->>'prep_time_text',
        pending_changes = null, rejection_reason = null
      where id = p_product_id;
      perform public.notify_user(v_owner, 'تم اعتماد تعديل المنتج', v.name, 'product', jsonb_build_object('product_id', v.id));
    else
      update public.products set pending_changes = null, rejection_reason = p_reason where id = p_product_id;
      perform public.notify_user(v_owner, 'لم يُعتمد تعديل المنتج', coalesce(p_reason, v.name), 'product', jsonb_build_object('product_id', v.id));
    end if;
  else
    update public.products
       set moderation_status = case when p_approve then 'approved'::public.moderation_status else 'rejected'::public.moderation_status end,
           rejection_reason = case when p_approve then null else p_reason end
     where id = p_product_id;
    perform public.notify_user(v_owner,
      case when p_approve then 'تم نشر منتجك' else 'لم يُعتمد منتجك' end,
      case when p_approve then v.name else coalesce(p_reason, v.name) end,
      'product', jsonb_build_object('product_id', v.id));
  end if;
  perform public.log_audit(case when p_approve then 'approve' else 'reject' end, 'product', p_product_id::text, jsonb_build_object('reason', p_reason));
end $$;

-- =====================================================================
-- دورة الطلب: إنشاء الطلب بحساب الأسعار في الخادم (لا يُوثق بسعر يرسله التطبيق)
-- p_items: [{"product_id": "...", "variant_id": 1, "quantity": 2, "notes": "..."}]
-- =====================================================================
create or replace function public.place_order(
  p_family_id uuid, p_items jsonb, p_payment_method public.payment_method, p_delivery_type public.delivery_type,
  p_customer_name text, p_customer_phone text, p_address text default null, p_notes text default null,
  p_scheduled_at timestamptz default null, p_coupon_code text default null)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_uid uuid := auth.uid();
  v_profile public.profiles%rowtype;
  v_family public.families%rowtype;
  v_item jsonb; v_product public.products%rowtype; v_offer public.offers%rowtype; v_coupon public.coupons%rowtype;
  v_variant_id bigint; v_variant_name text; v_unit numeric; v_qty int;
  v_subtotal numeric := 0; v_discount numeric := 0; v_fee numeric := 0;
  v_order_id uuid; v_code text; v_open int; v_limit int;
begin
  if v_uid is null then raise exception 'NOT_AUTHENTICATED'; end if;
  select * into v_profile from public.profiles where id = v_uid;
  if v_profile.status = 'suspended' then raise exception 'ACCOUNT_SUSPENDED'; end if;
  if coalesce(trim(p_customer_name), '') = '' or coalesce(trim(p_customer_phone), '') = '' then raise exception 'CONTACT_REQUIRED'; end if;

  select * into v_family from public.families where id = p_family_id;
  if not found or v_family.status <> 'approved' then raise exception 'FAMILY_UNAVAILABLE'; end if;
  if not v_family.is_open then raise exception 'FAMILY_CLOSED'; end if;
  if jsonb_array_length(coalesce(p_items, '[]'::jsonb)) = 0 then raise exception 'EMPTY_CART'; end if;
  if p_delivery_type = 'delivery' and coalesce(trim(p_address), '') = '' then raise exception 'ADDRESS_REQUIRED'; end if;

  -- حد الطلبات المفتوحة للحساب الضيف
  if v_profile.is_anonymous then
    v_limit := coalesce((public.get_setting('auth')->'customer'->>'max_open_orders_unverified')::int, 3);
    select count(*) into v_open from public.orders where customer_id = v_uid and status in ('new', 'preparing', 'ready');
    if v_open >= v_limit then raise exception 'OPEN_ORDERS_LIMIT'; end if;
  end if;

  perform public.enable_guard_bypass();
  v_fee := case when p_delivery_type = 'delivery' then v_family.delivery_fee else 0 end;

  insert into public.orders (customer_id, family_id, payment_method, delivery_type, delivery_fee,
                             customer_name, customer_phone, address_text, notes, scheduled_at)
  values (v_uid, p_family_id, p_payment_method, p_delivery_type, v_fee,
          trim(p_customer_name), trim(p_customer_phone), p_address, p_notes, p_scheduled_at)
  returning id, order_code into v_order_id, v_code;

  for v_item in select * from jsonb_array_elements(p_items) loop
    v_qty := greatest(1, coalesce((v_item->>'quantity')::int, 1));
    select * into v_product from public.products
     where id = (v_item->>'product_id')::uuid and family_id = p_family_id for update;
    if not found or v_product.moderation_status <> 'approved' or not v_product.is_available then
      raise exception 'PRODUCT_UNAVAILABLE';
    end if;
    if v_product.stock_qty is not null and v_product.stock_qty < v_qty then raise exception 'OUT_OF_STOCK'; end if;

    v_unit := v_product.price; v_variant_id := null; v_variant_name := null;
    if nullif(v_item->>'variant_id', '') is not null then
      select id, name, price into v_variant_id, v_variant_name, v_unit
        from public.product_variants where id = (v_item->>'variant_id')::bigint and product_id = v_product.id;
      if v_variant_id is null then v_unit := v_product.price; end if;
    end if;

    select * into v_offer from public.offers
     where product_id = v_product.id and is_active and now() between start_at and end_at
       and (max_qty is null or sold_qty + v_qty <= max_qty)
     order by created_at desc limit 1;
    if found then
      v_unit := public.apply_discount(v_unit, v_offer.discount_type, v_offer.discount_value);
      update public.offers set sold_qty = sold_qty + v_qty where id = v_offer.id;
    end if;

    insert into public.order_items (order_id, product_id, variant_id, product_name, variant_name, unit_price, quantity, notes, line_total)
    values (v_order_id, v_product.id, v_variant_id, v_product.name, v_variant_name, v_unit, v_qty, v_item->>'notes', v_unit * v_qty);

    v_subtotal := v_subtotal + v_unit * v_qty;
    if v_product.stock_qty is not null then
      update public.products set stock_qty = stock_qty - v_qty,
                                 is_available = (stock_qty - v_qty) > 0
       where id = v_product.id;
    end if;
  end loop;

  -- الكوبون
  if nullif(trim(p_coupon_code), '') is not null then
    select * into v_coupon from public.coupons
     where upper(code) = upper(trim(p_coupon_code)) and is_active
       and (family_id is null or family_id = p_family_id)
       and (expires_at is null or expires_at > now())
       and (usage_limit is null or used_count < usage_limit)
     for update;
    if not found or v_subtotal < v_coupon.min_order then raise exception 'INVALID_COUPON'; end if;
    v_discount := least(v_subtotal, v_subtotal - public.apply_discount(v_subtotal, v_coupon.discount_type, v_coupon.value));
    update public.coupons set used_count = used_count + 1 where id = v_coupon.id;
  end if;

  update public.orders
     set subtotal = v_subtotal, discount_amount = v_discount,
         total_amount = v_subtotal - v_discount + v_fee,
         coupon_code = case when v_discount > 0 then upper(trim(p_coupon_code)) end
   where id = v_order_id;

  insert into public.order_status_history (order_id, status, changed_by) values (v_order_id, 'new', v_uid);

  -- حفظ الاسم والرقم في الملف الشخصي إن كانا فارغين
  update public.profiles set full_name = coalesce(full_name, trim(p_customer_name)),
                             phone = coalesce(phone, trim(p_customer_phone))
   where id = v_uid;

  return jsonb_build_object(
    'order_id', v_order_id, 'order_code', v_code,
    'subtotal', v_subtotal, 'discount', v_discount, 'delivery_fee', v_fee,
    'total', v_subtotal - v_discount + v_fee,
    'whatsapp_number', v_family.whatsapp_number, 'store_name', v_family.store_name);
end $$;

-- إشعار الأسرة بطلب جديد، وإشعار العميل بتغيّر الحالة
create or replace function public.notify_order_changes()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_owner uuid; v_label text;
begin
  select owner_id into v_owner from public.families where id = new.family_id;
  if tg_op = 'INSERT' then
    perform public.notify_user(v_owner, 'طلب جديد ' || new.order_code, 'من ' || new.customer_name, 'order', jsonb_build_object('order_id', new.id));
  elsif new.status is distinct from old.status then
    v_label := case new.status
      when 'preparing' then 'طلبك قيد التجهيز'
      when 'ready'     then 'طلبك جاهز'
      when 'completed' then 'تم تسليم طلبك، قيّم تجربتك'
      when 'rejected'  then 'اعتذرت الأسرة عن طلبك'
      when 'cancelled' then 'تم إلغاء الطلب'
      else 'تحديث على طلبك' end;
    if new.cancelled_by is distinct from new.customer_id or new.status <> 'cancelled' then
      perform public.notify_user(new.customer_id, v_label, new.order_code || coalesce(' — ' || new.cancel_reason, ''), 'order', jsonb_build_object('order_id', new.id));
    end if;
    if new.status = 'cancelled' and new.cancelled_by = new.customer_id then
      perform public.notify_user(v_owner, 'ألغى العميل الطلب', new.order_code, 'order', jsonb_build_object('order_id', new.id));
    end if;
  end if;
  return new;
end $$;
create trigger orders_notify after insert or update on public.orders for each row execute function public.notify_order_changes();

-- تغيير حالة الطلب مع فرض الانتقالات المسموحة لكل دور
create or replace function public.update_order_status(p_order_id uuid, p_status public.order_status, p_reason text default null)
returns void language plpgsql security definer set search_path = public as $$
declare
  v public.orders%rowtype; v_uid uuid := auth.uid();
  v_is_family boolean; v_is_customer boolean; v_ok boolean := false; r record;
begin
  select * into v from public.orders where id = p_order_id for update;
  if not found then raise exception 'NOT_FOUND'; end if;
  v_is_family := v.family_id = public.my_family_id();
  v_is_customer := v.customer_id = v_uid;

  if public.is_admin() then
    v_ok := p_status in ('cancelled', 'completed') and v.status not in ('completed', 'cancelled', 'rejected');
  elsif v_is_family then
    v_ok := (v.status = 'new' and p_status in ('preparing', 'rejected'))
         or (v.status = 'preparing' and p_status in ('ready', 'cancelled'))
         or (v.status = 'ready' and p_status in ('completed', 'cancelled'));
  elsif v_is_customer then
    v_ok := v.status = 'new' and p_status = 'cancelled';
  end if;
  if not v_ok then raise exception 'INVALID_TRANSITION'; end if;
  if p_status in ('rejected', 'cancelled') and not v_is_customer and coalesce(trim(p_reason), '') = '' then
    raise exception 'REASON_REQUIRED';
  end if;

  perform public.enable_guard_bypass();
  update public.orders
     set status = p_status,
         cancel_reason = case when p_status in ('rejected', 'cancelled') then p_reason else cancel_reason end,
         cancelled_by  = case when p_status in ('rejected', 'cancelled') then v_uid else cancelled_by end
   where id = p_order_id;
  insert into public.order_status_history (order_id, status, changed_by, note) values (p_order_id, p_status, v_uid, p_reason);

  -- إرجاع المخزون عند الإلغاء أو الرفض
  if p_status in ('rejected', 'cancelled') then
    for r in select product_id, quantity from public.order_items where order_id = p_order_id loop
      update public.products set stock_qty = stock_qty + r.quantity, is_available = true
       where id = r.product_id and stock_qty is not null;
    end loop;
  end if;
  if p_status = 'completed' then
    update public.families set orders_count = orders_count + 1 where id = v.family_id;
  end if;
end $$;

-- الأسرة تؤكد استلام الدفع (يتم الدفع عبر واتساب خارج التطبيق)
create or replace function public.confirm_order_payment(p_order_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  update public.orders set payment_status = 'paid'
   where id = p_order_id and family_id = public.my_family_id();
  if not found then raise exception 'FORBIDDEN'; end if;
end $$;

-- العميل فتح واتساب فعلًا (لمتابعة الطلبات المعلقة)
create or replace function public.mark_whatsapp_opened(p_order_id uuid)
returns void language sql security definer set search_path = public as $$
  update public.orders set whatsapp_opened_at = coalesce(whatsapp_opened_at, now())
   where id = p_order_id and customer_id = auth.uid();
$$;

-- =====================================================================
-- التقييمات: بعد اكتمال الطلب فقط، مع إعادة حساب المتوسطات
-- =====================================================================
create or replace function public.submit_review(p_order_id uuid, p_product_id uuid, p_rating int, p_comment text default null, p_image_url text default null)
returns void language plpgsql security definer set search_path = public as $$
declare v public.orders%rowtype; v_name text;
begin
  select * into v from public.orders where id = p_order_id and customer_id = auth.uid();
  if not found or v.status <> 'completed' then raise exception 'ORDER_NOT_COMPLETED'; end if;
  if not exists (select 1 from public.order_items where order_id = p_order_id and product_id = p_product_id) then
    raise exception 'PRODUCT_NOT_IN_ORDER';
  end if;
  if (select is_anonymous from public.profiles where id = auth.uid()) then raise exception 'VERIFY_REQUIRED'; end if;
  select full_name into v_name from public.profiles where id = auth.uid();
  insert into public.reviews (order_id, product_id, family_id, customer_id, customer_name, rating, comment, image_url)
  values (p_order_id, p_product_id, v.family_id, auth.uid(), v_name, p_rating, p_comment, p_image_url)
  on conflict (order_id, product_id) do update set rating = excluded.rating, comment = excluded.comment, image_url = excluded.image_url;
end $$;

create or replace function public.reply_review(p_review_id uuid, p_reply text)
returns void language plpgsql security definer set search_path = public as $$
begin
  update public.reviews set family_reply = p_reply where id = p_review_id and family_id = public.my_family_id();
  if not found then raise exception 'FORBIDDEN'; end if;
end $$;

create or replace function public.refresh_ratings()
returns trigger language plpgsql security definer set search_path = public as $$
declare v_product uuid := coalesce(new.product_id, old.product_id); v_family uuid := coalesce(new.family_id, old.family_id); v_owner uuid;
begin
  perform public.enable_guard_bypass();
  update public.products p set
    rating_avg = coalesce((select avg(rating) from public.reviews where product_id = v_product and is_visible), 0),
    rating_count = (select count(*) from public.reviews where product_id = v_product and is_visible)
  where p.id = v_product;
  update public.families f set
    rating_avg = coalesce((select avg(rating) from public.reviews where family_id = v_family and is_visible), 0),
    rating_count = (select count(*) from public.reviews where family_id = v_family and is_visible)
  where f.id = v_family;
  if tg_op = 'INSERT' then
    select owner_id into v_owner from public.families where id = v_family;
    perform public.notify_user(v_owner, 'تقييم جديد ' || repeat('★', new.rating), coalesce(new.comment, ''), 'review', jsonb_build_object('product_id', v_product));
  end if;
  return null;
end $$;
create trigger reviews_refresh after insert or update or delete on public.reviews for each row execute function public.refresh_ratings();

-- =====================================================================
-- الإعلانات: طلب الأسرة يمر بالمراجعة، والأدمن ينشر مباشرة
-- =====================================================================
create or replace function public.guard_ad_write()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if public.guard_bypassed() or public.is_admin() then
    if tg_op = 'INSERT' then new.created_by := auth.uid(); end if;
    return new;
  end if;
  if public.my_family_id() is null then raise exception 'FORBIDDEN'; end if;
  new.owner_family_id := public.my_family_id();
  new.status := 'pending_review'; new.rejection_reason := null;
  new.url := null;
  if new.ad_type = 'url' then new.ad_type := 'family'; end if;
  if tg_op = 'INSERT' then
    new.created_by := auth.uid(); new.views_count := 0; new.clicks_count := 0; new.sort_order := 100;
  else
    new.views_count := old.views_count; new.clicks_count := old.clicks_count; new.sort_order := old.sort_order;
  end if;
  return new;
end $$;
create trigger ads_guard before insert or update on public.ads for each row execute function public.guard_ad_write();

create or replace function public.notify_ad_request()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.owner_family_id is not null and new.status = 'pending_review' then
    perform public.notify_admins('طلب إعلان مميز', new.title, 'ad', jsonb_build_object('ad_id', new.id));
  end if;
  return new;
end $$;
create trigger ads_notify after insert on public.ads for each row execute function public.notify_ad_request();

create or replace function public.moderate_ad(p_ad_id uuid, p_approve boolean, p_reason text default null,
                                              p_start timestamptz default null, p_end timestamptz default null, p_sort int default null)
returns void language plpgsql security definer set search_path = public as $$
declare v public.ads%rowtype; v_owner uuid;
begin
  if not public.is_admin() then raise exception 'FORBIDDEN'; end if;
  update public.ads set
    status = case when p_approve then 'approved'::public.moderation_status else 'rejected'::public.moderation_status end,
    rejection_reason = case when p_approve then null else p_reason end,
    start_at = coalesce(p_start, start_at), end_at = coalesce(p_end, end_at), sort_order = coalesce(p_sort, sort_order)
  where id = p_ad_id returning * into v;
  select owner_id into v_owner from public.families where id = v.owner_family_id;
  perform public.notify_user(v_owner, case when p_approve then 'تمت الموافقة على إعلانك' else 'لم يُعتمد إعلانك' end,
                             case when p_approve then v.title else coalesce(p_reason, v.title) end, 'ad', jsonb_build_object('ad_id', v.id));
  perform public.log_audit(case when p_approve then 'approve' else 'reject' end, 'ad', p_ad_id::text, jsonb_build_object('reason', p_reason));
end $$;

-- تسجيل مشاهدة أو نقرة على إعلان
create or replace function public.track_ad_event(p_ad_id uuid, p_event text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if p_event not in ('view', 'click') then return; end if;
  insert into public.ad_events (ad_id, user_id, event) values (p_ad_id, auth.uid(), p_event);
  perform public.enable_guard_bypass();
  if p_event = 'view' then update public.ads set views_count = views_count + 1 where id = p_ad_id;
  else update public.ads set clicks_count = clicks_count + 1 where id = p_ad_id; end if;
end $$;

-- =====================================================================
-- المحادثات: عميل ↔ أسرة، وأسرة ↔ إدارة (تذاكر دعم)
-- =====================================================================
create or replace function public.can_access_conversation(p_conversation_id uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.conversations c
     where c.id = p_conversation_id
       and (c.customer_id = auth.uid()
            or c.family_id = public.my_family_id()
            or (public.is_admin() and (c.type = 'family_admin'
                 or exists (select 1 from public.reports r where r.target_type = 'conversation' and r.target_id = c.id)))));
$$;

-- بدء محادثة أو استرجاع المفتوحة. يعيد معرف المحادثة
create or replace function public.start_conversation(p_type public.conversation_type, p_family_id uuid default null,
                                                     p_order_id uuid default null, p_product_id uuid default null, p_subject text default null)
returns uuid language plpgsql security definer set search_path = public as $$
declare v_id uuid; v_family uuid; v_chat jsonb := coalesce(public.get_setting('chat'), '{}');
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  if not coalesce((v_chat->>'enabled')::boolean, true) then raise exception 'CHAT_DISABLED'; end if;

  if p_type = 'customer_family' then
    if (select is_anonymous from public.profiles where id = auth.uid())
       and coalesce((v_chat->>'require_verified_customer')::boolean, true) then
      raise exception 'VERIFY_REQUIRED';
    end if;
    if not exists (select 1 from public.families where id = p_family_id and status = 'approved') then raise exception 'FAMILY_UNAVAILABLE'; end if;
    select id into v_id from public.conversations
     where type = 'customer_family' and customer_id = auth.uid() and family_id = p_family_id and status <> 'closed'
     order by created_at desc limit 1;
    if v_id is null then
      insert into public.conversations (type, customer_id, family_id, order_id, product_id, subject)
      values ('customer_family', auth.uid(), p_family_id, p_order_id, p_product_id, p_subject) returning id into v_id;
    else
      update public.conversations set order_id = coalesce(p_order_id, order_id), product_id = coalesce(p_product_id, product_id) where id = v_id;
    end if;
    return v_id;
  end if;

  -- family_admin: الأسرة تفتح تذكرة، أو الأدمن يراسل أسرة
  if public.is_admin() then
    v_family := p_family_id;
  else
    v_family := public.my_family_id();
  end if;
  if v_family is null then raise exception 'FORBIDDEN'; end if;
  insert into public.conversations (type, family_id, order_id, product_id, subject, assigned_admin_id)
  values ('family_admin', v_family, p_order_id, p_product_id, coalesce(nullif(p_subject, ''), 'استفسار عام'),
          case when public.is_admin() then auth.uid() end)
  returning id into v_id;
  return v_id;
end $$;

-- قائمة محادثات المستخدم الحالي مع اسم الطرف الآخر وحالة القراءة
create or replace function public.my_conversations()
returns table (id uuid, type public.conversation_type, subject text, status public.conversation_status,
               other_name text, other_avatar text, last_message text, last_message_at timestamptz,
               unread boolean, order_code text, family_id uuid, blocked boolean)
language sql stable security definer set search_path = public as $$
  select c.id, c.type, c.subject, c.status,
         case
           when c.customer_id = auth.uid() then f.store_name
           when public.is_admin() and c.family_id is distinct from public.my_family_id() then f.store_name
           when c.type = 'family_admin' then 'إدارة حِرفة وبيت'
           else coalesce(p.full_name, 'عميل') end,
         case when c.customer_id = auth.uid() or public.is_admin() then f.avatar_url
              when c.type = 'customer_family' then p.avatar_url end,
         c.last_message, coalesce(c.last_message_at, c.created_at),
         c.last_sender_id is not null and c.last_sender_id <> auth.uid() and c.last_message_at >
           coalesce(case when c.customer_id = auth.uid() then c.customer_last_read
                         when c.family_id = public.my_family_id() then c.family_last_read
                         else c.admin_last_read end, 'epoch'::timestamptz),
         o.order_code, c.family_id, c.blocked_by is not null
    from public.conversations c
    join public.families f on f.id = c.family_id
    left join public.profiles p on p.id = c.customer_id
    left join public.orders o on o.id = c.order_id
   where c.customer_id = auth.uid()
      or c.family_id = public.my_family_id()
      or (public.is_admin() and c.type = 'family_admin')
   order by coalesce(c.last_message_at, c.created_at) desc;
$$;

create or replace function public.mark_conversation_read(p_conversation_id uuid)
returns void language plpgsql security definer set search_path = public as $$
begin
  update public.conversations c set
    customer_last_read = case when c.customer_id = auth.uid() then now() else c.customer_last_read end,
    family_last_read   = case when c.family_id = public.my_family_id() then now() else c.family_last_read end,
    admin_last_read    = case when public.is_admin() and c.type = 'family_admin' then now() else c.admin_last_read end
  where c.id = p_conversation_id and public.can_access_conversation(c.id);
end $$;

create or replace function public.set_conversation_block(p_conversation_id uuid, p_block boolean)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.can_access_conversation(p_conversation_id) then raise exception 'FORBIDDEN'; end if;
  update public.conversations
     set blocked_by = case when p_block then auth.uid() else null end
   where id = p_conversation_id and (not p_block or blocked_by is null) and (p_block or blocked_by = auth.uid() or public.is_admin());
end $$;

create or replace function public.set_conversation_status(p_conversation_id uuid, p_status public.conversation_status)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'FORBIDDEN'; end if;
  update public.conversations set status = p_status,
         assigned_admin_id = coalesce(assigned_admin_id, auth.uid())
   where id = p_conversation_id and type = 'family_admin';
end $$;

-- قبل حفظ الرسالة: التحقق من الحظر + إخفاء أرقام الهواتف والروابط قبل وجود طلب (اختياري)
create or replace function public.before_message_insert()
returns trigger language plpgsql security definer set search_path = public as $$
declare c public.conversations%rowtype; v_chat jsonb := coalesce(public.get_setting('chat'), '{}');
begin
  new.sender_id := auth.uid();
  select * into c from public.conversations where id = new.conversation_id;
  if c.blocked_by is not null then raise exception 'BLOCKED'; end if;
  if c.status = 'closed' and c.type = 'customer_family' then raise exception 'CONVERSATION_CLOSED'; end if;
  if (select status from public.profiles where id = new.sender_id) = 'suspended' then raise exception 'ACCOUNT_SUSPENDED'; end if;

  if c.type = 'customer_family' and new.body is not null
     and coalesce((v_chat->>'filter_contacts_before_order')::boolean, true)
     and not exists (select 1 from public.orders o where o.customer_id = c.customer_id and o.family_id = c.family_id
                       and o.status not in ('cancelled', 'rejected')) then
    new.body := regexp_replace(new.body, '(\+?\d[\d\s\-]{6,}\d)', '•••', 'g');
    new.body := regexp_replace(new.body, '(https?://\S+|www\.\S+)', '[رابط محجوب]', 'gi');
  end if;
  return new;
end $$;
create trigger messages_before_insert before insert on public.messages for each row execute function public.before_message_insert();

-- بعد حفظ الرسالة: تحديث آخر رسالة وإشعار الطرف الآخر
create or replace function public.after_message_insert()
returns trigger language plpgsql security definer set search_path = public as $$
declare c public.conversations%rowtype; v_owner uuid; v_preview text; v_sender_name text;
begin
  select * into c from public.conversations where id = new.conversation_id;
  select owner_id into v_owner from public.families where id = c.family_id;
  v_preview := case new.type when 'image' then 'صورة' when 'audio' then 'رسالة صوتية' when 'product' then 'منتج' else left(new.body, 120) end;

  update public.conversations set last_message = v_preview, last_message_at = new.created_at, last_sender_id = new.sender_id,
         status = case when type = 'family_admin' and status = 'closed' then 'open' else status end
   where id = c.id;

  if new.sender_id = v_owner then
    select store_name into v_sender_name from public.families where id = c.family_id;
    if c.type = 'customer_family' then
      perform public.notify_user(c.customer_id, v_sender_name, v_preview, 'chat', jsonb_build_object('conversation_id', c.id));
    elsif c.assigned_admin_id is not null then
      perform public.notify_user(c.assigned_admin_id, 'دعم: ' || v_sender_name, v_preview, 'chat', jsonb_build_object('conversation_id', c.id));
    else
      perform public.notify_admins('دعم: ' || v_sender_name, v_preview, 'chat', jsonb_build_object('conversation_id', c.id));
    end if;
  else
    v_sender_name := case when c.type = 'family_admin' then 'إدارة حِرفة وبيت'
                          else coalesce((select full_name from public.profiles where id = new.sender_id), 'عميل') end;
    perform public.notify_user(v_owner, v_sender_name, v_preview, 'chat', jsonb_build_object('conversation_id', c.id));
  end if;
  return new;
end $$;
create trigger messages_after_insert after insert on public.messages for each row execute function public.after_message_insert();

-- =====================================================================
-- الإدارة: إيقاف الحسابات، البلاغات، الإحصائيات
-- =====================================================================
create or replace function public.set_user_status(p_user_id uuid, p_status public.account_status, p_reason text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'FORBIDDEN'; end if;
  if p_user_id = auth.uid() then raise exception 'CANNOT_SUSPEND_SELF'; end if;
  update public.profiles set status = p_status where id = p_user_id;
  update public.families set status = case when p_status = 'suspended' then 'suspended'::public.family_status else 'approved'::public.family_status end
   where owner_id = p_user_id and status in ('approved', 'suspended');
  perform public.log_audit(p_status::text, 'user', p_user_id::text, jsonb_build_object('reason', p_reason));
end $$;

create or replace function public.resolve_report(p_report_id uuid, p_status public.report_status, p_note text default null)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'FORBIDDEN'; end if;
  update public.reports set status = p_status, admin_note = p_note, resolved_by = auth.uid() where id = p_report_id;
  perform public.log_audit(p_status::text, 'report', p_report_id::text, jsonb_build_object('note', p_note));
end $$;

create or replace function public.notify_report()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  perform public.notify_admins('بلاغ جديد', new.reason, 'report', jsonb_build_object('report_id', new.id));
  return new;
end $$;
create trigger reports_notify after insert on public.reports for each row execute function public.notify_report();

-- تسجيل تغييرات الإعدادات في سجل التدقيق
create or replace function public.audit_settings()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  new.updated_at := now(); new.updated_by := auth.uid();
  perform public.log_audit('update', 'app_settings', new.key, jsonb_build_object('old', old.value, 'new', new.value));
  return new;
end $$;
create trigger app_settings_audit before update on public.app_settings for each row execute function public.audit_settings();

-- إحصائيات لوحة الأدمن
create or replace function public.admin_dashboard_stats()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v jsonb;
begin
  if not public.is_admin() then raise exception 'FORBIDDEN'; end if;
  select jsonb_build_object(
    'customers',        (select count(*) from public.profiles where role = 'customer'),
    'families',         (select count(*) from public.families where status = 'approved'),
    'pending_families', (select count(*) from public.families where status = 'pending'),
    'products',         (select count(*) from public.products where moderation_status = 'approved'),
    'pending_products', (select count(*) from public.products where moderation_status = 'pending_review' or pending_changes is not null),
    'pending_ads',      (select count(*) from public.ads where status = 'pending_review'),
    'orders_total',     (select count(*) from public.orders),
    'orders_today',     (select count(*) from public.orders where created_at >= date_trunc('day', now() at time zone 'Asia/Aden') at time zone 'Asia/Aden'),
    'revenue',          (select coalesce(sum(total_amount), 0) from public.orders where status = 'completed'),
    'open_reports',     (select count(*) from public.reports where status = 'open'),
    'open_tickets',     (select count(*) from public.conversations where type = 'family_admin' and status <> 'closed'),
    'orders_by_status', (select coalesce(jsonb_object_agg(status, n), '{}') from (select status, count(*) n from public.orders group by status) s),
    'orders_by_day',    (select coalesce(jsonb_agg(jsonb_build_object('day', d::date, 'count', coalesce(o.n, 0), 'total', coalesce(o.t, 0)) order by d), '[]')
                           from generate_series((now() at time zone 'Asia/Aden')::date - 13, (now() at time zone 'Asia/Aden')::date, '1 day') d
                           left join (select (created_at at time zone 'Asia/Aden')::date as dday, count(*) n, sum(total_amount) t
                                        from public.orders group by 1) o on o.dday = d::date),
    'top_categories',   (select coalesce(jsonb_agg(x), '[]') from (
                           select c.name, c.color_hex, sum(oi.quantity) qty
                             from public.order_items oi join public.products p on p.id = oi.product_id
                             join public.categories c on c.id = p.category_id
                            group by c.name, c.color_hex order by qty desc limit 5) x)
  ) into v;
  return v;
end $$;

-- إحصائيات لوحة الأسرة
create or replace function public.family_dashboard_stats()
returns jsonb language plpgsql stable security definer set search_path = public as $$
declare v_family uuid := public.my_family_id(); v jsonb;
begin
  if v_family is null then raise exception 'FORBIDDEN'; end if;
  select jsonb_build_object(
    'new_orders',       (select count(*) from public.orders where family_id = v_family and status = 'new'),
    'preparing',        (select count(*) from public.orders where family_id = v_family and status in ('preparing', 'ready')),
    'orders_today',     (select count(*) from public.orders where family_id = v_family and created_at >= now() - interval '24 hours'),
    'completed',        (select count(*) from public.orders where family_id = v_family and status = 'completed'),
    'revenue_month',    (select coalesce(sum(total_amount), 0) from public.orders where family_id = v_family and status = 'completed'
                           and created_at >= date_trunc('month', now())),
    'unpaid_completed', (select count(*) from public.orders where family_id = v_family and status = 'completed' and payment_status = 'unpaid'),
    'products',         (select count(*) from public.products where family_id = v_family and moderation_status = 'approved'),
    'pending_products', (select count(*) from public.products where family_id = v_family and (moderation_status = 'pending_review' or pending_changes is not null)),
    'rejected_products',(select count(*) from public.products where family_id = v_family and moderation_status = 'rejected'),
    'rating_avg',       (select rating_avg from public.families where id = v_family),
    'rating_count',     (select rating_count from public.families where id = v_family),
    'followers',        (select count(*) from public.family_follows where family_id = v_family),
    'orders_by_day',    (select coalesce(jsonb_agg(jsonb_build_object('day', d::date, 'count', coalesce(o.n, 0)) order by d), '[]')
                           from generate_series((now() at time zone 'Asia/Aden')::date - 6, (now() at time zone 'Asia/Aden')::date, '1 day') d
                           left join (select (created_at at time zone 'Asia/Aden')::date as dday, count(*) n
                                        from public.orders where family_id = v_family group by 1) o on o.dday = d::date),
    'top_products',     (select coalesce(jsonb_agg(x), '[]') from (
                           select oi.product_name name, sum(oi.quantity) qty from public.order_items oi
                             join public.orders o on o.id = oi.order_id
                            where o.family_id = v_family and o.status <> 'cancelled'
                            group by oi.product_name order by qty desc limit 5) x)
  ) into v;
  return v;
end $$;

-- حذف الحساب (مطلب متاجر التطبيقات). الطلبات تبقى بدون ربط بالعميل
create or replace function public.delete_my_account()
returns void language plpgsql security definer set search_path = public, auth as $$
begin
  if auth.uid() is null then raise exception 'NOT_AUTHENTICATED'; end if;
  if public.is_admin() then raise exception 'ADMIN_CANNOT_DELETE'; end if;
  delete from auth.users where id = auth.uid();
end $$;

-- مهمة صيانة دورية: إلغاء الطلبات المعلقة التي لم يُفتح لها واتساب
create or replace function public.run_maintenance()
returns void language plpgsql security definer set search_path = public as $$
declare v_hours int := coalesce((public.get_setting('orders')->>'auto_cancel_hours')::int, 24);
begin
  perform public.enable_guard_bypass();
  update public.orders set status = 'cancelled', cancel_reason = 'إلغاء تلقائي: لم يُرسل الطلب عبر واتساب'
   where status = 'new' and whatsapp_opened_at is null and created_at < now() - make_interval(hours => v_hours);
  update public.offers set is_active = false where is_active and end_at < now();
end $$;
