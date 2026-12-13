import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:wavezly/utils/number_formatter.dart';
import 'package:wavezly/widgets/hk/hk_icons.dart';

class AppStrings {
  AppStrings(this.locale);

  final Locale locale;

  static const LocalizationsDelegate<AppStrings> delegate =
      _AppStringsDelegate();

  static AppStrings of(BuildContext context) {
    final strings = Localizations.of<AppStrings>(context, AppStrings);
    assert(strings != null, 'AppStrings not found in context');
    return strings!;
  }

  /// Like [of], but falls back to Bangla when no [AppStrings] delegate is in
  /// scope (shared widgets pumped in isolation, e.g. widget tests).
  static AppStrings maybeOf(BuildContext context) =>
      Localizations.of<AppStrings>(context, AppStrings) ??
      AppStrings(const Locale('bn'));

  bool get isEnglish => locale.languageCode == 'en';

  String _text(String bangla, String english) {
    return isEnglish ? english : bangla;
  }

  String get appTitle => 'Halkhata';
  String get settingsTitle => _text('সেটিংস', 'Settings');
  String get appSettingsSection => _text('অ্যাপ সেটিংস', 'App settings');
  String get otherSection => _text('অন্যান্য', 'Other');
  String get edit => _text('এডিট করুন', 'Edit');
  String get logout => _text('লগ আউট', 'Log out');
  String get loggingOut => _text('লগআউট হচ্ছে...', 'Logging out...');

  String get userFallbackName => _text('হালখাতা ব্যবহারকারী', 'Halkhata user');
  String get phoneNotAdded =>
      _text('ফোন নম্বর যোগ করা হয়নি', 'Phone number not added');
  String get profileLoadFailed => _text(
      'প্রোফাইল তথ্য লোড করা যায়নি।', 'Could not load profile information.');
  String get profileNotReady => _text(
        'প্রোফাইল তথ্য এখনো প্রস্তুত নয়।',
        'Profile information is not ready yet.',
      );
  String get profileStatus => _text('প্রোফাইল স্টেটাস:', 'Profile status:');
  String get completeProfileForCard => _text(
        'ফ্রি বিজনেস কার্ড পেতে প্রোফাইল তথ্য ১০০% কমপ্লিট করুন',
        'Complete your profile to 100% to get a free business card.',
      );

  /// Credit rows of the Settings subscription card.
  String smsCount(int n) => _text(
        '${NumberFormatter.formatIntToBengali(n)} এস এম এস',
        '$n SMS',
      );
  String minutesCount(int n) => _text(
        '${NumberFormatter.formatIntToBengali(n)} মিনিট',
        '$n min',
      );

  String get subscription => _text('সাবস্ক্রিপশন', 'Subscription');
  String get subscriptionPending =>
      _text('তথ্য শীঘ্রই যুক্ত হবে', 'Details will be added soon');
  String get subscriptionDetail => _text(
        'AI ক্রেডিট, SMS এবং প্যাকেজ তথ্য এখানে দেখানো হবে।',
        'AI credits, SMS, and package details will appear here.',
      );
  String get switchShop => _text('দোকান পরিবর্তন করুন', 'Switch shop');

  String get halkhataAppSettings =>
      _text('হালখাতা অ্যাপ সেটিংস', 'Halkhata app settings');
  String get appSettings => _text('অ্যাপ সেটিংস', 'App settings');
  String get cashCounter => _text('ক্যাশ কাউন্টার', 'Cash counter');
  String get webApp => _text('হালখাতা ওয়েব অ্যাপ', 'Halkhata web app');
  String get appTraining => _text('অ্যাপ ট্রেইনিং', 'App training');
  String get language => _text('ভাষা', 'Language');
  String get currency => _text('কারেন্সি', 'Currency');
  String get businessCard => _text('বিজনেস কার্ড', 'Business card');
  String get cardProfileCompletion =>
      _text('প্রোফাইল সম্পূর্ণতা', 'Profile completion');
  String get cardCompleteProfile =>
      _text('প্রোফাইল সম্পূর্ণ করুন', 'Complete profile');
  String get cardEditProfile => _text('প্রোফাইল এডিট করুন', 'Edit profile');
  String get cardMissing => _text('বাকি আছে:', 'Missing:');
  String get cardFieldShopName => _text('দোকানের নাম', 'Shop name');
  String get cardFieldOwnerName => _text('মালিকের নাম', 'Owner name');
  String get cardFieldPhone => _text('মোবাইল', 'Mobile');
  String get cardFieldAddress => _text('ঠিকানা', 'Address');
  String get cardFieldEmail => _text('ইমেইল', 'Email');
  String get cardFieldPhoto => _text('ছবি', 'Photo');
  String get cardChooseTemplate =>
      _text('টেমপ্লেট বেছে নিন', 'Choose a template');
  String get cardTemplateClassic => _text('ক্লাসিক', 'Classic');
  String get cardTemplateModern => _text('মডার্ন', 'Modern');
  String get cardTemplateDark => _text('ডার্ক', 'Dark');
  String get cardTemplateMinimal => _text('মিনিমাল', 'Minimal');
  String get cardScanToCall => _text('স্ক্যান করে কল করুন', 'Scan to call');
  String get cardAddPhoneForQr => _text(
        'QR কোডের জন্য মোবাইল নম্বর যোগ করুন',
        'Add a mobile number to show the QR code',
      );
  String get cardDownload => _text('ডাউনলোড', 'Download');
  String get cardPrint => _text('প্রিন্ট', 'Print');
  String get cardSavedToGallery =>
      _text('কার্ড গ্যালারিতে সেভ হয়েছে', 'Card saved to gallery');
  String get cardGalleryDenied => _text(
        'গ্যালারিতে সেভ করার অনুমতি পাওয়া যায়নি',
        'Permission to save to the gallery was denied',
      );
  String get addShortcut => _text('শর্টকাট এড করুন', 'Add shortcut');
  String get appTrainingComingSoon => _text('অ্যাপ ট্রেনিং', 'App training');

  String get bkashNagadQr => _text('বিকাশ/নগদ কিউ আর', 'bKash/Nagad QR');
  String get customCategory => _text('কাস্টম ক্যাটাগরি', 'Custom category');
  String get decimalPoint => _text('দশমিক পয়েন্ট', 'Decimal point');
  String get dataBackup => _text('ডাটা ব্যাকআপ', 'Data backup');
  String get recycleBin => _text('রিসাইকেল বিন', 'Recycle bin');
  String get appLock => _text('অ্যাপ লক', 'App lock');
  String get dataDownload => _text('ডাটা ডাউনলোড', 'Data download');
  String get dataDownloadSubtitle =>
      _text('অ্যাপের সকল তথ্য ডাউনলোড', 'Download all app data');
  String get appReset => _text('অ্যাপ রিসেট', 'App reset');
  String get appResetSubtitle => _text(
        'রিসেট করলে অ্যাপের সকল তথ্য মুছে যাবে',
        'Resetting will erase all app data.',
      );

  String get featureRequest => _text('ফিচার অনুরোধ', 'Feature request');
  String get growthPartner =>
      _text('হালখাতা গ্রোথ পার্টনার', 'Halkhata growth partner');
  String get facebookCommunity =>
      _text('ফেসবুক কমিউনিটি', 'Facebook community');

  String get languageSheetTitle => _text('অ্যাপের ভাষা', 'App language');
  String get languageSheetSubtitle =>
      _text('English বা বাংলা বেছে নিন', 'Choose English or বাংলা');
  String get english => 'English';
  String get bangla => 'বাংলা';
  String get englishShort => 'Eng';
  String get banglaShort => 'বাং';
  String currentLanguageLabel(String languageCode) {
    return languageCode == 'en' ? english : bangla;
  }

  String get loginTitle => _text('আপনার হালখাতা অ্যাকাউন্টে\nলগ ইন করুন',
      'Log in to your Halkhata\naccount');
  String get mobileNumberLabel => _text('মোবাইল নম্বর', 'Mobile number');
  String get mobileNumberHint => _text('মোবাইল নং', 'Mobile no.');
  String get continueText => _text('এগিয়ে যান', 'Continue');
  String get helpline => _text('হেল্প লাইন', 'Helpline');
  String get securityBanner => _text(
        'আপনার তথ্য থাকবে ১০০% সুরক্ষিত',
        'Your information stays 100% secure',
      );
  String get invalidPhoneFormat => _text(
        'সঠিক মোবাইল নম্বর দিন (01XXXXXXXXX)',
        'Enter a valid mobile number (01XXXXXXXXX)',
      );
  String get genericRetryError => _text('সমস্যা হয়েছে। আবার চেষ্টা করুন',
      'Something went wrong. Please try again.');
  String get helplineTapped =>
      _text('হেল্প লাইন চাপা হয়েছে', 'Helpline tapped');

  String comingSoon(String label) {
    return isEnglish ? '$label coming soon.' : '$label শীঘ্রই যুক্ত হবে।';
  }

  String get cashCounterLiveUpdated => _text(
        'ক্যাশ কাউন্টার হিসাব লাইভ আপডেট হয়।',
        'Cash counter totals update live.',
      );
  String get cashCounterHistoryLater => _text(
        'ক্যাশ কাউন্টার হিস্ট্রি পরে যোগ হবে।',
        'Cash counter history will be added later.',
      );

  String get appLockEnabledMessage =>
      _text('অ্যাপ লক চালু করা হয়েছে।', 'App lock enabled.');
  String get appLockDisabledMessage =>
      _text('অ্যাপ লক বন্ধ করা হয়েছে।', 'App lock disabled.');
  String get appLockSaveFailed => _text(
        'অ্যাপ লক সেটিংস সংরক্ষণ করা যায়নি।',
        'Could not save the app lock setting.',
      );

  String get backupInProgress => _text(
        'ডাটা ব্যাকআপ চলছে। অনুগ্রহ করে অপেক্ষা করুন।',
        'Data backup is already running. Please wait.',
      );
  String get backupOffline => _text(
        'ইন্টারনেট সংযোগ ছাড়া ব্যাকআপ করা যাবে না।',
        'Backup requires an internet connection.',
      );
  String get backupFailed => _text(
      'ডাটা ব্যাকআপ সম্পন্ন করা যায়নি।', 'Could not complete data backup.');
  String backupSuccessCount(int count) {
    return isEnglish
        ? 'Data backup complete. Synced $count records.'
        : 'ডাটা ব্যাকআপ সম্পন্ন হয়েছে। $count টি রেকর্ড সিঙ্ক হয়েছে।';
  }

  String get backupSuccessNoChanges => _text(
        'ডাটা ব্যাকআপ সম্পন্ন হয়েছে। নতুন কোনো পরিবর্তন ছিল না।',
        'Data backup complete. No new changes were found.',
      );

  String get resetConfirmation => _text(
        'অ্যাপ রিসেট করলে আপনার সকল লোকাল ডাটা মুছে যেতে পারে। আপনি কি নিশ্চিত?',
        'Resetting the app may erase all local data. Are you sure?',
      );
  String get no => _text('না', 'No');
  String get yes => _text('হ্যাঁ', 'Yes');
  String get reset => _text('রিসেট', 'Reset');
  String get appResetNotAvailable => _text(
        'অ্যাপ রিসেট এখনো চালু হয়নি। পরে যুক্ত করা হবে।',
        'App reset is not available yet. It will be added later.',
      );

