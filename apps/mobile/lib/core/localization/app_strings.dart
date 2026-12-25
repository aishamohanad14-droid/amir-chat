import 'package:flutter/widgets.dart';

class AppStrings {
  const AppStrings._(this.isArabic);

  final bool isArabic;

  static AppStrings of(BuildContext context) =>
      AppStrings._(Localizations.localeOf(context).languageCode == 'ar');

  String text(String english, String arabic) => isArabic ? arabic : english;
  String get appName => 'AMIR CHAT';
  String get home => isArabic ? 'الرئيسية' : 'Home';
  String get discover => isArabic ? 'اكتشف' : 'Discover';
  String get rooms => isArabic ? 'الغرف الصوتية' : 'Voice Rooms';
  String get moments => isArabic ? 'اللحظات' : 'Moments';
  String get profile => isArabic ? 'الملف الشخصي' : 'Profile';
  String get welcome => isArabic
      ? 'مساحتك، صوتك، مجتمعك'
      : 'Your space. Your voice. Your people.';
  String get onlineNow => isArabic ? 'متصلون الآن' : 'Online now';
  String get featuredRooms => isArabic ? 'غرف مميزة' : 'Featured rooms';
  String get recommendedRooms => isArabic ? 'قد تعجبك' : 'Picked for you';
  String get popularCategories =>
      isArabic ? 'التصنيفات الشائعة' : 'Popular categories';
  String get socialActivity => isArabic ? 'من المجتمع' : 'From the community';
  String get seeAll => isArabic ? 'عرض الكل' : 'See all';
  String get search =>
      isArabic ? 'ابحث عن غرفة أو مجتمع' : 'Search rooms or communities';
  String get searchUsers => isArabic ? 'ابحث عن أشخاص' : 'Search people';
  String get all => isArabic ? 'الكل' : 'All';
  String get music => isArabic ? 'موسيقى' : 'Music';
  String get talk => isArabic ? 'دردشة' : 'Talk';
  String get culture => isArabic ? 'ثقافة' : 'Culture';
  String get games => isArabic ? 'ألعاب' : 'Games';
  String get featuredCommunities =>
      isArabic ? 'مجتمعات مميزة' : 'Featured communities';
  String get trending => isArabic ? 'رائج اليوم' : 'Trending today';
  String get recommendedPeople =>
      isArabic ? 'أشخاص مقترحون' : 'People you may like';
  String get live => isArabic ? 'مباشر' : 'LIVE';
  String get listeners => isArabic ? 'مستمع' : 'listeners';
  String get host => isArabic ? 'المضيف' : 'Host';
  String get roomInfo => isArabic ? 'عن الغرفة' : 'About this room';
  String get seats => isArabic ? 'مقاعد الصوت' : 'Voice seats';
  String get availableSeat => isArabic ? 'متاح' : 'Available';
  String get occupiedSeat => isArabic ? 'مشغول' : 'Occupied';
  String get joinRoom => isArabic ? 'استكشف الغرفة' : 'Preview room';
  String get giftPreview => isArabic ? 'استكشف الهدايا' : 'Explore gifts';
  String get roomDemo => isArabic
      ? 'المقعد والميكروفون متاحان حسب الصلاحيات.'
      : 'Seat and microphone availability depend on room permissions.';
  String get momentsTitle => isArabic ? 'لحظات المجتمع' : 'Community moments';
  String get momentsSubtitle => isArabic
      ? 'مساحة للحظات اليومية والأفكار.'
      : 'Small moments, shared with your community.';
  String get sampleContent => isArabic ? 'لا توجد لحظات بعد' : 'No moments yet';
  String get profileSample => isArabic ? 'مستخدم نشط' : 'Active member';
  String get level => isArabic ? 'المستوى' : 'Level';
  String get vip => isArabic ? 'VIP' : 'VIP';
  String get followers => isArabic ? 'متابعون' : 'Followers';
  String get following => isArabic ? 'يتابع' : 'Following';
  String get friends => isArabic ? 'أصدقاء' : 'Friends';
  String get wallet => isArabic ? 'المحفظة' : 'Wallet';
  String get gifts => isArabic ? 'معرض الهدايا' : 'Gift gallery';
  String get settings => isArabic ? 'الإعدادات' : 'Settings';
  String get coins => isArabic ? 'عملة' : 'coins';
  String get giftBalance => isArabic ? 'رصيد العملات' : 'Coin balance';
  String get transactions => isArabic ? 'سجل المعاملات' : 'Transactions';
  String get rechargePackages => isArabic ? 'باقات العملات' : 'Coin packages';
  String get demoOnly => isArabic ? 'حزمة نقدية' : 'Paid package';
  String get noPayments => isArabic
      ? 'لا توجد مدفوعات أو معاملات حقيقية.'
      : 'No real payments or transactions are available.';
  String get unavailable => isArabic
      ? 'هذه الميزة غير متاحة حاليًا.'
      : 'This feature is currently unavailable.';
  String get chooseGift => isArabic ? 'اختر هدية' : 'Choose a gift';
  String get select => isArabic ? 'تحديد' : 'Select';
  String get selected => isArabic ? 'تم التحديد' : 'Selected';
  String get noResults => isArabic ? 'لا توجد نتائج' : 'No results found';
  String get settingsTitle => isArabic ? 'تفضيلات التطبيق' : 'App preferences';
  String get language => isArabic ? 'لغة التطبيق' : 'App language';
  String get arabic => 'العربية';
  String get english => 'English';
  String get back => isArabic ? 'رجوع' : 'Back';
  String get notifications => isArabic ? 'الإشعارات' : 'Notifications';
  String get noNotifications =>
      isArabic ? 'أنت على اطلاع بكل جديد' : 'You are all caught up';
  String get newMoment =>
      isArabic ? 'شارك فكرة لطيفة اليوم' : 'Share a little thought today';
  String get likedMoment =>
      isArabic ? 'لحظة جميلة من مجتمعنا' : 'A lovely moment from the community';
  String get follow => isArabic ? 'متابعة' : 'Follow';
  String get followingState => isArabic ? 'تتابعه' : 'Following';
  String get recentlyActive => isArabic ? 'نشط منذ قليل' : 'Active recently';
  String get seat => isArabic ? 'مقعد' : 'Seat';
  String get free => isArabic ? 'حُر' : 'Open';
  String get reserved => isArabic ? 'محجوز' : 'Taken';
  String get hostLabel => isArabic ? 'مضيف المجتمع' : 'Community host';
  String get openingGift => isArabic ? 'تفاصيل الهدية' : 'Gift details';
  String get giftCategoryWarm => isArabic ? 'لطيف' : 'Kind';
  String get giftCategorySpecial => isArabic ? 'مميز' : 'Special';
  String get chooseLanguage =>
      isArabic ? 'اختر لغة العرض' : 'Choose display language';
  String get tryAgain => isArabic ? 'حاول مجددًا' : 'Try again';
  String get apiHealthDiagnostic =>
      isArabic ? 'تشخيص صحة API (للتطوير)' : 'API health diagnostic (debug)';
  String get apiHealthDescription => isArabic
      ? 'يرسل طلب فحص اتصال واحدًا دون بيانات حساب.'
      : 'Sends one liveness request without account data.';
  String get debugDiagnosticOnly =>
      isArabic ? 'للتطوير فقط' : 'Debug builds only';
  String get messages => isArabic ? 'الرسائل' : 'Messages';
  String get supportTeam =>
      isArabic ? 'فريق دعم AMIR CHAT' : 'AMIR CHAT Support';
  String get supportPreview => isArabic
      ? 'مرحباً بك — جاهزون لمساعدتك.'
      : 'Welcome — we are here to help.';
  String get now => isArabic ? 'الآن' : 'Now';
  String get localChatNotice => isArabic
      ? 'وضع محلي: لن تُرسل الرسائل إلى فريق الدعم حتى تتصل خدمة الدردشة.'
      : 'Local mode: messages are not delivered to support until chat service is connected.';
  String get chatServerConnected => isArabic
      ? 'متصل بخادم الرسائل. توافر فريق الدعم يعتمد على وجود مشغّل.'
      : 'Connected to messaging server. Support availability depends on an operator.';
  String get chatServerDisconnected => isArabic
      ? 'انقطع الاتصال بالخادم؛ ستُحفظ الرسائل الجديدة محلياً مؤقتاً.'
      : 'Server disconnected; new messages will be kept locally for now.';
  String get localRoomChatNotice => isArabic
      ? 'وضع محلي: رسائل الغرفة لا تظهر للمشاركين الآخرين دون اتصال بالخادم.'
      : 'Local mode: room messages are not shared with others without the server.';
  String get sendMessageFailed =>
      isArabic ? 'تعذر إرسال الرسالة. حاول مرة أخرى.' : 'Message could not be sent. Please try again.';
  String get supportWelcome => isArabic
      ? 'مرحباً بك — اكتب رسالتك وسنساعدك عند اتصال خدمة الدعم.'
      : 'Welcome — send a message when the support service is connected.';
  String get messageHint => isArabic ? 'اكتب رسالتك...' : 'Write a message...';
  String get send => isArabic ? 'إرسال' : 'Send';
  String get localMessageSaved => isArabic
      ? 'حُفظت الرسالة على هذا الجهاز فقط.'
      : 'Message saved on this device only.';
  String get noTransactions =>
      isArabic ? 'لا توجد معاملات بعد.' : 'No transactions yet.';
  String get walletSignInRequired =>
      isArabic ? 'سجّل الدخول لعرض محفظتك.' : 'Sign in to view your wallet.';
  String get currentBalance => isArabic ? 'الرصيد الحالي' : 'Current balance';
  String get topUpOptions => isArabic ? 'خيارات الشحن' : 'Top-up options';
  String get paidPackage => isArabic ? 'باقة مدفوعة' : 'Paid package';
  String get paymentNotConfigured => isArabic
      ? 'الشحن غير متاح حالياً. لم يتم إعداد التحقق من Google Play، ولن يُخصم أي مبلغ.'
      : 'Top-up is unavailable. Google Play receipt verification is not configured; no payment will be charged.';
  String get giftSent => isArabic ? 'إهداء' : 'Gift sent';
  String get giftRefund => isArabic ? 'استرداد الهدية' : 'Gift reward';
  String get coinPurchase => isArabic ? 'شحن عملات' : 'Coin purchase';
  String get welcomeCoins => isArabic ? 'رصيد ترحيبي' : 'Welcome coins';
  String get aristocracyPurchase =>
      isArabic ? 'ترقية الأرستقراطية' : 'Aristocracy upgrade';
  String get unknownTransaction => isArabic ? 'معاملة' : 'Transaction';
  String get roomChat => isArabic ? 'دردشة الغرفة' : 'Room chat';
  String get roomMessageHint =>
      isArabic ? 'قل شيئاً للغرفة...' : 'Say something to the room...';
  String get musicQueue => isArabic ? 'قائمة الموسيقى' : 'Music queue';
  String get addSong => isArabic ? 'إضافة أغنية' : 'Add song';
  String get songName => isArabic ? 'اسم الأغنية' : 'Song name';
  String get noSongs =>
      isArabic ? 'لا توجد أغانٍ في القائمة' : 'No songs in queue';
  String get microphone => isArabic ? 'الميكروفون' : 'Microphone';
  String get microphoneAction =>
      isArabic ? 'طلب صلاحية الميكروفون' : 'Request microphone permission';
  String get microphoneReady =>
      isArabic ? 'تم منح صلاحية الميكروفون' : 'Microphone permission granted';
  String get microphonePermissionRequired =>
      isArabic ? 'صلاحية الميكروفون مطلوبة' : 'Microphone permission required';
  String get microphoneAccessActive => isArabic
      ? 'تم منح صلاحية الميكروفون على الجهاز.'
      : 'Microphone permission is granted on this device.';
  String get microphonePermissionHelp => isArabic
      ? 'يمكنك منح الصلاحية من إعدادات Android. البث الصوتي المباشر غير متصل حالياً.'
      : 'Allow permission in Android settings. Live voice streaming is not connected.';
  String get muteMicrophone => isArabic ? 'كتم الميكروفون' : 'Mute microphone';
  String get unmuteMicrophone =>
      isArabic ? 'إلغاء كتم الميكروفون' : 'Unmute microphone';
  String get takeSeatToUseMic => isArabic
      ? 'اجلس على مقعد لتفعيل الميكروفون.'
      : 'Take a seat to enable the microphone.';
  String get voiceDemoNotice => isArabic
      ? 'المقاعد وحالة الكتم محفوظة محلياً؛ البث الصوتي المباشر يحتاج خدمة صوت متصلة.'
      : 'Seat and mute state are local; live audio requires a connected voice service.';
  String get leaveSeat => isArabic ? 'مغادرة المقعد' : 'Leave seat';
  String get seatOccupiedByYou =>
      isArabic ? 'أنت جالس هنا' : 'You are seated here';
  String get seatMicrophoneState =>
      isArabic ? 'حالة الميكروفون' : 'Microphone state';
  String get seatFree => isArabic ? 'المقعد متاح' : 'Seat available';
  String get roomManagement => isArabic ? 'إدارة الغرفة' : 'Room management';
  String get manageRoom => isArabic ? 'إدارة الغرفة' : 'Manage room';
  String get capacity => isArabic ? 'السعة' : 'Capacity';
  String get addStars => isArabic ? 'إضافة 10 نجوم' : 'Add 10 stars';
  String get member => isArabic ? 'عضو' : 'Member';
  String get premiumMember => isArabic ? 'عضو مميز' : 'Premium member';
  String get togglePremium =>
      isArabic ? 'تبديل العضوية المميزة' : 'Toggle premium';
  String get removeMember => isArabic ? 'إزالة العضو' : 'Remove member';
  String get close => isArabic ? 'إغلاق' : 'Close';
  String get cancel => isArabic ? 'إلغاء' : 'Cancel';
  String get aristocracy => isArabic ? 'الأرستقراطية' : 'Aristocracy';
  String get aristocracyRanks =>
      isArabic ? 'مستويات الأرستقراطية' : 'Aristocracy ranks';
  String get aristocracyRewards =>
      isArabic ? '15 مستوى · مكافآت الهدايا' : '15 ranks · gift rewards';
  String get coinBalanceAndTransactions => isArabic
      ? 'رصيد العملات وسجل المعاملات'
      : 'Coin balance and transactions';
  String get giftGalleryDescription =>
      isArabic ? 'استعرض الهدايا المتاحة' : 'Browse the gift gallery';
  String get settingsDescription =>
      isArabic ? 'إعدادات اللغة والعرض' : 'Language and display settings';
  String get paidCoinPurchase =>
      isArabic ? 'شراء عملات مدفوعة' : 'Paid coin purchase';
  String get startGame => isArabic ? 'بدء اللعبة' : 'Start game';
  String get nextTurn => isArabic ? 'الدور التالي' : 'Next turn';
  String get nextRound => isArabic ? 'جولة جديدة' : 'New round';
  String get addPlayers =>
      isArabic ? 'أضف لاعبين للبدء' : 'Add players to start';
  String get playerHandle => isArabic ? 'اسم اللاعب' : 'Player handle';
  String get addPlayer => isArabic ? 'إضافة لاعب' : 'Add player';
  String get soloMode => isArabic ? 'فردي' : 'Solo';
  String get groupMode => isArabic ? 'جماعي' : 'Group';
  String get gameMode => isArabic ? 'نمط اللعب' : 'Game mode';
  String get gameRules => isArabic ? 'قواعد اللعبة' : 'Game rules';
  String get players => isArabic ? 'اللاعبون' : 'Players';
  String get vote => isArabic ? 'تصويت' : 'Vote';
  String get castVote => isArabic ? 'تسجيل التصويت' : 'Cast vote';
  String get voteForLiar =>
      isArabic ? 'صوّت لمن تظنه الكاذب' : 'Vote for who you think is the liar';
  String get drawTile => isArabic ? 'سحب قطعة' : 'Draw a tile';
  String get playCard => isArabic ? 'العب الورقة' : 'Play card';
  String get dominoTable => isArabic ? 'طاولة الدومينو' : 'Domino table';
  String get yourTiles =>
      isArabic ? 'قطع الدور الحالي' : 'Current player tiles';
  String get winner => isArabic ? 'الفائز' : 'Winner';
  String get turn => isArabic ? 'الدور' : 'Turn';
  String get noPlayableTile => isArabic
      ? 'لا توجد قطعة مناسبة؛ اسحب قطعة أو تجاوز الدور.'
      : 'No matching tile. Draw a tile or pass.';
  String get discussionPhase => isArabic ? 'مرحلة النقاش' : 'Discussion';
  String get votingPhase => isArabic ? 'مرحلة التصويت' : 'Voting';
  String get roundResult => isArabic ? 'نتيجة الجولة' : 'Round result';
  String get liarRules => isArabic
      ? 'يحصل الجميع على كلمة سرية باستثناء لاعب واحد. اطرحوا الأسئلة، ثم صوّتوا لاكتشاف الكاذب.'
      : 'Everyone receives a secret word except one player. Ask questions, then vote to find the liar.';
  String get soloGameNotice => isArabic
      ? 'أُضيف لاعبون افتراضيون لإكمال النمط الفردي.'
      : 'Local computer players were added for solo mode.';
  String get authSignIn => isArabic ? 'تسجيل الدخول' : 'Sign in';
  String get createAccount => isArabic ? 'إنشاء حساب' : 'Create account';
  String get displayName => isArabic ? 'الاسم الظاهر' : 'Display name';
  String get handle => isArabic ? 'اسم المستخدم' : 'Handle';
  String get password => isArabic ? 'كلمة المرور' : 'Password';
  String get pleaseWait => isArabic ? 'يرجى الانتظار...' : 'Please wait...';
  String get continueWithGoogle =>
      isArabic ? 'المتابعة باستخدام Google' : 'Continue with Google';
  String get alreadyHaveAccount =>
      isArabic ? 'لديك حساب؟ سجّل الدخول' : 'Already have an account? Sign in';
  String get newHereCreateAccount =>
      isArabic ? 'جديد هنا؟ أنشئ حساباً' : 'New here? Create account';
  String get authInvalidHandle => isArabic
      ? 'اسم المستخدم أو كلمة المرور غير صالحة.'
      : 'Handle or password is invalid.';
  String get authHandleTaken =>
      isArabic ? 'اسم المستخدم مستخدم بالفعل.' : 'Handle is already taken.';
  String get authInvalidCredentials => isArabic
      ? 'اسم المستخدم أو كلمة المرور غير صحيحة.'
      : 'Invalid handle or password.';
  String get authServerUnavailable =>
      isArabic ? 'تعذر الاتصال بالخادم.' : 'Unable to reach the server.';
  String get googleSignInFailed => isArabic
      ? 'تعذر تسجيل الدخول باستخدام Google.'
      : 'Google sign-in failed.';
  String get googleSignInUnavailable => isArabic
      ? 'اختيار حساب Google غير متاح.'
      : 'Google account selection is unavailable.';
  String get changeProfilePhoto =>
      isArabic ? 'تغيير صورة الملف الشخصي' : 'Change profile photo';
  String get galleryOpenFailed =>
      isArabic ? 'تعذر فتح معرض الصور' : 'Could not open the image gallery';
  String get sendGiftsToRoomMembers =>
      isArabic ? 'أرسل الهدايا إلى أعضاء الغرفة' : 'Send gifts to room members';
  String get giftGalleryNotice => isArabic
      ? 'تُخصم العملات من رصيد المحفظة المحلي أو الحساب.'
      : 'Coins are deducted from your wallet balance.';
  String get chooseGiftFromRoom => isArabic
      ? 'اختر هدية لإرسالها إلى أحد أعضاء الغرفة.'
      : 'Choose a gift to send to a room member.';
  String get available => isArabic ? 'متاح' : 'Available';
  String get apiHealthNotChecked => isArabic ? 'لم يتم الفحص' : 'Not checked';
  String get apiHealthConnected => isArabic ? 'متصل' : 'Connected';
  String get apiHealthConnectionFailed =>
      isArabic ? 'فشل الاتصال' : 'Connection failed';
  String get apiHealthTimeout => isArabic ? 'انتهت المهلة' : 'Timeout';
  String get apiHealthInvalidResponse =>
      isArabic ? 'استجابة غير صالحة' : 'Invalid response';
  String get checkApiHealth => isArabic ? 'فحص الاتصال' : 'Check API health';
  String get apiHealthRetryWait => isArabic
      ? 'انتظر قليلًا قبل إعادة الفحص.'
      : 'Wait a few seconds before checking again.';
}
