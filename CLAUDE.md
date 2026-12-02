# موقع الشيخ أحمد النفيس — alnufaisqrn.com

- الموقع ملف واحد `index.html`، ينشر تلقائياً على Netlify من فرع `main` عند كل push.
- المستخدم (بو عمر) يعطي الأوامر، وClaude يضيف المحتوى ويجدول الإشعارات ويرفع على GitHub. المستخدم ما يسوي شي يدوي.

## إضافة حلقة لألفبائية النفيس
1. في `index.html`: أضف عنصر لمصفوفة `ANASHEED_ALIF` (id يوتيوب، title "ألفبائية النفيس — الحلقة …"، tag "ألفبائية النفيس").
2. انسخ آخر بطاقة داخل `#page-alifbaiya` وغيّر الـ id والعنوان ("الحلقة …").
3. للنشر في وقت محدد: أضف `showAt:'YYYY-MM-DDTHH:MM:00+03:00'` للعنصر و`data-show-at="…"` لنفس البطاقة.

## «جديد الشيخ» في الرئيسية
- عند إضافة أي محتوى جديد: أضف عنصر في أعلى مصفوفة `NUFAIS_LATEST` (id, open: feat|anasheed|lecture, tag, title, date). شارة «جديد» تظهر تلقائياً ٧ أيام.

## المدخل
- نجمة ذهبية ترتسم ثم تنفتح على الموقع (#intro أول body). مرة كل زيارة، يتخطى روابط # ، و `?intro=1` يعيده للمعاينة.

## الإشعارات
- مجدولة: أضف عنصر في `netlify/notify-queue.mjs`:
  `{ id: "alif-5", at: "2026-11-21T20:00:00+03:00", title: "…", body: "…", url: "/#alifbaiya" }`
  - الدالة `push-scheduled` تشتغل كل دقيقة وترسل كل عنصر مرة وحدة فقط (id لا يتكرر أبداً).
  - الأوقات بتوقيت الكويت +03:00. العناصر اللي فات وقتها أكثر من ٦ ساعات ما تنرسل.
  - "أرسل الحين" = حط at بالوقت الحالي؛ ينرسل خلال دقيقة بعد انتهاء النشر (~١–٢ دقيقة).
- عدد المشتركين: ابحث في سجلات Netlify (موصول) عن آخر سطر `PUSH_COUNT` (FunctionName=push-scheduled). نتائج الإرسال في `PUSH_SEND`.
- موقع Netlify: alnufaisqrn — siteId 2acea01e-d27b-42b4-ac40-4fdbfc433f61
- يدوي (احتياطي): `/admin.html` بكلمة المرور ADMIN_KEY.
- روابط تبويب: `/#featured:khalaf` (hafs/khalaf/warsh/qalon/sossi/shuaba) و `/#lectures:khutab` (khutab/mahadarat/podcast)
- أقسام url: `/#alifbaiya` `/#anasheed` `/#featured` `/#isha` `/#mushaf` `/#lectures` `/#adiya` `/#azkar`
- المفاتيح في متغيرات Netlify فقط (VAPID_PUBLIC_KEY, VAPID_PRIVATE_KEY, ADMIN_KEY) — لا تُكتب في المستودع (عام).
- التشفير في `netlify/lib/webpush.mjs` بدون مكتبات، مطابق لمثال RFC 8291.

## ممنوعات
- لا موسيقى. لا أسماء/شخصيات بنات. لا تكتب «جمعة مباركة» — اكتب «يوم الجمعة».