  // হালখাতা app settings screen
  String get settingsGeneralSection => _text('সাধারণ', 'General');
  String get settingsSecuritySection =>
      _text('নিরাপত্তা ও দোকান', 'Security & shop');
  String get settingsDataSection => _text('ডাটা', 'Data');
  String get settingsDangerSection => _text('সতর্কতা', 'Danger zone');
  String get bkashNagadQrSubtitle =>
      _text('পেমেন্ট নেওয়ার কিউ আর কোড', 'QR codes for receiving payments');
  String get customCategorySubtitle => _text(
      'প্রোডাক্ট ক্যাটাগরি তৈরি ও মুছুন', 'Create and remove product categories');
  String decimalPlacesLabel(int places) => isEnglish
      ? '$places ${places == 1 ? 'place' : 'places'}'
      : '${'০১২'[places]} ঘর';
  String get decimalSheetTitle =>
      _text('দশমিকের পর কয় ঘর দেখাবে?', 'How many decimal places?');
  String get decimalSaved =>
      _text('দশমিক পয়েন্ট সংরক্ষণ হয়েছে।', 'Decimal places saved.');
  String get currencyReadOnly => _text(
      'বর্তমানে শুধু বাংলাদেশি টাকা (BDT) সমর্থিত।',
      'Only Bangladeshi Taka (BDT) is supported for now.');
  String get appLockSubtitle =>
      _text('অ্যাপ খুললে পিন চাইবে', 'Asks for your PIN when the app opens');
  String get appLockNoPin => _text(
      'আপনার পিন পাওয়া যায়নি। ইন্টারনেট চালু করে আবার চেষ্টা করুন।',
      'Could not get your PIN. Connect to the internet and try again.');
  String get dataBackupSubtitle =>
      _text('সব ডাটা সার্ভারে সংরক্ষণ করুন', 'Save all data to the server');
  String get dataDownloadPreparing =>
      _text('এক্সেল ফাইল তৈরি হচ্ছে...', 'Preparing the Excel file...');
  String get dataDownloadFailed =>
      _text('ডাটা ডাউনলোড করা যায়নি।', 'Could not download the data.');
  String get recycleBinSubtitle => _text(
      'মুছে ফেলা তথ্য ৩০ দিন পর্যন্ত ফেরত আনুন',
      'Restore deleted records for up to 30 days');
  String get appResetTitle => _text('অ্যাপ রিসেট করবেন?', 'Reset the app?');
  String get appResetWarning => _text(
        'এই দোকানের সকল প্রোডাক্ট, বিক্রি, কেনা, বাকি, খরচ ও ক্যাশবক্সের তথ্য এই ফোন ও সার্ভার থেকে মুছে যাবে। এটি আর ফেরত আনা যাবে না।',
        'All products, sales, purchases, dues, expenses and cashbox records of this shop will be erased from this phone and the server. This cannot be undone.',
      );
  String get appResetTypeToConfirm => _text(
      'নিশ্চিত করতে নিচে RESET বা রিসেট লিখুন',
      'Type RESET (or রিসেট) below to confirm');
  String get appResetting =>
      _text('অ্যাপ রিসেট হচ্ছে...', 'Resetting the app...');
  String get appResetDone =>
      _text('অ্যাপ রিসেট সম্পন্ন হয়েছে।', 'The app has been reset.');
  String get appResetOffline => _text(
      'অ্যাপ রিসেট করতে ইন্টারনেট সংযোগ লাগবে।',
      'An internet connection is needed to reset the app.');
  String get appResetFailed => _text(
      'অ্যাপ রিসেট করা যায়নি। আবার চেষ্টা করুন।',
      'Could not reset the app. Please try again.');
  String get cancel => _text('বাতিল', 'Cancel');

  // Shop switcher (দোকান পরিবর্তন)
  String get shopListTitle => _text('আমার দোকান', 'My shops');
  String get activeShop => _text('চালু আছে', 'Active');
  String get addShop => _text('নতুন দোকান যোগ করুন', 'Add a new shop');
  String get shopNameLabel => _text('দোকানের নাম', 'Shop name');
  String get shopNameRequired =>
      _text('দোকানের নাম লিখুন', 'Enter the shop name');
  String get create => _text('তৈরি করুন', 'Create');
  String switchShopConfirm(String name) => isEnglish
      ? 'Switch to "$name"? The app will show that shop\'s data.'
      : '"$name" দোকানে যাবেন? অ্যাপে ওই দোকানের তথ্য দেখাবে।';
  String get switchingShop =>
      _text('দোকান পরিবর্তন হচ্ছে...', 'Switching shop...');
  String shopSwitched(String name) =>
      isEnglish ? 'Switched to $name.' : '$name দোকানে পরিবর্তন হয়েছে।';
  String get shopSwitchOffline => _text(
      'দোকান পরিবর্তন করতে ইন্টারনেট সংযোগ লাগবে।',
      'An internet connection is needed to switch shops.');
  String get shopSwitchFailed => _text(
      'দোকান পরিবর্তন করা যায়নি। আবার চেষ্টা করুন।',
      'Could not switch shops. Please try again.');
  String get shopListLoadFailed =>
      _text('দোকানের তালিকা লোড করা যায়নি।', 'Could not load your shops.');
  String get noShops => _text('কোনো দোকান পাওয়া যায়নি।', 'No shops found.');
  String get retry => _text('আবার চেষ্টা করুন', 'Try again');

  // bKash / Nagad QR
  String get bkash => _text('বিকাশ', 'bKash');
  String get nagad => _text('নগদ', 'Nagad');
  String paymentNumberLabel(String provider) =>
      isEnglish ? '$provider number' : '$provider নম্বর';
  String get paymentNumberInvalid => _text(
      'সঠিক ১১ ডিজিটের মোবাইল নম্বর দিন', 'Enter a valid 11-digit mobile number');
  String get paymentQrEmpty => _text(
      'নম্বর দিয়ে সংরক্ষণ করলে এখানে কিউ আর কোড দেখাবে।',
      'Save a number to see its QR code here.');
  String paymentQrScanHint(String provider) => isEnglish
      ? 'Scan to get the $provider number'
      : 'স্ক্যান করে $provider নম্বর নিন';
  String get saved => _text('সংরক্ষণ হয়েছে।', 'Saved.');
  String get share => _text('শেয়ার করুন', 'Share');
  String get rocket => _text('রকেট', 'Rocket');
  String get paymentAccountType => _text('অ্যাকাউন্টের ধরন', 'Account type');
  String get paymentPersonal => _text('পার্সোনাল', 'Personal');
  String get paymentMerchant => _text('মার্চেন্ট', 'Merchant');
  String get paymentAccountNumber => _text('অ্যাকাউন্ট নম্বর', 'Account number');
  String get paymentAccountName => _text('অ্যাকাউন্টের নাম', 'Account name');
  String get paymentAccountNameHint =>
      _text('যেমন: রহমান স্টোর', 'e.g. Rahman Store');
  String get paymentRocketNumberInvalid => _text(
      'সঠিক ১১ বা ১২ ডিজিটের রকেট নম্বর দিন',
      'Enter a valid 11 or 12-digit Rocket number');
  String get paymentUploadQr => _text('QR ছবি আপলোড করুন', 'Upload QR image');
  String get paymentChangeQrImage => _text('ছবি বদলান', 'Change image');
  String get paymentUseAutoQr =>
      _text('অটো QR ব্যবহার করুন', 'Use generated QR');
  String get paymentUploading => _text('আপলোড হচ্ছে...', 'Uploading...');
  String get paymentUploadFailed => _text(
      'ছবি আপলোড করা যায়নি। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
      'Could not upload the image. Check your internet and try again.');
  String get paymentScanToPay =>
      _text('স্ক্যান করে পেমেন্ট করুন', 'Scan to pay');
  String get paymentQrPlaceholder => _text(
      'অ্যাকাউন্ট নম্বর দিলে এখানে QR দেখাবে',
      'Enter an account number to see the QR here');
  String get paymentPrintOnReceipt =>
      _text('রিসিপ্টে QR প্রিন্ট করুন', 'Print QR on receipt');
  String get paymentShowOnline =>
      _text('অনলাইন শপে দেখান', 'Show on online shop');
  String get paymentSaveFirst => _text(
      'শেয়ার করার আগে নম্বর দিন', 'Enter a number before sharing');
  String get paymentQrHelpTitle => _text('কিভাবে কাজ করে', 'How it works');
  String get paymentQrHelpBody => _text(
      '• বিকাশ, নগদ বা রকেট বেছে নিয়ে আপনার অ্যাকাউন্ট নম্বর ও নাম দিন।\n'
          '• নিজের মার্চেন্ট QR থাকলে তার ছবি আপলোড করুন, না থাকলে নম্বর থেকে QR তৈরি হবে।\n'
          '• "রিসিপ্টে QR প্রিন্ট করুন" চালু থাকলে বিক্রয়ের রিসিপ্টে QR ছাপা হবে।\n'
          '• শেয়ার করে কাস্টমারকে QR পাঠাতে পারবেন।',
      '• Pick bKash, Nagad or Rocket and enter your account number and name.\n'
          '• Upload your merchant QR image if you have one; otherwise a QR is made from the number.\n'
          '• With "Print QR on receipt" on, the QR is printed on sale receipts.\n'
          '• Share the QR to send it to customers.');

  // ---- Online store settings (স্টোর সেটিংস) ----
  String get storeSettings => _text('স্টোর সেটিংস', 'Store settings');
  String get storeChangeCover =>
      _text('কভার ছবি পরিবর্তন করুন', 'Change cover photo');
  String get storeChangeLogo => _text('লোগো পরিবর্তন করুন', 'Change logo');
  String get storeName => _text('শপের নাম', 'Shop name');
  String get storeNameRequired =>
      _text('শপের নাম দিন', 'Enter the shop name');
  String get storeLink => _text('শপের লিংক', 'Shop link');
  String get storeLinkAvailable =>
      _text('লিংকটি ব্যবহারযোগ্য', 'This link is available');
  String get storeLinkTaken =>
      _text('এই লিংকটি পাওয়া যাচ্ছে না', 'This link is not available');
  String get storeLinkInvalid => _text(
      'ইংরেজি ছোট অক্ষর, সংখ্যা ও - দিয়ে ৩–৩০ অক্ষর',
      '3–30 lowercase letters, digits and -');
  String get storeLinkCheckFailed => _text(
      'লিংক যাচাই করা যায়নি। ইন্টারনেট দেখুন।',
      'Could not check the link. Check your internet.');
  String get storeDescription => _text('শপের বিবরণ', 'Shop description');
  String get storeDescriptionHint => _text(
      'আপনার দোকান সম্পর্কে সংক্ষেপে লিখুন...',
      'Write briefly about your shop...');
  String get storeMobile => _text('মোবাইল নম্বর', 'Mobile number');
  String get storeAddress => _text('ঠিকানা', 'Address');
  String get storeFacebook =>
      _text('ফেসবুক পেজ লিংক', 'Facebook page link');
  String get storeDeliveryCharge => _text('ডেলিভারি চার্জ', 'Delivery charge');
  String get storeInsideDhaka => _text('ঢাকার ভিতরে', 'Inside Dhaka');
  String get storeOutsideDhaka => _text('ঢাকার বাইরে', 'Outside Dhaka');
  String get storePaymentMethods => _text('পেমেন্ট মাধ্যম', 'Payment methods');
  String get storeCod => _text('ক্যাশ অন ডেলিভারি', 'Cash on delivery');
  String get storePaymentRequired => _text(
      'অন্তত একটি পেমেন্ট মাধ্যম চালু রাখুন',
      'Turn on at least one payment method');
  String get storeKeepLive => _text('শপ চালু রাখুন', 'Keep shop live');
  String get storeSave => _text('সেভ করুন', 'Save');
  String get storeSaved =>
      _text('স্টোর সেটিংস সেভ হয়েছে', 'Store settings saved');
  String get storeSaveFailed => _text(
      'সেভ করা যায়নি। আবার চেষ্টা করুন।', 'Could not save. Try again.');
  String get storeLoadFailed => _text(
      'স্টোর সেটিংস লোড করা যায়নি। ইন্টারনেট দেখুন।',
      'Could not load store settings. Check your internet.');
  String get storeHelpBody => _text(
      '• শপের লিংক দিয়ে কাস্টমার আপনার অনলাইন শপে ঢুকবে।\n'
          '• কভার ও লোগো ছবি শপের উপরে দেখাবে।\n'
          '• ডেলিভারি চার্জ অর্ডারের সাথে যোগ হবে।\n'
          '• "শপ চালু রাখুন" বন্ধ করলে শপটি কাস্টমার দেখতে পাবে না।',
      '• Customers open your online shop with the shop link.\n'
          '• The cover and logo show at the top of the shop.\n'
          '• The delivery charge is added to orders.\n'
          '• With "Keep shop live" off, customers cannot see the shop.');

