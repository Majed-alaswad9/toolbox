# Development plan

## Phase 0 scope

Establish the project foundation, design system, shared local services and application shell. Deliver a working preferences screen and a debug-only component gallery. Phase 0 combines the first four roadmap items. No utility category is included.

## Ordered roadmap

| Order | Area | Status |
| --- | --- | --- |
| 1 | Project foundation | Implemented |
| 2 | Global design system | Implemented |
| 3 | Global services | Phase 0 primitives implemented |
| 4 | Application shell | Preferences and development gallery implemented |
| 5 | Image tools | Compression, resizing, conversion, rotation/flip, watermarking, cropping, background removal, metadata removal, batches and Smart workflow approved. Smart workflow still has to run on an Android phone |
| 6 | Video tools | Compression, resizing, conversion, GIF, Video to audio, Merge videos and Video info approved. Other video tools require approval |
| 7 | Network tools | Internet speed test, network info, DNS lookup and connection monitor approved. Other network tools require approval |
| 8 | PDF tools | Images to PDF, PDF to images, Merge PDF, Compress PDF, Reorder PDF, Extract pages, Protect PDF and Unlock PDF approved. Other PDF tools require approval |
| 9 | Audio tools | Trim audio, Convert audio and Merge audio approved. All audio tests passed on an Android 16 phone after a fix to the length of decoded sound. Other audio tools require approval |
| 10 | File tools and authorized downloader | File downloader and Video downloader approved. Both ran on an Android 16 phone in a debug build. File tools are planned and require approval |
| 11 | Utility tools | Password generator, color picker, date and age calculators and UUID generator approved. Base64 and URL encoder await review. JSON viewer & formatter adds local file reading and external document opening; native device verification is required. Other utility tools require approval |
| 12 | Text tools | Image to text (OCR), Text to speech and Speech to text approved. Word counter, Remove duplicate lines and Text sorter await review. Speech to text ran on the simulator and an Android 16 phone with sound files. Recording with a real microphone still has to be tried by hand. Text to speech ran on an Android 16 phone in English only, because the phone's Arabic voice data is incomplete. Other text tools require approval |
| 13 | Device tools | Device, battery, storage, screen and sensor information and the compass await review. They still have to run on an Android phone and with a real iPhone battery. Other device tools require approval |
| 14 | Production readiness | Planned |

## Phase 1 scope

Compress one photo to JPEG with adjustable quality, then compare, share and list recent copies. The second tool resizes one photo in proportion. The third converts one image between JPEG, PNG, HEIC, GIF, WebP, AVIF, SVG, BMP and TIFF. The fourth crops one photo. The fifth rotates one photo in quarter turns with fine adjustment from −45° to +45° in 0.1° steps. The same editor can flip the photo horizontally and vertically. The sixth adds a text or photo watermark to one image. The seventh isolates the most prominent subject in one photo and saves a transparent PNG on the device. The eighth removes metadata from up to 20 images of all nine formats without re-encoding. Compression, resizing and conversion also process up to 20 photos with one setting. Smart workflow, which the owner asked for, runs resizing, metadata removal, conversion, a size limit and a ZIP on up to 20 images with one tap, and is saved or shared as JSON. Batches for cropping, rotation, watermarking and background removal, and other image tools, need separate approval.

The home screen follows the owner's design: categories, quick tools, search and a bottom bar. Categories and tools are added to the catalog only when they work. The **My files** tab lists every saved copy with ways to open, share, save and delete it. It awaits review.

The supplied instructions define category order only. Use the detailed feature plan when available to select the next image tool. Do not infer a feature list from gallery samples.

## Deferred backlog · ميزات Toolix المميّزة

**مؤجّلة بالكامل. لم يبدأ التنفيذ.** الميزات الثلاث اختيارية وخارج متطلبات الإصدار الأول. يحدّد الترتيب التالي الأولوية داخل هذه القائمة فقط إذا تقرّر تنفيذها لاحقاً. تبقى كل ميزة بانتظار طلب تنفيذ صريح، حتى لو اكتملت متطلباتها الأساسية. لا تُضاف لها مكتبات أو صلاحيات أو إعدادات Kotlin أو Swift أو مشروع Python قبل ذلك الطلب.

### 1. جهّز للإرسال

