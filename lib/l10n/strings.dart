import 'language_service.dart';

/// Bilingual UI strings. Urdu is the default; English applies when the
/// user picks it in Settings > Language.
///
/// Every member resolves at call time from the current language, so the
/// whole UI re-renders in the new language when
/// [LanguageService.current] changes (MaterialApp listens to it).
///
/// RULE: add every new string to BOTH [_ur] and [_en].
String _t(String key) {
  final Map<String, String> map =
      LanguageService.isEnglish ? _en : _ur;
  return map[key] ?? _ur[key] ?? key;
}

class S {
  // ---- App ----
  static String get appName => _t('appName');
  static String get tagline => _t('tagline');

  // ---- Common actions ----
  static String get send => _t('send');
  static String get cancel => _t('cancel');
  static String get save => _t('save');
  static String get retry => _t('retry');
  static String get ok => _t('ok');
  static String get later => _t('later');
  static String get search => _t('search');
  static String get loading => _t('loading');
  static String get done => _t('done');

  // ---- Tabs ----
  static String get chats => _t('chats');
  static String get groups => _t('groups');
  static String get calls => _t('calls');
  static String get settings => _t('settings');

  // ---- Auth ----
  static String get login => _t('login');
  static String get signup => _t('signup');
  static String get email => _t('email');
  static String get username => _t('username');
  static String get password => _t('password');
  static String get signOut => _t('signOut');
  static String get verifyNotice => _t('verifyNotice');
  static String get resendEmail => _t('resendEmail');
  static String get continue_ => _t('continue_');
  static String get emailSent => _t('emailSent');
  static String get errEmailRequired => _t('errEmailRequired');
  static String get errEmailInvalid => _t('errEmailInvalid');
  static String get errPasswordShort => _t('errPasswordShort');
  static String get errUsernameShort => _t('errUsernameShort');

  // ---- Phone verification (WhatsApp-style) ----
  static String get phoneVerifyTitle => _t('phoneVerifyTitle');
  static String get phoneVerifySubtitle => _t('phoneVerifySubtitle');
  static String get phoneNumberLabel => _t('phoneNumberLabel');
  static String get sendOtp => _t('sendOtp');
  static String get otpTitle => _t('otpTitle');
  static String otpSentTo(String n) =>
      _t('otpSentTo').replaceAll('{n}', n);
  static String get otpLabel => _t('otpLabel');
  static String get verify => _t('verify');
  static String get resendOtp => _t('resendOtp');
  static String resendInSeconds(int n) =>
      _t('resendInSeconds').replaceAll('{n}', n.toString());
  static String get errInvalidPhone => _t('errInvalidPhone');
  static String get errWrongOtp => _t('errWrongOtp');
  static String get errOtpNetwork => _t('errOtpNetwork');
  static String get errTooManyRequests => _t('errTooManyRequests');
  static String get otpAutoVerified => _t('otpAutoVerified');

  // ---- Updater (background) ----
  static String get updateBgStarted => _t('updateBgStarted');