  String get logoutConfirmation =>
      _text('আপনি কি লগআউট করতে চান?', 'Do you want to log out?');
  String get logoutTimeout => _text(
        'লগআউট সময় শেষ হয়েছে। আবার চেষ্টা করুন।',
        'Logout timed out. Please try again.',
      );
  String get logoutFailed => _text('লগআউট করা যায়নি। আবার চেষ্টা করুন।',
      'Could not log out. Please try again.');

  // Warranty (ওয়ারেন্টি)
  String get warrantyTitle => _text('ওয়ারেন্টি', 'Warranty');
  String get warrantyTabActive => _text('সক্রিয়', 'Active');
  String get warrantyTabExpiringSoon => _text('শীঘ্রই শেষ', 'Expiring soon');
  String get warrantyTabExpired => _text('মেয়াদ শেষ', 'Expired');
  String get warrantyClaimed => _text('ক্লেইম করা', 'Claimed');
  String get warrantyClaim => _text('ক্লেইম', 'Claim');
  String get warrantyAdd => _text('+ ওয়ারেন্টি যুক্ত করুন', '+ Add warranty');
  String get warrantySearchHint =>
      _text('পণ্য, সিরিয়াল বা কাস্টমার খুঁজুন',
          'Search product, serial or customer');
  String get warrantySoldOn => _text('বিক্রির তারিখ', 'Sold on');
  String get warrantyPeriod => _text('ওয়ারেন্টি', 'Warranty');
  String get warrantyExpiresOn => _text('মেয়াদ শেষ', 'Expires');
  String get warrantyDaysLeft => _text('দিন বাকি', 'days left');
  String get warrantyExpiredLabel => _text('মেয়াদ শেষ হয়েছে', 'Expired');
  String get warrantyEmpty =>
      _text('কোনো ওয়ারেন্টি নেই', 'No warranties here');
  String get warrantyClaimTitle => _text('ওয়ারেন্টি ক্লেইম', 'Warranty claim');
  String get warrantyClaimNoteHint =>
      _text('সমস্যা ও সমাধানের বিবরণ লিখুন', 'Describe the issue and fix');
  String get warrantyPreviousClaims => _text('আগের ক্লেইম', 'Earlier claims');
  String get warrantyClaimSaved =>
      _text('ক্লেইম সংরক্ষণ হয়েছে', 'Claim saved');
  String get warrantySaved =>
      _text('ওয়ারেন্টি যুক্ত হয়েছে', 'Warranty added');
  String get warrantySerial => _text('সিরিয়াল / IMEI', 'Serial / IMEI');
  String get warrantyCustomerName => _text('কাস্টমারের নাম', 'Customer name');
  String get warrantyCustomerPhone => _text('মোবাইল নম্বর', 'Mobile number');
  String get warrantyDuration => _text('মেয়াদ', 'Duration');
  String get save => _text('সংরক্ষণ করুন', 'Save');
  String get optional => _text('ঐচ্ছিক', 'optional');

  // Marketing (মার্কেটিং)
  String get marketingTitle => _text('মার্কেটিং', 'Marketing');
  String get marketingTabSms => _text('এস এম এস', 'SMS');
  String get marketingTabHistory => _text('ম্যাসেজ হিস্টোরি', 'Message history');
  String get smsRemaining => _text('এসএমএস অবশিষ্ট', 'SMS left');
  String get buySms => _text('এসএমএস কিনুন', 'Buy SMS');
  String get minutesRemaining => _text('মিনিট অবশিষ্ট', 'Minutes left');
  String get buyMinutes => _text('মিনিট কিনুন', 'Buy minutes');
  String get mobileNumber => _text('মোবাইল নম্বর', 'Mobile number');
  String get pickNumbers => _text('নম্বর নির্বাচন করুন', 'Pick numbers');
  String get recipientCustomers => _text('কাস্টমার', 'Customers');
  String get recipientEmployees => _text('কর্মচারী', 'Employees');
  String get recipientSuppliers => _text('সাপ্লায়ার', 'Suppliers');
  String get recipientPhonebook => _text('ফোনবুক', 'Phonebook');
  String get templateDueReminder => _text('বাকি রিমাইন্ডার', 'Due reminder');
  String get templateNewOffer => _text('নতুন অফার', 'New offer');
  String get templateEid => _text('ঈদ শুভেচ্ছা', 'Eid greetings');
  String get messageHint => _text('আপনার ম্যাসেজ লিখুন', 'Write your message');
  String get characters => _text('ক্যারেক্টার', 'characters');
  String get smsUnit => _text('ম্যাসেজ', 'SMS');
  String get sendVoiceMessage => _text('ভয়েস ম্যাসেজ পাঠান', 'Send voice message');
  String get sendMessage => _text('ম্যাসেজ পাঠান', 'Send message');
  String get soonAvailable => _text('শীঘ্রই আসছে', 'Coming soon');
  String get invalidMobileNumber =>
      _text('সঠিক মোবাইল নম্বর দিন (01XXXXXXXXX)', 'Enter a valid mobile number (01XXXXXXXXX)');
  String get noRecipients => _text('কমপক্ষে একজন প্রাপক বাছাই করুন', 'Pick at least one recipient');
  String get emptyMessage => _text('ম্যাসেজ লিখুন', 'Write a message');
  String get selectAll => _text('সবাই', 'All');
  String get done => _text('ঠিক আছে', 'Done');
  String get searchNameOrNumber => _text('নাম বা নম্বর দিয়ে খুঁজুন', 'Search name or number');
  String get noContactsWithPhone =>
      _text('মোবাইল নম্বরসহ কোনো কন্টাক্ট নেই', 'No contacts with a mobile number');
  String get contactsPermissionDenied =>
      _text('ফোনবুক দেখার অনুমতি দেওয়া হয়নি', 'Contacts permission was not granted');
  String get selectedRecipients => _text('বাছাই করা প্রাপক', 'Selected recipients');
  String get confirmSendTitle => _text('ম্যাসেজ পাঠাবেন?', 'Send message?');
  String get notEnoughSms => _text('পর্যাপ্ত এসএমএস নেই', 'Not enough SMS');
  String get sending => _text('পাঠানো হচ্ছে...', 'Sending...');
  String get noSmsHistory => _text('এখনো কোনো ম্যাসেজ পাঠানো হয়নি', 'No messages sent yet');
  String get smsHistoryLoadFailed =>
      _text('ম্যাসেজ হিস্টোরি লোড করা যায়নি। ইন্টারনেট সংযোগ পরীক্ষা করুন।', 'Could not load message history. Check your internet connection.');
  String get smsSent => _text('পাঠানো হয়েছে', 'Sent');
  String get smsFailed => _text('ব্যর্থ', 'Failed');
  String get buySmsTitle => _text('এসএমএস কিনুন', 'Buy SMS');
  String get pendingRequest => _text('পেন্ডিং অনুরোধ', 'Pending request');
  String get smsPackFootnote => _text(
      'আপনার পেমেন্ট যাচাই হওয়ার পর এসএমএস যোগ হবে।', 'SMS are added once your payment is verified.');

  // Stock history (স্টকের ইতিহাস)
  String get stockHistoryTitle => _text('স্টকের ইতিহাস', 'Stock history');
  String get periodDay => _text('দিন', 'Day');
  String get periodMonth => _text('মাস', 'Month');
  String get periodYear => _text('বছর', 'Year');
  String get periodAllTime => _text('সব সময়', 'All time');
  String get periodCustom => _text('কাস্টম', 'Custom');
  String get searchByProductName =>
      _text('পণ্যের নাম দিয়ে খুঁজুন', 'Search by product name');
  String get allProducts => _text('সব পণ্য', 'All products');
  String get selectProduct => _text('পণ্য বাছাই করুন', 'Select product');
  String get stockMovementSale => _text('বিক্রি', 'Sale');
  String get stockMovementPurchase => _text('কেনা', 'Purchase');
  String get stockMovementReturn => _text('ফেরত', 'Return');
  String get stockMovementAdjustment => _text('এডজাস্টমেন্ট', 'Adjustment');
  String get stockMovementOpening =>
      _text('প্রারম্ভিক স্টক', 'Opening stock');
  String get today => _text('আজ', 'Today');
  String get yesterday => _text('গতকাল', 'Yesterday');
  String get noStockMovements =>
      _text('কোনো স্টক পরিবর্তন পাওয়া যায়নি', 'No stock changes found');
  String get stockHistoryLoadFailed =>
      _text('স্টকের ইতিহাস লোড করা যায়নি', 'Could not load stock history');
  String get tryAgain => _text('আবার চেষ্টা করুন', 'Try again');
  String get timeMorning => _text('সকাল', 'AM');
  String get timeNoon => _text('দুপুর', 'PM');
  String get timeAfternoon => _text('বিকাল', 'PM');
  String get timeEvening => _text('সন্ধ্যা', 'PM');
  String get timeNight => _text('রাত', 'PM');

  // ---- F1: due ledger totals --------------------------------------------
  String get dueReceive => _text('পাবো', 'To receive');
  String get dueGive => _text('দিবো', 'To give');
  String get dueToReceive => _text('বাকি পাবো', 'Due to receive');
  String get dueHistory => _text('বাকির ইতিহাস', 'Due history');
  String dueNetReceive(String amount) => _text(
      'বাকী পাবো/দিবো হিসাবের পর সর্বমোট পাবো: $amount',
      'After dues to receive and give, net to receive: $amount');
  String dueNetGive(String amount) => _text(
      'বাকী পাবো/দিবো হিসাবের পর সর্বমোট দিবো: $amount',
      'After dues to receive and give, net to give: $amount');
  String dueNetZero(String amount) => _text(
      'বাকী পাবো/দিবো হিসাবের পর সর্বমোট: $amount',
      'After dues to receive and give, net: $amount');

  // ---- F9: due ledger layout --------------------------------------------
  String get dueLedgerTitle => _text('বাকির খাতা', 'Due ledger');
  String get dueNew => _text('নতুন বাকি', 'New due');
  String get dueSearchHint =>
      _text('খুঁজুন (নাম,মোবাইল)', 'Search (name, mobile)');
  String get dueSort => _text('সাজান', 'Sort');
  String get dueNoResults =>
      _text('কোনো ফলাফল পাওয়া যায়নি', 'No results found');
  String get dueRoleCustomer => _text('কাস্টমার', 'Customer');
  String get dueRoleSupplier => _text('সাপ্লায়ার', 'Supplier');
  String get dueRoleEmployee => _text('কর্মচারী', 'Employee');
  String dueCountsLine(String customers, String suppliers, String employees) =>
      _text(
          'কাস্টমার ($customers) / সাপ্লায়ার ($suppliers) / কর্মচারী ($employees)',
          'Customers ($customers) / Suppliers ($suppliers) / Employees ($employees)');
  String dueUntil(String date) => _text('$date পর্যন্ত', 'until $date');
  String get dueNoTransactions => _text('কোনো লেনদেন নেই', 'No transactions');

