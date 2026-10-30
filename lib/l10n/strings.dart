/// Central Urdu-first UI strings (bilingual where cheap).
/// Keep small: common actions + empty states + validation only.
class S {
  // ---- App ----
  static const String appName = 'TJ Connect';
  static const String tagline = 'اپنے لوگوں سے جڑے رہیں';

  // ---- Common actions ----
  static const String send = 'بھیجیں';
  static const String cancel = 'منسوخ';
  static const String save = 'محفوظ کریں';
  static const String retry = 'دوبارہ کوشش کریں';
  static const String ok = 'ٹھیک ہے';
  static const String later = 'بعد میں';
  static const String search = 'تلاش کریں';
  static const String loading = 'لوڈ ہو رہا ہے…';
  static const String done = 'ہو گیا';

  // ---- Tabs ----
  static const String chats = 'چیٹس';
  static const String groups = 'گروپس';
  static const String calls = 'کالز';
  static const String settings = 'سیٹنگز';

  // ---- Auth ----
  static const String login = 'لاگ اِن';
  static const String signup = 'سائن اپ';
  static const String email = 'ای میل';
  static const String username = 'یوزر نیم';
  static const String password = 'پاس ورڈ';
  static const String signOut = 'سائن آؤٹ';
  static const String verifyNotice =
      'سائن اپ کامیاب! براہ کرم اپنی ای میل ویریفائی کریں — '
      'ویریفیکیشن لنک بھیج دیا گیا ہے۔';
  static const String resendEmail = 'ای میل دوبارہ بھیجیں';
  static const String continue_ = 'آگے بڑھیں';
  static const String emailSent = 'ویریفیکیشن ای میل بھیج دی گئی';
  static const String errEmailRequired = 'ای میل لکھیں';
  static const String errEmailInvalid = 'درست ای میل لکھیں';
  static const String errPasswordShort = 'پاس ورڈ کم از کم 6 حروف کا ہو';
  static const String errUsernameShort =
      'یوزر نیم 3 سے 20 حروف کا ہو';

  // ---- Chats ----
  static const String newChat = 'نئی چیٹ';
  static const String newGroup = 'نیا گروپ';
  static const String groupName = 'گروپ کا نام';
  static const String groupNameHint = 'مثلاً: خاندان';
  static const String selectMembers = 'ممبرز منتخب کریں';
  static const String createGroup = 'گروپ بنائیں';
  static const String noChats = 'ابھی کوئی چیٹ نہیں — نیا بٹن دبائیں';
  static const String noMessages = 'ابھی کوئی پیغام نہیں';
  static const String noGroups = 'ابھی کوئی گروپ نہیں';
  static const String noUsers = 'کوئی یوزر نہیں ملا';
  static const String searchUsersHint = 'یوزر نیم لکھیں…';
  static const String typeMessage = 'پیغام لکھیں…';
  static const String online = 'آن لائن';
  static const String typing = 'لکھ رہا ہے…';
  static const String lastSeen = 'آخری بار';
  static const String today = 'آج';
  static const String yesterday = 'کل';
  static const String photoLabel = 'تصویر';
  static const String voiceLabel = 'صوتی پیغام';
  static const String holdToRecord = 'رکوریڈنگ کے لیے دبائے رکھیں';
  static const String recording = 'ریکارڈ ہو رہا ہے…';

  // ---- Calls ----
  static const String callBack = 'دوبارہ کال کریں';
  static const String noCalls = 'ابھی کوئی کال نہیں';
  static const String missed = 'مسڈ کال';
  static const String incoming = 'آنے والی';
  static const String outgoing = 'جانے والی';

  // ---- Settings ----
  static const String profile = 'پروفائل';
  static const String editUsername = 'یوزر نیم تبدیل کریں';
  static const String changePhoto = 'تصویر تبدیل کریں';
  static const String appHide = 'ایپ چھپائیں (App Hide)';
  static const String appHideDesc =
      'پاس ورڈ لگا کر ایپ کو لانچر سے غائب کریں۔';
  static const String setHidePassword = 'چھپانے کا پاس ورڈ لگائیں';
  static const String hideNow = 'ابھی چھپائیں';
  static const String unhide = 'ایپ واپس لائیں';
  static const String newPassword = 'نیا پاس ورڈ';
  static const String enterPassword = 'پاس ورڈ لکھیں';
  static const String dialCodeNote =
      'ایپ چھپنے کے بعد ڈائلر میں یہ کوڈ ڈائل کریں:\n*#*#4321#*#*';
  static const String appHidden = 'ایپ چھپا دی گئی';
  static const String appUnhidden = 'ایپ واپس آ گئی';
  static const String checkUpdate = 'اپ ڈیٹ چیک کریں';
  static const String about = 'ایپ کے بارے میں';
  static const String version = 'ورژن';

  // ---- Misc ----
  static const String firebasePending =
      'Firebase setup pending — چیٹ آف لائن موڈ میں ہے';
  static const String dismiss = 'بند کریں';
  static const String somethingWrong =
      'کچھ غلط ہوا — دوبارہ کوشش کریں';
  static const String callFailed = 'کال شروع نہیں ہو سکی';
}