  // ---- Chats ----
  static String get newChat => _t('newChat');
  static String get newGroup => _t('newGroup');
  static String get groupName => _t('groupName');
  static String get groupNameHint => _t('groupNameHint');
  static String get selectMembers => _t('selectMembers');
  static String get createGroup => _t('createGroup');
  static String get noChats => _t('noChats');
  static String get noMessages => _t('noMessages');
  static String get noGroups => _t('noGroups');
  static String get noUsers => _t('noUsers');
  static String get searchUsersHint => _t('searchUsersHint');
  static String get typeMessage => _t('typeMessage');
  static String get online => _t('online');
  static String get typing => _t('typing');
  static String get lastSeen => _t('lastSeen');
  static String get today => _t('today');
  static String get yesterday => _t('yesterday');
  static String get photoLabel => _t('photoLabel');
  static String get voiceLabel => _t('voiceLabel');
  static String get holdToRecord => _t('holdToRecord');
  static String get recording => _t('recording');
  static String get searchMessages => _t('searchMessages');
  static String get noSearchResults => _t('noSearchResults');
  static String get reactToMessage => _t('reactToMessage');
  static String get pinMessage => _t('pinMessage');
  static String get unpinMessage => _t('unpinMessage');
  static String get pinned => _t('pinned');
  static String get copyText => _t('copyText');
  static String get copiedNote => _t('copiedNote');
  static String get messageNotFound => _t('messageNotFound');
  static String get wallpaper => _t('wallpaper');
  static String get wallpaperDefault => _t('wallpaperDefault');
  static String get wallpaperSand => _t('wallpaperSand');
  static String get wallpaperOcean => _t('wallpaperOcean');
  static String get wallpaperForest => _t('wallpaperForest');
  static String get wallpaperSunset => _t('wallpaperSunset');
  static String get wallpaperLavender => _t('wallpaperLavender');
  static String get wallpaperRose => _t('wallpaperRose');
  static String get wallpaperSlate => _t('wallpaperSlate');
  static String get wallpaperMint => _t('wallpaperMint');
  static String get moreOptions => _t('moreOptions');

  // ---- Calls ----
  static String get callBack => _t('callBack');
  static String get noCalls => _t('noCalls');
  static String get missed => _t('missed');
  static String get incoming => _t('incoming');
  static String get outgoing => _t('outgoing');
  static String get unknownUser => _t('unknownUser');
  static String get unmute => _t('unmute');
  static String get mute => _t('mute');
  static String get endCall => _t('endCall');
  static String get speaker => _t('speaker');
  static String get incomingCallLabel => _t('incomingCallLabel');
  static String get decline => _t('decline');
  static String get accept => _t('accept');
  static String get calling => _t('calling');
  static String get notSignedIn => _t('notSignedIn');

  // ---- Settings ----
  static String get profile => _t('profile');
  static String get editUsername => _t('editUsername');
  static String get changePhoto => _t('changePhoto');
  static String get appHide => _t('appHide');
  static String get appHideDesc => _t('appHideDesc');
  static String get setHidePassword => _t('setHidePassword');
  static String get hideNow => _t('hideNow');
  static String get unhide => _t('unhide');
  static String get newPassword => _t('newPassword');
  static String get enterPassword => _t('enterPassword');
  static String get dialCodeNote => _t('dialCodeNote');
  static String get appHidden => _t('appHidden');
  static String get appUnhidden => _t('appUnhidden');
  static String get appCurrentlyHidden => _t('appCurrentlyHidden');
  static String get checkUpdate => _t('checkUpdate');
  static String get about => _t('about');
  static String get version => _t('version');
  static String get language => _t('language');

  // ---- App-hide errors ----
  static String get errHidePasswordShort =>
      _t('errHidePasswordShort');
  static String get errHideFailed => _t('errHideFailed');
  static String get errNoHidePassword => _t('errNoHidePassword');
  static String get errWrongPassword => _t('errWrongPassword');
  static String get errUnhideFailed => _t('errUnhideFailed');

  // ---- Updater ----
  static String get noUpdateFound => _t('noUpdateFound');
  static String get upToDate => _t('upToDate');
  static String get noInternetForUpdate => _t('noInternetForUpdate');
  static String get updateFileNotFound => _t('updateFileNotFound');
  static String get installManuallyNote =>
      _t('installManuallyNote');
  static String get updateReadyNote => _t('updateReadyNote');
  static String get installNow => _t('installNow');
  static String get updateWord => _t('updateWord');
  static String get installPromptHelp => _t('installPromptHelp');
  static String get downloadingUpdate => _t('downloadingUpdate');
  static String get downloading => _t('downloading');
  static String get downloadFailed => _t('downloadFailed');

