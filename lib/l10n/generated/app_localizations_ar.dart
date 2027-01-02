// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get tagline => 'منصة واحدة. لكل حرم جامعي.';

  @override
  String get welcomeHeadline => 'حرمك الجامعي. أصدقاؤك. مساحتك.';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navAnonymous => 'مجهول';

  @override
  String get navMessages => 'الرسائل';

  @override
  String get navProfile => 'الملف الشخصي';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get devBanner => 'بيانات تطوير. لا شيء هنا حقيقي أو محفوظ.';

  @override
  String get notConfiguredTitle => 'الخادم غير مُهيأ';

  @override
  String get notConfiguredBody =>
      'هذا الإصدار غير متصل بأي خادم. راجع ملف README لخطوات الإعداد.';

  @override
  String get chooseLanguage => 'اختر لغتك';

  @override
  String get chooseLanguageHint =>
      'يغيّر هذا واجهة التطبيق. يمكنك الكتابة بأي لغة.';

  @override
  String get continueLabel => 'متابعة';

  @override
  String get signIn => 'تسجيل الدخول';

  @override
  String get signUp => 'إنشاء حساب';

  @override
  String get signOut => 'تسجيل الخروج';

  @override
  String get haveAccount => 'لديّ حساب بالفعل';

  @override
  String get needAccount => 'أنا جديد هنا';

  @override
  String get email => 'البريد الإلكتروني';

  @override
  String get password => 'كلمة المرور';

  @override
  String get displayName => 'الاسم المعروض';

  @override
  String get invalidEmail => 'أدخل بريدًا إلكترونيًا صالحًا.';

  @override
  String get passwordTooShort => 'استخدم 8 أحرف على الأقل.';

  @override
  String get fieldRequired => 'هذا الحقل مطلوب.';

  @override
  String get forgotPassword => 'هل نسيت كلمة المرور؟';

  @override
  String get forgotPasswordHelp =>
      'أدخل بريدك الإلكتروني وسنرسل إليك رابطًا لاختيار كلمة مرور جديدة.';

  @override
  String get sendResetLink => 'إرسال الرابط';

  @override
  String get resetLinkSent =>
      'إذا كان لهذا العنوان حساب، فالرابط في طريقه إليك. تحقق أيضًا من البريد غير المرغوب فيه. إذا تعذّر فتح الرابط هناك، فحدّد أولًا أن الرسالة ليست غير مرغوب فيها.';

  @override
  String get backToSignIn => 'العودة إلى تسجيل الدخول';

  @override
  String get newPasswordTitle => 'اختر كلمة مرور جديدة';

  @override
  String get newPassword => 'كلمة المرور الجديدة';

  @override
  String get repeatPassword => 'أعد إدخال كلمة المرور الجديدة';

  @override
  String get passwordsDiffer => 'كلمتا المرور غير متطابقتين.';

  @override
  String get savePassword => 'حفظ كلمة المرور';

  @override
  String get samePassword => 'اختر كلمة مرور مختلفة عن السابقة.';

  @override
  String get linkExpired =>
      'لم يعد هذا الرابط يعمل. سجّل الدخول أو اطلب رابطًا جديدًا لكلمة المرور.';

  @override
  String get confirmEmail =>
      'تحقق من بريدك الإلكتروني لتأكيد حسابك، ثم سجّل الدخول.';

  @override
  String get checkEmailTitle => 'تحقق من بريدك الإلكتروني';

  @override
  String get checkEmailBody =>
      'أرسلنا رمزًا إلى العنوان أدناه. اكتبه هنا لتأكيد حسابك.';

  @override
  String get checkEmailSpam =>
      'لم تجد الرسالة؟ ابحث في مجلد الرسائل غير المرغوب فيها. قد يستغرق وصولها بضع دقائق.';

  @override
  String get checkEmailAgain => 'إعادة الإرسال';

  @override
  String get checkEmailSent => 'أُعيد الإرسال. يعمل أحدث رمز فقط.';

  @override
  String get checkEmailCode => 'الرمز من البريد الإلكتروني';

  @override
  String get checkEmailConfirm => 'تأكيد';

  @override
  String get codeWrong =>
      'هذا الرمز غير صحيح أو قديم. تحقق منه أو اطلب رمزًا جديدًا.';

  @override
  String get checkEmailDone => 'لاحقًا';

  @override
  String get unofficialNotice =>
      'مشروع مجتمعي طلابي. ليس خدمة رسمية لجامعة شاوشينغ.';

  @override
  String get composerHint => 'ماذا يحدث في الحرم الجامعي؟';

  @override
  String get newPost => 'منشور جديد';

  @override
  String get publish => 'نشر';

  @override
  String get emptyFeed => 'لا توجد منشورات بعد. ابدأ المحادثة.';

  @override
  String get commentsTitle => 'التعليقات';

  @override
  String get commentHint => 'اكتب تعليقًا';

  @override
  String replyingTo(String name) {
    return 'ردًا على $name';
  }

  @override
  String get reply => 'رد';

  @override
  String get send => 'إرسال';

  @override
  String get cancel => 'إلغاء';

  @override
  String get emptyComments => 'لا توجد تعليقات بعد.';

  @override
  String commentCount(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString تعليق',
      many: '$countString تعليقًا',
      few: '$countString تعليقات',
      two: 'تعليقان',
      one: 'تعليق واحد',
      zero: 'لا تعليقات',
    );
    return '$_temp0';
  }

  @override
  String get upvote => 'تصويت بالموافقة';

  @override
  String get downvote => 'تصويت بالمعارضة';

  @override
  String get anonymousTitle => 'نقاشات مجهولة';

  @override
  String get anonymousHint => 'ابدأ نقاشًا مجهولًا';

  @override
  String get newDiscussion => 'نقاش جديد';

  @override
  String get anonymousNotice =>
      'لا يرى الطلاب الآخرون سوى اسم مستعار يختلف في كل نقاش. ويظل بإمكان المشرفين المخوّلين التعامل مع الإساءة. اضغط على اسم مستعار لطلب محادثة خاصة.';

  @override
  String get emptyAnonymous => 'لا توجد نقاشات بعد.';

  @override
  String get originalPoster => 'صاحب النقاش';

  @override
  String get you => 'أنت';

  @override
  String get messagesTitle => 'الرسائل';

  @override
  String get messageHint => 'اكتب رسالة';

  @override
  String get emptyConversations => 'لا توجد محادثات بعد.';

  @override
  String get emptyMessages => 'ألقِ التحية.';

  @override
  String get selectConversation => 'اختر محادثة';

  @override
  String conversationRequest(String name) {
    return 'يرغب $name في التحدث معك.';
  }

  @override
  String requestPending(String name) {
    return 'في انتظار قبول $name.';
  }

  @override
  String get accept => 'قبول';

  @override
  String get messageAuthor => 'مراسلة';

  @override
  String get friendsTitle => 'الأصدقاء المقربون';

  @override
  String get friendsIncoming => 'الطلبات الواردة';

  @override
  String get friendsOutgoing => 'الطلبات المرسلة';

  @override
  String get friendsAccepted => 'أصدقائي المقربون';

  @override
  String get friendsEmpty =>
      'لا يوجد أصدقاء مقربون أو طلبات بعد. اضغط على اسم طالب في أي منشور لإرسال طلب.';

  @override
  String get addFriend => 'إضافة كصديق مقرب';

  @override
  String friendRequestSent(String name) {
    return 'تم إرسال طلب صداقة مقربة إلى $name.';
  }

  @override
  String friendRequestFrom(String name) {
    return 'يريد $name أن تصبحا صديقين مقربين.';
  }

  @override
  String get decline => 'رفض';

  @override
  String get cancelRequest => 'إلغاء الطلب';

  @override
  String get notificationsTitle => 'الإشعارات';

  @override
  String get notificationsEmpty => 'لا جديد حتى الآن.';

  @override
  String notifyComment(String name) {
    return 'تعليق جديد من $name على منشورك.';
  }

  @override
  String notifyReply(String name) {
    return 'رد جديد من $name على تعليقك.';
  }

  @override
  String notifyLike(String name) {
    return 'تصويت إيجابي جديد من $name على منشورك.';
  }

  @override
  String notifyFriendAccepted(String name) {
    return 'أصبح $name صديقك المقرب.';
  }

  @override
  String notifyChatAccepted(String name) {
    return 'تم قبول طلب محادثتك من $name.';
  }

  @override
  String notifyMessage(String name) {
    return 'رسالة جديدة من $name.';
  }

  @override
  String get profileTitle => 'الملف الشخصي';

  @override
  String get bio => 'نبذة عني';

  @override
  String get bioEmpty => 'لا شيء هنا بعد.';

  @override
  String get editBio => 'تعديل النبذة';

  @override
  String get save => 'حفظ';

  @override
  String get settingsTitle => 'الإعدادات';

  @override
  String get language => 'اللغة';

  @override
  String get appearance => 'المظهر';

  @override
  String get themeDark => 'داكن';

  @override
  String get themeLight => 'فاتح';

  @override
  String get translationPrivacyTitle => 'حول الترجمة';

  @override
  String get translationPrivacyBody =>
      'لا يُترجم المحتوى إلا عندما يضغط أحدهم على «ترجمة». عندها يُرسل النص من خادمنا إلى خدمة الترجمة. ولا تُرسل الرسائل الخاصة إلا إلى خدمة ترجمة نديرها بأنفسنا.';

  @override
  String get translate => 'ترجمة';

  @override
  String translateTo(String language) {
    return 'ترجمة إلى $language';
  }

  @override
  String get translationPrivacyOnDevice =>
      'لا يُترجم المحتوى إلا عندما تضغط على «ترجمة». تتم الترجمة على جهازك، لذلك لا يُرسل النص إلى أي خدمة ترجمة. عند استخدام لغة لأول مرة، تُنزَّل ملفات بحجم 25 إلى 75 ميغابايت وتُحفظ في متصفحك. استخدم شبكة Wi‑Fi إن أمكن.';

  @override
  String get translatingOnDevice =>
      'جارٍ الترجمة… تستغرق المرة الأولى وقتًا أطول ريثما تُنزَّل ملفات اللغة.';

  @override
  String get translating => 'جارٍ الترجمة…';

  @override
  String translatedFrom(String language) {
    return 'مترجم من $language';
  }

  @override
  String get translatedLabel => 'مترجم';

  @override
  String get originalLabel => 'النص الأصلي';

  @override
  String get showOriginal => 'عرض النص الأصلي';

  @override
  String get seeTranslation => 'عرض الترجمة';

  @override
  String alreadyInLanguage(String language) {
    return 'النص مكتوب بالفعل بـ$language.';
  }

  @override
  String get langEn => 'الإنجليزية';

  @override
  String get langFr => 'الفرنسية';

  @override
  String get langAr => 'العربية';

  @override
  String get langZh => 'الصينية';

  @override
  String get langEs => 'الإسبانية';

  @override
  String get langPt => 'البرتغالية';

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String get more => 'خيارات أخرى';

  @override
  String get report => 'إبلاغ';

  @override
  String get reportTitle => 'لماذا تبلّغ عن هذا؟';

  @override
  String get reasonHarassment => 'مضايقة أو تهديد';

  @override
  String get reasonPrivacy => 'نشر معلومات خاصة';

  @override
  String get reasonSexual => 'محتوى جنسي أو حميمي';

  @override
  String get reasonSpam => 'رسائل مزعجة أو احتيال';

  @override
  String get reasonOther => 'سبب آخر';

  @override
  String get reportSent => 'تم إرسال البلاغ. شكرًا لك.';

  @override
  String block(String name) {
    return 'حظر $name';
  }

  @override
  String blocked(String name) {
    return 'تم حظر $name.';
  }

  @override
  String get errorNetwork => 'تعذر الوصول إلى الخادم. تحقق من اتصالك.';

  @override
  String get errorCredentials => 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';

  @override
  String get errorPermission => 'ليس لديك إذن للوصول إلى هذا.';

  @override
  String get errorRateLimited => 'طلبات كثيرة جدًا. حاول لاحقًا.';

  @override
  String get errorTranslation => 'الترجمة غير متاحة حاليًا.';

  @override
  String get errorTooLong => 'هذا النص طويل جدًا.';

  @override
  String get errorUnknown => 'حدث خطأ ما.';

  @override
  String get profileShortcuts => 'اختصارات';

  @override
  String get activityTitle => 'نشاطي';

  @override
  String get activityPosts => 'منشوراتي';

  @override
  String get activityPostsEmpty => 'لم تنشر أي شيء بعد.';

  @override
  String get activityComments => 'تعليقاتي وردودي';

  @override
  String get activityCommentsEmpty => 'لم تعلّق على أي شيء بعد.';

  @override
  String activityOnPost(String post) {
    return 'على: $post';
  }

  @override
  String get activityContextUnavailable => 'منشور لم يعد بإمكانك رؤيته';

  @override
  String get activityAnonymous => 'نشاطي المجهول';

  @override
  String get activityAnonymousPrivate =>
      'خاص بك. أنت وحدك ترى هذه القائمة، ولا تظهر في ملفك الشخصي ولا للطلاب الآخرين.';

  @override
  String get activityAnonymousEmpty => 'لم تشارك في أي نقاش مجهول بعد.';

  @override
  String get activityAnonymousThread => 'نقاش بدأتَه';

  @override
  String get activityAnonymousComment => 'تعليقك المجهول';

  @override
  String activityInDiscussion(String thread) {
    return 'في: $thread';
  }

  @override
  String voteScore(String score) {
    return 'النتيجة: $score';
  }

  @override
  String get notFound => 'الصفحة غير موجودة';

  @override
  String get askToChat => 'طلب محادثة';

  @override
  String aliasSheetInfo(String alias) {
    return 'ستبقى هوية كل منكما مخفية. لن يرى $alias إلا اسمك المستعار في هذا النقاش، وليس اسمك.';
  }

  @override
  String get aliasIsYou => 'هذا أنت.';

  @override
  String get openChat => 'فتح المحادثة';

  @override
  String aliasRequestSent(String alias) {
    return 'تم إرسال الطلب إلى $alias.';
  }

  @override
  String youAreAlias(String alias) {
    return 'أنت $alias';
  }

  @override
  String closeFriendExplain(String alias) {
    return 'إذا وافق $alias، سيرى كل منكما الاسم الحقيقي والملف الشخصي للآخر، وستصلكما إشعارات بالمنشورات الجديدة. لا يمكن إخفاء الأسماء بعد ذلك.';
  }

  @override
  String closeFriendAsked(String alias) {
    return 'طلبت من $alias أن تصبحا صديقين مقربين.';
  }

  @override
  String closeFriendRequest(String alias) {
    return 'يريد $alias أن تصبحا صديقين مقربين.';
  }

  @override
  String get notNow => 'ليس الآن';

  @override
  String aliasRevealed(String alias, String name) {
    return '$alias هو $name';
  }

  @override
  String get endChat => 'إنهاء المحادثة';

  @override
  String endChatExplain(String alias) {
    return 'ستختفي هذه المحادثة لديك، ولن يتمكن $alias من مراسلتك من هذا النقاش بعد الآن.';
  }

  @override
  String get chatEnded => 'انتهت هذه المحادثة.';

  @override
  String get alreadyFriends => 'أنتما صديقان مقربان.';

  @override
  String notifyFriendPost(String name) {
    return 'نشر $name منشورًا جديدًا.';
  }

  @override
  String get pushTitle => 'الإشعارات عندما يكون التطبيق مغلقًا';

  @override
  String get pushOn =>
      'يعرض هذا الجهاز تنبيهًا عند وصول جديد. لا يُظهر أبدًا الأسماء أو الرسائل.';

  @override
  String get pushOff =>
      'احصل على تنبيه على هذا الجهاز عندما يكتب إليك أحد، حتى لو كان Campus Connect مغلقًا. لا يُظهر أبدًا الأسماء أو الرسائل.';

  @override
  String get pushInstall =>
      'على iPhone وiPad: افتح هذا الموقع في Safari، واضغط على مشاركة، ثم إضافة إلى الشاشة الرئيسية. افتح Campus Connect من هناك وعد إلى هذه الصفحة.';

  @override
  String get pushBlocked =>
      'يحظر متصفحك إشعارات هذا الموقع. اسمح بها من إعدادات المتصفح.';

  @override
  String get pushUnsupported =>
      'لا يمكن لهذا المتصفح عرض الإشعارات عندما يكون التطبيق مغلقًا.';

  @override
  String get pushTurnOn => 'تفعيل';

  @override
  String get pushTurnOff => 'إيقاف';

  @override
  String get errorPushUnavailable =>
      'تعذّر تفعيل الإشعارات. قد تكون خدمة إشعارات المتصفح محظورة على هذه الشبكة. في بر الصين الرئيسي يحتاج Chrome عادةً إلى VPN، وقد يعمل Firefox بدونه.';

  @override
  String get copyText => 'نسخ النص';

  @override
  String get textCopied => 'تم نسخ النص.';

  @override
  String get errorGone => 'لم يعد هذا متاحًا.';

  @override
  String addPhotos(int count) {
    return 'إضافة صور ($count كحد أقصى)';
  }

  @override
  String get choosePhotos => 'اختيار صور';

  @override
  String get takePhoto => 'التقاط صورة';

  @override
  String get removePhoto => 'إزالة الصورة';

  @override
  String get photoUploading => 'جارٍ رفع الصورة';

  @override
  String get photo => 'صورة';

  @override
  String photoNumber(int number, int total) {
    return 'الصورة $number من $total';
  }

  @override
  String get photoNotice => 'تُزال بيانات الموقع والكاميرا من الصور.';

  @override
  String get photoNoticeAnonymous =>
      'تُزال بيانات الموقع والكاميرا، لكن محتوى الصورة قد يكشف هويتك.';

  @override
  String get errorPhotoUnreadable =>
      'تعذّر فتح إحدى الصور. جرّب ملف JPEG أو PNG.';

  @override
  String get typing => 'يكتب الآن…';

  @override
  String get chatTheme => 'مظهر المحادثة';

  @override
  String get chatThemeInfo => 'أنت وحدك من يراه.';

  @override
  String get chatThemeCampus => 'الحرم الجامعي';

  @override
  String get chatThemeOcean => 'المحيط';

  @override
  String get chatThemeForest => 'الغابة';

  @override
  String get chatThemeSunset => 'الغروب';

  @override
  String get chatThemeCandy => 'الحلوى';

  @override
  String get chatThemeLemon => 'الليمون';

  @override
  String get chatThemeLagoon => 'البحيرة';

  @override
  String get chatThemeNight => 'الليل';

  @override
  String get voiceMessage => 'رسالة صوتية';

  @override
  String get voiceRecord => 'تسجيل رسالة صوتية';

  @override
  String get voiceRecording => 'جارٍ التسجيل…';

  @override
  String get voiceStop => 'إيقاف التسجيل';

  @override
  String get voiceDelete => 'حذف التسجيل';

  @override
  String get voicePlay => 'تشغيل';

  @override
  String get voicePause => 'إيقاف مؤقت';

  @override
  String get voiceNoticeAnonymous => 'قد يكشف صوتك هويتك.';

  @override
  String get errorMicrophone =>
      'لا يمكن لـ Campus Connect استخدام الميكروفون. اسمح به في إعدادات المتصفح ثم حاول مرة أخرى.';

  @override
  String get errorVoiceEmpty => 'لم يُسجَّل أي صوت. حاول مرة أخرى.';

  @override
  String get errorVoiceGone => 'لم يعد هذا التسجيل متاحًا. أرسله من جديد.';

  @override
  String get errorVoiceUnplayable => 'لا يمكن تشغيل هذه الرسالة الصوتية هنا.';

  @override
  String get errorVoiceFull =>
      'لا توجد مساحة للرسائل الصوتية حاليًا. ما زال بإمكانك إرسال نص.';

  @override
  String get errorPhotoFull =>
      'لا توجد مساحة لمزيد من الصور حاليًا. ما زال بإمكانك نشر نص.';

  @override
  String get errorPhotoGone =>
      'لم تعد إحدى الصور متاحة. أزلها ثم أضفها من جديد.';

  @override
  String get newestMessages => 'أحدث الرسائل';

  @override
  String get earlierMessage => 'رسالة سابقة';

  @override
  String get edit => 'تعديل';

  @override
  String get delete => 'حذف';

  @override
  String get edited => 'معدّل';

  @override
  String get editWindow => 'يمكنك التعديل خلال 5 دقائق من النشر.';

  @override
  String get deletePostTitle => 'هل تريد حذف هذا المنشور؟';

  @override
  String get deletePostScope =>
      'ستُحذف جميع تعليقاته وردوده أيضًا. لا يمكن التراجع عن ذلك.';

  @override
  String get deleteThreadTitle => 'هل تريد حذف هذا النقاش؟';

  @override
  String get deleteThreadScope =>
      'ستُحذف جميع تعليقاته وردوده أيضًا. تبقى المحادثات الخاصة التي بدأت هنا. لا يمكن التراجع عن ذلك.';

  @override
  String get deleteCommentTitle => 'هل تريد حذف هذا التعليق؟';

  @override
  String get deleteCommentScope =>
      'تبقى ردود الآخرين تحت ملاحظة بأن التعليق حُذف. لا يمكن التراجع عن ذلك.';

  @override
  String get deletedComment => 'حُذف هذا التعليق.';

  @override
  String get discussionDeleted => 'حُذف النقاش.';

  @override
  String get errorEditExpired => 'انتهت الدقائق الخمس المتاحة للتعديل.';

  @override
  String get errorEditConflict =>
      'جرى تغيير هذا النص على جهاز آخر. أغلق هذه النافذة لرؤية أحدث نسخة.';

  @override
  String get errorUnderReview =>
      'لا يمكن حذف هذا الآن، لأنه أو أحد الردود عليه قد أُبلغ عنه. يمكنك حذفه بعد مراجعة البلاغ.';

  @override
  String get updateReady => 'يتوفر إصدار جديد.';

  @override
  String get updateNow => 'تحديث';

  @override
  String get dayToday => 'اليوم';

  @override
  String get dayYesterday => 'أمس';

  @override
  String notifyMention(String name) {
    return 'أشار إليك $name في نقاش مجهول.';
  }

  @override
  String get errorTooManyMentions =>
      'يمكنك الإشارة إلى 5 أشخاص كحد أقصى في التعليق الواحد.';

  @override
  String mentionUnknown(String names) {
    return '$names: لا أحد هنا بهذا الاسم، لذلك لن يصل إشعار لأحد.';
  }

  @override
  String get mentionSuggestions => 'أشخاص يمكنك الإشارة إليهم';

  @override
  String get stickers => 'الملصقات';

  @override
  String get sticker => 'ملصق';

  @override
  String get stickersPack => 'الحرم الجامعي';

  @override
  String get stickersMine => 'ملصقاتي';

  @override
  String get stickersEdit => 'تعديل';

  @override
  String get stickersDone => 'تم';

  @override
  String get stickersEmpty =>
      'حوّل صورك إلى ملصقات. لا يرى هذه المجموعة أحد غيرك.';

  @override
  String get stickersEmptyHere =>
      'ليست لديك ملصقات خاصة بعد. يمكنك إضافتها من الموقع.';

  @override
  String get stickerAdd => 'إضافة ملصق';

  @override
  String get stickerAdding => 'جارٍ إضافة الملصق';

  @override
  String get stickerAddTitle => 'هل تريد إضافة هذا الملصق؟';

  @override
  String get stickerAddNote =>
      'لا يرى مجموعتك أحد غيرك. يرى الآخرون الملصق عندما ترسله. تصبح الصور المتحركة ثابتة.';

  @override
  String get stickerRemove => 'إزالة الملصق';

  @override
  String get stickerRemoveTitle => 'هل تريد إزالة هذا الملصق؟';

  @override
  String get stickerRemoveNote =>
      'سيختفي من مجموعتك، وسيبقى في التعليقات التي تعرضه من قبل.';

  @override
  String get stickerTakeOff => 'عدم إرسال هذا الملصق';

  @override
  String get stickerNoticeAnonymous =>
      'قد يعرف هويتك من رأى هذا الملصق منك من قبل.';

  @override
  String get errorStickersFull => 'مجموعتك ممتلئة. أزل ملصقًا لإضافة آخر.';

  @override
  String get errorStickerGone =>
      'لم يعد هذا الملصق في مجموعتك. اختر ملصقًا آخر.';

  @override
  String get stickerHello => 'مرحبًا';

  @override
  String get stickerThanks => 'شكرًا';

  @override
  String get stickerHaha => 'ضحك';

  @override
  String get stickerLove => 'إعجاب شديد';

  @override
  String get stickerCry => 'بكاء';

  @override
  String get stickerWow => 'دهشة';

  @override
  String get stickerCheer => 'تشجيع';

  @override
  String get stickerShy => 'خجل';

  @override
  String get stickerSleepy => 'نعاس';

  @override
  String get stickerStudy => 'مذاكرة';

  @override
  String get stickerNoodles => 'أكل النودلز';

  @override
  String get stickerTea => 'شاي الفقاعات';

  @override
  String get username => 'اسم المستخدم';

  @override
  String get usernameHelp =>
      'من 3 إلى 20 حرفًا: a–z و0–9 و_، ويبدأ بحرف. لا يمكنك تغييره لاحقًا.';

  @override
  String get usernameAvailable => 'اسم المستخدم هذا متاح.';

  @override
  String get usernameTaken => 'اسم المستخدم هذا محجوز. جرّب اسمًا آخر.';

  @override
  String get usernameNotAllowed => 'لا يمكن استخدام هذا الاسم. جرّب اسمًا آخر.';

  @override
  String get usernameChecking => 'جارٍ التحقق…';

  @override
  String get usernameUnchecked =>
      'تعذّر التحقق الآن. سيُعاد التحقق عند المتابعة.';

  @override
  String get chooseUsername => 'اختر اسم المستخدم';

  @override
  String get chooseUsernameHelp =>
      'يظهر تحت اسمك مسبوقًا بعلامة @ حتى لا يخلط أحد بينك وبين شخص يحمل الاسم نفسه. تختاره مرة واحدة فقط.';

  @override
  String get editProfile => 'تعديل الملف الشخصي';

  @override
  String get avatarChoose => 'اختيار صورة';

  @override
  String get avatarRemove => 'إزالة الصورة';

  @override
  String get avatar => 'صورة الملف الشخصي';

  @override
  String get avatarNotice =>
      'يمكن لطلاب حرمك الجامعي رؤية صورتك. ولا تظهر أبدًا في النقاشات المجهولة.';

  @override
  String get usernameLocked => 'اسم المستخدم دائم ولا يمكن تغييره.';

  @override
  String get avatarNotSaved =>
      'تم حفظ اسمك، لكن لم تُحفظ الصورة. حاول مرة أخرى.';

  @override
  String get adminTitle => 'الإدارة';

  @override
  String get adminOverview => 'نظرة عامة';

  @override
  String get adminUsers => 'الحسابات';

  @override
  String get adminSignIns => 'عمليات تسجيل الدخول';

  @override
  String get adminOnline => 'المستخدمون النشطون';

  @override
  String get adminNow => 'الآن';

  @override
  String get adminRecent => 'خلال آخر 15 دقيقة';

  @override
  String get adminRefresh => 'تحديث';

  @override
  String get adminTotal => 'الحسابات المسجلة';

  @override
  String get adminNew => 'الحسابات الجديدة';

  @override
  String get adminSignedIn => 'الحسابات التي سجلت الدخول';

  @override
  String adminPeriod(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'آخر $days يومًا',
      few: 'آخر $days أيام',
    );
    return '$_temp0';
  }

  @override
  String get adminSearch => 'البحث بالبريد الإلكتروني أو اسم المستخدم';

  @override
  String get adminCreated => 'تاريخ الإنشاء';

  @override
  String get adminLastSignIn => 'آخر تسجيل دخول';

  @override
  String get adminReverse => 'عكس الترتيب';

  @override
  String get adminUnknown => 'غير متوفر';

  @override
  String get adminNone => 'لا توجد نتائج';

  @override
  String adminRange(String from, String to, String total) {
    return '$from–$to من $total';
  }

  @override
  String get adminPrevious => 'الصفحة السابقة';

  @override
  String get adminNext => 'الصفحة التالية';

  @override
  String get adminHourNote => 'الأوقات مقرّبة إلى بداية الساعة.';

  @override
  String adminSince(String time) {
    return 'القائمة كاملة منذ $time. تُحفظ لمدة 90 يومًا.';
  }

  @override
  String get adminEarlier => 'أقدم، والقائمة غير كاملة';

  @override
  String get adminSucceeded => 'تم تسجيل الدخول';

  @override
  String get interests => 'الاهتمامات';

  @override
  String get editInterests => 'اختيار الاهتمامات';

  @override
  String get interestsEmpty => 'اختر ما تستمتع به ليجد أصدقاؤك ما يجمعكم.';

  @override
  String interestsHint(int max) {
    return 'يمكنك اختيار $max كحد أقصى.';
  }

  @override
  String interestsChosen(int count, int max) {
    return 'تم اختيار $count من $max';
  }

  @override
  String get interestFootball => 'كرة القدم';

  @override
  String get interestBasketball => 'كرة السلة';

  @override
  String get interestBadminton => 'الريشة الطائرة';

  @override
  String get interestRunning => 'الجري';

  @override
  String get interestFitness => 'اللياقة البدنية';

  @override
  String get interestSwimming => 'السباحة';

  @override
  String get interestHiking => 'المشي في الطبيعة';

  @override
  String get interestTravel => 'السفر';

  @override
  String get interestMusic => 'الموسيقى';

  @override
  String get interestSinging => 'الغناء';

  @override
  String get interestDancing => 'الرقص';

  @override
  String get interestMovies => 'الأفلام';

  @override
  String get interestAnime => 'الأنمي';

  @override
  String get interestGaming => 'ألعاب الفيديو';

  @override
  String get interestBoardGames => 'ألعاب الطاولة';

  @override
  String get interestReading => 'القراءة';

  @override
  String get interestWriting => 'الكتابة';

  @override
  String get interestPhotography => 'التصوير';

  @override
  String get interestArt => 'الفن';

  @override
  String get interestCooking => 'الطبخ';

  @override
  String get interestCoffee => 'القهوة';

  @override
  String get interestLanguages => 'اللغات';

  @override
  String get interestTechnology => 'التكنولوجيا';

  @override
  String get interestVolunteering => 'التطوع';

  @override
  String get messageSent => 'أُرسلت';

  @override
  String get messageDelivered => 'تم التسليم';

  @override
  String get messageRead => 'تمت القراءة';

  @override
  String unreadMessages(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count رسالة غير مقروءة',
      many: '$count رسالة غير مقروءة',
      few: '$count رسائل غير مقروءة',
      two: 'رسالتان غير مقروءتين',
      one: 'رسالة واحدة غير مقروءة',
      zero: 'لا رسائل غير مقروءة',
    );
    return '$_temp0';
  }

  @override
  String get navGroups => 'المجموعات';

  @override
  String get groupCreate => 'إنشاء مجموعة';

  @override
  String get groupEdit => 'تعديل المجموعة';

  @override
  String notifyGroupInvite(String name, String group) {
    return 'دعوة من $name إلى مجموعة $group.';
  }

  @override
  String notifyGroupComment(String name, String group) {
    return 'تعليق جديد من $name على منشورك في $group.';
  }

  @override
  String notifyGroupReply(String name, String group) {
    return 'رد جديد من $name على تعليقك في $group.';
  }

  @override
  String get groupInvitations => 'الدعوات';

  @override
  String groupInvitedBy(String username) {
    return 'دعوة من $username';
  }

  @override
  String get groupsMine => 'مجموعاتي';

  @override
  String get groupsMineEmpty => 'لست في أي مجموعة بعد.';

  @override
  String get groupsDiscover => 'اكتشف المجموعات';

  @override
  String get groupsSearch => 'ابحث في المجموعات العامة';

  @override
  String get groupsDiscoverEmpty => 'لا توجد مجموعات عامة أخرى.';

  @override
  String get groupName => 'اسم المجموعة';

  @override
  String get groupDescription => 'ما موضوعها؟ (اختياري)';

  @override
  String get groupPublic => 'عامة';

  @override
  String get groupPublicHint =>
      'يمكن للجميع في Campus Connect العثور عليها والانضمام إليها.';

  @override
  String get groupRestricted => 'بالدعوة فقط';

  @override
  String get groupRestrictedHint =>
      'لا يراها ولا ينضم إليها إلا من تدعوه. لا يمكن تغيير ذلك لاحقًا.';

  @override
  String get groupRestrictedNeedsPermission =>
      'لا ينشئ هذه المجموعات إلا الحسابات التي وافق عليها Campus Connect.';

  @override
  String get groupMembers => 'الأعضاء';

  @override
  String groupMemberCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عضو',
      many: '$count عضوًا',
      few: '$count أعضاء',
      two: 'عضوان',
      one: 'عضو واحد',
      zero: 'لا أعضاء',
    );
    return '$_temp0';
  }

  @override
  String get groupJoin => 'انضم إلى المجموعة';

  @override
  String get groupJoinExplained =>
      'يمكن للأعضاء النشر باسم المستخدم في القسم الرسمي، أو باسم يتغير كل يوم في القسم المجهول. يرى الأعضاء الآخرون أنك انضممت.';

  @override
  String get groupLeave => 'مغادرة المجموعة';

  @override
  String groupLeaveTitle(String group) {
    return 'مغادرة $group؟';
  }

  @override
  String get groupLeaveBody =>
      'يبقى ما نشرته في المجموعة. إذا كنت المالك فسيصبح عضو آخر هو المالك. وإذا كنت آخر عضو فستُحذف المجموعة.';

  @override
  String get groupDelete => 'حذف المجموعة';

  @override
  String groupDeleteTitle(String group) {
    return 'حذف $group؟';
  }

  @override
  String get groupDeleteBody =>
      'ستُحذف كل المنشورات والتعليقات في القسمين للجميع. لا يمكن التراجع عن ذلك.';

  @override
  String get groupOfficial => 'رسمي';

  @override
  String get groupOfficialNotice =>
      'يظهر اسمك واسم المستخدم على كل ما تنشره هنا.';

  @override
  String get groupAnonymousNotice =>
      'تتغير الأسماء هنا كل يوم عند منتصف الليل بتوقيت الصين. تحتفظ المنشورات والتعليقات القديمة بالاسم الذي كُتبت به. لا يرى الأعضاء ولا مشرفو المجموعة من كتب، لكن أسلوبك أو التفاصيل التي تذكرها أو صغر المجموعة قد يكشف هويتك.';

  @override
  String groupAliasToday(String alias) {
    return 'أنت اليوم $alias في كل ما تكتبه هنا.';
  }

  @override
  String get groupAliasLater => 'تحصل على اسم لليوم عندما تكتب شيئًا.';

  @override
  String get groupPostAnonymous => 'منشور مجهول جديد';

  @override
  String groupHintOfficial(String username) {
    return 'النشر باسم $username';
  }

  @override
  String get groupHintAnonymous => 'اكتب دون إظهار اسمك';

  @override
  String get groupCommentAnonymous => 'علّق بشكل مجهول';

  @override
  String get groupOlder => 'عرض المنشورات الأقدم';

  @override
  String get groupRemoveScope => 'سيختفي لدى جميع أعضاء المجموعة.';

  @override
  String get groupInvite => 'دعوة طلاب';

  @override
  String get groupInviteHint =>
      'أسماء المستخدمين مفصولة بمسافات أو فواصل. لا يمكن استخدام الدعوة إلا من الحسابات المدعوة.';

  @override
  String get groupInviteSend => 'إرسال الدعوات';

  @override
  String groupInviteDone(String username) {
    return 'تمت دعوة $username.';
  }

  @override
  String groupInviteMember(String username) {
    return '$username عضو بالفعل.';
  }

  @override
  String groupInviteUnknown(String username) {
    return 'لم يُعثر على $username.';
  }

  @override
  String get groupInvitedList => 'لم ينضموا بعد';

  @override
  String get groupWithdraw => 'سحب';

  @override
  String get groupRoleOwner => 'المالك';

  @override
  String get groupRoleAdmin => 'مشرف';

  @override
  String get groupRoleModerator => 'مراقب';

  @override
  String get groupRoleMember => 'عضو';

  @override
  String groupMakeRole(String role) {
    return 'تغيير الدور إلى: $role';
  }

  @override
  String groupHandOverTitle(String name) {
    return 'جعل $name المالك؟';
  }

  @override
  String get groupHandOverBody => 'ستصبح مشرفًا ولن تتمكن من التراجع بنفسك.';

  @override
  String get groupRemoveMember => 'إزالة من المجموعة';

  @override
  String groupRemoveMemberTitle(String name) {
    return 'إزالة $name؟';
  }

  @override
  String get groupRemoveMemberBody =>
      'سيفقد الوصول إلى القسمين ولا يمكنه العودة إلا بدعوة. يبقى ما نشره.';

  @override
  String get search => 'بحث';

  @override
  String searchHint(String app) {
    return 'ابحث في $app';
  }

  @override
  String get searchClear => 'مسح';

  @override
  String get searchAll => 'الكل';

  @override
  String get searchPeople => 'أشخاص';

  @override
  String get searchGroups => 'المجموعات';

  @override
  String get searchPosts => 'منشورات';

  @override
  String get searchTopics => 'مواضيع';

  @override
  String get searchMyTopics => 'مواضيع في مجموعاتي';

  @override
  String get searchSeeAll => 'عرض الكل';

  @override
  String get searchMore => 'عرض المزيد';

  @override
  String get searchRecent => 'عمليات البحث الأخيرة';

  @override
  String searchForget(String text) {
    return 'إزالة $text';
  }

  @override
  String get searchQuick => 'بحث سريع';

  @override
  String get searchAddFriend => 'إضافة صديق';

  @override
  String get searchByName => 'ابحث بالاسم أو اسم المستخدم';

  @override
  String get searchFindGroup => 'ابحث عن مجموعة';

  @override
  String get searchFindGroupHint => 'المجموعات العامة في الجامعة';

  @override
  String get searchAsked => 'تم الطلب';

  @override
  String get searchAnswer => 'الرد';

  @override
  String get searchHiddenNote => 'لا يظهر هنا من اختاروا عدم الظهور في البحث.';

  @override
  String get searchNothing => 'لا توجد نتائج';

  @override
  String get searchNothingHint =>
      'تحقق من الكتابة أو جرّب كلمة أقصر. لا تظهر هنا أبدًا المجموعات الخاصة ولا الرسائل الخاصة ولا الأسماء المجهولة.';

  @override
  String get searchTooShort => 'اكتب حرفين على الأقل.';

  @override
  String get findableTitle => 'إظهاري في البحث';

  @override
  String get findableHint =>
      'يمكن للطلاب الآخرين العثور عليك بالاسم أو اسم المستخدم. وفي كل الأحوال يمكن العثور على منشوراتك من كلماتها.';

  @override
  String get pickPeople => 'اختيار أشخاص';

  @override
  String pickPeopleDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'اختيار $count شخص',
      many: 'اختيار $count شخصًا',
      few: 'اختيار $count أشخاص',
      two: 'اختيار شخصين',
      one: 'اختيار شخص واحد',
      zero: 'اختيار',
    );
    return '$_temp0';
  }
}