  // ---- F10: expense screen ------------------------------------------------
  String get expenseTitle => _text('খরচ', 'Expense');
  String get expenseTotal => _text('মোট খরচ', 'Total expense');
  String get expenseList => _text('ব্যয়ের তালিকা', 'Expense list');
  String get expenseLastMonth => _text('গত মাসের তুলনা', 'Vs last month');
  String get expenseNoChange => _text('পরিবর্তন নেই', 'No change');
  String get expenseNoPrevious =>
      _text('গত মাসে খরচ ছিল না', 'No expense last month');
  String expenseMore(String percent) =>
      _text('$percent% বেশি', '$percent% more');
  String expenseLess(String percent) =>
      _text('$percent% কম', '$percent% less');
  String get expenseNew => _text('নতুন খরচ', 'New expense');
  String get expenseAddCategory => _text('খরচের খাত', 'Expense type');
  String get expenseSearchHint => _text('খোজ করুন', 'Search');
  String get expenseNoMatch =>
      _text('কোনো খরচের খাত পাওয়া যায়নি', 'No expense type found');
  String expenseLoadError(String error) => _text(
      'ডেটা লোড করতে সমস্যা হয়েছে: $error', 'Could not load data: $error',);
  String expenseCategoryError(String error) => _text(
      'খরচের খাত তৈরি করা যায়নি: $error',
      'Could not create the expense type: $error',);

  // ---- F12: business report ---------------------------------------------
  String get reportTitle => _text('ব্যবসার রিপোর্ট', 'Business report');
  String get reportPdf => _text('PDF ডাউনলোড', 'Download PDF');
  String get reportHelp => _text('সাহায্য', 'Help');
  String get reportHelpText =>
      _text('তারিখ ও সময়কাল বদলে হিসাব দেখুন', 'Change the date or period to see the figures');
  String get reportLoadError =>
      _text('রিপোর্ট লোড করা যায়নি', 'Could not load the report');
  String get reportPdfError =>
      _text('PDF তৈরি করা যায়নি', 'Could not create the PDF');
  String get reportSalesSection =>
      _text('সাধারণ বিক্রি রিপোর্ট', 'General sales report');
  String get reportBalance => _text('সর্বমোট ব্যালেন্স', 'Total balance');
  String get reportBalanceIn => _text(
      '(মোট বিক্রি + কাস্টমারের বাকির টাকা + অন্যান্য আয়)',
      '(Total sales + customer dues received + other income)',);
  String get reportBalanceOut => _text(
      '- (মোট কেনা + সাপ্লায়ারকে বাকির টাকা + অন্যান্য খরচ)',
      '- (Total purchases + supplier dues paid + other expenses)',);
  String reportOnDue(String amount) =>
      _text('বাকিতে $amount', 'On due $amount');
  String get reportProfit =>
      _text('পন্য বিক্রি থেকে লাভ', 'Profit from product sales');
  String get reportProfitCaption => _text(
      '(বিক্রিত পণ্যের বিক্রয় - ক্রয় মূল্য)',
      '(sale price - buy price of products sold)',);
  String get reportCash => _text('নগদ টাকা', 'Cash');
  String get reportDue => _text('বাকি', 'Due');
  String get reportTotal => _text('মোট', 'Total');
  String get reportOtherIncome => _text('অন্যান্য আয়', 'Other income');
  String get reportOtherExpense => _text('অন্যান্য খরচ', 'Other expenses');
  String get reportAddIncome => _text('আয় যোগ করুন', 'Add income');
  String get reportAddExpense => _text('ব্যয় যোগ করুন', 'Add expense');
  String get reportOthers => _text('অন্যান্য রিপোর্ট', 'Other reports');
  String get reportSales => _text('বিক্রি রিপোর্ট', 'Sales report');
  String get reportPurchases => _text('কেনা রিপোর্ট', 'Purchase report');
  String get reportStock => _text('স্টক রিপোর্ট', 'Stock report');
  String get reportExpenses => _text('খরচ রিপোর্ট', 'Expense report');
  String get reportTopCustomers => _text('সেরা কাস্টমার', 'Top customers');
  String get reportProfitLoss => _text('লাভ-ক্ষতি', 'Profit & loss');
  String get reportSuppliers => _text('সাপ্লায়ার রিপোর্ট', 'Supplier report');
  String get reportSaleReturns => _text('বিক্রি ফেরত', 'Sale returns');

  // ---- F11: stock book ----------------------------------------------------
  String get stockTitle => _text('স্টকের হিসাব', 'Stock book');
  String get stockTotalQty => _text('মোট মজুদ', 'Total stock');
  String get stockTotalValue => _text('মজুদ মূল্য', 'Stock value');
  String get stockSearchHint => _text('পণ্য খোজ করুন', 'Search products');
  String get stockFilterAll => _text('সব', 'All');
  String get stockFilterLow => _text('কম স্টক', 'Low stock');
  String get stockFilterOut => _text('স্টক শেষ', 'Out of stock');
  String get stockFilterCategory => _text('ক্যাটাগরি', 'Category');
  String get stockNoCategory => _text('কোনো ক্যাটাগরি নেই', 'No categories');
  String get stockNoProducts => _text('কোনো পণ্য নেই', 'No products');
  String get stockNoMatch =>
      _text('কোনো পণ্য পাওয়া যায়নি', 'No products found');
  String stockCount(String n) => _text('স্টক সংখ্যা $n', 'Stock $n');
  String get stockUpdateQty =>
      _text('পণ্য সংখ্যা আপডেট করুন', 'Update quantities');
  String get stockNoDetails =>
      _text('পণ্যের বিস্তারিত দেখা যাচ্ছে না', 'Product details unavailable');
  String stockLoadError(String error) =>
      _text('ত্রুটি: $error', 'Error: $error');

  // ---- F1: screen titles that match their Home tiles ---------------------
  String get productListTitle => _text('প্রোডাক্ট লিস্ট', 'Product list');
  String get addProduct => _text('প্রোডাক্ট যুক্ত করুন', 'Add product');
  String get buyTitle => _text('কেনা', 'Buy');
  String get salesBookTitle => _text('বেচার খাতা', 'Sales book');
  String get purchaseBookTitle => _text('কেনার খাতা', 'Purchase book');

  // ---- F1: add product ---------------------------------------------------
  String get openingStockHint => _text(
        'পূর্বের প্রোডাক্টের ক্ষেত্রে স্টকের পরিমাণ দিন। নতুন স্টক থাকলে জিরো পরিমাণ দিয়ে পরবর্তীতে স্টক আপডেট করুন।',
        'For existing products, enter the stock quantity. For new stock, enter zero and update the stock later.',
      );

  // ---- F1: settings profile and subscription status ----------------------
  String get addName => _text('নাম যোগ করুন', 'Add name');
  String get support24Hours =>
      _text('হালখাতায় ২৪ ঘণ্টা কাস্টমার সাপোর্ট', '24-hour customer support in Halkhata');
  String get billingTrialActive => _text('ট্রায়াল চলছে', 'Trial active');
  String get billingGrace => _text('গ্রেস পিরিয়ড', 'Grace period');
  String get billingActive => _text('সাবস্ক্রিপশন সক্রিয়', 'Subscription active');
  String get billingExpired => _text('মেয়াদ শেষ', 'Expired');
  String get billingCancelled => _text('বাতিল', 'Cancelled');
  String get billingPending => _text('অপেক্ষমাণ', 'Pending');
  String billingTrialEnds(String date) =>
      _text('ট্রায়াল শেষ হবে $date', 'Trial ends $date');
  String billingGraceEnds(String date) =>
      _text('গ্রেস পিরিয়ড শেষ হবে $date', 'Grace ends $date');
  String billingAccessUntil(String date) =>
      _text('$date পর্যন্ত ব্যবহার করা যাবে', 'Access until $date');
  String get billingReadOnly =>
      _text('শুধু দেখার মোড চালু আছে।', 'Read-only mode is enabled.');
  String get billingAwaitingActivation => _text(
      'সাবস্ক্রিপশন সক্রিয় হওয়ার অপেক্ষায়', 'Waiting for the subscription to be activated');

  // ---- F3: shared Hk widgets ---------------------------------------------
  String get hkBack => _text('পিছনে যান', 'Back');
  String get hkHelp => _text('সাহায্য', 'Help');
  String get hkFilter => _text('ফিল্টার', 'Filter');
  String get hkMore => _text('আরও', 'More');
  String get hkPdf => _text('PDF ডাউনলোড', 'Download PDF');
  String get hkSearch => _text('অনুসন্ধান করুন', 'Search');
  String get hkScanBarcode => _text('বারকোড স্ক্যান করুন', 'Scan barcode');
  String get hkPrevious => _text('আগের সময়', 'Previous period');
  String get hkNext => _text('পরের সময়', 'Next period');
  String get hkWhatsappSupport => _text('হোয়াটসঅ্যাপ সাপোর্ট', 'WhatsApp support');
  String get hkNotifications => _text('নোটিফিকেশন', 'Notifications');
  /// Screen-reader label of an illustrated [HkIcons] icon.
  String hkIconLabel(HkIcons icon) => switch (icon) {
        HkIcons.buy => _text('কেনা', 'Buy'),
        HkIcons.sell => _text('বেচা', 'Sell'),
        HkIcons.buyLedger => _text('কেনার খাতা', 'Purchase ledger'),
        HkIcons.sellLedger => _text('বেচার খাতা', 'Sales ledger'),
        HkIcons.dueLedger => _text('বাকির খাতা', 'Due ledger'),
        HkIcons.expenseLedger => _text('খরচের খাতা', 'Expense ledger'),
        HkIcons.expiredProducts => _text('মেয়াদোত্তীর্ণ পণ্য', 'Expired products'),
        HkIcons.stock => _text('স্টকের হিসাব', 'Stock'),
        HkIcons.topup => _text('টপ আপ', 'Top-up'),
        HkIcons.businessReport => _text('ব্যবসার রিপোর্ট', 'Business report'),
        HkIcons.cashbox => _text('ক্যাশবক্স', 'Cashbox'),
        HkIcons.productList => _text('প্রোডাক্ট লিস্ট', 'Product list'),
        HkIcons.warranty => _text('ওয়ারেন্টি', 'Warranty'),
        HkIcons.marketing => _text('মার্কেটিং', 'Marketing'),
        HkIcons.contacts => _text('যোগাযোগ', 'Contacts'),
        HkIcons.appAccess => _text('অ্যাপ অ্যাক্সেস', 'App access'),
        HkIcons.printer => _text('প্রিন্টার', 'Printer'),
        HkIcons.capital => _text('পুঁজি', 'Capital'),
        HkIcons.appTraining => _text('অ্যাপ ট্রেইনিং', 'App training'),
        HkIcons.growthPartner => _text('গ্রোথ পার্টনার', 'Growth partner'),
        HkIcons.recycleBin => _text('রিসাইকেল বিন', 'Recycle bin'),
        HkIcons.liveChat => _text('লাইভ চ্যাট', 'Live chat'),
        HkIcons.expenseSalary => _text('বেতন', 'Salary'),
        HkIcons.expensePurchase => _text('কেনা (খরচ)', 'Purchase (expense)'),
        HkIcons.expenseBill => _text('বিল', 'Bill'),
        HkIcons.expenseRent => _text('ভাড়া', 'Rent'),
        HkIcons.expenseDefault => _text('অন্যান্য খরচ', 'Other expense'),
        HkIcons.shopSettings => _text('স্টোর সেটিংস', 'Store settings'),
        HkIcons.onlineProducts => _text('অনলাইন প্রোডাক্ট', 'Online products'),
        HkIcons.orderList => _text('অর্ডার লিস্ট', 'Order list'),
        HkIcons.themes => _text('থিমস', 'Themes'),
        HkIcons.customDomain => _text('নিজস্ব ডোমেইন', 'Custom domain'),
        HkIcons.delivery => _text('ডেলিভারি মাধ্যম', 'Delivery'),
        HkIcons.appBuild => _text('অ্যাপ বিল্ড করুন', 'Build an app'),
        HkIcons.featuredProducts => _text('ফিচারড পণ্য', 'Featured products'),
        HkIcons.marketingSeo => _text('মার্কেটিং & SEO', 'Marketing & SEO'),
        HkIcons.shopPolicy => _text('শপ পলিসি', 'Shop policy'),
        HkIcons.fraudCheck => _text('ফ্রড চেক', 'Fraud check'),
        HkIcons.promoCode => _text('প্রোমো কোড', 'Promo code'),
        HkIcons.customization => _text('কাস্টমাইজেশন', 'Customisation'),
        HkIcons.message => _text('মেসেজ', 'Message'),
        HkIcons.website => _text('ওয়েবসাইট', 'Website'),
        HkIcons.linkCopy => _text('লিংক কপি', 'Copy link'),
        HkIcons.qrCode => _text('QR কোড', 'QR code'),
        HkIcons.commissionSales => _text('বিনা পুঁজিতে বিক্রি', 'Sell without capital'),
        HkIcons.rechargeBills => _text('রিচার্জ ও বিল', 'Recharge and bills'),
        HkIcons.doctor => _text('ডাক্তার', 'Doctor'),
        HkIcons.consult => _text('পরামর্শ', 'Expert advice'),
        HkIcons.successStory => _text('সফলতার গল্প', 'Success stories'),
        HkIcons.emptyState => _text('খালি অবস্থা', 'Empty'),
        HkIcons.notification => _text('নোটিফিকেশন', 'Notifications'),
        HkIcons.backup => _text('ডাটা ব্যাকআপ', 'Data backup'),
      };
  /// Two lines (label, then time), as the home header shows them.
  String hkLastBackup(String time) =>
      _text('সর্বশেষ ব্যাকআপঃ\n$time', 'Last backup:\n$time');
  String get hkTutorialPrompt => _text(
      'চলুন শিখে নেই কিভাবে এই ফিচারটি কাজ করে', "Let's learn how this feature works");