يحدّد المستخدم النتيجة المطلوبة للدفعة، مثل «حوّل هالـ٥ صور إلى JPG، وبحدّ 2 MB لكل صورة». تستند الميزة إلى أدوات ضغط الصور وتحويلها وتصديرها في المسار الأساسي.

- **النسخة الأولى** يختار المستخدم عدة صور من داخل Toolix ويحدّد سقف الحجم لكل صورة. يعاين النتائج ثم يحفظ النسخ أو يشاركها. يبقى الفيديو خارج هذه النسخة.
- **معالجة كل صورة** يخفّض التطبيق الجودة أولاً، ثم يقترح تصغير الأبعاد عند الحاجة. يعرض الحجم الفعلي لكل ملف، ويميّز بوضوح الملفات التي تجاوزت السقف. يبقى الأصل دون تعديل.
- **بعد نجاح النسخة الأولى** تُضاف وصفات محفوظة، ثم استقبال الملفات من Android Sharesheet عبر Kotlin، ثم تُدرس إضافة iOS Share Extension عبر Swift.
- **معيار القبول** تعمل الدفعة دون إنترنت. لا تظهر صورة ضمن النتائج الناجحة إلا إذا كان حجم ملفها الفعلي أقل من السقف أو مساوياً له. تظهر الحالات غير المطابقة بوضوح، وتُفتح النسخ المصدّرة في تطبيق آخر.

### 2. شارك بدون ما تفضح شي

يجهّز المستخدم نسخة من لقطة شاشة أو صورة للمشاركة، ويختار المعلومات التي يريد طمسها. تعتمد الميزة على معاينة الصور وتصدير نسخ جديدة.

- **النسخة الأولى** يحدّد المستخدم مناطق الطمس يدوياً، ويختار إن كان يريد إزالة بيانات الموقع، ويعاين النسخة قبل تصديرها.
- **لاحقاً** تُستخدم تقنيات التعرّف الضوئي على النصوص (OCR) أو واجهات النظام المحلية لاقتراح مناطق مثل أرقام الهواتف ورموز QR. يراجع المستخدم الاقتراحات ويعدّلها. يُختبر دعم النص العربي قبل الإعلان عنه.
- **معيار القبول** يصبح الطمس جزءاً من بكسلات الملف المصدّر، وتغيب بيانات الموقع عند اختيار إزالتها، ويبقى الأصل سليماً. لا تُرفع الملفات ولا يُقدَّم ضمان باكتشاف كل معلومة حساسة تلقائياً.

### 3. كمّل عالكمبيوتر

يقترن الجوال بكمبيوتر عبر رمز QR وينقل إليه ملفاً كبيراً عبر الشبكة المحلية. يعالج الكمبيوتر الملف ويعيد النتيجة إلى الجوال. تعتمد الميزة على استقرار معالجة الفيديو وتصديره.

- **النسخة الأولى** تطبيق مرافق مستقل يدعم Windows وLinux وmacOS. يقتصر النطاق على كمبيوتر مقترن واحد في كل مرة، وملف فيديو واحد، وعملية ضغط واحدة.
- **خيارات تقنية للدراسة** Flutter Desktop للواجهة وFFmpeg للضغط، مع إمكانية استخدام Python لإدارة طابور المعالجة إذا ظهرت الحاجة.
- **الخصوصية والاقتران** لا سحابة ولا حساب. لا يبدأ النقل قبل موافقة المستخدم على الكمبيوتر المقترن. يُدرس الاقتران المؤقت وحماية الاتصال قبل اختيار التقنية النهائية.
- **معيار القبول** يُختبر كل نظام من الأنظمة الثلاثة بالاقتران ونقل فيديو تجريبي وضغطه على الكمبيوتر وإعادة النتيجة وفتحها على الجوال. عند انقطاع الاتصال يظهر فشل واضح دون تلف الأصل أو حفظ نتيجة ناقصة.

## Delivery gate

Work on one approved feature at a time. Review architecture, reuse, dependency maintenance, licensing and device support before coding. Explain the approach and affected files. Implement the necessary layers, state transitions, cancellation where applicable, both locales and tests. Format, analyze, test and report actual validation. Update documentation and wait for approval before moving on.

Interrupted work is now cleaned up before the first job of each launch. Before release, verify that cleanup, large-file memory use and storage exhaustion on real devices. Production readiness also includes release signing, branded launcher assets, native privacy and backup settings, accessibility, profiling, dependency notices and distribution checks.