  // ---- Misc ----
  static String get firebasePending => _t('firebasePending');
  static String get dismiss => _t('dismiss');
  static String get somethingWrong => _t('somethingWrong');
  static String get callFailed => _t('callFailed');
  static String get supportUs => _t('supportUs');
  static String get helpSupport => _t('helpSupport');
  static String get helpSupportName => _t('helpSupportName');
  static String get supportDesc => _t('supportDesc');
  static String get watchAd => _t('watchAd');
  static String get adRunning => _t('adRunning');
  static String get adNotReady => _t('adNotReady');
  static String get thanksSupport => _t('thanksSupport');
  static String get adSkipped => _t('adSkipped');
  static String get adFailed => _t('adFailed');

  // ---- Parametrized ----
  static String newVersionTitle(String v) =>
      _t('newVersionTitle').replaceAll('{v}', v);
  static String updateReadyTitle(String v) =>
      _t('updateReadyTitle').replaceAll('{v}', v);
  static String timeJustNow() => _t('timeJustNow');
  static String minutesAgo(int n) =>
      _t('minutesAgo').replaceAll('{n}', n.toString());
  static String hoursAgo(int n) =>
      _t('hoursAgo').replaceAll('{n}', n.toString());
  static String membersCount(int n) =>
      _t('membersCount').replaceAll('{n}', n.toString());
  static String percentDone(int d) =>
      _t('percentDone').replaceAll('{n}', d.toString());
  static String percentLeft(int d) =>
      _t('percentLeft').replaceAll('{n}', d.toString());
}

