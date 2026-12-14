The Super Genius In English — Mr. Hatim Abdelaziz
==================================================

الملفات دي كلها بترفع في نفس المكان، مفيش فولدرات:

  index.html
  manifest.webmanifest
  sw.js
  icon-192.png
  icon-512.png
  icon-maskable-512.png
  apple-touch-icon.png
  supabase.sql        (مش بيتفع على جيتهاب — بيتلزق في سوبابيز)
  README.txt


١) سوبابيز — بالترتيب ده بالظبط
   أ) اعمل مشروع جديد على supabase.com (منطقة Frankfurt).

   ب) الأول: Authentication → Users → Add user
      - Email: ايميلك
      - Password: الباسورد اللي هتدخل بيه
      - علّم على Auto Confirm User
      - Create user

   ج) بعد كده: SQL Editor → New query → الزق كل اللي في supabase.sql → Run.
      (السكريبت بياخد أول مستخدم في الداتابيز ويخليه صاحب المنصة.
       لو شغّلته قبل ما تعمل المستخدم، مش هيتعمل صاحب منصة — شوف آخر الورقة.)

   د) Authentication → Sign In / Providers → Email → اقفل Confirm email.

   هـ) Project Settings → API → خد Project URL و anon public key.


٢) جيتهاب — التطبيق
   - Repository جديد، Public.
   - Add file → Upload files → اسحب الملفات (index.html و manifest و sw.js والأربع صور) → Commit.
   - Settings → Pages → Deploy from a branch → main / (root) → Save.
   - اللينك: https://USERNAME.github.io/REPO/


٣) اربط التطبيق بالداتابيز
   - على جيتهاب افتح index.html → علامة القلم.
   - فوق خالص في أول <script>:
         const SUPABASE_URL      = "";
         const SUPABASE_ANON_KEY = "";
     حط القيمتين → Commit.


٤) دخول المدرس
   - افتح اللينك → Email or code: الايميل اللي عملته في (ب) → Password → Sign in.
   - هتفتح على لوحة المدرس.


٥) عمل حساب طالب
   - Students → اكتب الاسم، اختار الصف، واكتب باسورد.
   - الكود: لو سيبته فاضي هيتولد لوحده، ولو كتبت كود بنفسك هو اللي هيتستخدم.
   - Create → هتطلعلك نافذة فيها الكود والباسورد — ابعتهم للطالب.
   - الطالب بيدخل من نفس اللينك: Email or code = الكود، Password = الباسورد.
   - الطالب مش بيعمل حساب ولا بيغيّر باسورد ولا صف. انت اللي بتعمل كل حاجة.
   - لو طالب نسي الباسورد: اضغط علامة المفتاح جنبه، اكتب باسورد جديد،
     وهتطلعلك نافذة فيها الكود والباسورد الجديد. نفس الكود، من غير ما تمسح الحساب.


٦) المحتوى
   - Grades: أسماء الصفوف.
   - Lessons: عناوين الحصص لكل صف.
   - Videos: الزق لينك البلايليست (لازم Unlisted مش Private) → اختار الصفوف → Import،
     وبعدها من القايمة اللي تحت كل فيديو حدد هو تبع أنهي درس.


٧) على الموبايل
   - كروم → ⋮ → Add to Home screen → Install. بيفتح full screen بأيقونته.


لو حصلت مشكلة
-------------
- عملت المستخدم بعد السكريبت، أو نسيت تعمله: اعمل المستخدم الأول
  (Authentication → Users → Add user + Auto Confirm)، وبعدها شغّل السطر ده لوحده
  في SQL Editor وحط ايميلك مكان الايميل:
      insert into public.admins (user_id, email)
      select id, email from auth.users where lower(email) = lower('email@example.com')
      on conflict (user_id) do nothing;
- لو عندك أكتر من مستخدم في auth.users والسكريبت خد واحد غلط:
      delete from public.admins;
      delete from public.owners;
  وبعدها شغّل السطر اللي فوق بالايميل الصح.
- عايز تضيف حساب تاني (مدرس معاك مثلاً): تسجيل الحسابات مقفول، فقبل ما تعمله
  شغّل السطر ده بالايميل بتاعه، وبعدها اعمل المستخدم:
      insert into public.owners (email) values (lower('email@example.com'));
- الباسورد مش بيتخزن في أي مكان تقدر تشوفه، عشان كده لما تغيّره بتشوفه مرة واحدة بس.
- البلايليست لازم Unlisted. Private مش بتشتغل جوه أي تطبيق.
- المجاني في سوبابيز: ٥٠٠ ميجا و٥٠ ألف مستخدم شهري. ٦٠٠ طالب مش هتلمس الحدود.
- لو عدّلت index.html بعدين، ارفعه تاني من Upload files واستنى دقيقة.