  // ---- F8: sell/buy ledgers, cashbox ----------------------------------------
  String get ledgerSearchHint => _text(
      'অনুসন্ধান করুন (নাম, মোবাইল, রিসিপ্ট)', 'Search (name, mobile, receipt)');
  String get noTransactionsYet =>
      _text('আপনার কোন লেনদেন করা নেই', 'You have no transactions yet');
  String get ledgerTotalSale => _text('মোট বিক্রি', 'Total sales');
  String get ledgerTotalBuy => _text('মোট কেনা', 'Total purchases');
  String get cashboxTitle => _text('ক্যাশবক্স', 'Cashbox');
  String get cashboxBalance => _text('ব্যালেন্স', 'Balance');
  String get cashIn => _text('ক্যাশ ইন', 'Cash in');
  String get cashOut => _text('ক্যাশ আউট', 'Cash out');
  String cashboxTotalTxns(String n) =>
      _text('মোট লেনদেনঃ $n', 'Total transactions: $n');
  String get cashboxCurrentDay => _text('বর্তমান দিন', 'Today');
  String get cashboxCurrentMonth => _text('বর্তমান মাস', 'This month');
  String get cashboxCurrentYear => _text('বর্তমান বছর', 'This year');
  String get cashboxHelpBody => _text(
      '• ক্যাশ ইন: দোকানের ক্যাশে টাকা ঢুকলে লিখুন\n'
          '• ক্যাশ আউট: ক্যাশ থেকে টাকা বের হলে লিখুন\n'
          '• ব্যালেন্স = ক্যাশ ইন − ক্যাশ আউট, বেছে নেওয়া সময়ের জন্য\n'
          '• দিন / মাস / বছর / সব সময় / কাস্টম দিয়ে সময় বাছুন, ‹ › দিয়ে আগের/পরের সময় দেখুন',
      '• Cash in: record money that comes into the shop cash\n'
          '• Cash out: record money that leaves the cash\n'
          '• Balance = cash in − cash out for the chosen period\n'
          '• Pick a period with the chips and step with ‹ ›');
  String get helpGotIt => _text('বুঝেছি', 'Got it');
  String get filterComingSoon => _text('ফিল্টার শীঘ্রই আসছে', 'Filter coming soon');

  // ---- F5: home ------------------------------------------------------------
  String get homeDemoShop => _text('ডেমো শপ দেখুন', 'View demo shop');
  String get homeDemoShopClose =>
      _text('ডেমো শপ ব্যানার বন্ধ করুন', 'Close demo shop banner');
  String get homeDemoShopFailed =>
      _text('শপ খোলা যায়নি', 'Could not open the shop');
  String get homeOnboardingIntro => _text(
        'হালখাতা অ্যাপ কিভাবে আপনার ব্যবসায় সাহায্য করবে, নিচের ধাপগুলো কমপ্লিট করলে বুঝতে পারবেন',
        'Complete the steps below to see how Halkhata helps your business',
      );
  String homeOnboardingPercent(String percent) =>
      _text('$percent % সম্পন্ন', '$percent % complete');
  String get onboardingProductTitle =>
      _text('প্রথম পণ্য যোগ করুন', 'Add your first product');
  String get onboardingProductBody => _text(
      'পণ্য যোগ করলে স্টক ও বিক্রির হিসাব নিজে থেকেই হবে।',
      'Stock and sales are tracked once you add products.');
  String get onboardingProductAction => _text('পণ্য যোগ করুন', 'Add product');
  String get onboardingSaleTitle =>
      _text('প্রথম বিক্রি করুন', 'Make your first sale');
  String get onboardingSaleBody => _text(
      'বিক্রি লিখে রাখলে দিন শেষে লাভ-ক্ষতি দেখতে পাবেন।',
      'Record sales to see your profit at the end of the day.');
  String get onboardingSaleAction => _text('বিক্রি করুন', 'Sell now');
  String get onboardingDueTitle =>
      _text('প্রথম বাকি লিখুন', 'Record your first due');
  String get onboardingDueBody => _text(
      'কাস্টমারের বাকি লিখে রাখুন, তাগাদা দিতে সুবিধা হবে।',
      'Keep customer dues here and remind them easily.');
  String get onboardingDueAction => _text('বাকির খাতা', 'Due book');
  String get onboardingProfileTitle =>
      _text('দোকানের প্রোফাইল সাজান', 'Set up your shop profile');
  String get onboardingProfileBody => _text(
      'দোকানের ঠিকানা দিলে রশিদ ও বিজনেস কার্ডে দেখাবে।',
      'Your address appears on receipts and the business card.');
  String get onboardingProfileAction =>
      _text('প্রোফাইল এডিট করুন', 'Edit profile');
  String get onboardingBackupTitle =>
      _text('ডাটা ব্যাকআপ নিন', 'Back up your data');
  String get onboardingBackupBody => _text(
      'ব্যাকআপ থাকলে ফোন হারালেও হিসাব হারাবে না।',
      'With a backup your records are safe even if you lose the phone.');
  String get onboardingBackupAction => _text('ব্যাকআপ নিন', 'Back up now');
  String get homeBalance => _text('ব্যালেন্স', 'Balance');
  String get homeTodaySales => _text('আজকের বিক্রি', "Today's sales");
  String get homeMonthSales => _text('এই মাসের বিক্রি', "This month's sales");
  String get homeTodayExpense => _text('আজকের ব্যয়', "Today's expense");
  String get homeMonthExpense => _text('এই মাসের ব্যয়', "This month's expense");
  String get homeDue => _text('বাকি', 'Due');
  String get homeDueGiven => _text('দিয়েছি', 'Given');
  String get homeDueTaken => _text('নিয়েছি', 'Taken');
  String get homeStockCount => _text('স্টক সংখ্যা', 'Stock count');
  String get homeDay => _text('দিন', 'Day');
  String get homeMonth => _text('মাস', 'Month');
  String get homeSell => _text('বেচা', 'Sell');
  String get homeBooksSection => _text('খাতা সমূহ', 'Books');
  String get homeBusinessSection =>
      _text('আপনার ব্যবসার জন্য', 'For your business');
  String get homeOtherSection => _text('অন্যান্য', 'Other');
  String get homeDueBook => _text('বাকির খাতা', 'Due book');
  String get homeExpenseBook => _text('খরচের খাতা', 'Expense book');
  String get homeExpiredProducts =>
      _text('মেয়াদোত্তীর্ণ পণ্য', 'Expired products');
  String get homeStockBook => _text('স্টকের হিসাব', 'Stock book');
  String get homeTopUp => _text('টপ আপ', 'Top up');
  String get homeBusinessReport => _text('ব্যবসার রিপোর্ট', 'Business report');
  String get homeCashbox => _text('ক্যাশবক্স', 'Cashbox');
  String get homeWarranty => _text('ওয়ারেন্টি', 'Warranty');
  String get homeMarketing => _text('মার্কেটিং', 'Marketing');
  String get homeContacts => _text('যোগাযোগ', 'Contacts');
  String get homeAppAccess => _text('অ্যাপ অ্যাক্সেস', 'App access');
  String get homePrinter => _text('প্রিন্টার', 'Printer');
  String get homeCapital => _text('পুঁজি', 'Capital');
  String get homeAppTraining => _text('অ্যাপ ট্রেইনিং', 'App training');
  String get homeGrowthPartner => _text('গ্রোথ পার্টনার', 'Growth partner');
  String get homeRecycleBin => _text('রিসাইকেল বিন', 'Recycle bin');
  String get homeLiveChatLine1 => _text('যেকোনো প্রয়োজনে', 'Need anything?');
  String get homeLiveChatLine2 => _text(
      'এক্সপার্টের কাছ থেকে সহায়তা নিন', 'Get help from an expert');
  String get homeLiveChat => _text('লাইভ চ্যাট', 'Live chat');
  String get homeNoPermission =>
      _text('এই ফিচারে আপনার অনুমতি নেই', "You don't have access to this");
  String get comingSoonTitle => _text('শীঘ্রই আসছে', 'Coming soon');
  String comingSoonBody(String feature) => _text(
      '$feature ফিচারটি নিয়ে আমরা কাজ করছি। খুব শীঘ্রই এটি চালু হবে।',
      "We're working on $feature. It will be available soon.");
  String get ok => _text('ঠিক আছে', 'OK');

  // ---- F6: sell -------------------------------------------------------------
  String get sellQuickSell => _text('দ্রুত বিক্রি', 'Quick sell');
  String get sellProductList => _text('প্রোডাক্ট লিস্ট', 'Product list');
  String get sellSearchProduct => _text('পণ্য খোজ করুন', 'Search products');
  String get sellStockCount => _text('স্টক সংখ্যা', 'Stock');
  String get sellSalePrice => _text('বিক্রয় মূল্য', 'Sale price');
  String get sellTotal => _text('সর্বমোট:', 'Total:');
  String get sellOpenCart => _text('কার্ট দেখুন', 'Open cart');
  String get sellSubmit => _text('সাবমিট', 'Submit');

  // ---- F7: buy --------------------------------------------------------------
  String get buyCostPrice => _text('ক্রয় মূল্য', 'Cost price');
  String buySelectedCount(String count) =>
      _text('পণ্য নির্বাচন করেছেনঃ $count', 'Products selected: $count');
  String get buyProducts => _text('পণ্য কিনুন', 'Buy products');
  String buySelectedBadge(String count) =>
      _text('$count টি নির্বাচিত', '$count selected');
  String get buyNoProducts => _text('কোনো পণ্য পাওয়া যায়নি', 'No products found');
  String get buyLoadError => _text('পণ্য লোড করতে ত্রুটি', 'Error loading products');
  String get buyRetry => _text('আবার চেষ্টা করুন', 'Retry');
  String get buyFilterTitle => _text('ফিল্টার নির্বাচন করুন', 'Choose a filter');
  String get buyFilterAll => _text('সব পণ্য', 'All products');
  String get buyFilterLow => _text('স্টক কম (১০ টির কম)', 'Low stock (under 10)');
  String get buyFilterOut => _text('স্টক শেষ (০ টি)', 'Out of stock');
  String get buyFilterIn => _text('স্টক আছে', 'In stock');
  String get buyClose => _text('বন্ধ করুন', 'Close');