const Map<String, String> _ur = {
  'appName': 'TJ Connect',
  'tagline': 'اپنے لوگوں سے جڑے رہیں',
  'send': 'بھیجیں',
  'cancel': 'منسوخ',
  'save': 'محفوظ کریں',
  'retry': 'دوبارہ کوشش کریں',
  'ok': 'ٹھیک ہے',
  'later': 'بعد میں',
  'search': 'تلاش کریں',
  'loading': 'لوڈ ہو رہا ہے…',
  'done': 'ہو گیا',
  'chats': 'چیٹس',
  'groups': 'گروپس',
  'calls': 'کالز',
  'settings': 'سیٹنگز',
  'login': 'لاگ اِن',
  'signup': 'سائن اپ',
  'email': 'ای میل',
  'username': 'یوزر نیم',
  'password': 'پاس ورڈ',
  'signOut': 'سائن آؤٹ',
  'verifyNotice':
      'سائن اپ کامیاب! براہ کرم اپنی ای میل ویریفائی کریں — ویریفیکیشن لنک بھیج دیا گیا ہے۔',
  'resendEmail': 'ای میل دوبارہ بھیجیں',
  'continue_': 'آگے بڑھیں',
  'emailSent': 'ویریفیکیشن ای میل بھیج دی گئی',
  'errEmailRequired': 'ای میل لکھیں',
  'errEmailInvalid': 'درست ای میل لکھیں',
  'errPasswordShort': 'پاس ورڈ کم از کم 6 حروف کا ہو',
  'errUsernameShort': 'یوزر نیم 3 سے 20 حروف کا ہو',
  'newChat': 'نئی چیٹ',
  'newGroup': 'نیا گروپ',
  'groupName': 'گروپ کا نام',
  'groupNameHint': 'مثلاً: خاندان',
  'selectMembers': 'ممبرز منتخب کریں',
  'createGroup': 'گروپ بنائیں',
  'noChats': 'ابھی کوئی چیٹ نہیں — نیا بٹن دبائیں',
  'noMessages': 'ابھی کوئی پیغام نہیں',
  'noGroups': 'ابھی کوئی گروپ نہیں',
  'noUsers': 'کوئی یوزر نہیں ملا',
  'searchUsersHint': 'یوزر نیم لکھیں…',
  'typeMessage': 'پیغام لکھیں…',
  'online': 'آن لائن',
  'typing': 'لکھ رہا ہے…',
  'lastSeen': 'آخری بار',
  'today': 'آج',
  'yesterday': 'کل',
  'photoLabel': 'تصویر',
  'voiceLabel': 'صوتی پیغام',
  'holdToRecord': 'رکوریڈنگ کے لیے دبائے رکھیں',
  'recording': 'ریکارڈ ہو رہا ہے…',
  'searchMessages': 'پیغامات میں تلاش کریں…',
  'noSearchResults': 'کوئی پیغام نہیں ملا',
  'reactToMessage': 'پیغام پر رد عمل دیں',
  'pinMessage': 'پیغام پن کریں',
  'unpinMessage': 'پن ہٹائیں',
  'pinned': 'پن شدہ',
  'copyText': 'کاپی کریں',
  'copiedNote': 'کاپی ہو گیا',
  'messageNotFound': 'پیغام نہیں ملا',
  'wallpaper': 'چیٹ وال پیپر',
  'wallpaperDefault': 'پہلے جیسا',
  'wallpaperSand': 'ریت',
  'wallpaperOcean': 'سمندر',
  'wallpaperForest': 'جنگل',
  'wallpaperSunset': 'غروبِ آفتاب',
  'wallpaperLavender': 'لیونڈر',
  'wallpaperRose': 'گلاب',
  'wallpaperSlate': 'سلیٹ',
  'wallpaperMint': 'پودینہ',
  'moreOptions': 'مزید آپشنز',
  'callBack': 'دوبارہ کال کریں',
  'noCalls': 'ابھی کوئی کال نہیں',
  'missed': 'مسڈ کال',
  'incoming': 'آنے والی',
  'outgoing': 'جانے والی',
  'unknownUser': 'نامعلوم',
  'unmute': 'آواز آن کریں',
  'mute': 'میوٹ',
  'endCall': 'ختم کریں',
  'speaker': 'اسپیکر',
  'incomingCallLabel': 'آنے والی کال',
  'decline': 'مسترد کریں',
  'accept': 'قبول کریں',
  'calling': 'کال ملائی جا رہی ہے…',
  'notSignedIn': 'آپ لاگ اِن نہیں ہیں',
  'profile': 'پروفائل',
  'editUsername': 'یوزر نیم تبدیل کریں',
  'changePhoto': 'تصویر تبدیل کریں',
  'appHide': 'ایپ چھپائیں (App Hide)',
  'appHideDesc': 'پاس ورڈ لگا کر ایپ کو لانچر سے غائب کریں۔',
  'setHidePassword': 'چھپانے کا پاس ورڈ لگائیں',
  'hideNow': 'ابھی چھپائیں',
  'unhide': 'ایپ واپس لائیں',
  'newPassword': 'نیا پاس ورڈ',
  'enterPassword': 'پاس ورڈ لکھیں',
  'dialCodeNote':
      'ایپ چھپنے کے بعد ڈائلر میں یہ کوڈ ڈائل کریں:\n*#*#4321#*#*',
  'appHidden': 'ایپ چھپا دی گئی',
  'appUnhidden': 'ایپ واپس آ گئی',
  'appCurrentlyHidden': 'ایپ اس وقت چھپی ہوئی ہے',
  'checkUpdate': 'اپ ڈیٹ چیک کریں',
  'about': 'ایپ کے بارے میں',
  'version': 'ورژن',
  'language': 'زبان',
  'errHidePasswordShort': 'کم از کم 4 حرف کا پاسورڈ رکھیں',
  'errHideFailed': 'چھپانے میں خرابی',
  'errNoHidePassword': 'پاسورڈ سیٹ نہیں ہے',
  'errWrongPassword': 'غلط پاسورڈ',
  'errUnhideFailed': 'بحال کرنے میں خرابی',
  'noUpdateFound':
      'کوئی نیا ورژن نہیں ملا۔ انٹرنیٹ یا اپ ڈیٹ فائل نہ ملنے پر بھی یہی دکھتا ہے۔',
  'upToDate': 'آپ کا ایپ اپ ٹو ڈیٹ ہے۔',
  'noInternetForUpdate':
      'انٹرنیٹ کنکشن نہیں ہے — چیک کرنے کے لیے انٹرنیٹ آن کریں۔',
  'updateFileNotFound': 'اپ ڈیٹ فائل نہیں ملی — بعد میں کوشش کریں۔',
  'installManuallyNote':
      'انسٹال کرنے کے لیے آپ کو خود Install دبانا ہوگا — ایپ خود بخود انسٹال نہیں ہو سکتی۔',
  'updateReadyNote':
      'اپ ڈیٹ ڈاؤن لوڈ ہو چکا ہے۔ انسٹال کرنے کے لیے آپ کو خود Install دبانا ہوگا — ایپ خود بخود انسٹال نہیں ہو سکتی۔',
  'installNow': 'انسٹال کریں',
  'updateWord': 'اپ ڈیٹ',
  'installPromptHelp':
      'انسٹال پرومپٹ نہیں کھلا۔ Settings میں TJ Connect کے لیے "Install unknown apps" allow کریں، پھر دوبارہ اپ ڈیٹ دبائیں۔',
  'downloadingUpdate': 'اپ ڈیٹ ڈاؤن لوڈ ہو رہا ہے',
  'downloading': 'ڈاؤن لوڈ ہو رہا ہے…',
  'downloadFailed':
      'اپ ڈیٹ ڈاؤن لوڈ نہیں ہو سکا۔ انٹرنیٹ چیک کر کے دوبارہ کوشش کریں۔',
  'firebasePending':
      'Firebase setup pending — چیٹ آف لائن موڈ میں ہے',
  'dismiss': 'بند کریں',
  'somethingWrong': 'کچھ غلط ہوا — دوبارہ کوشش کریں',
  'callFailed': 'کال شروع نہیں ہو سکی',
  'supportUs': 'ہمیں سپورٹ کریں',
  'helpSupport': 'مدد اور سپورٹ',
  'helpSupportName': 'Jaani Bhatti — 03090808180',
  'supportDesc':
      'ایک مختصر اشتہار دیکھیں — اس سے حاصل ہونے والی آمدنی TJ Connect کو مفت رکھنے اور بہتر بنانے میں استعمال ہوگی۔ یہ مکمل طور پر اختیاری ہے۔',
  'watchAd': 'اشتہار دیکھیں',
  'adRunning': 'اشتہار چل رہا ہے…',
  'adNotReady': 'اشتہار ابھی تیار نہیں — تھوڑی دیر بعد کوشش کریں',
  'thanksSupport': 'شکریہ! آپ کے تعاون کا شکریہ ❤️',
  'adSkipped': 'اشتہار ادھورا رہ گیا',
  'adFailed': 'اشتہار نہیں چل سکا — دوبارہ کوشش کریں',
  'newVersionTitle': 'نیا ورژن: {v}',
  'updateReadyTitle': 'نیا ورژن تیار ہے: {v}',
  'timeJustNow': 'ابھی',
  'minutesAgo': '{n} منٹ پہلے',
  'hoursAgo': '{n} گھنٹے پہلے',
  'membersCount': '{n} ممبرز',
  'percentDone': '{n}٪ مکمل — ',
  'percentLeft': '{n}٪ باقی',
  'updateBgStarted': 'اپ ڈیٹ بیک گراؤنڈ میں ڈاؤن لوڈ ہو رہی ہے',
  'phoneVerifyTitle': 'فون نمبر کی تصدیق',
  'phoneVerifySubtitle':
      'اپنا موبائل نمبر درج کریں۔ ہم تصدیق کے لیے ایس ایم ایس کوڈ بھیجیں گے۔',
  'phoneNumberLabel': 'موبائل نمبر',
  'sendOtp': 'کوڈ بھیجیں',
  'otpTitle': 'کوڈ درج کریں',
  'otpSentTo': '{n} پر 6 ہندسوں کا کوڈ بھیجا گیا',
  'otpLabel': 'تصدیقی کوڈ',
  'verify': 'تصدیق کریں',
  'resendOtp': 'کوڈ دوبارہ بھیجیں',
  'resendInSeconds': '{n} سیکنڈ بعد دوبارہ بھیجیں',
  'errInvalidPhone': 'صحیح موبائل نمبر درج کریں',
  'errWrongOtp': 'غلط کوڈ ہے — دوبارہ کوشش کریں',
  'errOtpNetwork': 'نیٹ ورک میں مسئلہ ہے — دوبارہ کوشش کریں',
  'errTooManyRequests': 'بہت زیادہ درخواستیں — کچھ دیر بعد کوشش کریں',
  'otpAutoVerified': 'فون نمبر خودکار طور پر تصدیق ہو گیا',
};

