-- =====================================================================
-- حِرفة وبيت | 005 — البيانات الأساسية: المدن، التصنيفات، الإعدادات، الصفحات
-- =====================================================================

insert into public.cities (name, sort_order) values
  ('صنعاء', 1), ('عدن', 2), ('تعز', 3), ('إب', 4), ('الحديدة', 5), ('المكلا', 6), ('ذمار', 7), ('سيئون', 8)
on conflict (name) do nothing;

-- icon: مفتاح أيقونة يترجمه التطبيق (lib/core/widgets/category_icon.dart)
insert into public.categories (name, icon, color_hex, sort_order, requires_prep_time) values
  ('مأكولات منزلية',     'food',       '#C85028', 1, true),
  ('حلويات ومخبوزات',    'sweets',     '#D9A441', 2, true),
  ('حرف يدوية وفخار',    'pottery',    '#8C5A3C', 3, false),
  ('عطور وبخور',         'perfume',    '#6E4B6B', 4, false),
  ('تطريز وأزياء',       'embroidery', '#2F6F6A', 5, true),
  ('هدايا يدوية',        'gift',       '#7A8B6F', 6, false)
on conflict (name) do nothing;

-- إعدادات يتحكم بها الأدمن من شاشة "إعدادات التسجيل"
-- method: none (بدون مصادقة: حساب ضيف + اسم ورقم) | email | phone (رمز OTP)
insert into public.app_settings (key, value) values
  ('auth', '{
     "customer": {"registration_open": true, "method": "email", "phone_verification_required": false,
                  "guest_browsing": true, "guest_requires_account_at": "checkout", "max_open_orders_unverified": 3},
     "family":   {"registration_open": true, "method": "email", "require_admin_approval": true},
     "closed_message": "التسجيل متوقف مؤقتًا، حاول لاحقًا"
   }'),
  ('chat',   '{"enabled": true, "filter_contacts_before_order": true, "require_verified_customer": true}'),
  ('orders', '{"auto_cancel_hours": 24}'),
  ('app',    '{"min_version": "1.0.0", "support_whatsapp": "", "currency": "ر.ي"}')
on conflict (key) do nothing;

insert into public.app_pages (slug, title, content) values
  ('about', 'من نحن', 'حِرفة وبيت سوق رقمي يجمع الأسر المنتجة بعملائها: مأكولات منزلية، حلويات، حرف يدوية، عطور وبخور، وتطريز. كل منتج يمر بمراجعة قبل نشره، وكل طلب يُوثق برقم مرجعي قبل التواصل عبر واتساب.'),
  ('terms', 'الشروط والأحكام', '١. المنتجات تعرضها أسر منتجة مستقلة وتتحمل مسؤولية جودتها.\n٢. يتم الاتفاق على الدفع والتسليم بين العميل والأسرة عبر واتساب.\n٣. يحق للإدارة إخفاء أي منتج أو إيقاف أي حساب يخالف سياسات المنصة.\n٤. التقييمات متاحة فقط بعد اكتمال الطلب.'),
  ('privacy', 'سياسة الخصوصية', 'نحفظ الاسم ورقم الجوال والعنوان لإتمام الطلبات فقط. لا تُعرض أرقام الجوال داخل المحادثات. لا تطّلع الإدارة على محادثات العملاء والأسر إلا عند وجود بلاغ عليها، ويُسجَّل كل اطلاع. يمكنك حذف حسابك في أي وقت من الإعدادات.'),
  ('faq', 'الأسئلة الشائعة', 'كيف أدفع؟\nيتم الدفع مباشرة مع الأسرة عبر واتساب بعد إرسال الطلب.\n\nلماذا لا يظهر منتجي؟\nكل منتج جديد أو معدّل يمر بمراجعة الإدارة قبل الظهور.\n\nهل يمكنني إلغاء الطلب؟\nنعم، ما دام الطلب في حالة "جديد" ولم تبدأ الأسرة تجهيزه.')
on conflict (slug) do nothing;