  // ---- F13: product list ------------------------------------------------
  String get productSearchHint => _text('পণ্য খোঁজ করুন', 'Search products');
  String totalProductsCount(String count) =>
      _text('মোট পণ্য আছে: $count', 'Total products: $count');
  String get productFilterTitle =>
      _text('ক্যাটাগরি দিয়ে ফিল্টার', 'Filter by category');
  String get productFilterAll => _text('সব ক্যাটাগরি', 'All categories');
  String get productEmptyTitle => _text('কোন পণ্য নেই', 'No products');
  String get productEmptyHint => _text(
      'নতুন পণ্য যুক্ত করতে নিচের বাটনে ক্লিক করুন',
      'Tap the button below to add a product');
  String get productNoMatchTitle =>
      _text('কোন পণ্য পাওয়া যায়নি', 'No products found');
  String get productNoMatchHint =>
      _text('অন্য শব্দ দিয়ে খুঁজে দেখুন', 'Try another search');
  String get productCannotOpen =>
      _text('পণ্যের বিস্তারিত দেখা যাচ্ছে না', 'Product details unavailable');
  String get productCannotEdit =>
      _text('পণ্য সম্পাদনা করা যাচ্ছে না', 'This product cannot be edited');
  String get productEditAction => _text('সম্পাদনা করুন', 'Edit');
  String get productDeleteAction => _text('মুছে ফেলুন', 'Delete');
  String get productDeleteWhat => _text('এই পণ্যটি', 'this product');
  String get productAdded =>
      _text('পণ্য সফলভাবে যুক্ত হয়েছে', 'Product added');
  String get productAddFailed =>
      _text('পণ্য যুক্ত করতে ব্যর্থ হয়েছে', 'Could not add the product');
  String get productPdfFailed =>
      _text('পণ্যের PDF তৈরি করা যায়নি', 'Failed to export product PDF');
  String get productPdfAll => _text('সব পণ্য', 'All products');
  String productPdfSearch(String q) => _text('খোঁজ: $q', 'Search: $q');

  // ---- F13: add / edit product form --------------------------------------
  String get productNameLabel => _text('পণ্যের নাম', 'Product name');
  String get productNameHint => _text('পণ্যের নাম লিখুন', 'Enter product name');
  String get productNameRequired =>
      _text('পণ্যের নাম আবশ্যক', 'Product name is required');
  String get salePriceLabel => _text('বিক্রয় মূল্য', 'Sale price');
  String get salePriceHint => _text('বিক্রয় মূল্য লিখুন', 'Enter sale price');
  String get salePriceRequired =>
      _text('বিক্রয় মূল্য আবশ্যক', 'Sale price is required');
  String get stockInHandLabel => _text('বর্তমান মজুদ আছে', 'Current stock');
  String get stockCurrentLabel => _text('বর্তমান মজুদ', 'Current stock');
  String get stockQtyHint => _text('স্টকের পরিমাণ লিখুন', 'Enter stock quantity');
  String get purchasePriceLabel => _text('ক্রয়মূল্য', 'Purchase price');
  String get purchasePriceInputHint =>
      _text('ক্রয় মূল্য লিখুন', 'Enter purchase price');
  String get purchasePriceHint => _text(
      'পণ্যের ক্রয়মূল্য না দিলে ব্যবসার লাভ ক্ষতির হিসাব সঠিক ভাবে দেখা যাবে না',
      'Without a purchase price, profit and loss cannot be shown correctly');
  String get productAdvancedInfo =>
      _text('পণ্যের অ্যাডভান্স তথ্য', 'Advanced product details');
  String get barcodeLabel => _text('বারকোড', 'Barcode');
  String get barcodeHint =>
      _text('বারকোড নম্বর (ঐচ্ছিক)', 'Barcode number (optional)');
  String get barcodeLinked => _text(
      'এই প্রোডাক্টে বারকোড সফল ভাবে যুক্ত হয়েছে',
      'Barcode linked to this product');
  String get productSaveButton => _text('সেভ করুন', 'Save');
  String get productUpdateButton => _text('আপডেট করুন', 'Update');

  // অনলাইন শপ tab (F15)
  String get shopBannerTitle =>
      _text('আপনার দোকান এখন অনলাইনে', 'Your shop is now online');
  String get shopBannerBody => _text(
        'লিংক শেয়ার করুন, ঘরে বসেই অর্ডার নিন',
        'Share your link and take orders from home',
      );
  String get shopLive => _text('লাইভ', 'Live');
  String get shopOffline => _text('অফলাইন', 'Offline');
  String get shopActiveOrders => _text('অ্যাকটিভ অর্ডার', 'Active orders');
  String get shopOnlineProducts => _text('অনলাইন প্রোডাক্ট', 'Online products');
  String get shopEarnings => _text('আয় করেছেন', 'Earned');
  String get shopVisits => _text('ওয়েবসাইট ভিজিট', 'Website visits');
  String get shopWebsite => _text('ওয়েবসাইট', 'Website');
  String get shopCopyLink => _text('লিংক কপি', 'Copy link');
  String get shopQrCode => _text('QR কোড', 'QR code');
  String get shopMessage => _text('মেসেজ', 'Messages');
  String get shopOrderList => _text('অর্ডার লিস্ট', 'Order list');
  String get shopThemes => _text('থিমস', 'Themes');
  String get shopCustomDomain => _text('নিজস্ব ডোমেইন', 'Custom domain');
  String get shopDelivery => _text('ডেলিভারি মাধ্যম', 'Delivery partners');
  String get shopAppBuild => _text('অ্যাপ বিল্ড করুন', 'Build an app');
  String get shopFeatured => _text('ফিচারড পণ্য', 'Featured products');
  String get shopMarketing => _text('মার্কেটিং & SEO', 'Marketing & SEO');
  String get shopPolicy => _text('শপ পলিসি', 'Shop policy');
  String get shopFraudCheck => _text('ফ্রড চেক', 'Fraud check');
  String get shopPromoCode => _text('প্রোমো কোড', 'Promo code');
  String get shopCustomization => _text('কাস্টমাইজেশন', 'Customisation');
  String get shopComingSoon => _text('শীঘ্রই আসছে', 'Coming soon');
  String get shopWebsiteOpenFailed =>
      _text('ওয়েবসাইট খোলা যায়নি', 'Could not open the website');
  String get shopLinkCopied => _text('লিংক কপি হয়েছে', 'Link copied');
  String get shopDefaultName => _text('আমার দোকান', 'My shop');
  String shopShareText(String name, String url) => _text(
        '$name এর অনলাইন শপ ভিজিট করুন:\n$url',
        'Visit the online shop of $name:\n$url',
      );
  String get shopQrTitle => _text('স্টোরের QR কোড', 'Store QR code');
  String get shopQrBody => _text(
        'স্ক্যান করলেই কাস্টমার আপনার অনলাইন শপে চলে যাবে',
        'Customers who scan it go straight to your online shop',
      );
  String get shopShare => _text('শেয়ার করুন', 'Share');

  // বাড়তি আয় tab (F15)
  String get extraHeroTitle => _text(
        'আপনার দোকান থেকে বাড়তি আয় করুন',
        'Earn extra income from your shop',
      );
  String get extraHeroBody => _text(
        'সহজ ডিজিটাল সেবার মাধ্যমে প্রতিদিন অতিরিক্ত কমিশন ও মুনাফা অর্জন করুন।',
        'Earn extra commission and profit every day through simple digital services.',
      );
  String get extraConsultTitle =>
      _text('পরামর্শ নিন, ব্যবসা বাড়ান দ্বিগুণ', 'Get advice, double your business');
  String get extraConsultBody => _text(
        'আমাদের বিজনেস এক্সপার্টদের থেকে পরামর্শ নিন',
        'Get advice from our business experts',
      );
  String get extraContact => _text('যোগাযোগ করুন', 'Contact us');
  String get extraContactSheetTitle =>
      _text('বিজনেস এক্সপার্টের সাথে যোগাযোগ', 'Contact a business expert');
  String get extraWhatsapp =>
      _text('WhatsApp-এ মেসেজ করুন', 'Message on WhatsApp');
  String get extraWhatsappHint => _text(
        'সাধারণত কয়েক মিনিটের মধ্যে উত্তর দেওয়া হয়',
        'We usually reply within a few minutes',
      );
  String get extraCall => _text('কল করুন', 'Call');
  String get extraLinkFailed =>
      _text('লিংকটি খোলা যায়নি', 'Could not open the link');

  // Launch popups (PopupCoordinator).
  String get popupNotifTitle =>
      _text('নোটিফিকেশনের পারমিশন দিন', 'Allow notifications');
  String get popupNotifReasonStock => _text(
        'স্টক কমে গেলে সাথে সাথে জানিয়ে দেব',
        'We\'ll tell you right away when stock runs low',
      );
  String get popupNotifReasonDue => _text(
        'বাকি আদায়ের সময় হলে মনে করিয়ে দেব',
        'We\'ll remind you when a due payment is to be collected',
      );
  String get popupNotifAllow => _text('অনুমতি দিন', 'Allow');
  String get popupNotifLater => _text('পরে', 'Later');
  String get popupClose => _text('বন্ধ করুন', 'Close');
  String get ratingTitle => _text('মতামত দিন', 'Give feedback');
  String get ratingQuestion => _text(
        'হালখাতা অ্যাপের ব্যাপারে আপনার মন্তব্য কি?',
        'What do you think of the Halkhata app?',
      );
  String get ratingBad => _text('খারাপ', 'Bad');
  String get ratingGood => _text('ভালো', 'Good');
  String get feedbackPrompt => _text(
        'কোন জিনিসটা আপনার ভালো লাগেনি? আমাদের জানান, আমরা ঠিক করব।',
        'What didn\'t you like? Tell us and we\'ll fix it.',
      );
  String get feedbackMessageHint =>
      _text('আপনার মতামত লিখুন', 'Write your feedback');
  String get feedbackPhoneHint => _text(
        'ফোন নম্বর (ঐচ্ছিক)',
        'Phone number (optional)',
      );
  String get feedbackSend => _text('পাঠান', 'Send');
  String get feedbackSendFailed => _text(
        'পাঠানো যায়নি। ইন্টারনেট চেক করে আবার চেষ্টা করুন।',
        'Could not send. Check your internet and try again.',
      );
  String get feedbackThanks => _text('ধন্যবাদ!', 'Thank you!');
  String get feedbackThanksBody => _text(
        'আপনার মতামত আমরা পেয়েছি।',
        'We have received your feedback.',
      );