const Map<String, String> _en = {
  'appName': 'TJ Connect',
  'tagline': 'Stay connected with your people',
  'send': 'Send',
  'cancel': 'Cancel',
  'save': 'Save',
  'retry': 'Retry',
  'ok': 'OK',
  'later': 'Later',
  'search': 'Search',
  'loading': 'Loading…',
  'done': 'Done',
  'chats': 'Chats',
  'groups': 'Groups',
  'calls': 'Calls',
  'settings': 'Settings',
  'login': 'Log in',
  'signup': 'Sign up',
  'email': 'Email',
  'username': 'Username',
  'password': 'Password',
  'signOut': 'Sign out',
  'verifyNotice':
      'Sign-up successful! Please verify your email — a verification link has been sent.',
  'resendEmail': 'Resend email',
  'continue_': 'Continue',
  'emailSent': 'Verification email sent',
  'errEmailRequired': 'Enter your email',
  'errEmailInvalid': 'Enter a valid email',
  'errPasswordShort': 'Password must be at least 6 characters',
  'errUsernameShort': 'Username must be 3–20 characters',
  'newChat': 'New chat',
  'newGroup': 'New group',
  'groupName': 'Group name',
  'groupNameHint': 'e.g. Family',
  'selectMembers': 'Select members',
  'createGroup': 'Create group',
  'noChats': 'No chats yet — tap New',
  'noMessages': 'No messages yet',
  'noGroups': 'No groups yet',
  'noUsers': 'No users found',
  'searchUsersHint': 'Type a username…',
  'typeMessage': 'Type a message…',
  'online': 'Online',
  'typing': 'typing…',
  'lastSeen': 'Last seen',
  'today': 'Today',
  'yesterday': 'Yesterday',
  'photoLabel': 'Photo',
  'voiceLabel': 'Voice message',
  'holdToRecord': 'Hold to record',
  'recording': 'Recording…',
  'searchMessages': 'Search messages…',
  'noSearchResults': 'No messages found',
  'reactToMessage': 'React to message',
  'pinMessage': 'Pin message',
  'unpinMessage': 'Unpin',
  'pinned': 'Pinned',
  'copyText': 'Copy text',
  'copiedNote': 'Copied',
  'messageNotFound': 'Message not found',
  'wallpaper': 'Chat wallpaper',
  'wallpaperDefault': 'Default',
  'wallpaperSand': 'Sand',
  'wallpaperOcean': 'Ocean',
  'wallpaperForest': 'Forest',
  'wallpaperSunset': 'Sunset',
  'wallpaperLavender': 'Lavender',
  'wallpaperRose': 'Rose',
  'wallpaperSlate': 'Slate',
  'wallpaperMint': 'Mint',
  'moreOptions': 'More options',
  'callBack': 'Call back',
  'noCalls': 'No calls yet',
  'missed': 'Missed call',
  'incoming': 'Incoming',
  'outgoing': 'Outgoing',
  'unknownUser': 'Unknown',
  'unmute': 'Unmute',
  'mute': 'Mute',
  'endCall': 'End call',
  'speaker': 'Speaker',
  'incomingCallLabel': 'Incoming call',
  'decline': 'Decline',
  'accept': 'Accept',
  'calling': 'Calling…',
  'notSignedIn': 'You are not signed in',
  'profile': 'Profile',
  'editUsername': 'Change username',
  'changePhoto': 'Change photo',
  'appHide': 'Hide app (App Hide)',
  'appHideDesc':
      'Set a password to hide the app from the launcher.',
  'setHidePassword': 'Set hide password',
  'hideNow': 'Hide now',
  'unhide': 'Unhide app',
  'newPassword': 'New password',
  'enterPassword': 'Enter password',
  'dialCodeNote':
      'After hiding, dial this code in the dialer:\n*#*#4321#*#*',
  'appHidden': 'App hidden',
  'appUnhidden': 'App is back',
  'appCurrentlyHidden': 'App is currently hidden',
  'checkUpdate': 'Check for update',
  'about': 'About the app',
  'version': 'Version',
  'language': 'Language',
  'errHidePasswordShort':
      'Password must be at least 4 characters',
  'errHideFailed': 'Failed to hide the app',
  'errNoHidePassword': 'No hide password set',
  'errWrongPassword': 'Wrong password',
  'errUnhideFailed': 'Failed to restore the app',
  'noUpdateFound':
      'No new version found. This also shows when there is no internet or the update file cannot be reached.',
  'upToDate': 'Your app is up to date.',
  'noInternetForUpdate':
      'No internet connection — turn on internet to check for updates.',
  'updateFileNotFound': 'Update file not found — try again later.',
  'installManuallyNote':
      'To install, you must tap Install yourself — the app cannot install on its own.',
  'updateReadyNote':
      'The update has downloaded. To install, you must tap Install yourself — the app cannot install on its own.',
  'installNow': 'Install',
  'updateWord': 'Update',
  'installPromptHelp':
      'Install prompt did not open. Allow "Install unknown apps" for TJ Connect in Settings, then tap Update again.',
  'downloadingUpdate': 'Downloading update',
  'downloading': 'Downloading…',
  'downloadFailed':
      'Update download failed. Check your internet and try again.',
  'firebasePending':
      'Firebase setup pending — chat is in offline mode',
  'dismiss': 'Dismiss',
  'somethingWrong': 'Something went wrong — try again',
  'callFailed': 'Could not start the call',
  'supportUs': 'Support us',
  'helpSupport': 'Help & Support',
  'helpSupportName': 'Jaani Bhatti — 03090808180',
  'supportDesc':
      'Watch a short ad — the revenue helps keep TJ Connect free and improve it. Fully optional.',
  'watchAd': 'Watch ad',
  'adRunning': 'Ad playing…',
  'adNotReady': 'Ad not ready yet — try again in a moment',
  'thanksSupport': 'Thank you for your support! ❤️',
  'adSkipped': 'Ad was skipped',
  'adFailed': "Couldn't play the ad — try again",
  'newVersionTitle': 'New version: {v}',
  'updateReadyTitle': 'New version ready: {v}',
  'timeJustNow': 'Just now',
  'minutesAgo': '{n} min ago',
  'hoursAgo': '{n} hr ago',
  'membersCount': '{n} members',
  'percentDone': '{d}% done — ',
  'percentLeft': '{d}% left',
  'updateBgStarted': 'Update background me download ho rahi hai',
  'phoneVerifyTitle': 'Verify your phone number',
  'phoneVerifySubtitle':
      'Enter your mobile number. We will send an SMS code to verify it.',
  'phoneNumberLabel': 'Mobile number',
  'sendOtp': 'Send code',
  'otpTitle': 'Enter the code',
  'otpSentTo': 'A 6-digit code was sent to {n}',
  'otpLabel': 'Verification code',
  'verify': 'Verify',
  'resendOtp': 'Resend code',
  'resendInSeconds': 'Resend in {n}s',
  'errInvalidPhone': 'Enter a valid mobile number',
  'errWrongOtp': 'Wrong code — please try again',
  'errOtpNetwork': 'Network problem — please try again',
  'errTooManyRequests': 'Too many requests — try again later',
  'otpAutoVerified': 'Phone number verified automatically',
};
