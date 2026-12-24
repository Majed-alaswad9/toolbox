// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get videoDetails => 'معلومات الفيديو';

  @override
  String get videoDetailsHint => 'المدة والترميز ومعدل الإطارات والدقة';

  @override
  String get videoDetailsHelp =>
      'اختر فيديو من المعرض أو الملفات لعرض مدته وترميزه ومعدل إطاراته ودقته. لا يُغيَّر أو يُحفظ شيء.';

  @override
  String get detailsPicture => 'الصورة';

  @override
  String get detailsDuration => 'المدة';

  @override
  String get detailsResolution => 'الدقة';

  @override
  String get detailsFrameRate => 'معدل الإطارات';

  @override
  String detailsFps(double rate) {
    final intl.NumberFormat rateNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String rateString = rateNumberFormat.format(rate);

    return '$rateString إطار/ث';
  }

  @override
  String get detailsCodec => 'الترميز';

  @override
  String get detailsBitrate => 'متوسط معدل البت';

  @override
  String detailsMbps(double rate) {
    final intl.NumberFormat rateNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String rateString = rateNumberFormat.format(rate);

    return '$rateString ميغابت/ث';
  }

  @override
  String detailsKbps(int rate) {
    return '$rate كيلوبت/ث';
  }

  @override
  String get detailsFormat => 'الصيغة';

  @override
  String get detailsSound => 'الصوت';

  @override
  String get detailsNoSound => 'لا يحتوي هذا الفيديو على صوت.';

  @override
  String get detailsSampleRate => 'معدل العينات';

  @override
  String detailsKhz(double rate) {
    final intl.NumberFormat rateNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String rateString = rateNumberFormat.format(rate);

    return '$rateString كيلوهرتز';
  }

  @override
  String get detailsChannels => 'القنوات';

  @override
  String detailsChannelCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قناة',
      few: '$count قنوات',
      two: 'ستيريو',
      one: 'أحادي',
    );
    return '$_temp0';
  }

  @override
  String get detailsNotReported => 'غير متوفر';

  @override
  String get detailsLocal =>
      'قُرئت هذه المعلومات على جهازك، ولم يُغيَّر أو يُحفظ شيء. يمكنك تحديد أي قيمة ونسخها.';

  @override
  String get detailsAnother => 'اختيار فيديو آخر';

  @override
  String get videoMerge => 'دمج الفيديوهات';

  @override
  String get videoMergeHint => 'اجمع عدة فيديوهات بالترتيب الذي تختاره';

  @override
  String get videoMergeHelp =>
      'اختر فيديوهين أو أكثر من المعرض أو الملفات لدمجها في فيديو واحد. تبقى الملفات الأصلية دون تغيير.';

  @override
  String get mergeAdd => 'إضافة فيديوهات';

  @override
  String get mergeOrder =>
      'تُعرض الفيديوهات من الأعلى إلى الأسفل. اضغط مطولًا على فيديو أو اسحب مقبضه لنقله.';

  @override
  String mergeSummary(int count, String length) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فيديو · $length',
      few: '$count فيديوهات · $length',
      two: 'فيديوهان · $length',
      one: 'فيديو واحد · $length',
    );
    return '$_temp0';
  }

  @override
  String mergeFrame(String size) {
    return 'أبعاد الفيديو المدمج $size مثل الفيديو الأول، وتُوضع الفيديوهات الأخرى داخله على خلفية سوداء.';
  }

  @override
  String get mergeSilent => 'تُعرض الفيديوهات التي لا صوت فيها بلا صوت.';

  @override
  String get mergeNeedMore => 'أضف فيديو آخر على الأقل للدمج.';

  @override
  String mergeLimited(int limit) {
    return 'يمكن دمج $limit فيديوهات فقط في المرة الواحدة.';
  }

  @override
  String get mergeAction => 'دمج الفيديوهات';

  @override
  String get merging => 'جارٍ دمج الفيديوهات…';

  @override
  String get mergeFailed =>
      'تعذّر دمج هذه الفيديوهات. جرّب عددًا أقل أو فيديوهات أخرى.';

  @override
  String get removeVideo => 'إزالة الفيديو';

  @override
  String videoPosition(int index) {
    return 'الفيديو $index';
  }

  @override
  String get videoAudio => 'استخراج الصوت من الفيديو';

  @override
  String get videoAudioHint => 'حفظ صوت الفيديو بصيغة M4A أو WAV';

  @override
  String get videoAudioHelp =>
      'اختر فيديو من المعرض أو الملفات لحفظ صوته. يبقى الملف الأصلي دون تغيير.';

  @override
  String get videoNoAudio =>
      'لا يحتوي هذا الفيديو على صوت لحفظه. اختر فيديو آخر.';

  @override
  String get audioFormat => 'صيغة الصوت';

  @override
  String get audioCopyInfo =>
      'تحتفظ M4A بصوت AAC الأصلي دون إعادة ترميز، فلا تتغيّر الجودة.';

  @override
  String get audioEncodeInfo =>
      'تُرمّز M4A الصوت بصيغة AAC، وقد تنخفض الجودة قليلًا.';

  @override
  String audioWavInfo(String size) {
    return 'WAV صوت غير مضغوط بدقة 16 بت لتطبيقات التحرير. الحجم نحو $size.';
  }

  @override
  String get audioInfo =>
      'يُحفظ أول مسار صوتي فقط دون الصورة. أبقِ هذه الشاشة مفتوحة حتى انتهاء الحفظ.';

  @override
  String get audioAction => 'استخراج الصوت';

  @override
  String get audioExtracting => 'جارٍ استخراج الصوت…';

  @override
  String get audioFailed =>
      'تعذّر حفظ صوت هذا الفيديو. جرّب الصيغة الأخرى أو فيديو آخر.';

  @override
  String get videoGif => 'تحويل الفيديو إلى GIF';

  @override
  String get videoGifHint => 'صورة GIF متحركة من جزء من الفيديو';

  @override
  String get videoGifHelp =>
      'اختر فيديو لإنشاء صورة GIF على جهازك. يبقى الملف الأصلي دون تغيير.';

  @override
  String get gifClip => 'الجزء المحدد من الفيديو';

  @override
  String gifRange(String start, String end) {
    return 'من $start إلى $end';
  }

  @override
  String gifStart(String time) {
    return 'البداية: $time';
  }

  @override
  String gifLength(String seconds) {
    return 'المدة: $seconds ث';
  }

  @override
  String get gifRate => 'معدل الإطارات';

  @override
  String gifRateValue(int rate) {
    return '$rate إطار/ث';
  }

  @override
  String get gifSize => 'الضلع الأطول';

  @override
  String gifFrames(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'نحو $count إطار',
      many: 'نحو $count إطارًا',
      few: 'نحو $count إطارات',
      two: 'نحو إطارين',
      one: 'نحو إطار واحد',
    );
    return '$_temp0';
  }

  @override
  String get gifInfo =>
      'بلا صوت. يحتوي كل إطار على 256 لونًا كحد أقصى، لذا قد يكون حجم GIF أكبر من الفيديو. المدة حتى 10 ثوانٍ. أبقِ هذه الشاشة مفتوحة حتى انتهاء الحفظ.';

  @override
  String get gifAction => 'إنشاء GIF';

  @override
  String get gifReading => 'جارٍ قراءة إطارات الفيديو…';

  @override
  String get gifMaking => 'جارٍ إنشاء GIF…';

  @override
  String get gifFailed =>
      'تعذّر إنشاء GIF من هذا الفيديو. جرّب جزءًا أقصر أو حجمًا أصغر أو فيديو آخر.';

  @override
  String get videoConvert => 'تحويل صيغة الفيديو';

  @override
  String get videoConvertHint => 'حفظ الفيديو بصيغة أخرى';

  @override
  String get videoConvertHelp =>
      'اختر فيديو من المعرض أو الملفات لعرض الصيغ المتاحة. يبقى الملف الأصلي دون تغيير.';

  @override
  String get videoConvertInfo =>
      'تحتفظ النسخة بأبعاد الفيديو. قد تتغيّر الجودة وحجم الملف، وقد لا تُنقل المسارات الإضافية والترجمة.';

  @override
  String get videoConverting => 'جارٍ تحويل الفيديو…';

  @override
  String get videoConvertError =>
      'تعذّر حفظ الفيديو بالصيغة المختارة. جرّب صيغة أخرى أو فيديو آخر.';

  @override
  String get videoNoFormats =>
      'لا تتوفر على هذا الجهاز صيغة أخرى لهذا الفيديو. اختر فيديو آخر.';

  @override
  String get videoResize => 'تغيير أبعاد الفيديو';

  @override
  String get videoResizeHint => 'تغيير دقة الفيديو من 360p إلى 1080p';

  @override
  String get videoResizeHelp =>
      'اختر فيديو لتغيير أبعاده على جهازك. يبقى الملف الأصلي دون تغيير.';

  @override
  String get videoResolution => 'دقة الفيديو';

  @override
  String get videoResizeInfo =>
      'تُحفظ نسخة MP4 بنفس التناسب والاتجاه. قد يختلف حجم الملف.';

  @override
  String get videoUpscale =>
      'الدقة المختارة أعلى من الأصل. قد يزيد حجم الملف دون تحسين التفاصيل.';

  @override
  String get videoReaderMissing =>
      'قارئ الفيديو غير متاح في هذه النسخة. حدّث التطبيق وأعد فتحه.';

  @override
  String get videoResizeFailed =>
      'تعذّر تصدير الفيديو بالأبعاد المطلوبة على هذا الجهاز. جرّب أبعادًا أخرى أو فيديو آخر.';

  @override
  String get videoResizing => 'جارٍ تغيير أبعاد الفيديو…';

  @override
  String get categoryVideo => 'الفيديو';

  @override
  String get videoCompression => 'ضغط الفيديو';

  @override
  String get videoHint => 'إنشاء نسخة MP4 بحجم أصغر';

  @override
  String get videoPick => 'اختيار فيديو';

  @override
  String get videoHelp =>
      'اختر فيديو لضغطه على جهازك. يبقى الملف الأصلي دون تغيير.';

  @override
  String get videoQuality => 'جودة الفيديو';

  @override
  String get videoBalanced => 'متوازنة';

  @override
  String get videoInfo =>
      'قد تقل الدقة والتفاصيل مع تصغير الحجم. أبقِ هذه الشاشة مفتوحة حتى انتهاء الحفظ.';

  @override
  String get videoEncoding => 'جارٍ ضغط الفيديو…';

  @override
  String get videoFailed =>
      'تعذّر ضغط الفيديو على هذا الجهاز. جرّب فيديو آخر أو مستوى جودة مختلفًا.';

  @override
  String get videoNotSmaller =>
      'لم ينخفض الحجم، فلم تُحفظ نسخة. جرّب جودة أقل أو فيديو آخر.';

  @override
  String get appName => 'Toolix';

  @override
  String get settings => 'التفضيلات';

  @override
  String get appearance => 'المظهر';

  @override
  String get language => 'اللغة';

  @override
  String get system => 'النظام';

  @override
  String get light => 'فاتح';

  @override
  String get dark => 'داكن';

  @override
  String get english => 'English';

  @override
  String get arabic => 'العربية';

  @override
  String get development => 'التطوير';

  @override
  String get showcase => 'معرض المكوّنات';

  @override
  String get showcaseHint => 'استكشف نظام التصميم';

  @override
  String get readFailed => 'تعذّر تحميل تفضيلاتك. سنستخدم إعدادات النظام.';

  @override
  String get saveFailed => 'تعذّر حفظ التفضيلات على هذا الجهاز.';

  @override
  String get missing => 'الصفحة غير متاحة';

  @override
  String get home => 'العودة إلى الرئيسية';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get dismiss => 'إغلاق';

  @override
  String get clear => 'مسح';

  @override
  String get search => 'البحث في الأقسام';

  @override
  String get noMatches => 'لا توجد أقسام مطابقة';

  @override
  String get colors => 'الألوان والخطوط';

  @override
  String get primary => 'أساسي';

  @override
  String get accent => 'إضافي';

  @override
  String get success => 'نجاح';

  @override
  String get error => 'خطأ';

  @override
  String get titleSample => 'كل أداة في مكانها';

  @override
  String get bodySample => 'عاين النصوص والألوان وعناصر التحكّم باللغتين.';

  @override
  String get actions => 'الإجراءات والنوافذ';

  @override
  String get dialog => 'فتح مربع حوار';

  @override
  String get sheet => 'عرض اللوحة';

  @override
  String get snackbar => 'عرض رسالة';

  @override
  String get message => 'هذه معاينة لرسالة قصيرة.';

  @override
  String get favorite => 'المفضلة';

  @override
  String get inputs => 'عناصر النموذج';

  @override
  String get name => 'الاسم المعروض';

  @override
  String get checked => 'تضمين التفاصيل';

  @override
  String get enabled => 'عرض المعاينة';

  @override
  String get level => 'المستوى';

  @override
  String get states => 'حالات التحميل والفراغ والخطأ';

  @override
  String get loading => 'جارٍ التحميل…';

  @override
  String get empty => 'لم يتم اختيار ملفات';

  @override
  String get problem => 'حدث خطأ ما';

  @override
  String get chooseState => 'حالة المعاينة';

  @override
  String get emptyLabel => 'فارغ';

  @override
  String get busy => 'تحميل';

  @override
  String get files => 'اختيار الملفات';

  @override
  String get chooseFile => 'اختيار ملف';

  @override
  String get fileHint => 'عاين اسم الملف وحجمه محليًا. لن يُرفع أي ملف.';

  @override
  String get fileFailed => 'تعذّرت قراءة الملف. اختر ملفًا آخر.';

  @override
  String get storageFull => 'لا توجد مساحة كافية على هذا الجهاز.';

  @override
  String get unsupported => 'نوع الملف غير مدعوم.';

  @override
  String get remove => 'إزالة التحديد';

  @override
  String bytes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString بايت';
  }

  @override
  String get processing => 'التقدّم والنتائج';

  @override
  String get sampleOnly =>
      'هذه معاينة للمكوّنات فقط. حرّك شريط التمرير لتغيير نسبة التقدّم.';

  @override
  String get progress => 'التقدّم';

  @override
  String get cancel => 'إلغاء';

  @override
  String get reset => 'إعادة ضبط';

  @override
  String get result => 'معاينة النتيجة';

  @override
  String get comparison => 'قبل وبعد';

  @override
  String get before => 'قبل';

  @override
  String get after => 'بعد';

  @override
  String get reveal => 'إظهار الأصل';

  @override
  String kilobytes(double size) {
    final intl.NumberFormat sizeNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String sizeString = sizeNumberFormat.format(size);

    return '$sizeString كيلوبايت';
  }

  @override
  String megabytes(double size) {
    final intl.NumberFormat sizeNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String sizeString = sizeNumberFormat.format(size);

    return '$sizeString ميغابايت';
  }

  @override
  String get imageCompression => 'ضغط الصورة';

  @override
  String get compressionHint => 'إنشاء نسخة JPEG بحجم أصغر';

  @override
  String get imageResize => 'تغيير أبعاد الصورة';

  @override
  String get resizeHint => 'إنشاء نسخة بأبعاد أصغر';

  @override
  String get newSize => 'الأبعاد الجديدة';

  @override
  String get widthPx => 'العرض (بكسل)';

  @override
  String get heightPx => 'الارتفاع (بكسل)';

  @override
  String sizeRange(int most) {
    final intl.NumberFormat mostNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String mostString = mostNumberFormat.format(most);

    return 'أدخل رقمًا من 1 إلى $mostString';
  }

  @override
  String dimensions(int width, int height) {
    return '$width × $height';
  }

  @override
  String get resizeInfo =>
      'تبقى نسبة الأبعاد كما هي. تُحفظ صور PNG بصيغة PNG وباقي الصور بصيغة JPEG، بحد أقصى 4,096 بكسل للضلع الأطول. تُحذف البيانات الوصفية الأصلية.';

  @override
  String get resizeAction => 'تغيير الأبعاد وحفظ';

  @override
  String get resizingPhoto => 'جارٍ تغيير الأبعاد…';

  @override
  String get choosePhoto => 'اختيار صورة';

  @override
  String get selectedPhoto => 'الصورة المختارة';

  @override
  String get changePhoto => 'تغيير الصورة';

  @override
  String get photoHelp =>
      'اختر صورة JPEG أو PNG أو HEIC إذا كان جهازك يدعمها. ستبقى الصورة الأصلية كما هي.';

  @override
  String get jpegInfo =>
      'تُحفظ الصورة بصيغة JPEG بحد أقصى 2,560 بكسل للضلع الأطول. تصبح المناطق الشفافة بيضاء وتُحذف البيانات الوصفية الأصلية.';

  @override
  String get quality => 'جودة JPEG';

  @override
  String percentValue(int value) {
    final intl.NumberFormat valueNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String valueString = valueNumberFormat.format(value);

    return '$valueString٪';
  }

  @override
  String get smaller => 'حجم أصغر';

  @override
  String get clearer => 'جودة أعلى';

  @override
  String get compressAction => 'ضغط وحفظ';

  @override
  String get encodingPhoto => 'جارٍ ضغط الصورة…';

  @override
  String get savingPhoto => 'جارٍ حفظ النسخة…';

  @override
  String get finishingPhoto => 'جارٍ تسجيل النتيجة…';

  @override
  String get cancellingPhoto => 'جارٍ إنهاء الخطوة الحالية قبل الإلغاء…';

  @override
  String get cancelledPhoto => 'أُلغيت العملية ولم تُحفظ أي نسخة.';

  @override
  String get savedInApp => 'تم الحفظ في ملفاتي';

  @override
  String savedBytes(String size) {
    return 'تم توفير $size';
  }

  @override
  String get anotherPhoto => 'اختيار صورة أخرى';

  @override
  String get shareCopy => 'مشاركة النسخة';

  @override
  String get recentCopies => 'النسخ الأخيرة';

  @override
  String get photoUnsupported =>
      'اختر صورة ثابتة بصيغة JPEG أو PNG أو HEIC مدعومة.';

  @override
  String get photoTooLarge =>
      'الذاكرة المتاحة لا تكفي لمعالجة هذه الصورة. اختر صورة أصغر.';

  @override
  String get photoBusy => 'تجري عملية أخرى حاليًا. أعد المحاولة بعد قليل.';

  @override
  String get photoNotSmaller =>
      'لم يُقلّل هذا الإعداد حجم الملف، لذا لم تُحفظ نسخة. جرّب جودة أقل أو صورة أخرى.';

  @override
  String get photoProcessFailed => 'تعذّرت معالجة الصورة. جرّب صورة أخرى.';

  @override
  String get photoShareFailed => 'تعذّر فتح هذه النسخة للمشاركة.';

  @override
  String get photoHistoryFailed => 'تعذّر تحميل النسخ الأخيرة.';

  @override
  String get photoPreview => 'معاينة الصورة';

  @override
  String get imageConvert => 'تحويل صيغة الصورة';

  @override
  String get convertHint => 'JPEG وPNG وHEIC وGIF وWebP وAVIF وSVG وBMP وTIFF';

  @override
  String get convertAction => 'تحويل وحفظ';

  @override
  String get convertingPhoto => 'جارٍ تحويل الصورة…';

  @override
  String get jpegFormat => 'JPEG';

  @override
  String get pngFormat => 'PNG';

  @override
  String get heifFormat => 'HEIF / HEIC';

  @override
  String inputFormat(String format) {
    return 'الصيغة الأصلية · $format';
  }

  @override
  String get chooseFormat => 'اختر صيغة النسخة';

  @override
  String keptDimensions(String size) {
    return 'بنفس الأبعاد · $size بكسل';
  }

  @override
  String limitedDimensions(String size) {
    return 'ستُصغّر أبعاد هذه الصورة إلى $size بكسل.';
  }

  @override
  String convertJpegInfo(String quality) {
    return 'جودة JPEG هي $quality. تتحوّل المناطق الشفافة إلى اللون الأبيض.';
  }

  @override
  String get convertPngInfo =>
      'تحافظ صيغة PNG على كل التفاصيل والشفافية، وقد يزيد حجم الملف.';

  @override
  String get convertHelp =>
      'اختر صورة من مكتبتك، أو افتح ملف SVG أو TIFF أو أي صورة أخرى من الملفات. تبقى صورتك الأصلية دون تغيير.';

  @override
  String get chooseImageFile => 'اختيار من الملفات';

  @override
  String get convertUnsupported =>
      'تعذّرت قراءة هذه الصورة. اختر ملفًا بصيغة JPEG أو PNG أو HEIC أو GIF أو WebP أو AVIF أو SVG أو BMP أو TIFF.';

  @override
  String get gifFormat => 'GIF';

  @override
  String get webpFormat => 'WebP';

  @override
  String get avifFormat => 'AVIF';

  @override
  String get svgFormat => 'SVG';

  @override
  String get bmpFormat => 'BMP';

  @override
  String get tiffFormat => 'TIFF';

  @override
  String convertHeicInfo(String quality) {
    return 'جودة HEIC هي $quality. حجم الملف صغير، لكن بعض الأجهزة والمواقع لا تفتحه. تتحوّل المناطق الشفافة إلى اللون الأبيض.';
  }

  @override
  String get convertGifInfo =>
      'تقتصر صيغة GIF على 256 لونًا، لذلك قد تبدو الصور الفوتوغرافية محبّبة. تصبح الحواف الشفافة الناعمة حادّة.';

  @override
  String get convertWebpInfo =>
      'تعطي صيغة WebP ملفًا صغيرًا بجودة عالية وتحافظ على الشفافية.';

  @override
  String get convertAvifInfo =>
      'تعطي صيغة AVIF ملفًا صغيرًا جدًا وتحافظ على الشفافية. لا تفتحها الأجهزة القديمة.';

  @override
  String get convertSvgInfo =>
      'توضع الصورة داخل ملف SVG كما هي ولا تتحوّل إلى أشكال متجهة، لذلك تظهر البكسلات عند تكبيرها.';

  @override
  String get convertBmpInfo =>
      'صيغة BMP غير مضغوطة، لذلك سيكون حجم الملف كبيرًا. تتحوّل المناطق الشفافة إلى اللون الأبيض.';

  @override
  String get convertTiffInfo =>
      'تُحفظ صيغة TIFF دون ضغط للطباعة والأرشفة، لذلك سيكون حجم الملف كبيرًا. تبقى الشفافية كما هي.';

  @override
  String get convertMetadataInfo =>
      'يُحذف الموقع وبقية البيانات الوصفية الأصلية.';

  @override
  String animationKept(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'ستبقى الحركة كاملة. عدد الإطارات: $countString.';
  }

  @override
  String animationLost(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'هذه الصورة متحركة وعدد إطاراتها $countString. سيُحفظ الإطار الأول فقط. اختر GIF أو WebP أو AVIF للحفاظ على الحركة.';
  }

  @override
  String pagesLost(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'عدد صفحات هذا الملف $countString. ستُحفظ الصفحة الأولى فقط.';
  }

  @override
  String get heicUnavailable => 'لا يستطيع هذا الجهاز حفظ ملفات HEIC.';

  @override
  String drawingDimensions(String size) {
    return 'سيُحفظ هذا الرسم بأبعاد $size بكسل.';
  }

  @override
  String get tagline => 'كل ما تحتاجه.';

  @override
  String get searchTools => 'ابحث عن أداة…';

  @override
  String get categories => 'الأقسام';

  @override
  String get viewAll => 'عرض الكل';

  @override
  String get quickTools => 'أدوات سريعة';

  @override
  String get categoryImages => 'الصور';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navTools => 'الأدوات';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String noToolsFound(String query) {
    return 'لا توجد أدوات تطابق «$query».';
  }

  @override
  String get switchToDark => 'التبديل إلى الوضع الداكن';

  @override
  String get switchToLight => 'التبديل إلى الوضع الفاتح';

  @override
  String get toolCrop => 'قص';

  @override
  String get toolCompress => 'ضغط';

  @override
  String get toolResize => 'الأبعاد';

  @override
  String get toolConvert => 'تحويل';

  @override
  String get convertShortHint => 'تغيير صيغة الصورة';

  @override
  String get imageCrop => 'قص الصورة';

  @override
  String get cropHint => 'احتفظ بالجزء الذي تحتاجه فقط';

  @override
  String get cropAction => 'قص وحفظ';

  @override
  String get croppingPhoto => 'جارٍ قص الصورة…';

  @override
  String get cropShape => 'الشكل';

  @override
  String get aspectFree => 'حر';

  @override
  String get aspectOriginal => 'الأصلي';

  @override
  String cropSize(String size) {
    return 'منطقة القص · $size بكسل';
  }

  @override
  String get resetCrop => 'إعادة الضبط';

  @override
  String get cropInfo =>
      'اسحب داخل الإطار لتحريكه، أو اسحب إحدى زواياه لتغيير حجمه. تبقى صيغة PNG كما هي، وتُحفظ بقية الصور بصيغة JPEG. تُحذف البيانات الوصفية الأصلية.';

  @override
  String get cropEditorLabel =>
      'إطار القص. اسحب داخله لتحريكه، أو اسحب إحدى زواياه لتغيير حجمه.';

  @override
  String get imageRotate => 'تدوير الصورة وقلبها';

  @override
  String get toolRotate => 'تدوير وقلب';

  @override
  String get rotateHint => 'تدوير الصورة أو قلبها أفقياً وعمودياً';

  @override
  String get rotateAction => 'حفظ نسخة';

  @override
  String get rotatingPhoto => 'جارٍ تطبيق التعديلات…';

  @override
  String get flipHorizontal => 'قلب أفقي';

  @override
  String get flipVertical => 'قلب عمودي';

  @override
  String get rotationAngle => 'ضبط زاوية التدوير';

  @override
  String get quarterTurn => 'تدوير 90° باتجاه عقارب الساعة';

  @override
  String get resetRotation => 'إعادة ضبط التدوير والقلب';

  @override
  String get rotateHelp =>
      'اسحب التدريج أو انقر على أحد جانبي المؤشر لتعديل الميل بمقدار 0.1°. تُقصّ الأطراف تلقائياً لملء الإطار.';

  @override
  String get rotateInfo =>
      'تبقى صور PNG بصيغتها وتُحفظ الصور الأخرى بصيغة JPEG. تُزال البيانات الوصفية الأصلية.';

  @override
  String get imageWatermark => 'إضافة علامة مائية';

  @override
  String get toolWatermark => 'علامة مائية';

  @override
  String get watermarkHint => 'أضف نصاً أو شعاراً إلى الصورة';

  @override
  String get watermarkAction => 'حفظ نسخة بعلامة مائية';

  @override
  String get watermarkWorking => 'جارٍ إضافة العلامة المائية…';

  @override
  String get markText => 'نص';

  @override
  String get markLogo => 'شعار';

  @override
  String get logoPick => 'اختيار شعار';

  @override
  String get logoChange => 'تغيير الشعار';

  @override
  String get markInput => 'نص العلامة المائية';

  @override
  String get markSize => 'الحجم';

  @override
  String get markOpacity => 'العتامة';

  @override
  String get markPosition => 'الموضع';

  @override
  String get markWhite => 'أبيض';

  @override
  String get markBlack => 'أسود';

  @override
  String get markHelp =>
      'تحتفظ صور PNG بالشفافية وتُحفظ الصور الأخرى بصيغة JPEG. تُزال البيانات الوصفية الأصلية.';

  @override
  String get markTopLeft => 'أعلى اليسار';

  @override
  String get markTop => 'أعلى الوسط';

  @override
  String get markTopRight => 'أعلى اليمين';

  @override
  String get markLeft => 'وسط اليسار';

  @override
  String get markCenter => 'الوسط';

  @override
  String get markRight => 'وسط اليمين';

  @override
  String get markBottomLeft => 'أسفل اليسار';

  @override
  String get markBottom => 'أسفل الوسط';

  @override
  String get markBottomRight => 'أسفل اليمين';

  @override
  String get imageBackground => 'إزالة خلفية الصورة';

  @override
  String get toolBackground => 'إزالة الخلفية';

  @override
  String get backgroundHint => 'عزل العنصر الرئيسي وحفظه بصورة PNG شفافة';

  @override
  String get backgroundAction => 'إزالة الخلفية وحفظ نسخة';

  @override
  String get backgroundWorking => 'جارٍ عزل العنصر الرئيسي…';

  @override
  String backgroundOutput(String size) {
    return 'PNG شفافة · $size بكسل';
  }

  @override
  String get backgroundHelp =>
      'تتم المعالجة على جهازك دون إنترنت. اختر صورة بعنصر رئيسي واضح. قد تضيع بعض تفاصيل الشعر والعناصر المتداخلة. الحد الأقصى للضلع الأطول ٢٥٦٠ بكسل.';

  @override
  String get backgroundResult =>
      'تُظهر المربعات المناطق الشفافة ولا تظهر في ملف PNG المحفوظ.';

  @override
  String get noSubject => 'تعذّر عزل العنصر الرئيسي. جرّب صورة بخلفية أبسط.';

  @override
  String get severalPhotos => 'معالجة عدة صور دفعة واحدة';

  @override
  String get batchWords => 'دفعة عدة صور مجموعة دفعات';

  @override
  String get batchPhotoHelp =>
      'اختر حتى 20 صورة JPEG أو PNG أو HEIC مدعومة. تُحفظ نسخة منفصلة لكل صورة، وتبقى الصور الأصلية كما هي.';

  @override
  String get choosePhotos => 'اختيار صور';

  @override
  String get addPhotos => 'إضافة صور';

  @override
  String get addImageFiles => 'إضافة من الملفات';

  @override
  String get removePhoto => 'إزالة هذه الصورة';

  @override
  String numberedPhoto(int number) {
    return 'الصورة $number';
  }

  @override
  String batchCount(int count, int limit) {
    return '$count من $limit صورة';
  }

  @override
  String batchFull(int limit) {
    return 'تتسع الدفعة لـ$limit صورة كحد أقصى.';
  }

  @override
  String batchNotAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تعذّرت إضافة $count ملفًا.',
      few: 'تعذّرت إضافة $count ملفات.',
      two: 'تعذّرت إضافة ملفين.',
      one: 'تعذّرت إضافة ملف واحد.',
    );
    return '$_temp0';
  }

  @override
  String batchLimited(int limit) {
    return 'أُضيفت أول $limit صورة فقط.';
  }

  @override
  String get clearAll => 'مسح الكل';

  @override
  String batchWorking(int index, int total) {
    return 'الصورة $index من $total…';
  }

  @override
  String get batchProcessing => 'جارٍ العمل على هذه الصورة…';

  @override
  String get batchWaiting => 'في الانتظار';

  @override
  String get batchNotProcessed => 'لم تُعالَج';

  @override
  String batchSaved(int saved, int total) {
    return 'حُفظت $saved من $total نسخة';
  }

  @override
  String get batchNoneSaved => 'لم تُحفظ أي نسخة.';

  @override
  String get shareAll => 'مشاركة كل النسخ';

  @override
  String get newBatch => 'بدء دفعة جديدة';

  @override
  String sizeChange(String before, String after) {
    return 'من $before إلى $after';
  }

  @override
  String compressBatchAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ضغط $count صورة',
      few: 'ضغط $count صور',
      two: 'ضغط صورتين',
      one: 'ضغط صورة واحدة',
    );
    return '$_temp0';
  }

  @override
  String resizeBatchAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تغيير حجم $count صورة',
      few: 'تغيير حجم $count صور',
      two: 'تغيير حجم صورتين',
      one: 'تغيير حجم صورة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get scaleBy => 'التصغير بنسبة';

  @override
  String get longestSide => 'أو تحديد أطول ضلع بـ';

  @override
  String pixels(int count) {
    return '$count بكسل';
  }

  @override
  String resizeTo(String size) {
    return 'ستصبح $size بكسل';
  }

  @override
  String get alreadySmaller => 'حجمها أصغر من ذلك أصلًا، لذا ستُتخطّى.';

  @override
  String get resizeBatchInfo =>
      'تُحفظ النسب ولا تُكبَّر الصور أبدًا. تبقى PNG بصيغة PNG وتُحفظ بقية الصور بصيغة JPEG بجودة 92. تُحذف البيانات الوصفية الأصلية.';

  @override
  String get convertBatchHelp =>
      'اختر حتى 20 صورة من مكتبتك، أو صورًا مثل SVG وTIFF من الملفات. تبقى الصور الأصلية كما هي.';

  @override
  String convertBatchAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تحويل $count صورة',
      few: 'تحويل $count صور',
      two: 'تحويل صورتين',
      one: 'تحويل صورة واحدة',
    );
    return '$_temp0';
  }

  @override
  String alreadyFormat(String format) {
    return 'بصيغة $format أصلًا، لذا ستُتخطّى.';
  }

  @override
  String get convertBatchInfo =>
      'تُتخطّى الصور التي بهذه الصيغة أصلًا. يُحذف الموقع وبقية البيانات الوصفية الأصلية.';

  @override
  String get imageMetadata => 'إزالة البيانات الوصفية';

  @override
  String get toolMetadata => 'البيانات الوصفية';

  @override
  String get metadataHint => 'احذف الموقع وبيانات الكاميرا قبل المشاركة';

  @override
  String get metadataWords =>
      'الخصوصية الموقع بيانات وصفية ميتاداتا EXIF GPS XMP IPTC';

  @override
  String get metadataHelp =>
      'اختر حتى 20 صورة. يعرض Toolix ما تحمله كل صورة، مثل موقعها، ثم يحفظ نسخًا من دونه. تبقى الصور الأصلية كما هي.';

  @override
  String metadataAction(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'الحذف من $count صورة',
      few: 'الحذف من $count صور',
      two: 'الحذف من صورتين',
      one: 'الحذف من صورة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get metadataInfo =>
      'تبقى الصورة وأبعادها وصيغتها وجودتها كما هي تمامًا لأنها لا تُعاد ترميزها. يُبقي Toolix الاتجاه وملف الألوان فقط. ما يظهر داخل الصورة نفسها لا يُحذف.';

  @override
  String metadataFound(String kinds) {
    return 'تحتوي على: $kinds';
  }

  @override
  String metadataRemoved(String kinds) {
    return 'حُذف: $kinds';
  }

  @override
  String get metadataNone => 'لا توجد بيانات وصفية لحذفها';

  @override
  String get metadataUnreadable => 'تعذّرت قراءة البيانات الوصفية لهذا الملف';

  @override
  String get metadataLocation => 'الموقع';

  @override
  String get metadataDevice => 'الجهاز والكاميرا';

  @override
  String get metadataDate => 'التواريخ';

  @override
  String get metadataAuthor => 'المؤلف والأوصاف';

  @override
  String get metadataSoftware => 'البرامج';

  @override
  String get metadataOther => 'تفاصيل أخرى';

  @override
  String get listSeparator => '، ';

  @override
  String get categoryNetwork => 'الشبكة';

  @override
  String get speedTest => 'اختبار سرعة الإنترنت';

  @override
  String get toolSpeed => 'اختبار السرعة';

  @override
  String get speedHint => 'التحميل والرفع وزمن الاستجابة والتذبذب';

  @override
  String get speedWords =>
      'سرعة الإنترنت انترنت واي فاي شبكة اتصال بنغ تحميل تنزيل رفع ميغابت';

  @override
  String get speedStart => 'ابدأ';

  @override
  String get speedStartLabel => 'ابدأ اختبار السرعة';

  @override
  String get speedAgain => 'أعد الاختبار';

  @override
  String get speedStop => 'إيقاف';

  @override
  String get speedDownload => 'التحميل';

  @override
  String get speedUpload => 'الرفع';

  @override
  String get speedPing => 'زمن الاستجابة';

  @override
  String get speedJitter => 'التذبذب';

  @override
  String get speedMbps => 'ميغابت/ث';

  @override
  String get speedMs => 'ملي ث';

  @override
  String get speedIdle => 'اضغط «ابدأ» لقياس سرعة اتصالك.';

  @override
  String get speedMeasuringPing => 'جارٍ قياس زمن الاستجابة…';

  @override
  String get speedMeasuringDownload => 'جارٍ اختبار التحميل…';

  @override
  String get speedMeasuringUpload => 'جارٍ اختبار الرفع…';

  @override
  String get speedFinished => 'اكتمل الاختبار';

  @override
  String speedServer(String location) {
    return 'Cloudflare · $location';
  }

  @override
  String get speedServerUnknown => 'Cloudflare';

  @override
  String speedReading(String label, String value, String unit) {
    return '$label: $value $unit';
  }

  @override
  String get speedUses => 'ما يناسب هذا الاتصال';

  @override
  String get speedUsesNote =>
      'دليل تقريبي مبني على المتطلبات الشائعة، وليس ضماناً.';

  @override
  String get useBrowsing => 'التصفح والبريد';

  @override
  String get useHdVideo => 'فيديو HD';

  @override
  String get useUhdVideo => 'فيديو 4K';

  @override
  String get useVideoCalls => 'مكالمات الفيديو';

  @override
  String get useGaming => 'الألعاب عبر الإنترنت';

  @override
  String get speedFits => 'مناسب';

  @override
  String get speedStruggles => 'قد يتعثّر';

  @override
  String speedDataUsed(String size) {
    return 'البيانات المستخدمة: $size';
  }

  @override
  String get speedRecent => 'الاختبارات الأخيرة';

  @override
  String speedPrivacy(String size) {
    return 'يجري الاختبار عبر الإنترنت مع Cloudflare. لا تُرسَل سوى بيانات اختبار عشوائية، وتبقى النتائج على هذا الجهاز. قد يستهلك الاختبار الواحد حتى $size على اتصال سريع.';
  }

  @override
  String get speedOffline =>
      'تعذّر الوصول إلى خادم الاختبار. تحقّق من اتصالك بالإنترنت وحاول مجدداً.';

  @override
  String get speedInterrupted =>
      'تعذّر إكمال الاختبار. انقطع الاتصال أو توقّف الخادم عن الاستجابة.';

  @override
  String get networkInfo => 'معلومات الشبكة';

  @override
  String get toolNetwork => 'معلومات الشبكة';

  @override
  String get networkHint => 'Wi-Fi وبيانات الجوال وعناوين IP';

  @override
  String get networkWords =>
      'شبكة معلومات الشبكة واي فاي wifi wi-fi راوتر موجه بيانات الجوال خلوي شريحة sim المشغل الشركة 4g 5g lte عنوان ip محلي عام ipv4 ipv6 بوابة dns الإشارة قوة الإشارة نوع الاتصال vpn';

  @override
  String get netConnection => 'الاتصال';

  @override
  String get netWifi => 'Wi-Fi';

  @override
  String get netCellular => 'بيانات الجوال';

  @override
  String get netEthernet => 'إيثرنت';

  @override
  String get netOther => 'اتصال آخر';

  @override
  String get netNone => 'غير متصل';

  @override
  String get netChecking => 'جارٍ قراءة الاتصال…';

  @override
  String get netOnline => 'الإنترنت يعمل';

  @override
  String get netNoInternet => 'لا يوجد وصول إلى الإنترنت';

  @override
  String get netVpn => 'VPN مفعّل';

  @override
  String get netMetered => 'محسوب الاستهلاك';

  @override
  String get netLowData => 'توفير البيانات مفعّل';

  @override
  String get netAddresses => 'عناوين IP';

  @override
  String get netLocalIp => 'IP المحلي';

  @override
  String get netLocalIpv6 => 'IPv6 المحلي';

  @override
  String get netVpnIp => 'عنوان VPN';

  @override
  String get netPublicIp => 'IP العام';

  @override
  String get netShowPublic => 'إظهار IP العام';

  @override
  String get netPublicNote =>
      'يسأل Cloudflare عن العنوان الذي يراه، ولا يُرسَل أي شيء آخر.';

  @override
  String get netCountry => 'الدولة';

  @override
  String get netLookingUp => 'جارٍ البحث عن IP العام…';

  @override
  String get netPublicOffline =>
      'تعذّر الوصول إلى Cloudflare. تحقّق من اتصالك بالإنترنت وحاول مجدداً.';

  @override
  String get netPublicFailed => 'لم يُرجع Cloudflare أي عنوان. حاول مجدداً.';

  @override
  String netCopy(Object label) {
    return 'نسخ $label';
  }

  @override
  String netCopied(Object label) {
    return 'تم نسخ $label';
  }

  @override
  String get netWifiName => 'اسم الشبكة';

  @override
  String get netShowName => 'إظهار الاسم';

  @override
  String get netNameWhy =>
      'لا يشارك Android وiOS اسم شبكة Wi-Fi إلا مع التطبيقات المسموح لها باستخدام الموقع. لا يقرأ Toolix موقعك ولا يحتفظ به.';

  @override
  String get netNameDenied => 'لم يُسمح بالموقع، لذا يبقى الاسم مخفياً.';

  @override
  String get netNameBlocked =>
      'الموقع متوقف لـ Toolix. اسمح به من الإعدادات لإظهار الاسم.';

  @override
  String get netNameImprecise =>
      'يحتاج الاسم إلى الموقع الدقيق. فعّل الموقع الدقيق لـ Toolix من الإعدادات.';

  @override
  String get netNameLocationOff => 'خدمات الموقع متوقفة. فعّلها لإظهار الاسم.';

  @override
  String get netNameUnavailable => 'لم يشارك النظام اسم الشبكة.';

  @override
  String get netOpenSettings => 'فتح الإعدادات';

  @override
  String get netSignal => 'الإشارة';

  @override
  String get netExcellent => 'ممتازة';

  @override
  String get netGood => 'جيدة';

  @override
  String get netFair => 'متوسطة';

  @override
  String get netWeak => 'ضعيفة';

  @override
  String netDbm(Object value) {
    return '$value dBm';
  }

  @override
  String netBars(Object count) {
    return '$count من 4 أشرطة';
  }

  @override
  String get netBand => 'النطاق';

  @override
  String netGhz(Object value) {
    return '$value غيغاهرتز';
  }

  @override
  String netChannel(Object channel) {
    return 'القناة $channel';
  }

  @override
  String get netLinkSpeed => 'سرعة الربط';

  @override
  String get netLinkNote => 'بين هذا الجهاز والموجّه، وليست سرعة الإنترنت.';

  @override
  String get netStandard => 'المعيار';

  @override
  String get netGateway => 'الموجّه';

  @override
  String get netDns => 'DNS';

  @override
  String get netNoWifi => 'غير متصل بشبكة Wi-Fi.';

  @override
  String get netCarrier => 'المشغّل';

  @override
  String get netTechnology => 'نوع الشبكة';

  @override
  String get netDataSwitch => 'مفتاح بيانات الجوال';

  @override
  String get netOn => 'مفعّل';

  @override
  String get netOff => 'متوقف';

  @override
  String get netRoaming => 'التجوال';

  @override
  String get netYes => 'نعم';

  @override
  String get netNo => 'لا';

  @override
  String get netNoSim => 'لا توجد شريحة SIM.';

  @override
  String get netNoCellular => 'لا يدعم هذا الجهاز شبكات الجوال.';

  @override
  String get netLimited => 'لا يشارك هذا النظام بعض التفاصيل مع التطبيقات.';

  @override
  String get netReadFailed => 'تعذّرت قراءة تفاصيل الشبكة.';

  @override
  String get netRefresh => 'تحديث';

  @override
  String get netPrivacy =>
      'تُقرأ كل هذه التفاصيل على هذا الجهاز ولا يُحفظ شيء. لا يُبحث عن IP العام إلا عند النقر.';

  @override
  String get dnsLookup => 'استعلام DNS';

  @override
  String get toolDns => 'استعلام DNS';

  @override
  String get dnsHint => 'سجلات A وAAAA وMX وTXT وغيرها';

  @override
  String get dnsWords =>
      'استعلام dns نطاق دومين اسم النطاق سجلات خادم الأسماء بريد عكسي nslookup dig a aaaa mx txt ns soa cname caa srv ptr';

  @override
  String get dnsField => 'النطاق أو عنوان IP';

  @override
  String get dnsType => 'نوع السجل';

  @override
  String get dnsResolver => 'الخادم';

  @override
  String get dnsLookUp => 'استعلام';

  @override
  String get dnsLooking => 'جارٍ الاستعلام…';

  @override
  String get dnsIdle =>
      'أدخل نطاقاً لعرض سجلاته. يُستعلم عن عنوان IP بشكل عكسي.';

  @override
  String get dnsEmptyName => 'أدخل نطاقاً مثل example.com أو عنوان IP.';

  @override
  String get dnsInvalidName => 'هذا ليس اسم نطاق صالحاً.';

  @override
  String get dnsLongName => 'هذا الاسم أطول مما يسمح به DNS.';

  @override
  String dnsRecords(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count سجل',
      many: '$count سجلاً',
      few: '$count سجلات',
      two: 'سجلان',
      one: 'سجل واحد',
      zero: 'لا سجلات',
    );
    return '$_temp0';
  }

  @override
  String get dnsDnssec => 'موثّق بـ DNSSEC';

  @override
  String dnsMissing(Object name) {
    return '$name غير موجود.';
  }

  @override
  String dnsEmpty(Object name, Object type) {
    return 'لا توجد سجلات $type للاسم $name.';
  }

  @override
  String dnsFailed(Object resolver) {
    return 'تعذّر على $resolver الإجابة عن هذا الاستعلام. جرّب خادماً آخر.';
  }

  @override
  String dnsRefused(Object resolver) {
    return 'رفض $resolver هذا الاستعلام.';
  }

  @override
  String dnsOffline(Object resolver) {
    return 'تعذّر الوصول إلى $resolver. تحقّق من اتصالك بالإنترنت وحاول مجدداً.';
  }

  @override
  String dnsServerError(Object resolver) {
    return 'تعذّر على Toolix قراءة الإجابة من $resolver. جرّب خادماً آخر.';
  }

  @override
  String dnsTtl(Object value) {
    return 'TTL $value';
  }

  @override
  String dnsSeconds(Object value) {
    return '$value ث';
  }

  @override
  String dnsMinutes(Object value) {
    return '$value د';
  }

  @override
  String dnsHours(Object value) {
    return '$value س';
  }

  @override
  String dnsDays(Object value) {
    return '$value ي';
  }

  @override
  String get dnsRecent => 'الأخيرة';

  @override
  String get dnsClear => 'مسح';

  @override
  String get dnsPrivacy =>
      'تمر الاستعلامات عبر HTTPS مشفّر إلى الخادم الذي تختاره، وهو يرى الاسم وعنوان IP الخاص بك. تبقى الأسماء الأخيرة على هذا الجهاز.';

  @override
  String get connectionMonitor => 'مراقبة الاتصال';

  @override
  String get toolMonitor => 'مراقبة الاتصال';

  @override
  String get monitorHint =>
      'الانقطاعات وزمن الاستجابة والفحوص الفاشلة مع الوقت';

  @override
  String get monitorWords =>
      'مراقبة الاتصال انقطاع انقطاعات فصل استقرار ثبات الشبكة زمن الاستجابة فقد الحزم سجل إنترنت';

  @override
  String get monStart => 'بدء المراقبة';

  @override
  String get monStop => 'إيقاف';

  @override
  String get monIdle =>
      'يفحص الإنترنت كل ثانيتين ما دامت هذه الشاشة مفتوحة، ويسجّل كل انقطاع.';

  @override
  String get monOnline => 'متصل';

  @override
  String get monDown => 'لا يوجد إنترنت';

  @override
  String get monChecking => 'جارٍ الفحص…';

  @override
  String get monPaused => 'متوقفة مؤقتاً ما دام Toolix في الخلفية';

  @override
  String get monStopped => 'متوقفة';

  @override
  String monFor(Object time) {
    return 'مدة المراقبة $time';
  }

  @override
  String get monLatency => 'زمن الاستجابة';

  @override
  String get monChart => 'آخر 5 دقائق';

  @override
  String monChartLabel(Object answered, Object missed) {
    return 'زمن الاستجابة في الفحوص الأخيرة: $answered ناجح و$missed فاشل';
  }

  @override
  String get monUptime => 'نسبة الاتصال';

  @override
  String get monLoss => 'الفحوص الفاشلة';

  @override
  String get monAverage => 'متوسط زمن الاستجابة';

  @override
  String get monOutages => 'الانقطاعات';

  @override
  String get monLongest => 'أطول انقطاع';

  @override
  String get monTimeline => 'السجل الزمني';

  @override
  String monEventStarted(Object connection) {
    return 'بدأت على $connection';
  }

  @override
  String monEventConnection(Object connection) {
    return 'تحوّل إلى $connection';
  }

  @override
  String get monEventLost => 'انقطع الإنترنت';

  @override
  String monEventLostReason(Object reason) {
    return 'انقطع الإنترنت: $reason';
  }

  @override
  String get monReasonOffline => 'لا يوجد اتصال';

  @override
  String get monReasonTimeout => 'لا توجد استجابة';

  @override
  String get monReasonBlocked => 'محجوب أو صفحة تسجيل دخول';

  @override
  String monEventRestored(Object duration) {
    return 'عاد الإنترنت بعد $duration';
  }

  @override
  String get monEventPaused => 'إيقاف مؤقت';

  @override
  String get monEventResumed => 'استئناف';

  @override
  String get monSessions => 'الجلسات السابقة';

  @override
  String monOutageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count انقطاع',
      many: '$count انقطاعاً',
      few: '$count انقطاعات',
      two: 'انقطاعان',
      one: 'انقطاع واحد',
      zero: 'بلا انقطاعات',
    );
    return '$_temp0';
  }

  @override
  String monUptimeShort(Object value) {
    return 'اتصال $value';
  }

  @override
  String get monClear => 'حذف الكل';

  @override
  String monPrivacy(Object size) {
    return 'أثناء المراقبة يجلب Toolix صفحة تتبّع صغيرة من Cloudflare كل ثانيتين تقريباً، بنحو $size في الساعة. تتوقف المراقبة مؤقتاً عندما يكون Toolix في الخلفية. لا يُحفظ على هذا الجهاز إلا ملخص كل جلسة.';
  }

  @override
  String get categoryPdf => 'PDF';

  @override
  String get imagesToPdf => 'تحويل الصور إلى PDF';

  @override
  String get toolImagesToPdf => 'صور إلى PDF';

  @override
  String get imagesToPdfHint => 'حوّل عدة صور إلى ملف PDF واحد';

  @override
  String imagesToPdfHelp(int limit) {
    return 'اختر حتى $limit صورة من المعرض أو الملفات. تصبح كل صورة صفحة بالترتيب الذي تحدده، وتبقى الملفات الأصلية دون تغيير.';
  }

  @override
  String get pdfWords =>
      'jpg to pdf png jpeg صور إلى pdf الى صورة صفحة صفحات مستند ملف مسح ضوئي تحويل جمع بي دي اف';

  @override
  String pdfSummary(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صفحة',
      many: '$count صفحة',
      few: '$count صفحات',
      two: 'صفحتان',
      one: 'صفحة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get pdfOrder =>
      'تظهر الصفحات بهذا الترتيب. اضغط مطولًا على صورة أو اسحب مقبضها لنقلها.';

  @override
  String pdfPage(int number) {
    return 'الصفحة $number';
  }

  @override
  String get pdfPageSize => 'حجم الصفحة';

  @override
  String get pdfFit => 'بحجم الصورة';

  @override
  String get pdfA4 => 'A4';

  @override
  String get pdfLetter => 'Letter';

  @override
  String get pdfMargin => 'هامش أبيض';

  @override
  String get pdfFitHint => 'كل صفحة بحجم صورتها، دون هامش.';

  @override
  String get pdfPaperHint =>
      'تتوسط كل صورة صفحتها وتملؤها، وتدور الصفحة لتناسب الصورة.';

  @override
  String get pdfQuality => 'جودة الصور';

  @override
  String get pdfQualityHigh => 'عالية';

  @override
  String get pdfQualityBalanced => 'متوازنة';

  @override
  String get pdfQualitySmall => 'ملف أصغر';

  @override
  String get pdfCreate => 'إنشاء PDF';

  @override
  String get pdfCreating => 'جارٍ إنشاء PDF…';

  @override
  String get pdfShare => 'مشاركة PDF';

  @override
  String get pdfNew => 'ملف PDF جديد';

  @override
  String get pdfRecent => 'ملفات PDF الأخيرة';

  @override
  String pdfPageFailed(int number) {
    return 'تعذّرت إضافة الصفحة $number.';
  }

  @override
  String get pdfFailed => 'تعذّر إنشاء ملف PDF. حاول مرة أخرى.';

  @override
  String get pdfToImages => 'تحويل الصفحات إلى صور';

  @override
  String get toolPdfToImages => 'PDF إلى صور';

  @override
  String get pdfToImagesHint => 'احفظ صفحات PDF كصور JPEG أو PNG';

  @override
  String get pdfToImagesHelp =>
      'اختر ملف PDF من الملفات، وحدّد الصفحات التي تريدها لتُحفظ كل صفحة كصورة. يبقى ملف PDF دون تغيير.';

  @override
  String get pdfToImagesWords =>
      'pdf to jpg png صور صورة صفحات صفحة تحويل استخراج تصدير بي دي اف';

  @override
  String get pdfChoose => 'اختيار ملف PDF';

  @override
  String get pdfChooseAnother => 'اختيار ملف PDF آخر';

  @override
  String get pdfImageFormat => 'صيغة الصور';

  @override
  String get pdfJpegOption => 'JPEG · ملفات أصغر';

  @override
  String get pdfPngOption => 'PNG · نص أوضح';

  @override
  String get pdfResolution => 'الدقة';

  @override
  String get pdfResScreen => 'للشاشة · 72 DPI';

  @override
  String get pdfResStandard => 'عادية · 150 DPI';

  @override
  String get pdfResHigh => 'عالية · 300 DPI';

  @override
  String pdfPixelHint(int number, String size) {
    return 'تصبح الصفحة $number بمقاس $size.';
  }

  @override
  String pdfSelected(int count, int total) {
    return '$count من $total صفحة محددة';
  }

  @override
  String get pdfSelectAll => 'تحديد الكل';

  @override
  String get pdfSelectNone => 'إلغاء التحديد';

  @override
  String pdfPageLimit(int limit) {
    return 'حتى $limit صفحة في كل مرة.';
  }

  @override
  String pdfSaveImages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'حفظ $count صورة',
      many: 'حفظ $count صورة',
      few: 'حفظ $count صور',
      two: 'حفظ صورتين',
      one: 'حفظ صورة واحدة',
    );
    return '$_temp0';
  }

  @override
  String pdfRendering(int index, int total) {
    return 'الصفحة $index من $total…';
  }

  @override
  String pdfImagesSaved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'حُفظت $count صورة في Toolix',
      many: 'حُفظت $count صورة في Toolix',
      few: 'حُفظت $count صور في Toolix',
      two: 'حُفظت صورتان في Toolix',
      one: 'حُفظت صورة واحدة في Toolix',
    );
    return '$_temp0';
  }

  @override
  String pdfImagesPartial(int saved, int total) {
    return 'حُفظت $saved من $total صورة في Toolix';
  }

  @override
  String get pdfLocked =>
      'هذا الملف محمي بكلمة مرور. أزل كلمة المرور في تطبيق آخر ثم حاول مرة أخرى.';

  @override
  String get pdfUnsupported =>
      'تعذّر فتح هذا الملف كملف PDF. ربما يكون تالفًا.';

  @override
  String get pdfEmpty => 'لا يحتوي ملف PDF هذا على صفحات.';

  @override
  String pdfRenderFailed(int number) {
    return 'تعذّر حفظ الصفحة $number كصورة.';
  }

  @override
  String get pdfPageFallback => 'معاينة الصفحة غير متاحة';

  @override
  String get pdfTooLarge =>
      'هذه الصفحة كبيرة جدًا بالنسبة للذاكرة المتاحة. اختر دقة أقل.';

  @override
  String get pdfCancelled =>
      'أُلغيت العملية. احتُفظ بالصور المحفوظة قبل الإلغاء.';

  @override
  String get mergePdf => 'دمج ملفات PDF';

  @override
  String get toolMergePdf => 'دمج PDF';

  @override
  String get mergePdfHint => 'ادمج عدة ملفات PDF في ملف واحد';

  @override
  String mergePdfHelp(int limit) {
    return 'اختر حتى $limit ملف PDF من الملفات ورتّبها. تُنسخ كل صفحة كما هي، فيبقى النص واضحًا وقابلًا للتحديد. تبقى الملفات الأصلية دون تغيير.';
  }

  @override
  String get mergePdfWords =>
      'merge pdf combine دمج جمع ضم ملفات ملف وثائق بي دي اف إشارات';

  @override
  String get pdfChooseFiles => 'اختيار ملفات PDF';

  @override
  String get pdfAddFiles => 'إضافة ملفات PDF';

  @override
  String pdfFiles(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ملف',
      many: '$count ملفًا',
      few: '$count ملفات',
      two: 'ملفان',
      one: 'ملف واحد',
    );
    return '$_temp0';
  }

  @override
  String get pdfMergeOrder =>
      'اسحب لتغيير الترتيب. يحصل كل ملف على إشارة مرجعية في الملف المدمج.';

  @override
  String get pdfMergeNeedsTwo => 'أضف ملفَّي PDF على الأقل للدمج.';

  @override
  String pdfMergeFull(int limit) {
    return 'أضفت أقصى عدد من الملفات لعملية دمج واحدة ($limit).';
  }

  @override
  String pdfMergeLimited(int limit) {
    return 'أُضيف أول $limit ملفًا فقط.';
  }

  @override
  String get removePdf => 'إزالة هذا الملف';

  @override
  String get pdfMerge => 'دمج الملفات';

  @override
  String get pdfMerging => 'جارٍ الدمج…';

  @override
  String get pdfMergeNew => 'دمج جديد';

  @override
  String pdfMergeFileFailed(int number) {
    return 'تعذّر دمج الملف $number.';
  }

  @override
  String get pdfMergeLocked =>
      'لا يمكن دمج ملفات PDF المشفّرة. احفظ نسخة غير محمية في تطبيق آخر ثم حاول مرة أخرى.';

  @override
  String pdfMergeTooBig(String size) {
    return 'لا يمكن دمج ملفات PDF الأكبر من $size.';
  }

  @override
  String get pdfMergeTooLarge =>
      'تحتاج هذه الملفات إلى ذاكرة أكثر من المتاحة. جرّب ملفات أقل أو أصغر.';

  @override
  String get pdfMergeFailed => 'تعذّر دمج الملفات.';

  @override
  String get compressPdf => 'ضغط PDF';

  @override
  String get toolCompressPdf => 'ضغط PDF';

  @override
  String get compressPdfHint => 'صغّر ملف PDF حسب محتواه';

  @override
  String get compressPdfHelp =>
      'اختر ملف PDF من الملفات. يقيس Toolix صوره وخطوطه وبنيته، ويقترح مستوى للضغط ويحفظ نسخة أصغر. يبقى النص واضحًا وقابلًا للتحديد، ويبقى الملف الأصلي دون تغيير.';

  @override
  String get compressPdfWords =>
      'compress pdf ضغط تصغير تقليل حجم تخفيف ملف بي دي اف';

  @override
  String get pdfInside => 'محتوى الملف';

  @override
  String get pdfPartImages => 'الصور';

  @override
  String get pdfPartFonts => 'الخطوط';

  @override
  String get pdfPartOther => 'النص والبنية';

  @override
  String pdfImageCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صورة',
      many: '$count صورة',
      few: '$count صور',
      two: 'صورتان',
      one: 'صورة واحدة',
      zero: 'لا توجد صور',
    );
    return '$_temp0';
  }

  @override
  String pdfSharpImages(int count, int dpi) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صورة أدق من $dpi DPI في مكان ظهورها.',
      few: '$count صور أدق من $dpi DPI في مكان ظهورها.',
      two: 'صورتان أدق من $dpi DPI في مكان ظهورهما.',
      one: 'صورة واحدة أدق من $dpi DPI في مكان ظهورها.',
    );
    return '$_temp0';
  }

  @override
  String get pdfSigned =>
      'هذا الملف موقّع رقميًا. لن تحتفظ النسخة المضغوطة بتوقيع صالح.';

  @override
  String get pdfLevel => 'مستوى الضغط';

  @override
  String get pdfLevelLossless => 'بلا فقد';

  @override
  String get pdfLevelBalanced => 'متوازن';

  @override
  String get pdfLevelStrong => 'قوي';

  @override
  String get pdfLosslessInfo =>
      'تحتفظ كل صورة بكل بكسلاتها. تُرتَّب البيانات بإحكام أكبر، وتُحذف الكائنات غير المستخدمة والصور المصغّرة للصفحات وبيانات برامج التحرير الخاصة.';

  @override
  String pdfBalancedInfo(int dpi) {
    return 'تحتفظ الصور بدقة حتى $dpi DPI في مكان ظهورها وتُحفظ بصيغة JPEG. مناسب للشاشات والطباعة اليومية. يبقى النص والرسوم واضحة.';
  }

  @override
  String pdfStrongInfo(int dpi) {
    return 'تحتفظ الصور بدقة حتى $dpi DPI مع ضغط JPEG أقوى. أصغر ملف، للمشاركة والقراءة على الشاشات. يبقى النص والرسوم واضحة.';
  }

  @override
  String pdfRecommended(String level) {
    return 'المستوى المقترح لهذا الملف: $level';
  }

  @override
  String get pdfCompress => 'ضغط PDF';

  @override
  String get pdfCompressing => 'جارٍ الضغط…';

  @override
  String pdfCompressSaved(String percent, String size) {
    return 'أصغر بنسبة $percent من الأصل ($size)';
  }

  @override
  String get pdfCompressNew => 'ضغط ملف PDF آخر';

  @override
  String get pdfCompressNotSmaller =>
      'هذا الملف مضغوط أصلًا في هذا المستوى، لذلك لم تُحفظ أي نسخة.';

  @override
  String get pdfTryStronger => 'جرّب مستوى أقوى.';

  @override
  String get pdfCompressLocked =>
      'لا يمكن ضغط ملفات PDF المشفّرة. احفظ نسخة غير محمية في تطبيق آخر ثم حاول مرة أخرى.';

  @override
  String pdfCompressTooBig(String size) {
    return 'لا يمكن ضغط ملفات PDF الأكبر من $size.';
  }

  @override
  String get pdfCompressTooLarge =>
      'يحتاج هذا الملف إلى ذاكرة أكثر من المتاحة.';

  @override
  String get pdfCompressFailed => 'تعذّر ضغط الملف.';

  @override
  String get reorderPdf => 'ترتيب صفحات PDF';

  @override
  String get toolReorderPdf => 'ترتيب صفحات PDF';

  @override
  String get reorderPdfHint => 'انقل الصفحات ودوّرها واحذفها';

  @override
  String get reorderPdfHelp =>
      'اختر ملف PDF من الملفات. اسحب الصفحات إلى ترتيب جديد، أو دوّرها أو احذفها، ثم احفظ نسخة جديدة. يبقى النص والروابط والفهرس، ويبقى الملف الأصلي دون تغيير.';

  @override
  String get reorderPdfWords =>
      'reorder pdf ترتيب إعادة ترتيب صفحات نقل تدوير حذف صفحة تنظيم بي دي اف';

  @override
  String pdfReorderKept(int count, int total) {
    return '$count من $total صفحة';
  }

  @override
  String get pdfReverse => 'عكس';

  @override
  String get pdfReset => 'استعادة';

  @override
  String get pdfReorderTip =>
      'اضغط مطولًا على صفحة واسحبها لنقلها. اضغط على صفحة لتدويرها أو نقلها أو حذفها.';

  @override
  String get pdfTurnLeft => 'تدوير لليسار';

  @override
  String get pdfTurnRight => 'تدوير لليمين';

  @override
  String get pdfMoveFirst => 'نقل إلى البداية';

  @override
  String get pdfMoveEarlier => 'نقل للخلف صفحة';

  @override
  String get pdfMoveLater => 'نقل للأمام صفحة';

  @override
  String get pdfMoveLast => 'نقل إلى النهاية';

  @override
  String get pdfDeletePage => 'حذف الصفحة';

  @override
  String get pdfLastPage => 'لا يمكن حذف الصفحة الأخيرة';

  @override
  String pdfPageWas(int number) {
    return 'كانت الصفحة $number';
  }

  @override
  String pdfPageTurned(int degrees) {
    return 'مدوّرة $degrees°';
  }

  @override
  String pdfPageMoved(int position, int page) {
    return '$position · كانت $page';
  }

  @override
  String get pdfReorderSave => 'حفظ ملف PDF جديد';

  @override
  String get pdfReorderSaving => 'جارٍ كتابة الصفحات…';

  @override
  String get pdfReorderUnchanged =>
      'انقل صفحة أو دوّرها أو احذفها لحفظ نسخة جديدة.';

  @override
  String get pdfReorderNew => 'ترتيب ملف PDF آخر';

  @override
  String get pdfReorderSigned =>
      'هذا الملف موقّع رقميًا. لن تحتفظ النسخة الجديدة بتوقيع صالح.';

  @override
  String get pdfReorderLocked =>
      'لا يمكن ترتيب ملفات PDF المشفّرة. احفظ نسخة غير محمية في تطبيق آخر ثم حاول مرة أخرى.';

  @override
  String pdfReorderTooBig(String size) {
    return 'لا يمكن ترتيب ملفات PDF الأكبر من $size.';
  }

  @override
  String pdfReorderTooMany(int count) {
    return 'لا يمكن ترتيب ملفات PDF التي تزيد على $count صفحة.';
  }

  @override
  String get pdfReorderTooLarge => 'يحتاج هذا الملف إلى ذاكرة أكثر من المتاحة.';

  @override
  String get pdfReorderFailed => 'تعذّر حفظ ملف PDF الجديد.';

  @override
  String get extractPdf => 'استخراج صفحات';

  @override
  String get toolExtractPdf => 'استخراج صفحات';

  @override
  String get extractPdfHint => 'احفظ صفحات محددة في ملف PDF جديد';

  @override
  String get extractPdfHelp =>
      'اختر ملف PDF من الملفات. اضغط على الصفحات التي تريدها أو اكتب أرقامها، مثل 1-3, 7، ثم احفظها في ملف PDF جديد. يبقى النص والروابط والفهرس لتلك الصفحات، ويبقى الملف الأصلي دون تغيير.';

  @override
  String get extractPdfWords =>
      'extract split pdf استخراج صفحات محددة تقسيم فصل اقتطاع جزء نطاق اختيار حفظ بي دي اف';

  @override
  String get pdfExtractRanges => 'الصفحات، مثل 1-3, 7';

  @override
  String get pdfExtractTip =>
      'اضغط على الصفحات لاختيارها، أو اكتب أرقام الصفحات ونطاقاتها.';

  @override
  String get pdfExtractInvalid => 'اكتب أرقام صفحات ونطاقات، مثل 1-3, 7.';

  @override
  String pdfExtractOutOfRange(int count) {
    return 'صفحات هذا الملف من 1 إلى $count.';
  }

  @override
  String get pdfExtractNone => 'اختر الصفحات التي تريد الاحتفاظ بها.';

  @override
  String get pdfExtractEvery =>
      'كل الصفحات مختارة. اترك بعضها لاستخراج الباقي.';

  @override
  String get pdfExtractSave => 'استخراج الصفحات';

  @override
  String get pdfExtractNew => 'الاستخراج من ملف PDF آخر';

  @override
  String get pdfExtractLocked =>
      'لا يمكن استخراج صفحات من ملفات PDF المشفّرة. احفظ نسخة غير محمية في تطبيق آخر ثم حاول مرة أخرى.';

  @override
  String pdfExtractTooBig(String size) {
    return 'لا يمكن استخراج صفحات من ملفات PDF الأكبر من $size.';
  }

  @override
  String pdfExtractTooMany(int count) {
    return 'لا يمكن استخراج صفحات من ملفات PDF التي تزيد على $count صفحة.';
  }

  @override
  String get protectPdf => 'حماية PDF بكلمة مرور';

  @override
  String get toolProtectPdf => 'حماية PDF';

  @override
  String get protectPdfHint => 'أضف كلمة مرور لفتح ملف PDF';

  @override
  String get protectPdfHelp =>
      'اختر ملف PDF من الملفات وحدّد كلمة مرور. يحفظ Toolix نسخة مشفّرة بمعيار AES-256 لا تُفتح إلا بهذه الكلمة. تبقى الصفحات والنص والروابط والفهرس، ويبقى الملف الأصلي دون تغيير.';

  @override
  String get protectPdfWords =>
      'protect password lock encrypt pdf حماية كلمة مرور سر سرية قفل تشفير تأمين بي دي اف';

  @override
  String get pdfPassword => 'كلمة المرور';

  @override
  String get pdfPasswordConfirm => 'أعد كتابة كلمة المرور';

  @override
  String get pdfPasswordShow => 'إظهار كلمة المرور';

  @override
  String get pdfPasswordHide => 'إخفاء كلمة المرور';

  @override
  String pdfPasswordRules(int count) {
    return '$count أحرف على الأقل. تُحتسب الحروف بأي لغة والأرقام والرموز والمسافات.';
  }

  @override
  String pdfPasswordTooShort(int count) {
    return 'استخدم $count أحرف على الأقل.';
  }

  @override
  String get pdfPasswordTooLong => 'كلمة المرور طويلة جدًا. استخدم أحرفًا أقل.';

  @override
  String get pdfPasswordInvisible =>
      'احذف أسطر الإدخال الجديدة وعلامات الجدولة من كلمة المرور.';

  @override
  String get pdfPasswordMismatch => 'كلمتا المرور غير متطابقتين.';

  @override
  String get pdfPasswordWarning =>
      'احتفظ بكلمة المرور في مكان آمن. بدونها لا يمكن فتح النسخة المحمية، ولا يستطيع Toolix استعادتها.';

  @override
  String get pdfProtectSigned =>
      'هذا الملف موقّع رقميًا. لن تحتفظ النسخة المحمية بتوقيع صالح.';

  @override
  String get pdfProtectSave => 'حماية الملف';

  @override
  String get pdfProtectSaving => 'جارٍ تشفير الملف…';

  @override
  String get pdfProtectDone =>
      'مشفّر بمعيار AES-256، ولا يُفتح إلا بكلمة المرور.';

  @override
  String get pdfProtectNew => 'حماية ملف PDF آخر';

  @override
  String get pdfProtectLocked => 'هذا الملف محمي أو مشفّر مسبقًا.';

  @override
  String pdfProtectTooBig(String size) {
    return 'لا يمكن حماية ملفات PDF الأكبر من $size.';
  }

  @override
  String get pdfProtectFailed => 'تعذّر حفظ ملف PDF المحمي.';

  @override
  String get unlockPdf => 'إزالة كلمة مرور PDF';

  @override
  String get toolUnlockPdf => 'إزالة كلمة مرور PDF';

  @override
  String get unlockPdfHint => 'إزالة كلمة المرور من ملف PDF';

  @override
  String get unlockPdfHelp =>
      'اختر ملف PDF محميًا من الملفات واكتب كلمة مروره. يحفظ Toolix نسخة تُفتح بلا كلمة مرور وبلا قيود على الطباعة أو النسخ. تبقى الصفحات والنص والروابط والفهرس، ولا يتغيّر الملف الأصلي.';

  @override
  String get unlockPdfWords =>
      'unlock remove password decrypt unprotect pdf إزالة كلمة المرور فك الحماية فك التشفير فتح قفل القيود الصلاحيات الطباعة النسخ كلمة مرور المالك بي دي اف';

  @override
  String pdfUnlockNeedsPassword(String cipher) {
    return 'يُفتح بكلمة مرور فقط · $cipher';
  }

  @override
  String pdfUnlockRestricted(String cipher) {
    return 'يُفتح بلا كلمة مرور، مع قيود على الطباعة أو النسخ أو التعديل · $cipher';
  }

  @override
  String pdfUnlockRc4(int bits) {
    return 'RC4 ‏$bits بت';
  }

  @override
  String get pdfUnlockNoPassword =>
      'لا حاجة إلى كلمة مرور. ستُفتح النسخة في أي مكان بلا قيود على الطباعة أو النسخ أو التعديل.';

  @override
  String get pdfUnlockPasswordHint =>
      'اكتب كلمة المرور التي تفتح هذا الملف. تعمل كلمة مرور المالك أيضًا.';

  @override
  String get pdfUnlockWrong => 'كلمة المرور هذه لا تفتح الملف.';

  @override
  String get pdfUnlockSigned =>
      'هذا الملف موقّع رقميًا. لن تحتفظ النسخة غير المحمية بتوقيع صالح.';

  @override
  String get pdfUnlockSave => 'إزالة كلمة المرور';

  @override
  String get pdfUnlockSaveRestricted => 'إزالة القيود';

  @override
  String get pdfUnlockSaving => 'جارٍ فك تشفير الملف…';

  @override
  String get pdfUnlockDone => 'حُفظ بلا كلمة مرور أو قيود.';

  @override
  String get pdfUnlockNew => 'إزالة كلمة مرور ملف آخر';

  @override
  String get pdfUnlockNotProtected => 'هذا الملف غير محمي، فلا شيء لإزالته.';

  @override
  String get pdfUnlockUnsupported =>
      'هذا الملف تالف أو محمي بطريقة لا يستطيع Toolix فتحها، مثل الشهادات.';

  @override
  String pdfUnlockTooBig(String size) {
    return 'لا يمكن فك حماية ملفات PDF أكبر من $size.';
  }

  @override
  String get pdfUnlockFailed => 'تعذّر حفظ ملف PDF غير المحمي.';

  @override
  String get categoryAudio => 'الصوت';

  @override
  String get audioTrim => 'قص الصوت';

  @override
  String get audioTrimHint => 'احتفظ بجزء محدد من أغنية أو تسجيل';

  @override
  String get audioTrimWords =>
      'trim cut shorten ringtone mp3 m4a wav aac قص الملفات الصوتية اقتطاع تقصير مقطع نغمة رنين أغنية موسيقى تسجيل صوتي';

  @override
  String get audioTrimHelp =>
      'اختر ملفًا صوتيًا من الملفات، ثم حدّد الجزء الذي تريد الاحتفاظ به. يبقى الملف الأصلي دون تغيير.';

  @override
  String get audioPick => 'اختيار ملف صوتي';

  @override
  String get audioPickAnother => 'اختيار ملف آخر';

  @override
  String get audioReading => 'جارٍ قراءة الصوت…';

  @override
  String get audioPart => 'الجزء المحدد';

  @override
  String get audioStart => 'البداية';

  @override
  String get audioEnd => 'النهاية';

  @override
  String audioLength(String time) {
    return 'المدة: $time';
  }

  @override
  String get audioStartEarlier => 'تقديم البداية 0.1 ثانية';

  @override
  String get audioStartLater => 'تأخير البداية 0.1 ثانية';

  @override
  String get audioEndEarlier => 'تقديم النهاية 0.1 ثانية';

  @override
  String get audioEndLater => 'تأخير النهاية 0.1 ثانية';

  @override
  String get audioPlay => 'تشغيل هذا الجزء';

  @override
  String get audioStop => 'إيقاف';

  @override
  String get audioZoomIn => 'تكبير';

  @override
  String get audioZoomOut => 'تصغير';

  @override
  String get audioWhole => 'اسحب البداية أو النهاية لتحديد جزء.';

  @override
  String get audioTrimMp3Info =>
      'يُقص ملف MP3 دون إعادة ترميز، فلا تتغيّر الجودة. قد يختلف موضع القص حتى 0.1 ثانية.';

  @override
  String get audioTrimInfo =>
      'لا يُنسخ العنوان واسم الفنان والغلاف. أبقِ هذه الشاشة مفتوحة حتى انتهاء الحفظ.';

  @override
  String get audioTrimAction => 'حفظ هذا الجزء';

  @override
  String get audioTrimming => 'جارٍ قص الصوت…';

  @override
  String get audioTrimNew => 'قص ملف آخر';

  @override
  String get audioShare => 'مشاركة الصوت';

  @override
  String get audioRecent => 'المقاطع الصوتية الأخيرة';

  @override
  String get audioTrimFailed =>
      'تعذّر حفظ هذا الجزء. جرّب صيغة أخرى أو ملفًا آخر.';

  @override
  String get audioNoSound => 'لا يحتوي هذا الملف على صوت. اختر ملفًا آخر.';

  @override
  String get audioTooShort => 'هذا الملف أقصر من أن يُقص.';

  @override
  String get audioUnsupported =>
      'تعذّرت قراءة هذا الصوت. ربما يكون تالفًا أو محميًا أو بصيغة لا يدعمها جهازك.';

  @override
  String get audioPlayFailed => 'تعذّر تشغيل هذا الجزء.';

  @override
  String get audioReaderMissing =>
      'قارئ الصوت غير متاح في هذه النسخة. حدّث التطبيق وأعد فتحه.';

  @override
  String get audioConvert => 'تحويل صيغة الصوت';

  @override
  String get audioConvertHint =>
      'حوّل الأغاني والتسجيلات إلى MP3 أو M4A أو WAV';

  @override
  String get audioConvertWords =>
      'audio converter mp3 aac m4a wav flac محول الصوت تحويل تغيير صيغة الملفات الصوتية أغنية موسيقى تسجيل صوتي عدة ملفات';

  @override
  String audioConvertHelp(int limit) {
    return 'اختر حتى $limit ملفًا صوتيًا من الملفات. تُحفظ نسخة منفصلة لكل ملف، وتبقى الملفات الأصلية دون تغيير.';
  }

  @override
  String get audioPickMany => 'اختيار ملفات صوتية';

  @override
  String get audioAddMore => 'إضافة ملفات';

  @override
  String get audioRemove => 'إزالة هذا الملف';

  @override
  String audioCount(int count, int limit) {
    return '$count من $limit ملفًا';
  }

  @override
  String audioFull(int limit) {
    return 'يمكنك تحويل $limit ملفًا كحد أقصى في المرة الواحدة.';
  }

  @override
  String audioLimited(int limit) {
    return 'أُضيفت أول $limit ملفًا فقط.';
  }

  @override
  String audioConvertSize(String format, String size) {
    return '$format، نحو $size';
  }

  @override
  String get audioConvertMp3Info =>
      'يعمل MP3 على كل الأجهزة تقريبًا. يُعاد ترميز الصوت، فقد تنخفض الجودة قليلًا.';

  @override
  String get audioConvertM4aInfo =>
      'يحفظ M4A الصوت بترميز AAC، وجودته أفضل من MP3 بالحجم نفسه.';

  @override
  String get audioConvertWavInfo =>
      '‏WAV صوت غير مضغوط بدقة 16 بت لتطبيقات التحرير. ملفاته كبيرة، ولا تتحسّن الجودة.';

  @override
  String get audioKeepAac => 'نسخ صوت AAC دون إعادة ترميز';

  @override
  String get audioQuality => 'الجودة';

  @override
  String get audioQualitySmall => 'ملف صغير';

  @override
  String get audioQualityBalanced => 'متوازنة';

  @override
  String get audioQualityHigh => 'عالية';

  @override
  String audioQualityInfo(int rate) {
    return '‏$rate كيلوبت/ث للستيريو ونصفها للأحادي، وأقل للصوت ذي معدل العينات المنخفض.';
  }

  @override
  String get audioConvertInfo =>
      'لا يُنسخ العنوان واسم الفنان والغلاف. أبقِ هذه الشاشة مفتوحة حتى تنتهي كل الملفات.';

  @override
  String get audioConvertAction => 'تحويل وحفظ';

  @override
  String audioConverting(int index, int total) {
    return 'الملف $index من $total…';
  }

  @override
  String get audioConvertingThis => 'جارٍ التحويل…';

  @override
  String get audioNotConverted => 'لم يُحوَّل';

  @override
  String get audioConvertStopped => 'أُلغي التحويل. حُفظت النسخ التي اكتملت.';

  @override
  String get audioConvertNew => 'تحويل ملفات أخرى';

  @override
  String get audioConvertFailed => 'تعذّر تحويل هذا الملف. جرّب صيغة أخرى.';

  @override
  String get audioConvertTooLarge =>
      'هذا الصوت أطول مما تتيحه هذه الصيغة. اختر M4A.';

  @override
  String get audioConvertChannels =>
      'يدعم MP3 الصوت الأحادي والستيريو فقط. اختر M4A أو WAV لهذا الملف.';

  @override
  String get licenses => 'تراخيص البرامج المفتوحة';

  @override
  String get licensesHint =>
      'المكتبات المستخدمة في Toolix، ومنها مُرمِّز LAME لملفات MP3';

  @override
  String get audioConvertSurround => 'قد يُحفظ الصوت المحيطي بقناتين فقط.';

  @override
  String get audioMerge => 'دمج الملفات الصوتية';

  @override
  String get audioMergeHint => 'اجمع الأغاني والتسجيلات بالترتيب الذي تختاره';

  @override
  String get audioMergeWords =>
      'audio merger merge join mp3 aac m4a wav دمج الصوت جمع ضم ربط الملفات الصوتية أغاني موسيقى تسجيلات';

  @override
  String audioMergeHelp(int limit) {
    return 'اختر من ملفين إلى $limit ملفًا صوتيًا من الملفات لدمجها في ملف واحد. يمكن أن تختلف صيغها. تبقى الملفات الأصلية دون تغيير.';
  }

  @override
  String audioMergeSummary(int count, String length) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ملفًا · $length',
      few: '$count ملفات · $length',
      two: 'ملفان · $length',
      one: 'ملف واحد · $length',
    );
    return '$_temp0';
  }

  @override
  String get audioMergeOrder =>
      'تُسمع الملفات من الأعلى إلى الأسفل. اضغط مطولًا على ملف أو اسحب مقبضه لنقله.';

  @override
  String audioPosition(int index) {
    return 'الملف $index';
  }

  @override
  String audioMergeFull(int limit) {
    return 'يمكنك دمج $limit ملفًا كحد أقصى في المرة الواحدة.';
  }

  @override
  String get audioMergeNeedMore => 'أضف ملفًا آخر على الأقل للدمج.';

  @override
  String get audioGap => 'الصمت بين الملفات';

  @override
  String get audioGapNone => 'بلا صمت';

  @override
  String audioGapSeconds(num seconds) {
    final intl.NumberFormat secondsNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String secondsString = secondsNumberFormat.format(seconds);

    return '$secondsString ث';
  }

  @override
  String get audioLevel => 'توحيد مستوى الصوت';

  @override
  String get audioLevelInfo =>
      'يقرّب مستوى الملفات الهادئة والعالية دون تشويه. يستغرق الدمج وقتًا أطول.';

  @override
  String get audioMergeInfo =>
      'يُعاد ترميز الصوت. لا تُنسخ العناوين وأسماء الفنانين والأغلفة. أبقِ هذه الشاشة مفتوحة حتى انتهاء الحفظ.';

  @override
  String audioMergeSize(String size) {
    return 'حجم الملف المدمج نحو $size.';
  }

  @override
  String get audioMergeAction => 'دمج وحفظ';

  @override
  String get audioMerging => 'جارٍ دمج الصوت…';

  @override
  String get audioMergeNew => 'دمج ملفات أخرى';

  @override
  String get audioMergeFailed =>
      'تعذّر دمج هذه الملفات. جرّب صيغة أخرى أو ملفات أقل.';

  @override
  String audioMergeFileFailed(String name) {
    return 'تعذّرت قراءة «$name» حتى نهايته. أزله وحاول مرة أخرى.';
  }

  @override
  String get audioMergeTooLong =>
      'سيكون الصوت المدمج أطول من الحد المسموح. أزل بعض الملفات.';

  @override
  String get audioMergeSurround =>
      'لا يمكن دمج الصوت المحيطي. اختر ملفات أحادية أو ستيريو.';

  @override
  String get categoryDownloads => 'التنزيلات';

  @override
  String get fileDownloader => 'تنزيل الملفات المباشرة';

  @override
  String get toolFileDownloader => 'تنزيل ملف';

  @override
  String get fileDownloaderHint => 'احفظ ملفًا من رابطه المباشر';

  @override
  String get fileDownloaderWords =>
      'downloader download file link url تحميل ملفات رابط حفظ';

  @override
  String get videoDownloader => 'تنزيل الفيديوهات المصرح بها';

  @override
  String get toolVideoDownloader => 'تنزيل فيديو';

  @override
  String get videoDownloaderHint => 'احفظ الفيديوهات المسموح لك بحفظها';

  @override
  String get videoDownloaderWords =>
      'downloader download video mp4 webm تحميل فيديو مقطع رابط';

  @override
  String get dlLink => 'الرابط';

  @override
  String get dlPaste => 'لصق';

  @override
  String get dlPasteEmpty => 'لا يوجد نص للصقه.';

  @override
  String get dlCheckFile => 'فحص الرابط';

  @override
  String get dlCheckVideo => 'البحث عن الفيديوهات';

  @override
  String get dlCheckingFile => 'جارٍ فحص الرابط…';

  @override
  String get dlCheckingVideo => 'جارٍ البحث عن الفيديوهات…';

  @override
  String get dlHelpFile =>
      'الصق رابطًا مباشرًا لملف. سترى اسمه وحجمه قبل حفظ أي شيء.';

  @override
  String get dlHelpVideo =>
      'الصق رابط ملف فيديو، أو رابط صفحة تتيحه علنًا. لا يمكن حفظ الفيديوهات المحمية أو المتاحة بالبث فقط.';

  @override
  String get dlEmptyLink => 'أدخل رابطًا أو الصقه.';

  @override
  String get dlInvalidLink => 'لا يبدو هذا رابط ويب.';

  @override
  String get dlRestricted =>
      'لا يسمح هذا الموقع بحفظ محتواه، لذلك لا ينزّل Toolix منه.';

  @override
  String get dlPermission => 'أملك هذه الفيديوهات أو لدي إذن بحفظها';

  @override
  String get dlDownload => 'تنزيل';

  @override
  String dlFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'وُجد $count فيديو',
      few: 'وُجدت $count فيديوهات',
      two: 'وُجد فيديوهان',
      one: 'وُجد فيديو واحد',
    );
    return '$_temp0';
  }

  @override
  String dlDownloadNamed(String name) {
    return 'تنزيل $name';
  }

  @override
  String get dlUnknownSize => 'الحجم غير معروف';

  @override
  String get dlActive => 'قيد التنزيل';

  @override
  String get dlRecent => 'آخر التنزيلات';

  @override
  String get dlWaiting => 'بانتظار البدء…';

  @override
  String get dlRunning => 'جارٍ التنزيل…';

  @override
  String get dlPaused => 'متوقف مؤقتًا';

  @override
  String get dlRetrying => 'انقطع الاتصال. ستُعاد المحاولة قريبًا…';

  @override
  String get dlSaving => 'جارٍ الحفظ…';

  @override
  String get dlPause => 'إيقاف مؤقت';

  @override
  String get dlResume => 'استئناف';

  @override
  String get dlDismiss => 'إزالة من القائمة';

  @override
  String dlOf(String done, String total) {
    return '$done من $total';
  }

  @override
  String dlSpeed(String size) {
    return '$size/ث';
  }

  @override
  String dlLeft(String time) {
    return 'متبقٍ $time';
  }

  @override
  String get dlNoResume =>
      'لا يستطيع هذا الخادم متابعة تنزيل متوقف، لذلك لا يتوفر الإيقاف المؤقت.';

  @override
  String get dlSaveToDevice => 'حفظ في الجهاز';

  @override
  String get dlSavedToDevice => 'حُفظ الملف في المكان الذي اخترته.';

  @override
  String get dlSaveFailed => 'تعذّر حفظ هذا الملف في الجهاز.';

  @override
  String get dlShare => 'مشاركة الملف';

  @override
  String get dlPrivacy =>
      'يتصل جهازك بموقع الرابط مباشرة وعبر HTTPS فقط. تستمر التنزيلات عند مغادرة Toolix. نزّل فقط ما تملكه أو لديك إذن بحفظه.';

  @override
  String get dlOffline =>
      'تعذّر الوصول إلى هذا الموقع. تحقق من الرابط ومن اتصالك.';

  @override
  String get dlInsecure =>
      'لا يوفر هذا الموقع اتصال HTTPS موثوقًا، لذلك لا ينزّل Toolix منه.';

  @override
  String get dlNotFound => 'لم يعد هناك شيء في هذا الرابط.';

  @override
  String get dlDenied =>
      'رفض الموقع الطلب. قد يحتاج الرابط إلى تسجيل دخول أو تكون صلاحيته قد انتهت.';

  @override
  String get dlServer => 'واجه الموقع مشكلة. حاول لاحقًا.';

  @override
  String get dlWebPage =>
      'يفتح هذا الرابط صفحة ويب وليس ملفًا. انسخ رابط زر التنزيل الخاص بالملف.';

  @override
  String get dlNoVideo => 'لم يُعثر على ملف فيديو متاح علنًا في هذه الصفحة.';

  @override
  String get dlStreaming => 'هذا الفيديو متاح بالبث فقط، ولا يمكن حفظه.';

  @override
  String get dlNotVideo => 'لا يؤدي هذا الرابط إلى فيديو مدعوم.';

  @override
  String get dlIncomplete =>
      'لم يطابق الملف الحجم الذي أعلنه الموقع، لذلك لم يُحفظ.';

  @override
  String get dlFailed => 'لم ينجح هذا التنزيل. حاول مرة أخرى.';

  @override
  String get dlNoticeRunning => 'جارٍ التنزيل';

  @override
  String get dlNoticeComplete => 'اكتمل التنزيل';

  @override
  String get dlNoticeFailed => 'فشل التنزيل';

  @override
  String get dlNoticePaused => 'التنزيل متوقف مؤقتًا';

  @override
  String get categoryUtilities => 'أدوات مساعدة';

  @override
  String get passwordTool => 'مولّد كلمات المرور';

  @override
  String get toolPassword => 'كلمات المرور';

  @override
  String get passwordHint => 'كلمات مرور عشوائية آمنة';

  @override
  String get passwordWords =>
      'كلمة مرور كلمه سر توليد إنشاء عشوائي قوية باسورد password generator';

  @override
  String get colorTool => 'منتقي الألوان';

  @override
  String get colorHint => 'رموز HEX وRGB وHSL';

  @override
  String get colorWords => 'لون ألوان كود hex rgb hsl color picker';

  @override
  String get dateTool => 'حاسبة التاريخ';

  @override
  String get dateHint => 'الفرق بين تاريخين';

  @override
  String get dateWords =>
      'حساب فرق أيام أسابيع مدة تقويم هجري ميلادي تحويل date calculator';

  @override
  String get ageTool => 'حاسبة العمر';

  @override
  String get ageHint => 'هجري وميلادي مع يوم الولادة';

  @override
  String get ageWords => 'حساب عمر عمري ميلاد مواليد كم age calculator';

  @override
  String get uuidTool => 'مولّد UUID';

  @override
  String get uuidHint => 'إنشاء معرّفات فريدة';

  @override
  String get uuidWords => 'معرف فريد توليد uuid guid generator';

  @override
  String get pwNew => 'كلمة مرور جديدة';

  @override
  String get pwCopy => 'نسخ كلمة المرور';

  @override
  String get pwCopied => 'نُسخت كلمة المرور';

  @override
  String get pwCopyFailed => 'تعذّر نسخ كلمة المرور. حاول مرة أخرى.';

  @override
  String get pwYours => 'كلمة المرور';

  @override
  String pwLength(int count) {
    return 'الطول: $count';
  }

  @override
  String get pwLengthLabel => 'الطول';

  @override
  String get pwUpper => 'أحرف كبيرة (A–Z)';

  @override
  String get pwLower => 'أحرف صغيرة (a–z)';

  @override
  String get pwDigits => 'أرقام (0–9)';

  @override
  String get pwSymbols => 'رموز (مثل ! # %)';

  @override
  String get pwLookalikes => 'استبعاد المتشابهة مثل l و1 وO و0';

  @override
  String get pwWeak => 'ضعيفة';

  @override
  String get pwFair => 'متوسطة';

  @override
  String get pwStrong => 'قوية';

  @override
  String get pwExcellent => 'قوية جدًا';

  @override
  String pwStrength(String strength, int bits) {
    return '$strength · عشوائية بمقدار $bits بت';
  }

  @override
  String get pwLonger => 'زد الطول أو أضف أنواع أحرف.';

  @override
  String get pwPrivacy =>
      'تُنشأ على جهازك بالمولّد الآمن في النظام. لا يحفظ Toolix كلمات المرور ولا يرسلها، فاحتفظ بها في مدير كلمات مرور.';

  @override
  String get uuidV4 => 'عشوائي (v4)';

  @override
  String get uuidV7 => 'زمني (v7)';

  @override
  String get uuidV4Hint => 'عشوائي بالكامل. الخيار المعتاد.';

  @override
  String get uuidV7Hint =>
      'يُرتّب حسب وقت الإنشاء، فيناسب مفاتيح قواعد البيانات. يمكن لمن يملك المعرّف معرفة ذلك الوقت.';

  @override
  String get uuidCount => 'العدد';

  @override
  String get uuidUpper => 'أحرف كبيرة';

  @override
  String get uuidNew => 'إنشاء معرّفات جديدة';

  @override
  String get uuidCopyAll => 'نسخ الكل';

  @override
  String uuidCopied(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'نُسخ $count معرّف',
      many: 'نُسخ $count معرّفًا',
      few: 'نُسخت $count معرّفات',
      two: 'نُسخ معرّفان',
      one: 'نُسخ المعرّف',
    );
    return '$_temp0';
  }

  @override
  String get uuidLocal => 'تُنشأ على جهازك. لا يُحفظ شيء ولا يُرسل.';

  @override
  String get colorField => 'رمز اللون';

  @override
  String get colorFieldHelp =>
      'اكتب #404040 أو #444 أو rgb(64, 64, 64) أو hsl(0, 0%, 25%).';

  @override
  String get colorInvalid => 'ليس لونًا بصيغة HEX أو RGB أو HSL.';

  @override
  String get colorHueName => 'درجة اللون';

  @override
  String get colorSaturationName => 'التشبع';

  @override
  String get colorBrightnessName => 'السطوع';

  @override
  String colorNow(String code) {
    return 'اللون المختار: $code';
  }

  @override
  String get dateFrom => 'التاريخ الأول';

  @override
  String get dateTo => 'التاريخ الثاني';

  @override
  String get dateGregorian => 'ميلادي';

  @override
  String get dateHijri => 'هجري';

  @override
  String get dateDay => 'اليوم';

  @override
  String get dateMonth => 'الشهر';

  @override
  String get dateYear => 'السنة';

  @override
  String get dateToday => 'تاريخ اليوم';

  @override
  String dateYearRange(int first, int last) {
    return 'أدخل سنة من $first إلى $last.';
  }

  @override
  String get dateInclude => 'احتساب اليوم الأخير أيضًا';

  @override
  String get dateSwapped => 'التاريخ الأول هو الأحدث. الفرق نفسه في الاتجاهين.';

  @override
  String get dateDifference => 'الفرق';

  @override
  String get dateEmpty => 'أدخل التاريخين لعرض الفرق.';

  @override
  String dateYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count سنة',
      many: '$count سنة',
      few: '$count سنوات',
      two: 'سنتان',
      one: 'سنة واحدة',
    );
    return '$_temp0';
  }

  @override
  String dateMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شهر',
      many: '$count شهرًا',
      few: '$count أشهر',
      two: 'شهران',
      one: 'شهر واحد',
    );
    return '$_temp0';
  }

  @override
  String dateWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count أسبوع',
      many: '$count أسبوعًا',
      few: '$count أسابيع',
      two: 'أسبوعان',
      one: 'أسبوع واحد',
    );
    return '$_temp0';
  }

  @override
  String dateDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count يوم',
      many: '$count يومًا',
      few: '$count أيام',
      two: 'يومان',
      one: 'يوم واحد',
    );
    return '$_temp0';
  }

  @override
  String dateJoin(String first, String second) {
    return '$first و$second';
  }

  @override
  String get dateInWeeks => 'بالأسابيع';

  @override
  String dateAh(String date) {
    return '$date هـ';
  }

  @override
  String get dateHijriNote =>
      'التواريخ الهجرية حسب تقويم أم القرى، من 1300 إلى 1600 هـ. قد يختلف يومًا واحدًا عن رؤية الهلال في بلدك.';

  @override
  String get ageBirth => 'تاريخ الميلاد';

  @override
  String get ageEmpty => 'أدخل تاريخ الميلاد لعرض العمر.';

  @override
  String get ageFuture => 'هذا التاريخ في المستقبل.';

  @override
  String get ageNow => 'العمر';

  @override
  String get ageGregorian => 'العمر بالميلادي';

  @override
  String get ageHijri => 'العمر بالهجري';

  @override
  String ageBorn(String weekday) {
    return 'يوم الولادة: $weekday';
  }

  @override
  String get ageTotal => 'بالمجموع';

  @override
  String get ageNext => 'يوم الميلاد القادم';

  @override
  String get ageNextGregorian => 'بالميلادي';

  @override
  String get ageNextHijri => 'بالهجري';

  @override
  String get ageToday => 'اليوم هو يوم الميلاد!';

  @override
  String ageIn(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'بعد $count يوم',
      many: 'بعد $count يومًا',
      few: 'بعد $count أيام',
      two: 'بعد يومين',
      one: 'غدًا',
    );
    return '$_temp0';
  }

  @override
  String get ageLocal => 'يُحسب على جهازك. لا يُحفظ التاريخ.';

  @override
  String get hijriMonth1 => 'محرم';

  @override
  String get hijriMonth2 => 'صفر';

  @override
  String get hijriMonth3 => 'ربيع الأول';

  @override
  String get hijriMonth4 => 'ربيع الآخر';

  @override
  String get hijriMonth5 => 'جمادى الأولى';

  @override
  String get hijriMonth6 => 'جمادى الآخرة';

  @override
  String get hijriMonth7 => 'رجب';

  @override
  String get hijriMonth8 => 'شعبان';

  @override
  String get hijriMonth9 => 'رمضان';

  @override
  String get hijriMonth10 => 'شوال';

  @override
  String get hijriMonth11 => 'ذو القعدة';

  @override
  String get hijriMonth12 => 'ذو الحجة';

  @override
  String get categoryText => 'النصوص';

  @override
  String get imageText => 'صورة إلى نص';

  @override
  String get imageTextHint => 'انسخ الكلمات من الصورة';

  @override
  String get imageTextWords =>
      'استخراج النص من الصورة التعرف على النصوص قراءة مسح ضوئي مستند فاتورة نسخ ocr';

  @override
  String get imageTextHelp =>
      'اختر أو التقط صورة فيها نص مطبوع بالعربية أو الإنجليزية. يقرؤها Toolix على جهازك.';

  @override
  String get takePhoto => 'التقاط صورة';

  @override
  String get imageTextRead => 'قراءة النص';

  @override
  String get imageTextReading => 'جارٍ قراءة النص…';

  @override
  String get imageTextFound => 'تم العثور على نص';

  @override
  String get imageTextLabel => 'النص';

  @override
  String get imageTextCheck =>
      'راجع النص مع الصورة. قد تُقرأ الأسماء والأرقام والخطوط الصغيرة بشكل خاطئ.';

  @override
  String get imageTextCopy => 'نسخ النص';

  @override
  String get imageTextCopied => 'تم نسخ النص';

  @override
  String get imageTextShare => 'مشاركة النص';

  @override
  String get imageTextSave => 'حفظ كملف نصي';

  @override
  String get imageTextRecent => 'الملفات النصية المحفوظة';

  @override
  String get ocrNoText =>
      'لم يُعثر على نص مقروء. جرّب صورة أوضح وأقرب لنص مطبوع.';

  @override
  String get noCamera =>
      'تعذّر استخدام الكاميرا. اسمح بالوصول إليها من إعدادات النظام، أو اختر صورة بدلًا من ذلك.';

  @override
  String get speech => 'تحويل النص إلى صوت';

  @override
  String get speechHint => 'استمع إلى النص أو احفظه كملف صوتي';

  @override
  String get speechWords =>
      'نص إلى صوت قراءة النص بصوت عالٍ نطق ناطق قارئ استماع تعليق صوتي tts mp3';

  @override
  String get speechText => 'النص المراد قراءته';

  @override
  String speechCount(int count, int limit) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return '$countString من $limitString حرف';
  }

  @override
  String speechTooLong(int limit) {
    final intl.NumberFormat limitNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String limitString = limitNumberFormat.format(limit);

    return 'النص طويل جدًا. اختصره إلى $limitString حرف.';
  }

  @override
  String get speechLanguage => 'لغة الصوت';

  @override
  String get speechAutomatic => 'تلقائي';

  @override
  String speechAutomaticInfo(String language) {
    return 'حسب النص: $language';
  }

  @override
  String get speechVoice => 'الصوت';

  @override
  String speechVoiceNumber(int number) {
    final intl.NumberFormat numberNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String numberString = numberNumberFormat.format(number);

    return 'الصوت $numberString';
  }

  @override
  String get speechMismatch =>
      'قد يتجاوز هذا الصوت الكلمات العربية. اختر «تلقائي» أو صوتًا عربيًا.';

  @override
  String get speechMissing => 'لا يوجد على جهازك صوت مثبّت لهذه اللغة.';

  @override
  String get speechMissingAndroid =>
      'افتح إعدادات النطق في النظام وثبّت بيانات الصوت، ثم عُد.';

  @override
  String get speechMissingIos =>
      'أضف صوتًا من الإعدادات ← تسهيلات الاستخدام، ضمن أصوات المحتوى المنطوق، ثم عُد.';

  @override
  String get speechSettings => 'فتح إعدادات النطق';

  @override
  String get speechNoSettings =>
      'تعذّر فتح إعدادات النطق. ابحث عن «تحويل النص إلى كلام» في إعدادات النظام.';

  @override
  String get speechSpeed => 'السرعة';

  @override
  String speechSpeedValue(String speed) {
    return '‎$speed×';
  }

  @override
  String get speechPitch => 'طبقة الصوت';

  @override
  String get speechPitchLow => 'منخفضة';

  @override
  String get speechPitchNormal => 'عادية';

  @override
  String get speechPitchHigh => 'مرتفعة';

  @override
  String get speechCreate => 'استماع';

  @override
  String get speechCreating => 'جارٍ إنشاء الصوت…';

  @override
  String get speechReady => 'الصوت جاهز';

  @override
  String get speechPlay => 'تشغيل';

  @override
  String get speechPause => 'إيقاف مؤقت';

  @override
  String get speechPosition => 'الموضع';

  @override
  String get speechSave => 'حفظ الصوت';

  @override
  String get speechSaving => 'جارٍ حفظ الصوت…';

  @override
  String get speechVoicesFailed =>
      'تعذّرت قراءة الأصوات على هذا الجهاز. أعد المحاولة.';

  @override
  String get speechUnreadable =>
      'لا يستطيع هذا الصوت قراءة هذا النص. اختر صوتًا بلغة النص.';

  @override
  String get speechFailed =>
      'تعذّر إنشاء الصوت. أعد المحاولة أو اختر صوتًا آخر.';

  @override
  String get speechFailedAndroid =>
      'تعذّر على هذا الصوت قراءة النص. قد تكون بياناته ناقصة: نزّلها من جديد من إعدادات النطق، أو اختر صوتًا آخر.';

  @override
  String get speechPrivacy =>
      'الأصوات من جهازك وتعمل دون إنترنت، ولا يُرفع نصك إلى أي مكان.';

  @override
  String get transcript => 'تحويل الكلام إلى نص';

  @override
  String get transcriptHint => 'حوّل التسجيل الصوتي إلى كلمات مكتوبة';

  @override
  String get transcriptWords =>
      'كلام إلى نص صوت إلى نص تفريغ صوتي تفريغ التسجيل كتابة بالصوت إملاء ملاحظة صوتية ميكروفون stt';

  @override
  String get transcriptLanguage => 'لغة الكلام';

  @override
  String get transcriptArabic => 'العربية';

  @override
  String get transcriptEnglish => 'الإنجليزية';

  @override
  String get transcriptHelp =>
      'سجّل كلامك أو اختر ملفًا صوتيًا. يكتب Toolix الكلمات على جهازك دون رفع الصوت.';

  @override
  String get transcriptRecord => 'تسجيل';

  @override
  String get transcriptChoose => 'اختيار ملف صوتي';

  @override
  String get transcriptRecording => 'جارٍ التسجيل…';

  @override
  String get transcriptRecordingHint =>
      'تحدّث بوضوح وبالقرب من الميكروفون. مغادرة التطبيق تنهي التسجيل.';

  @override
  String get transcriptFinish => 'إيقاف وكتابة النص';

  @override
  String get transcriptYourRecording => 'تسجيلك';

  @override
  String get transcriptListening => 'جارٍ كتابة الكلمات…';

  @override
  String get transcriptStart => 'كتابة النص';

  @override
  String get transcriptAnother => 'تسجيل أو ملف آخر';

  @override
  String transcriptRetry(String language) {
    return 'اللغة غير صحيحة؟ جرّب $language';
  }

  @override
  String get transcriptCheck =>
      'راجع النص مع الصوت. كثيرًا ما تُسمع الأسماء والأرقام واللهجات بشكل خاطئ.';

  @override
  String get transcriptCancelled => 'أُلغيت العملية ولم يُحفظ أي نص.';

  @override
  String get transcriptNoSpeech =>
      'لم يُعثر على كلام واضح. تحقّق من لغة الكلام أو جرّب تسجيلًا أوضح.';

  @override
  String transcriptTooLong(int minutes) {
    return 'هذا الصوت طويل جدًا. اختر ملفًا لا يتجاوز $minutes دقيقة، أو قصّه أولًا.';
  }

  @override
  String get transcriptTooShort => 'التسجيل قصير جدًا. أعد المحاولة.';

  @override
  String get transcriptDenied =>
      'يحتاج Toolix إلى الميكروفون للتسجيل. ما زال بإمكانك اختيار ملف صوتي.';

  @override
  String get transcriptBlocked =>
      'الميكروفون متوقف لتطبيق Toolix. اسمح به من الإعدادات، أو اختر ملفًا صوتيًا.';

  @override
  String get transcriptRecordFailed =>
      'تعذّر التسجيل. ربما يستخدم تطبيق آخر الميكروفون.';

  @override
  String get transcriptFailed =>
      'تعذّرت كتابة هذا الصوت. أعد المحاولة أو اختر ملفًا آخر.';

  @override
  String get navFiles => 'ملفاتي';

  @override
  String filesSummary(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ملف · $size',
      many: '$count ملفًا · $size',
      few: '$count ملفات · $size',
      two: 'ملفان · $size',
      one: 'ملف واحد · $size',
    );
    return '$_temp0';
  }

  @override
  String get filesEmpty =>
      'لا ملفات محفوظة بعد. تظهر هنا النسخ التي تحفظها بالأدوات والملفات التي تنزّلها.';

  @override
  String get filesBrowse => 'تصفّح الأدوات';

  @override
  String get filesAll => 'الكل';

  @override
  String get filesOther => 'أخرى';

  @override
  String get filesSort => 'ترتيب';

  @override
  String get filesNewest => 'الأحدث أولًا';

  @override
  String get filesLargest => 'الأكبر أولًا';

  @override
  String get filesSelect => 'تحديد ملفات';

  @override
  String get filesSelectAll => 'تحديد الكل';

  @override
  String get filesSelectStop => 'إنهاء التحديد';

  @override
  String filesSelected(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'المحدَّد: $count',
    );
    return '$_temp0';
  }

  @override
  String get filesOpen => 'فتح';

  @override
  String get filesShare => 'مشاركة';

  @override
  String get filesDelete => 'حذف';

  @override
  String filesDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'حذف $count ملف؟',
      many: 'حذف $count ملفًا؟',
      few: 'حذف $count ملفات؟',
      two: 'حذف ملفين؟',
      one: 'حذف هذا الملف؟',
    );
    return '$_temp0';
  }

  @override
  String get filesDeleteInfo =>
      'لا يمكن التراجع عن الحذف. تبقى الملفات الأصلية والنسخ التي شاركتها أو حفظتها في مكان آخر.';

  @override
  String filesDeleted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'حُذف $count ملف.',
      many: 'حُذف $count ملفًا.',
      few: 'حُذفت $count ملفات.',
      two: 'حُذف ملفان.',
      one: 'حُذف الملف.',
    );
    return '$_temp0';
  }

  @override
  String filesDeleteFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تعذّر حذف $count ملف. أعد المحاولة.',
      many: 'تعذّر حذف $count ملفًا. أعد المحاولة.',
      few: 'تعذّر حذف $count ملفات. أعد المحاولة.',
      two: 'تعذّر حذف ملفين. أعد المحاولة.',
      one: 'تعذّر حذف ملف. أعد المحاولة.',
    );
    return '$_temp0';
  }

  @override
  String get filesNoApp =>
      'لا يوجد في هذا الجهاز ما يفتح هذا الملف. جرّب مشاركته.';

  @override
  String get filesOpenFailed => 'تعذّر فتح هذا الملف.';

  @override
  String get filesLoadFailed => 'تعذّر تحميل ملفاتك.';

  @override
  String get wordCounter => 'عدّاد الكلمات';

  @override
  String get wordCounterHint => 'عدّ الكلمات والأحرف والأسطر';

  @override
  String get wordCounterWords =>
      'عدد الكلمات عدد الأحرف عدد الحروف عدد الأسطر عداد طول النص مقال word count';

  @override
  String get countText => 'النص';

  @override
  String get countWords => 'الكلمات';

  @override
  String get countCharacters => 'الأحرف';

  @override
  String get countLines => 'الأسطر';

  @override
  String countVisible(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString دون مسافات';
  }

  @override
  String countFilled(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString فيها نص';
  }

  @override
  String get countRules =>
      'يُحسب الحرف مع حركاته حرفًا واحدًا، وكذلك الرمز التعبيري. ينتهي السطر حيث تضغط Enter، لا حيث يلتفّ على الشاشة.';

  @override
  String get countLocal => 'يجري العدّ على جهازك. لا يُحفظ النص ولا يُرسل.';

  @override
  String get linesTool => 'إزالة الأسطر المكررة';

  @override
  String get toolLines => 'الأسطر المكررة';

  @override
  String get linesHint => 'أبقِ كل سطر في القائمة مرة واحدة';

  @override
  String get linesWords =>
      'حذف الأسطر المكررة سطر مكرر تكرار قائمة بدون تكرار duplicate lines';

  @override
  String get linesCase => 'تجاهل الفرق بين A وa';

  @override
  String get linesEdges => 'تجاهل المسافات في أول السطر وآخره';

  @override
  String get linesBlank => 'إزالة الأسطر الفارغة';

  @override
  String get linesResult => 'النص دون تكرار';

  @override
  String get linesNone => 'لا توجد أسطر مكررة';

  @override
  String linesRepeated(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'المكرر المحذوف: $countString';
  }

  @override
  String linesBlankRemoved(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'الفارغ المحذوف: $countString';
  }

  @override
  String linesKept(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'الأسطر الباقية: $countString';
  }

  @override
  String get linesRules =>
      'يبقى أول سطر من الأسطر المتطابقة كما كُتب، ولا يتغير الترتيب. تبقى الأسطر الفارغة ما لم تختر إزالتها.';

  @override
  String get linesLocal => 'تجري الإزالة على جهازك. لا يُحفظ النص ولا يُرسل.';

  @override
  String get sortTool => 'ترتيب الأسطر';

  @override
  String get sortHint => 'رتّب أسطر القائمة';

  @override
  String get sortWords =>
      'ترتيب أبجدي ترتيب هجائي فرز ترتيب نص قائمة تصاعدي تنازلي ترتيب أرقام sort';

  @override
  String get sortLetters => 'حسب الحروف';

  @override
  String get sortNumbers => 'حسب الأرقام';

  @override
  String get sortLength => 'حسب الطول';

  @override
  String get sortLettersReverse => 'من الياء إلى الألف';

  @override
  String get sortNumbersReverse => 'الأكبر أولًا';

  @override
  String get sortLengthReverse => 'الأطول أولًا';

  @override
  String get sortResult => 'النص مرتّبًا';

  @override
  String sortCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'الأسطر: $countString';
  }

  @override
  String get sortRules =>
      'في الترتيب حسب الحروف تأتي الأرقام أولًا، ثم الحروف اللاتينية ثم العربية، ويسبق 2 العدد 10. يعتمد الترتيب حسب الأرقام على أول رقم في كل سطر، وتأتي الأسطر التي بلا رقم في النهاية. تُحذف الأسطر الفارغة.';

  @override
  String get sortLocal => 'يجري الترتيب على جهازك. لا يُحفظ النص ولا يُرسل.';

  @override
  String get base64Tool => 'Base64';

  @override
  String get base64Hint => 'ترميز النص إلى Base64 أو فكّ ترميزه';

  @override
  String get base64Words => 'ترميز النص فك الترميز تكويد base64 encode decode';

  @override
  String get base64Encode => 'ترميز';

  @override
  String get base64Decode => 'فكّ الترميز';

  @override
  String get base64Code => 'Base64';

  @override
  String get base64Decoded => 'النص بعد فكّ الترميز';

  @override
  String get base64Url => 'للروابط وأسماء الملفات';

  @override
  String get base64Character => 'توجد رموز لا يستخدمها Base64.';

  @override
  String get base64Damaged => 'هذا الرمز ناقص أو تغيّر.';

  @override
  String get base64NotText =>
      'هذا ترميز ملف أو نص بترميز آخر، فلا يمكن عرضه كنص.';

  @override
  String get base64Long => 'تظهر البداية فقط. النسخ يشمل النتيجة كاملة.';

  @override
  String get base64Copy => 'نسخ النتيجة';

  @override
  String get base64Copied => 'نُسخت النتيجة.';

  @override
  String get base64ThenDecode => 'فكّ ترميز هذه النتيجة';

  @override
  String get base64ThenEncode => 'ترميز هذه النتيجة';

  @override
  String get base64Open =>
      'Base64 ليس تشفيرًا. يستطيع أي شخص فكّه، فلا تستخدمه لإخفاء كلمات المرور.';

  @override
  String get base64Local => 'يجري التحويل على جهازك. لا يُحفظ شيء ولا يُرسل.';

  @override
  String get urlTool => 'ترميز الروابط';

  @override
  String get urlHint => 'ترميز النص للروابط أو فكّ ترميزه';

  @override
  String get urlWords => 'رابط روابط ترميز فك الترميز عنوان url encode decode';

  @override
  String get urlCode => 'النص المرمّز';

  @override
  String get urlWhole => 'رابط كامل';

  @override
  String get urlPlus => 'قراءة + كمسافة';

  @override
  String get urlPercent => 'يجب أن يتبع % رقمان أو حرفان من A إلى F.';

  @override
  String get urlNotText => 'الجزء المرمّز ليس نصًا بترميز UTF-8، أو أنه مقطوع.';

  @override
  String get urlRules =>
      'رمّز القيمة الواحدة كما هي. فعّل «رابط كامل» للإبقاء على رموز مثل / ? & التي تكوّن الرابط.';

  @override
  String get jsonTool => 'قارئ ومنسّق JSON';

  @override
  String get jsonHint => 'فتح وقراءة وتنسيق وفحص ملفات JSON';

  @override
  String get jsonWords =>
      'قارئ عارض فتح قراءة ملف json ملفات تنسيق json تصغير json تحقق فحص json مدقق';

  @override
  String get jsonTwo => 'مسافتان';

  @override
  String get jsonFour => '4 مسافات';

  @override
  String get jsonMinify => 'تصغير';

  @override
  String get jsonValid => 'JSON صحيح';

  @override
  String get jsonShow => 'عرض موضع الخطأ';

  @override
  String get jsonRules =>
      'لا يتغير إلا المسافات وفواصل الأسطر. تبقى الأسماء وترتيبها والأرقام والنصوص كما كُتبت.';

  @override
  String get jsonEarly => 'ينتهي قبل أن يكتمل. تنقصه قيمة أو قوس إغلاق.';

  @override
  String get jsonTrailingComma => 'احذف هذه الفاصلة، فلا شيء بعدها.';

  @override
  String get jsonMissingComma => 'تنقص فاصلة قبل هذا الموضع.';

  @override
  String get jsonMissingColon => 'تنقص النقطتان الرأسيتان بعد الاسم.';

  @override
  String get jsonQuotes =>
      'تحتاج الأسماء والنصوص إلى علامتي اقتباس مستقيمتين (\"). وحدها true وfalse وnull تُكتب دونهما.';

  @override
  String get jsonOpenText =>
      'هذا النص غير مغلق، أو فيه سطر جديد أو Tab. اكتبهما \\n و\\t.';

  @override
  String get jsonEscape =>
      'الشرطة المائلة هنا غير صحيحة. اكتب \\\\ للشرطة نفسها.';

  @override
  String get jsonNumber =>
      'هذا ليس رقمًا في JSON. لا يبدأ بـ + أو بصفر زائد، ولا ينتهي بنقطة.';

  @override
  String get jsonComment => 'لا تعليقات في JSON.';

  @override
  String get jsonBracket => 'هذا القوس لا يطابق القوس المفتوح.';

  @override
  String get jsonExtra => 'يوجد نص زائد بعد النهاية. يحتوي JSON قيمة واحدة.';

  @override
  String get jsonSign => 'هذا الرمز في غير مكانه.';

  @override
  String jsonDeep(int depth) {
    return 'التداخل عميق جدًا. يقرأ Toolix حتى $depth مستوى.';
  }

  @override
  String jsonSizes(String before, String after) {
    return 'كان $before، وأصبح $after';
  }

  @override
  String jsonProblem(int line, int column, String problem) {
    return 'السطر $line، العمود $column: $problem';
  }

  @override
  String get categoryDevice => 'الجهاز';

  @override
  String get deviceInfo => 'معلومات الجهاز';

  @override
  String get toolDevice => 'معلومات الجهاز';

  @override
  String get deviceHint => 'الطراز والشركة المصنّعة والنظام';

  @override
  String get deviceWords =>
      'معلومات الجهاز الهاتف الجوال الموديل الطراز الشركة النظام الإصدار أندرويد';

  @override
  String get deviceModel => 'الطراز';

  @override
  String get deviceCode => 'رمز الطراز';

  @override
  String get deviceMaker => 'الشركة المصنّعة';

  @override
  String get deviceSystem => 'النظام';

  @override
  String get deviceApi => 'مستوى API';

  @override
  String get devicePatch => 'تحديث الأمان';

  @override
  String get deviceBuild => 'رقم الإصدار';

  @override
  String get deviceCopy => 'نسخ المعلومات';

  @override
  String get deviceCopied => 'نُسخت المعلومات.';

  @override
  String get deviceReadFailed => 'تعذّرت قراءة هذه المعلومات.';

  @override
  String get deviceLocal => 'تُقرأ على جهازك. لا يُحفظ شيء ولا يُرسل.';

  @override
  String get batteryInfo => 'معلومات البطارية';

  @override
  String get toolBattery => 'البطارية';

  @override
  String get batteryHint => 'النسبة وحالة الشحن';

  @override
  String get batteryWords =>
      'بطارية شحن نسبة الشحن الشاحن حرارة البطارية توفير الطاقة صحة';

  @override
  String get batteryLevel => 'نسبة البطارية';

  @override
  String get batteryUnknown => 'غير معروفة';

  @override
  String get batteryCharging => 'قيد الشحن';

  @override
  String get batteryFull => 'مشحونة بالكامل';

  @override
  String get batteryUnplugged => 'غير موصولة بالكهرباء';

  @override
  String get batteryIdle => 'موصولة دون شحن';

  @override
  String get batterySource => 'مصدر الطاقة';

  @override
  String get batteryAc => 'شاحن';

  @override
  String get batteryWireless => 'لاسلكي';

  @override
  String get batteryDock => 'قاعدة شحن';

  @override
  String get batteryUntilFull => 'حتى اكتمال الشحن';

  @override
  String get batterySaver => 'توفير الطاقة';

  @override
  String get batteryOn => 'مفعّل';

  @override
  String get batteryOff => 'متوقف';

  @override
  String get batteryHealth => 'الحالة';

  @override
  String get batteryGood => 'جيدة';

  @override
  String get batteryHot => 'ساخنة جدًا';

  @override
  String get batteryCold => 'باردة جدًا';

  @override
  String get batteryDead => 'تالفة';

  @override
  String get batteryVoltage => 'الجهد مرتفع جدًا';

  @override
  String get batteryFailure => 'عطل غير معروف';

  @override
  String get batteryTemperature => 'الحرارة';

  @override
  String get batteryRounded =>
      'يعطي iOS التطبيقات نسبة تقريبية، فقد تختلف قليلًا عن شريط الحالة.';

  @override
  String get batteryMissing => 'لا يعطي هذا الجهاز نسبة البطارية.';

  @override
  String get storageInfo => 'معلومات التخزين';

  @override
  String get toolStorage => 'التخزين';

  @override
  String get storageHint => 'المساحة الكلية والمستخدمة والمتاحة';

  @override
  String get storageWords =>
      'تخزين مساحة ذاكرة الهاتف المساحة المتبقية فارغة مستخدمة متاحة سعة';

  @override
  String get storageTotal => 'الكلية';

  @override
  String get storageUsed => 'المستخدمة';

  @override
  String get storageAvailable => 'المتاحة';

  @override
  String get storageRules =>
      'تخزين الجهاز نفسه دون بطاقات الذاكرة. يُحسب النظام ضمن المستخدم. قد تختلف الأرقام قليلًا في الإعدادات.';

  @override
  String get screenInfo => 'معلومات الشاشة';

  @override
  String get toolScreen => 'الشاشة';

  @override
  String get screenHint => 'الدقة ونسبة البكسل';

  @override
  String get screenWords =>
      'شاشة دقة الشاشة بكسل كثافة معدل التحديث هرتز أبعاد';

  @override
  String get screenPixels => 'الدقة بالبكسل';

  @override
  String get screenResolution => 'الدقة';

  @override
  String get screenDrawn => 'يُرسم بدقة';

  @override
  String get screenRatio => 'نسبة البكسل';

  @override
  String get screenLogical => 'الأبعاد للتطبيقات';

  @override
  String get screenRefresh => 'أعلى معدل تحديث';

  @override
  String get screenDensity => 'الكثافة';

  @override
  String get screenRules =>
      'العرض × الارتفاع والجهاز قائم. نسبة البكسل هي عدد وحدات البكسل لكل وحدة في التطبيقات، وتتبع حجم العرض في إعدادات Android.';

  @override
  String gigabytes(double size) {
    final intl.NumberFormat sizeNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String sizeString = sizeNumberFormat.format(size);

    return '$sizeString غيغابايت';
  }

  @override
  String batteryCelsius(double degrees) {
    final intl.NumberFormat degreesNumberFormat =
        intl.NumberFormat.decimalPatternDigits(
          locale: localeName,
          decimalDigits: 1,
        );
    final String degreesString = degreesNumberFormat.format(degrees);

    return '$degreesString °C';
  }

  @override
  String batteryMinutes(int minutes) {
    return 'نحو $minutes د';
  }

  @override
  String storageFree(String size) {
    return 'المتاح $size';
  }

  @override
  String storageShare(String share) {
    return 'المستخدم $share';
  }

  @override
  String screenHertz(int rate) {
    return '$rate هرتز';
  }

  @override
  String screenDpi(int dpi) {
    return '$dpi dpi';
  }

  @override
  String batteryHours(int hours, int minutes) {
    return 'نحو $hours س $minutes د';
  }

  @override
  String get sensorInfo => 'معلومات المستشعرات';

  @override
  String get toolSensors => 'المستشعرات';

  @override
  String get sensorHint => 'مقياس التسارع والجيروسكوب مباشرة';

  @override
  String get sensorWords =>
      'مستشعرات حساسات حساس مستشعر التسارع جيروسكوب الجيروسكوب دوران حركة جاذبية ميل محاور';

  @override
  String get sensorAccelerometer => 'مقياس التسارع';

  @override
  String get sensorGyroscope => 'الجيروسكوب';

  @override
  String get sensorNoAccelerometer => 'لا يوجد مقياس تسارع في هذا الجهاز.';

  @override
  String get sensorNoGyroscope => 'لا يوجد جيروسكوب في هذا الجهاز.';

  @override
  String get sensorSilent =>
      'لا يرسل المستشعر أي قراءة. تأكد أن المستشعرات غير موقوفة في النظام.';

  @override
  String get sensorName => 'اسم المستشعر';

  @override
  String get sensorMaker => 'صانع المستشعر';

  @override
  String get sensorRange => 'المدى';

  @override
  String get sensorRules =>
      'والهاتف قائم، يتجه المحور X إلى اليمين وY إلى الأعلى وZ إلى خارج الشاشة. الرقم الكبير يجمع المحاور الثلاثة. يشعر مقياس التسارع بالجاذبية أيضًا، فيعرض نحو 9.8 م/ث² والهاتف ساكن. ويعرض الجيروسكوب سرعة دوران الهاتف حول كل محور.';

  @override
  String get compass => 'البوصلة';

  @override
  String get compassHint => 'الاتجاه من الشمال المغناطيسي';

  @override
  String get compassWords =>
      'بوصلة اتجاه الاتجاهات شمال جنوب شرق غرب الشمال المغناطيسي';

  @override
  String get compassMissing => 'لا توجد بوصلة في هذا الجهاز.';

  @override
  String get compassN => 'ش';

  @override
  String get compassE => 'ق';

  @override
  String get compassS => 'ج';

  @override
  String get compassW => 'غ';

  @override
  String get compassNorth => 'شمال';

  @override
  String get compassNorthEast => 'شمال شرق';

  @override
  String get compassEast => 'شرق';

  @override
  String get compassSouthEast => 'جنوب شرق';

  @override
  String get compassSouth => 'جنوب';

  @override
  String get compassSouthWest => 'جنوب غرب';

  @override
  String get compassWest => 'غرب';

  @override
  String get compassNorthWest => 'شمال غرب';

  @override
  String get compassAccuracy => 'الدقة';

  @override
  String get compassLow => 'منخفضة';

  @override
  String get compassMedium => 'متوسطة';

  @override
  String get compassHigh => 'عالية';

  @override
  String get compassUnknown => 'غير معروفة';

  @override
  String get compassField => 'المجال المغناطيسي';

  @override
  String get compassCalibrate =>
      'البوصلة غير دقيقة بعد. حرّك الهاتف على شكل الرقم 8 عدة مرات.';

  @override
  String get compassDisturbed =>
      'يوجد شيء مغناطيسي قريب. ابتعد عن المعادن والمغناطيس والأغطية المغناطيسية.';

  @override
  String get compassRules =>
      'تعرض الشمال المغناطيسي، وهو يختلف عن الشمال في الخرائط ببضع درجات أو أكثر بحسب المكان. أمسك الهاتف مستويًا: الاتجاه هو ما يشير إليه أعلى الشاشة.';

  @override
  String sensorAcceleration(String value) {
    return '$value م/ث²';
  }

  @override
  String sensorRotation(String value) {
    return '$value°/ث';
  }

  @override
  String compassDegrees(String value) {
    return '$value°';
  }

  @override
  String compassTesla(String value) {
    return '$value µT';
  }

  @override
  String batchPacked(int saved, int total) {
    final intl.NumberFormat savedNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String savedString = savedNumberFormat.format(saved);
    final intl.NumberFormat totalNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String totalString = totalNumberFormat.format(total);

    return 'حُفظ ملف ZIP فيه $savedString من $totalString صورة';
  }

  @override
  String get workflowTool => 'سير عمل ذكي';

  @override
  String get workflowHint => 'نفّذ عدة خطوات على الصور بضغطة واحدة';

  @override
  String get workflowWords =>
      'سير العمل أتمتة تلقائي خطوات سلسلة عمليات موقع ويب workflow zip';

  @override
  String get workflowEmpty =>
      'اجمع خطوات الصور مرة واحدة، ثم نفّذها على 20 صورة كحد أقصى بضغطة واحدة.';

  @override
  String get workflowExample => 'ابدأ من مثال الموقع';

  @override
  String get workflowExampleName => 'تجهيز الصور للموقع';

  @override
  String get workflowNew => 'سير عمل جديد';

  @override
  String get workflowEdit => 'تعديل سير العمل';

  @override
  String get workflowImport => 'فتح سير عمل مُشارَك';

  @override
  String workflowMenu(String name) {
    return 'خيارات $name';
  }

  @override
  String get workflowShare => 'مشاركة بصيغة JSON';

  @override
  String get workflowDelete => 'حذف';

  @override
  String workflowDeleteTitle(String name) {
    return 'حذف «$name»؟';
  }

  @override
  String get workflowDeleteInfo =>
      'الصور التي حفظتها به سابقًا تبقى في ملفاتي.';

  @override
  String get workflowLoadFailed => 'تعذّر فتح مسارات العمل المحفوظة.';

  @override
  String get workflowInvalid =>
      'هذا الملف ليس سير عمل من Toolix، أو أن بعض قيمه غير مدعومة.';

  @override
  String get workflowNewer =>
      'أُنشئ سير العمل هذا بإصدار أحدث من Toolix. حدّث التطبيق لاستخدامه.';

  @override
  String workflowFull(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return 'يمكنك الاحتفاظ بـ $countString مسار عمل كحد أقصى. احذف واحدًا لإضافة غيره.';
  }

  @override
  String get workflowReadFailed => 'تعذّرت قراءة الملف. حاول اختياره مجددًا.';

  @override
  String get workflowSaveFailed => 'تعذّر حفظ التغيير. حاول مجددًا.';

  @override
  String get workflowName => 'اسم سير العمل';

  @override
  String get workflowSteps => 'الخطوات';

  @override
  String get workflowOnce =>
      'تُنفَّذ كل الخطوات في ترميز واحد، فلا تنخفض جودة الصورة إلا مرة واحدة. لهذا ترتيبها ثابت.';

  @override
  String get workflowSave => 'حفظ سير العمل';

  @override
  String get workflowNeedsName => 'أدخل اسمًا.';

  @override
  String get workflowNeedsStep => 'فعّل خطوة واحدة على الأقل.';

  @override
  String workflowRange(int least, int most) {
    final intl.NumberFormat leastNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String leastString = leastNumberFormat.format(least);
    final intl.NumberFormat mostNumberFormat = intl.NumberFormat.decimalPattern(
      localeName,
    );
    final String mostString = mostNumberFormat.format(most);

    return 'أدخل رقمًا من $leastString إلى $mostString.';
  }

  @override
  String get stepResize => 'تغيير الحجم';

  @override
  String get stepMetadata => 'إزالة البيانات الوصفية';

  @override
  String get stepConvert => 'تحويل الصيغة';

  @override
  String get stepCompress => 'تحديد حجم الملف';

  @override
  String get stepZip => 'تصدير ملف ZIP';

  @override
  String get stepResizeField => 'أطول ضلع بالبكسل';

  @override
  String get stepResizeInfo => 'تبقى النسب كما هي، ولا تُكبَّر الصور الأصغر.';

  @override
  String get stepMetadataInfo =>
      'تحذف الموقع وبيانات الكاميرا والتواريخ. وتُحذف في كل الأحوال من أي صورة يتغير حجمها أو صيغتها أو تُضغط.';

  @override
  String get stepCompressField => 'أكبر حجم بالكيلوبايت';

  @override
  String get stepCompressInfo =>
      'تُخفَّض الجودة أولًا، ثم الأبعاد عند الحاجة. صور PNG وGIF لا يمكن تصغيرها إلا بالأبعاد.';

  @override
  String get stepZipInfo =>
      'يُحفظ ملف ZIP واحد بدل صور منفصلة، وتُسمّى الصور image-01 وimage-02 وهكذا.';

  @override
  String stepKilobytes(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    return '$countString كيلوبايت';
  }

  @override
  String stepResizeTo(String size) {
    return 'تغيير الحجم إلى $size';
  }

  @override
  String stepConvertTo(String format) {
    return 'التحويل إلى $format';
  }

  @override
  String stepCompressTo(String size) {
    return 'الضغط إلى $size';
  }

  @override
  String get workflowRun => 'تشغيل سير العمل';

  @override
  String get workflowRunHelp =>
      'اختر 20 صورة كحد أقصى. تبقى الصور الأصلية كما هي.';

  @override
  String get workflowNoChange => 'لا شيء لتغييره، لذا ستُتخطّى.';

  @override
  String get workflowKept => 'ستوضع في ملف ZIP كما هي';

  @override
  String get workflowCleaned => 'ستُحذف بياناتها الوصفية فقط';

  @override
  String get workflowShareZip => 'مشاركة ملف ZIP';

  @override
  String get workflowTooSmall =>
      'لا يمكن تصغير هذه الصورة إلى هذا الحد. اختر حجمًا أكبر.';

  @override
  String get jsonChooseFile => 'فتح ملف JSON';

  @override
  String get jsonFileTooLarge =>
      'حجم الملف أكبر من 1 ميغابايت. اختر ملف JSON أصغر.';

  @override
  String get jsonFileUnreadable => 'تعذّرت قراءة الملف بترميز UTF-8.';

  @override
  String get jsonFileUnsupported => 'اختر مستند JSON وليس رابطاً أو ملفاً آخر.';

  @override
  String get jsonFileEmpty => 'هذا الملف فارغ.';

  @override
  String get jsonOutputTooLarge =>
      'الناتج المنسّق كبير جداً. اعرض الأصل أو اختر التصغير.';

  @override
  String get jsonViewOriginal => 'عرض المحتوى الأصلي كاملاً';

  @override
  String get jsonViewFormatted => 'عرض JSON المنسّق كاملاً';
}