  // ---- F15c: অ্যাপ ট্রেইনিং ------------------------------------------------
  String get trainingTitle => _text('অ্যাপ ট্রেইনিং', 'App training');
  String get trainingTabVideos => _text('ট্রেনিং ভিডিও', 'Training videos');
  String get trainingTabGuides => _text('গাইডলাইন', 'Guides');
  String get trainingTabCall => _text('প্রশিক্ষণ কল', 'Training call');
  String get trainingVideosEmpty =>
      _text('শীঘ্রই ভিডিও যুক্ত হবে', 'Videos are coming soon');
  String get trainingVideosEmptyCta =>
      _text('প্রশিক্ষণ কল বুক করুন', 'Book a training call');
  String get trainingVideoNeedsInternet => _text(
      'ভিডিও দেখতে ইন্টারনেট সংযোগ প্রয়োজন', 'Video needs an internet connection');
  String get trainingVideoOpenFailed =>
      _text('ভিডিওটি খোলা যায়নি', 'Could not open the video');
  String get trainingBookButton => _text('ট্রেনিং বুক করুন', 'Book training');
  String get trainingBookedButton =>
      _text('অনুরোধ পাঠানো হয়েছে', 'Request sent');
  String get trainingBookConfirmTitle =>
      _text('ট্রেনিং কল বুক করবেন?', 'Book a training call?');
  String trainingBookConfirmBody(String? phone) => phone == null
      ? _text('আমাদের টিম আপনার নম্বরে কল করবে', 'Our team will call your number')
      : _text('আমাদের টিম $phone নম্বরে কল করবে', 'Our team will call $phone');
  String get trainingBookCancel => _text('বাতিল', 'Cancel');
  String get trainingBookConfirm => _text('বুক করুন', 'Book');
  String get trainingBookedSnack =>
      _text('আমরা শীঘ্রই আপনাকে কল করব', 'We will call you soon');
  String get trainingBookOffline =>
      _text('ইন্টারনেট সংযোগ প্রয়োজন', 'Internet connection needed');
  String get trainingBookFailed => _text(
      'অনুরোধ পাঠানো যায়নি। পরে আবার চেষ্টা করুন।',
      'Could not send the request. Please try again later.');

  // Guided tours (গাইডলাইন)
  String get tourPracticeBanner =>
      _text('অনুশীলন মোড — কিছু সেভ হবে না', 'Practice mode — nothing is saved');
  String get tourExitTitle => _text('ট্রেনিং বন্ধ করবেন?', 'Stop the training?');
  String get tourExitBody => _text(
      'বন্ধ করলে আপনি ট্রেনিং পেজে ফিরে যাবেন।',
      'You will go back to the training page.');
  String get tourExitStay => _text('চালিয়ে যান', 'Continue');
  String get tourExitLeave => _text('বন্ধ করুন', 'Stop');
  String get tourCancel => _text('বাতিল করুন', 'Cancel');
  String get tourLearnMore => _text('আরও শিখুন', 'Learn more');
  String get tourFinish => _text('শেষ করুন', 'Finish');
  String get tourNothingSaved => _text(
      'এটি অনুশীলন ছিল, কিছুই সেভ হয়নি।', 'This was practice; nothing was saved.');
  String get tourReceiptTotal => _text('মোট', 'Total');

  String get tourProductTitle => _text('পণ্য যোগ করে কিভাবে?', 'How to add a product');
  String get tourProductDesc => _text(
      'ধাপে ধাপে দেখে নিন কিভাবে নতুন পণ্য যোগ করবেন',
      'See step by step how to add a new product');
  String get tourProductStart => _text('পণ্য যোগ দেখি', 'Show me');
  String get tourProductStep1 =>
      _text('নতুন পণ্য যোগ করতে এই বাটনে চাপ দিন', 'Tap this button to add a product');
  String get tourProductStep2 =>
      _text('এখানে চাপ দিয়ে পণ্যের নাম লিখুন', 'Tap here and type the product name');
  String get tourProductStep3 => _text(
      'পণ্যটি কত দামে বিক্রি করবেন, এখানে দিন', 'Enter the selling price here');
  String get tourProductStep4 =>
      _text('এখন দোকানে কতগুলো আছে, তা দিন', 'Enter how many you have now');
  String get tourProductStep5 =>
      _text('পণ্যটি কত দামে কিনেছেন, এখানে দিন', 'Enter the buying price here');
  String get tourProductStep6 =>
      _text('সেভ করতে এই বাটনে চাপ দিন', 'Tap this button to save');
  String get tourProductDone =>
      _text('প্রোডাক্ট যোগ করা হয়েছে (অনুশীলন)', 'Product added (practice)');
  String get tourSampleProductName => _text('চা পাতা', 'Tea leaves');

  String get tourSellTitle => _text('কীভাবে পণ্য বিক্রি করবেন', 'How to sell');
  String get tourSellDesc => _text(
      'একটি বিক্রি শুরু থেকে শেষ পর্যন্ত করে দেখুন', 'Make a sale from start to finish');
  String get tourSellStart => _text('পণ্য বিক্রি করি', "Let's sell");
  String get tourSellStep1 =>
      _text('যে পণ্য বিক্রি করবেন, তাতে চাপ দিন', 'Tap the product you are selling');
  String get tourSellStep2 =>
      _text('নিচে চাপ দিয়ে কার্টে এগিয়ে যান', 'Tap below to go to the cart');
  String get tourSellStep3 =>
      _text('কতগুলো বিক্রি করছেন, এখানে দিন', 'Enter the quantity here');
  String get tourSellStep4 =>
      _text('পেমেন্টের জন্য এগিয়ে যান', 'Go on to payment');
  String get tourSellStep5 =>
      _text('টাকা কিভাবে পেলেন বেছে নিন: নগদ', 'Choose how you were paid: cash');
  String get tourSellStep6 =>
      _text('বিক্রি নিশ্চিত করতে এখানে চাপ দিন', 'Tap here to confirm the sale');
  String get tourSellDone =>
      _text('বিক্রি সম্পন্ন হয়েছে (অনুশীলন)', 'Sale completed (practice)');
  String get tourSampleSellProduct => _text('নমুনা পণ্য', 'Sample product');

  String get tourDueTitle =>
      _text('বাকির খাতা কিভাবে কাজ করে?', 'How the due ledger works');
  String get tourDueDesc => _text(
      'কাস্টমারকে বাকি দেওয়া আর তার হিসাব রাখা শিখে নিন',
      'Learn to give credit and keep track of it');
  String get tourDueStart => _text('বাকিতে লেনদেন', 'Credit sale');
  String get tourDueStep1 => _text(
      'মোট কত পাবেন আর কত দেবেন, এখানে দেখুন',
      'See here how much you will get and give');
  String get tourDueStep2 => _text(
      'যে কাস্টমারকে বাকি দেবেন, তাকে বেছে নিন', 'Choose the customer');
  String get tourDueStep3 =>
      _text('বাকি দিতে এই বাটনে চাপ দিন', 'Tap this button to give credit');
  String get tourDueStep4 => _text('বাকির পরিমাণ লিখুন', 'Enter the amount');
  String get tourDueStep5 => _text('সেভ করতে এখানে চাপ দিন', 'Tap here to save');
  String get tourDueDone =>
      _text('বাকি যোগ করা হয়েছে (অনুশীলন)', 'Credit added (practice)');
  String get tourSampleCustomer => _text('রহিম স্টোর', 'Rahim Store');

  String get tourReportTitle =>
      _text('পণ্যের লাভ-ক্ষতি দেখতে চান?', 'Want to see your profit?');
  String get tourReportDesc => _text(
      'ব্যবসার রিপোর্টে কোথায় কী আছে দেখে নিন', 'See what the business report shows');
  String get tourReportStart => _text('ব্যবসার রিপোর্ট', 'Business report');
  String get tourReportStep1 =>
      _text('আপনার অন্যান্য আয় ও ব্যয় এখানে দেখুন', 'Your other income and expenses');
  String get tourReportStep2 =>
      _text('সব বিক্রির রিপোর্ট এখানে দেখুন', 'The report of all your sales');
  String get tourReportStep3 =>
      _text('বিক্রি করা পণ্যের লাভ এখানে দেখুন', 'The profit on products sold');

  String get trainingCallTitle => _text(
      'অ্যাপ কিভাবে ব্যবহার করতে হবে বুঝতে পারছেন না?',
      'Not sure how to use the app?');
  String get trainingCallBody => _text(
      'আমাদের সাপোর্ট টিমকে ফোন করুন, আমরা ধাপে ধাপে দেখিয়ে দেব:',
      'Call our support team and we will walk you through it:');

  // ---- Subscription: plans, payment, hint box ------------------------------
  String get subGreetingTitle => _text('অভিনন্দন!', 'Congratulations!');
  String get subGreetingBody => _text(
      'আপনার ব্যবসার হিসাব গুছিয়ে রাখার সঠিক সিদ্ধান্ত নিচ্ছেন।',
      'You are making the right choice for your business records.');
  String get subPackagesTitle => _text('আমাদের প্যাকেজসমূহ', 'Our packages');
  String get subInvest =>
      _text('সাবস্ক্রিপশনে বিনিয়োগ করুন', 'Invest in a subscription');
  String get subPendingButton =>
      _text('রিকোয়েস্ট যাচাই চলছে', 'Request under review');
  String get subPendingTitle => _text('আপনার পেমেন্ট রিকোয়েস্ট যাচাই চলছে',
      'Your payment request is being checked');
  String subPendingDetail(String plan, String trxId) =>
      _text('$plan - ট্রানজেকশন আইডি: $trxId', '$plan - Transaction ID: $trxId');
  String get subLoadError => _text('সাবস্ক্রিপশন তথ্য লোড করা যাচ্ছে না।',
      'Could not load subscription details.');
  String get subNoPlans => _text('এই মুহূর্তে কোনো প্যাকেজ পাওয়া যাচ্ছে না।',
      'No packages are available right now.');
  String get subNoChannels => _text(
      'পেমেন্ট নম্বর এখনো কনফিগার করা হয়নি। সহায়তার জন্য যোগাযোগ করুন।',
      'Payment numbers are not set up yet. Please contact support.');
  String get subRetry => _text('আবার চেষ্টা করুন', 'Try again');
  String get subLimitedTime => _text('সীমিত সময়ের জন্য', 'For a limited time');
  String get subBenefit1Title =>
      _text('বাকির হিসাব এক ক্লিকে', 'Dues in one tap');
  String get subBenefit1Body => _text('কে কত দেবে, সব সময় হাতের কাছে',
      'Who owes what, always at hand');
  String get subBenefit2Title =>
      _text('মোবাইল + কম্পিউটার একসাথে', 'Phone and computer together');
  String get subBenefit2Body => _text('একই হিসাব দুই জায়গাতেই দেখুন',
      'The same books on both');
  String get subBenefit3Title =>
      _text('ইন্টারনেট ছাড়াও চলে', 'Works without internet');
  String get subBenefit3Body => _text('নেট এলে নিজে থেকেই সিঙ্ক হয়',
      'Syncs by itself when you are back online');
  String get subBenefit4Title =>
      _text('নিরাপদ ব্যাকআপ', 'Safe backup');
  String get subBenefit4Body => _text('ফোন হারালেও হিসাব হারাবে না',
      'Lose the phone, keep the books');
  String get subBenefit5Title =>
      _text('২৪ ঘণ্টা সাপোর্ট', '24-hour support');
  String get subBenefit5Body => _text('যেকোনো সমস্যায় আমরা পাশে আছি',
      'We are here whenever you need us');

  String get subPayTitle => _text('পেমেন্ট', 'Payment');
  String get subPayFor => _text('আপনি কিনছেন', 'You are buying');
  String get subPayMobileTitle =>
      _text('মোবাইল ব্যাংকিং', 'Mobile banking');
  String get subPayMobileNote => _text(
      'Send Money করে ট্রানজেকশন আইডি দিন। যাচাইয়ের পর প্যাকেজ চালু হবে।',
      'Send Money, then enter the transaction ID. The package starts once it is checked.');
  String get subPayManualTitle =>
      _text('ম্যানুয়াল পেমেন্ট', 'Manual payment');
  String get subPayManualNote => _text(
      'হোয়াটসঅ্যাপে আমাদের সাথে কথা বলে পেমেন্ট করুন',
      'Pay by chatting with us on WhatsApp');
  String get subPayWhatsApp => _text('হোয়াটসঅ্যাপ', 'WhatsApp');
  String subPayWhatsAppText(String plan, String amount) => _text(
      'আমি হালখাতার $plan ($amount) কিনতে চাই।',
      'I want to buy the Halkhata $plan ($amount).');
  String subPaySendMoneyTo(String number) =>
      _text('$number নম্বরে Send Money করুন', 'Send Money to $number');
  String get subPayAmount => _text('টাকার পরিমাণ', 'Amount');
  String get subPayCopy => _text('নম্বর কপি করুন', 'Copy number');
  String get subPayCopied => _text('নম্বর কপি করা হয়েছে', 'Number copied');
  String get subPayTrxId => _text('ট্রানজেকশন আইডি', 'Transaction ID');
  String get subPayTrxHint => _text('যেমন: 9CF2A7D8XY', 'e.g. 9CF2A7D8XY');
  String get subPaySubmit =>
      _text('পেমেন্ট রিকোয়েস্ট পাঠান', 'Send payment request');
  String get subPayNeedTrx =>
      _text('ট্রানজেকশন আইডি দিন।', 'Enter the transaction ID.');
  String get subPayFailed => _text(
      'রিকোয়েস্ট পাঠানো যায়নি। ট্রানজেকশন আইডি যাচাই করে আবার চেষ্টা করুন।',
      'Could not send the request. Check the transaction ID and try again.');
  String get subPaySent =>
      _text('রিকোয়েস্ট পাঠানো হয়েছে', 'Request sent');
  String get subPayFootnote => _text(
      'আপনার পেমেন্ট যাচাই হওয়ার পর সাবস্ক্রিপশন চালু হবে।',
      'Your subscription starts once the payment is checked.');
  String get subHintPrefix =>
      _text('সাবস্ক্রিপশন কিনতে', 'To buy a subscription');
  String get subHintLink => _text('এখানে ক্লিক করুন', 'tap here');
  String get subEpsTitle => _text('অনলাইন পেমেন্ট', 'Online payment');
  String get subEpsNote => _text(
      'বিকাশ, নগদ, রকেট, কার্ড বা ইন্টারনেট ব্যাংকিং। পেমেন্ট সফল হলেই প্যাকেজ চালু হবে।',
      'bKash, Nagad, Rocket, card or internet banking. The package starts as soon as the payment succeeds.');
  String get subEpsStarting =>
      _text('পেমেন্ট পেজ খোলা হচ্ছে…', 'Opening the payment page…');
  String get subEpsStartFailed => _text(
      'পেমেন্ট শুরু করা যায়নি। কিছুক্ষণ পর আবার চেষ্টা করুন।',
      'Could not start the payment. Please try again shortly.');
  String get subEpsWaitTitle =>
      _text('পেমেন্ট শেষ করুন', 'Finish the payment');
  String get subEpsWaitBody => _text(
      'ব্রাউজারে পেমেন্ট শেষ করে অ্যাপে ফিরে আসুন। আমরা নিজে থেকেই যাচাই করব।',
      'Finish paying in the browser, then come back. We check it automatically.');
  String get subEpsCheck => _text('পেমেন্ট যাচাই করুন', 'Check payment');
  String get subEpsReopen => _text('পেমেন্ট পেজ আবার খুলুন', 'Open the payment page again');
  String get subEpsStillPending => _text(
      'পেমেন্ট এখনো সম্পন্ন হয়নি।', 'The payment is not complete yet.');
  String get subEpsRejected => _text(
      'পেমেন্ট হয়নি। আবার চেষ্টা করুন বা অন্য মাধ্যম বেছে নিন।',
      'The payment did not go through. Try again or pick another method.');
  String get subEpsApproved => _text(
      'পেমেন্ট সফল! আপনার সাবস্ক্রিপশন চালু হয়েছে।',
      'Payment successful! Your subscription is active.');
  String homeOfferNowOnly(String price) =>
      _text('এখন মাত্র $price', 'Now only $price');

  // ---- Training-call slot booking ------------------------------------------
  String get onboardingCallTitle => _text('যোগাযোগ করুন', 'Talk to us');
  String get onboardingCallBody => _text(
      'সুবিধামতো সময় বেছে নিন, আমাদের টিম ফোন করে অ্যাপ শিখিয়ে দেবে।',
      'Pick a time and our team will call to show you the app.');
  String get slotBookButton => _text('স্লট বুক করুন', 'Book a slot');
  String get slotScreenTitle => _text('ট্রেনিং কল বুক করুন', 'Book a training call');
  String get slotIntro => _text(
      'আমাদের টিম আপনাকে ফোন করে ধাপে ধাপে অ্যাপ ব্যবহার শিখিয়ে দেবে। সুবিধামতো দিন ও সময় বেছে নিন।',
      'Our team will call and walk you through the app. Pick a day and time that suits you.');
  String get slotPickDay => _text('দিন বেছে নিন', 'Pick a day');
  String get slotPickTime => _text('সময় বেছে নিন', 'Pick a time');
  String get slotPhoneLabel => _text('যে নম্বরে কল করব', 'Number to call');
  String get slotNoteLabel =>
      _text('কিছু জানাতে চাইলে (ঐচ্ছিক)', 'Anything we should know (optional)');
  String get slotNoteHint => _text(
      'যেমন: বিক্রি ও বাকির হিসাব শিখতে চাই', 'e.g. I want to learn sales and dues');
  String get slotPhoneInvalid =>
      _text('সঠিক মোবাইল নম্বর দিন', 'Enter a valid mobile number');
  String get slotToday => _text('আজ', 'Today');
  String get slotTomorrow => _text('আগামীকাল', 'Tomorrow');
  String get slotFull => _text('পূর্ণ', 'Full');
  String slotFreeCount(int n) => _text(
      '${NumberFormatter.formatIntToBengali(n)}টি জায়গা খালি',
      '$n ${n == 1 ? 'place' : 'places'} left');
  String get slotDayFull =>
      _text('এই দিনের সব স্লট পূর্ণ', 'Every slot on this day is full');
  String get slotNoneTitle =>
      _text('এখন কোনো স্লট খালি নেই', 'No free slots right now');
  String get slotNoneBody => _text(
      'পরে আবার দেখুন, অথবা সরাসরি আমাদের ফোন করুন।',
      'Check again later, or call us directly.');
  String get slotCallUs => _text('ফোন করুন', 'Call us');
  String get slotOfflineTitle =>
      _text('ইন্টারনেট সংযোগ প্রয়োজন', 'Internet connection needed');
  String get slotOfflineBody => _text(
      'স্লট দেখতে ও বুক করতে ইন্টারনেট চালু করুন।',
      'Turn on the internet to see and book slots.');
  String get slotRetry => _text('আবার চেষ্টা করুন', 'Try again');
  String get slotLoadFailedTitle =>
      _text('স্লট দেখানো যাচ্ছে না', 'Could not load the slots');
  String get slotLoadFailedBody => _text(
      'কিছুক্ষণ পরে আবার চেষ্টা করুন, অথবা সরাসরি আমাদের ফোন করুন।',
      'Please try again in a while, or call us directly.');
  String get slotBookedSnack => _text(
      'স্লট বুক হয়েছে। নির্ধারিত সময়ে আমরা আপনাকে কল করব।',
      'Slot booked. We will call you at that time.');
  String get slotAlreadyBooked => _text(
      'আপনার একটি বুকিং আগে থেকেই আছে', 'You already have a booking');
  String get slotTakenSnack => _text(
      'এই স্লটটি এইমাত্র পূর্ণ হয়ে গেছে, অন্য সময় বেছে নিন',
      'That slot just filled up, please pick another time');
  String get slotGoneSnack => _text(
      'এই স্লটটি আর পাওয়া যাচ্ছে না, অন্য সময় বেছে নিন',
      'That slot is no longer available, please pick another time');
  String get slotYourBooking => _text('আপনার ট্রেনিং কল', 'Your training call');
  String get slotStatusRequested =>
      _text('অপেক্ষমাণ — আমরা নিশ্চিত করে কল করব', 'Pending — we will confirm and call');
  String get slotStatusScheduled => _text('নিশ্চিত হয়েছে', 'Confirmed');
  String get slotStatusPending => _text('অপেক্ষমাণ', 'Pending');
  String slotCallAt(String when) =>
      _text('কলের সময়: $when', 'Call time: $when');
  String get slotCancelBooking => _text('বুকিং বাতিল করুন', 'Cancel booking');
  String get slotCancelConfirmTitle =>
      _text('বুকিং বাতিল করবেন?', 'Cancel the booking?');
  String get slotCancelConfirmBody => _text(
      'পরে চাইলে আবার নতুন স্লট বুক করতে পারবেন।',
      'You can book a new slot again later.');
  String get slotCancelKeep => _text('না', 'No');
  String get slotCancelYes => _text('বাতিল করুন', 'Cancel it');
  String get slotCancelledSnack =>
      _text('বুকিং বাতিল হয়েছে', 'Booking cancelled');
  String get slotCancelFailed => _text(
      'বাতিল করা যায়নি। ইন্টারনেট চালু করে আবার চেষ্টা করুন।',
      'Could not cancel. Turn on the internet and try again.');

  static const _bnWeekdays = ['সোম', 'মঙ্গল', 'বুধ', 'বৃহস্পতি', 'শুক্র', 'শনি', 'রবি'];
  static const _enWeekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _enMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  /// "রবি" / "Sun".
  String weekdayShort(DateTime d) =>
      (isEnglish ? _enWeekdays : _bnWeekdays)[d.weekday - 1];

  /// "১৫ ডিসে" / "15 Dec".
  String dayMonth(DateTime d) => isEnglish
      ? '${d.day} ${_enMonths[d.month - 1]}'
      : NumberFormatter.formatBanglaDate(d);

  /// One clock time: "সকাল ১০টা", "বিকেল ৩:৩০" / "10:00 AM".
  String clockTime(int minutes) {
    final h = minutes ~/ 60;
    final m = minutes % 60;
    final h12 = h % 12 == 0 ? 12 : h % 12;
    if (isEnglish) {
      return '$h12:${m.toString().padLeft(2, '0')} ${h < 12 ? 'AM' : 'PM'}';
    }
    final period = h < 5
        ? 'রাত'
        : h < 12
            ? 'সকাল'
            : h < 15
                ? 'দুপুর'
                : h < 18
                    ? 'বিকেল'
                    : h < 20
                        ? 'সন্ধ্যা'
                        : 'রাত';
    final hour = NumberFormatter.formatIntToBengali(h12);
    final time = m == 0
        ? '$hourটা'
        : '$hour:${NumberFormatter.englishToBengali(m.toString().padLeft(2, '0'))}';
    return '$period $time';
  }

  /// "সকাল ১০টা – দুপুর ১২টা", "বিকেল ৩টা – ৫টা" / "10:00 AM – 12:00 PM".
  String slotWindow(int start, int end) {
    final a = clockTime(start);
    final b = clockTime(end);
    if (isEnglish) return '$a – $b';
    final pa = a.split(' ').first;
    final pb = b.split(' ').first;
    return pa == pb ? '$a – ${b.substring(pb.length + 1)}' : '$a – $b';
  }

  /// "রবি, ১৫ ডিসে · বিকেল ৩টা – ৫টা".
  String slotWhen(DateTime day, int start, int end) =>
      '${weekdayShort(day)}, ${dayMonth(day)} · ${slotWindow(start, end)}';
}

class _AppStringsDelegate extends LocalizationsDelegate<AppStrings> {
  const _AppStringsDelegate();

  @override
  bool isSupported(Locale locale) {
    return locale.languageCode == 'bn' || locale.languageCode == 'en';
  }

  @override
  Future<AppStrings> load(Locale locale) {
    return SynchronousFuture<AppStrings>(AppStrings(locale));
  }

  @override
  bool shouldReload(_AppStringsDelegate old) => false;
}
