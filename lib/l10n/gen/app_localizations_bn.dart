// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Bengali Bangla (`bn`).
class AppLocalizationsBn extends AppLocalizations {
  AppLocalizationsBn([String locale = 'bn']) : super(locale);

  @override
  String get appTitle => 'LanShare';

  @override
  String get tabNearby => 'কাছাকাছি';

  @override
  String get tabShare => 'শেয়ার';

  @override
  String get tabTransfers => 'ট্রান্সফার';

  @override
  String get tabSettings => 'সেটিংস';

  @override
  String get sharingBar => 'শেয়ার চলছে';

  @override
  String sharingBarPin(String pin) {
    return 'শেয়ার চলছে · পিন $pin';
  }

  @override
  String get cancel => 'বাতিল';

  @override
  String get save => 'সংরক্ষণ';

  @override
  String get clear => 'মুছুন';

  @override
  String get dismiss => 'বন্ধ করুন';

  @override
  String get disconnect => 'সংযোগ বিচ্ছিন্ন করুন';

  @override
  String get refresh => 'রিফ্রেশ';

  @override
  String get open => 'খুলুন';

  @override
  String get resume => 'আবার শুরু';

  @override
  String get discard => 'ফেলে দিন';

  @override
  String get tryAgain => 'আবার চেষ্টা করুন';

  @override
  String get removeFromHistory => 'ইতিহাস থেকে সরান';

  @override
  String get next => 'পরবর্তী';

  @override
  String get connect => 'সংযোগ করুন';

  @override
  String get address => 'ঠিকানা';

  @override
  String get addressHint => '192.168.1.10:47213';

  @override
  String get yes => 'হ্যাঁ';

  @override
  String get no => 'না';

  @override
  String securityCode(String code) {
    return 'নিরাপত্তা কোড $code';
  }

  @override
  String connectedTo(String name) {
    return '$name-এর সাথে সংযুক্ত';
  }

  @override
  String get netWifi => 'ওয়াই-ফাই';

  @override
  String get netHotspot => 'হটস্পট';

  @override
  String get netEthernet => 'ইথারনেট';

  @override
  String get netOther => 'নেটওয়ার্ক';

  @override
  String netChip(String kind, String address) {
    return '$kind · $address';
  }

  @override
  String get noLocalNetwork => 'কোনো লোকাল নেটওয়ার্ক নেই';

  @override
  String get nearbyTitle => 'কাছাকাছি ডিভাইস';

  @override
  String get lookAgain => 'আবার খুঁজুন';

  @override
  String get looking => 'শেয়ার করছে এমন ডিভাইস খোঁজা হচ্ছে…';

  @override
  String filesShared(int count) {
    return '$countটি ফাইল শেয়ার করা হয়েছে';
  }

  @override
  String peerSharingAt(String address) {
    return 'শেয়ার করছে · $address';
  }

  @override
  String get peerNotSharing => 'শেয়ার করছে না';

  @override
  String get scanQr => 'QR কোড স্ক্যান করুন';

  @override
  String get enterAddress => 'ঠিকানা লিখুন';

  @override
  String get helpTitle => 'খুঁজে পাচ্ছেন না?';

  @override
  String get helpSharing =>
      '• অন্য ডিভাইসে \"শেয়ার শুরু করুন\" চাপা হয়েছে কিনা দেখুন।';

  @override
  String get helpSameNetwork =>
      '• দুটি ডিভাইসই একই ওয়াই-ফাই বা হটস্পটে থাকতে হবে।';

  @override
  String get helpScan => '• বদলে প্রেরকের স্ক্রিনের QR কোড স্ক্যান করুন।';

  @override
  String get helpAddress => '• অথবা প্রেরকের স্ক্রিনে দেখানো ঠিকানা লিখুন।';

  @override
  String get helpIsolation =>
      '• ক্যাম্পাস, হোটেল ও পাবলিক ওয়াই-ফাই প্রায়ই ডিভাইসগুলোকে একে অপরকে দেখতে দেয় না: বদলে ফোনের হটস্পট ব্যবহার করুন।';

  @override
  String get enterPin => 'পিন লিখুন';

  @override
  String enterPinOf(String name) {
    return '$name-এ দেখানো পিন লিখুন';
  }

  @override
  String checkSecurityCode(String code) {
    return 'নিরাপত্তা কোড $code: প্রেরকের কোডের সাথে মিলিয়ে নিন।';
  }

  @override
  String pinLockedFor(int seconds) {
    return 'অনেকবার চেষ্টা হয়েছে। $seconds সেকেন্ড পরে আবার চেষ্টা করুন।';
  }

  @override
  String get checking => 'যাচাই হচ্ছে…';

  @override
  String get unlock => 'আনলক';

  @override
  String get pinBoxesLabel => 'পিন, ৬ সংখ্যা';

  @override
  String get enterAddressTitle => 'প্রেরকের স্ক্রিনে দেখানো ঠিকানা লিখুন';

  @override
  String get kindAll => 'সব';

  @override
  String get kindImages => 'ছবি';

  @override
  String get kindVideos => 'ভিডিও';

  @override
  String get kindAudio => 'অডিও';

  @override
  String get kindDocuments => 'ডকুমেন্ট';

  @override
  String get kindApps => 'অ্যাপ';

  @override
  String get kindOther => 'অন্যান্য';

  @override
  String get sortBy => 'সাজান';

  @override
  String get sortByName => 'নাম অনুযায়ী';

  @override
  String get sortBySize => 'আকার অনুযায়ী';

  @override
  String get sortByType => 'ধরন অনুযায়ী';

  @override
  String get files => 'ফাইল';

  @override
  String downloadingOne(String name) {
    return '$name ডাউনলোড হচ্ছে';
  }

  @override
  String downloadingMany(int count) {
    return '$countটি ফাইল ডাউনলোড হচ্ছে';
  }

  @override
  String get nothingShared =>
      'এই ডিভাইস এখন কিছু শেয়ার করছে না। রিফ্রেশ করতে নিচে টানুন।';

  @override
  String selectAll(int count) {
    return 'সব নির্বাচন ($count)';
  }

  @override
  String get unselectAll => 'নির্বাচন বাতিল';

  @override
  String downloadSelected(int count, String size) {
    return 'ডাউনলোড ($count) · $size';
  }

  @override
  String get download => 'ডাউনলোড';

  @override
  String get scanNotLanShare => 'এটি LanShare কোড নয়।';

  @override
  String get scanNoPermission =>
      'স্ক্যান করতে LanShare-এর ক্যামেরা লাগবে। সেটিংসে অনুমতি দিন, অথবা অন্যভাবে সংযোগ করুন।';

  @override
  String get scanNoCamera => 'ক্যামেরা পাওয়া যাচ্ছে না। অন্যভাবে সংযোগ করুন।';

  @override
  String get scanHint => 'প্রেরক ডিভাইসের QR কোডের দিকে ক্যামেরা ধরুন।';

  @override
  String get shareTitle => 'ফাইল শেয়ার করুন';

  @override
  String shareIntro(String name) {
    return 'একই ওয়াই-ফাই বা হটস্পটে থাকা মানুষ \"$name\" দেখতে পাবে এবং এই ফাইলগুলো ডাউনলোড করতে পারবে।';
  }

  @override
  String fileCountSize(int count, String size) {
    return '$countটি ফাইল · $size';
  }

  @override
  String get addFiles => 'ফাইল যোগ করুন';

  @override
  String get pickFiles => 'ফাইল বেছে নিন';

  @override
  String get pickFilesHint => 'যে ফাইলগুলো শেয়ার করতে চান সেগুলো বেছে নিন।';

  @override
  String get startSharing => 'শেয়ার শুরু করুন';

  @override
  String get stopSharing => 'শেয়ার বন্ধ করুন';

  @override
  String removeFile(String name) {
    return '$name সরান';
  }

  @override
  String get stopSharingQ => 'শেয়ার বন্ধ করবেন?';

  @override
  String stopSharingBody(int count) {
    return '$count জন সংযুক্ত আছেন। তাদের ডাউনলোড থেমে যাবে; আপনি আবার শেয়ার করলে তারা আবার শুরু করতে পারবেন।';
  }

  @override
  String get keepSharing => 'শেয়ার চালু রাখুন';

  @override
  String get stop => 'বন্ধ';

  @override
  String get networkLostBody =>
      'এখন কেউ আপনার কাছে পৌঁছাতে পারবে না। ওয়াই-ফাই আবার সংযুক্ত করুন বা হটস্পট চালু করুন; শেয়ার নিজে থেকেই চলবে।';

  @override
  String sharingAs(String name) {
    return '$name নামে শেয়ার চলছে';
  }

  @override
  String stopsAt(String time) {
    return '$time-এ নিজে থেকে বন্ধ হবে।';
  }

  @override
  String filesCount(int count) {
    return 'ফাইল ($count)';
  }

  @override
  String get pin => 'পিন';

  @override
  String pinSpoken(String digits) {
    return 'পিন $digits';
  }

  @override
  String get pinLockedHost =>
      'অনেকবার ভুল চেষ্টা হয়েছে। অন্যদের ঢুকতে দিতে নতুন পিন তৈরি করুন।';

  @override
  String get newPin => 'নতুন পিন';

  @override
  String get orEnterAddress => 'অথবা এই ঠিকানা লিখুন';

  @override
  String get copyAddress => 'ঠিকানা কপি করুন';

  @override
  String get addressCopied => 'ঠিকানা কপি হয়েছে';

  @override
  String theyShouldSee(String code) {
    return 'তারা নিরাপত্তা কোড $code দেখতে পাবে।';
  }

  @override
  String connectedCount(int count) {
    return 'সংযুক্ত ($count)';
  }

  @override
  String get waitingForReceivers => 'কেউ সংযোগ করার অপেক্ষায়…';

  @override
  String receiverConnected(String address) {
    return 'সংযুক্ত · $address';
  }

  @override
  String receiverDownloading(String names) {
    return 'ডাউনলোড হচ্ছে: $names';
  }

  @override
  String disconnectName(String name) {
    return '$name-কে বিচ্ছিন্ন করুন';
  }

  @override
  String get scanToConnect => 'সংযোগ করতে স্ক্যান করুন';

  @override
  String get qrSemantics => 'এই ডিভাইসে সংযোগের QR কোড';

  @override
  String get noPinWhenScanning => 'স্ক্যান করলে পিন লাগবে না।';

  @override
  String filesAdded(int count) {
    return 'অন্য অ্যাপ থেকে $countটি ফাইল যোগ হয়েছে';
  }

  @override
  String get filterAll => 'সব';

  @override
  String get filterCompleted => 'সম্পন্ন';

  @override
  String get filterFailed => 'ব্যর্থ';

  @override
  String get clearHistoryQ => 'ইতিহাস মুছবেন?';

  @override
  String get clearHistoryBody =>
      'এতে শুধু তালিকা মুছবে। ডাউনলোড করা ফাইল ডিভাইসেই থাকবে।';

  @override
  String activeCount(int count) {
    return 'চলমান ($count)';
  }

  @override
  String get history => 'ইতিহাস';

  @override
  String get nothingHere => 'এখানে কিছু নেই।';

  @override
  String get noTransfers => 'এখনও কোনো ট্রান্সফার নেই।';

  @override
  String get noTransfersHint =>
      'কাছাকাছি ডিভাইস থেকে ডাউনলোড করা ফাইল এখানে দেখা যাবে।';

  @override
  String get transferRemoved => 'এই ট্রান্সফারটি সরানো হয়েছে।';

  @override
  String get transfer => 'ট্রান্সফার';

  @override
  String get detailFrom => 'প্রেরক';

  @override
  String get detailSize => 'আকার';

  @override
  String get detailReceived => 'পাওয়া গেছে';

  @override
  String get detailStarted => 'শুরু';

  @override
  String get detailFinished => 'শেষ';

  @override
  String get detailCheck => 'যাচাই';

  @override
  String get detailVerified => 'যাচাইকৃত (SHA-256 মিলেছে)';

  @override
  String get detailSizeOnly => 'শুধু আকার যাচাই হয়েছে';

  @override
  String get detailSavedTo => 'সংরক্ষিত হয়েছে';

  @override
  String get detailProblem => 'সমস্যা';

  @override
  String statusQueued(String size) {
    return 'অপেক্ষমাণ · $size';
  }

  @override
  String get statusWaiting => 'প্রেরক ব্যস্ত। ফাঁকা হওয়ার অপেক্ষা…';

  @override
  String statusProgress(String done, String total, String speed) {
    return '$done / $total · $speed';
  }

  @override
  String statusTimeLeft(String time) {
    return 'আর $time';
  }

  @override
  String get statusVerifying => 'ফাইল যাচাই হচ্ছে…';

  @override
  String get statusRetrying => 'সংযোগ বিচ্ছিন্ন। আবার চেষ্টা হচ্ছে…';

  @override
  String statusSaved(String done, String total) {
    return '$total-এর মধ্যে $done সংরক্ষিত';
  }

  @override
  String statusCompleted(String size, String check, String name) {
    return '$size · $check · $name থেকে';
  }

  @override
  String get verified => 'যাচাইকৃত';

  @override
  String get sizeChecked => 'আকার যাচাইকৃত';

  @override
  String get statusCancelled => 'বাতিল';

  @override
  String get statusFailed => 'ডাউনলোড ব্যর্থ হয়েছে।';

  @override
  String durationSeconds(int n) {
    return '$n সেকেন্ড';
  }

  @override
  String durationMinutes(int n) {
    return '$n মিনিট';
  }

  @override
  String durationHours(int h, int m) {
    return '$h ঘণ্টা $m মিনিট';
  }

  @override
  String progressAnnounce(String name, int percent) {
    return '$name: $percent%';
  }

  @override
  String downloadDone(String name) {
    return '$name ডাউনলোড হয়েছে';
  }

  @override
  String get settingsDevice => 'এই ডিভাইস';

  @override
  String get deviceName => 'ডিভাইসের নাম';

  @override
  String get deviceNameHelp => 'কাছাকাছি ডিভাইস এই নাম দেখবে।';

  @override
  String get nameEmpty => 'একটি নাম লিখুন।';

  @override
  String nameTooLong(int max) {
    return 'সর্বোচ্চ $maxটি অক্ষর ব্যবহার করুন।';
  }

  @override
  String get securityCodeTitle => 'নিরাপত্তা কোড';

  @override
  String get securityCodeHelp =>
      'আপনার পিন দেওয়ার আগে অন্যরা এই কোড মিলিয়ে নেয়।';

  @override
  String get settingsSharing => 'শেয়ার';

  @override
  String get visible => 'কাছাকাছি ডিভাইসে দৃশ্যমান';

  @override
  String get visibleHelp =>
      'বন্ধ থাকলে: শুধু QR কোড বা ঠিকানা দিয়ে সংযোগ করা যাবে।';

  @override
  String get autoStop => 'স্বয়ংক্রিয়ভাবে শেয়ার বন্ধ';

  @override
  String get autoStopNever => 'কখনও না';

  @override
  String get autoStop15 => '১৫ মিনিট পরে';

  @override
  String get autoStop60 => '১ ঘণ্টা পরে';

  @override
  String get settingsReceiving => 'গ্রহণ';

  @override
  String get saveLocation => 'সংরক্ষণের স্থান';

  @override
  String get sameName => 'একই নামের ফাইল থাকলে';

  @override
  String get sameNameTitle => 'একই নাম';

  @override
  String get conflictRename => 'দুটোই রাখুন (নতুনটির নাম বদলান)';

  @override
  String get conflictOverwrite => 'পুরনো ফাইল প্রতিস্থাপন করুন';

  @override
  String get settingsHelp => 'সাহায্য';

  @override
  String get diagnostics => 'নেটওয়ার্ক পরীক্ষা';

  @override
  String get diagnosticsHelp => 'যখন ডিভাইসগুলো একে অপরকে খুঁজে পায় না';

  @override
  String get language => 'ভাষা';

  @override
  String get languageSystem => 'সিস্টেম ডিফল্ট';

  @override
  String get aboutBody =>
      'ফাইল আপনার লোকাল নেটওয়ার্কে এনক্রিপ্ট হয়ে সরাসরি এক ডিভাইস থেকে আরেক ডিভাইসে যায়। কিছুই আপলোড হয় না, কোনো অ্যাকাউন্ট লাগে না।';

  @override
  String get diagInterfaces => 'ইন্টারফেস';

  @override
  String get diagNoInterfaces => 'কোনো IPv4 ইন্টারফেস নেই।';

  @override
  String diagUsed(String kind) {
    return 'শেয়ারের জন্য ব্যবহৃত ($kind)';
  }

  @override
  String get diagNotPrivate => 'ব্যবহৃত নয়: লোকাল নেটওয়ার্কের ঠিকানা নয়';

  @override
  String get diagExcluded =>
      'ব্যবহৃত নয়: VPN, মোবাইল ডেটা বা ভার্চুয়াল ইন্টারফেস';

  @override
  String get diagDiscovery => 'খোঁজা';

  @override
  String get diagMdns => 'এই ডিভাইসে mDNS কাজ করে';

  @override
  String get diagBrowsing => 'ডিভাইস খোঁজা চলছে';

  @override
  String get diagAdvertising => 'এই ডিভাইসের ঘোষণা চলছে';

  @override
  String get diagUdp => 'UDP বিকল্প';

  @override
  String get diagUdpNa => 'এই প্ল্যাটফর্মে নেই';

  @override
  String get diagSeen => 'দেখা ডিভাইস';

  @override
  String get diagTest => 'সংযোগ পরীক্ষা করুন';

  @override
  String get diagTestButton => 'পরীক্ষা';

  @override
  String get diagTesting => 'পরীক্ষা চলছে…';

  @override
  String diagOk(int ms, String name, String code, String state) {
    return '$ms ms-এ ঠিক আছে: $name, নিরাপত্তা কোড $code, $state।';
  }

  @override
  String get diagSharing => 'শেয়ার করছে';

  @override
  String get diagNotSharing => 'শেয়ার করছে না';

  @override
  String diagFailed(int ms, String reason) {
    return '$ms ms পরে ব্যর্থ ($reason)।';
  }

  @override
  String get obWelcomeTitle => 'কাছাকাছি ফাইল শেয়ার করুন';

  @override
  String get obWelcomeBody =>
      'একই ওয়াই-ফাই বা হটস্পটে থাকা মানুষকে ছবি, ভিডিও ও ডকুমেন্ট পাঠান। ইন্টারনেট লাগে না, অ্যাকাউন্ট লাগে না, কিছুই আপলোড হয় না।';

  @override
  String get obNameTitle => 'ডিভাইসের নাম দিন';

  @override
  String get obNameBody => 'কাছাকাছি ডিভাইস এই নাম দেখবে।';

  @override
  String get obPermTitle => 'অনুমতি';

  @override
  String get obPermIos =>
      'iOS লোকাল নেটওয়ার্কে ডিভাইস খোঁজার অনুমতি চাইবে। \"Allow\" চাপুন, নইলে কাছাকাছি ডিভাইস দেখা যাবে না।\n\nশুধু QR কোড স্ক্যান করার সময় ক্যামেরা ব্যবহার হয়।';

  @override
  String get obPermOther =>
      'LanShare শুধু আপনার নিজের নেটওয়ার্কের ডিভাইসের সাথে যোগাযোগ করে।\n\nশুধু QR কোড স্ক্যান করার সময় ক্যামেরা ব্যবহার হয়।';

  @override
  String get obStart => 'শুরু করুন';

  @override
  String obStep(int step, int total) {
    return 'ধাপ $step / $total';
  }

  @override
  String get errInvalidAddress =>
      '192.168.1.10:47213-এর মতো একটি ঠিকানা লিখুন।';

  @override
  String get errNotQrCode => 'এটি LanShare-এর QR কোড নয়।';

  @override
  String errPeerNotSharing(String name) {
    return '$name এখন শেয়ার করছে না।';
  }

  @override
  String get errPinFormat => 'পিন ৬ সংখ্যার।';

  @override
  String get errNoLan => 'আগে ওয়াই-ফাই-এ সংযুক্ত হন বা হটস্পট চালু করুন।';

  @override
  String get errIsolation =>
      'এই নেটওয়ার্ক ডিভাইসগুলোকে পরস্পরের সাথে যোগাযোগ করতে দেয় না (ক্যাম্পাস, হোটেল ও পাবলিক ওয়াই-ফাই-এ সাধারণ)। একটি ফোনে হটস্পট চালু করে অন্যটিকে তাতে যুক্ত করুন।';

  @override
  String get errDifferentNetwork =>
      'ঠিকানাটি আপনার নেটওয়ার্কে নেই। দুটি ডিভাইস একই ওয়াই-ফাই বা হটস্পটে আছে কিনা দেখুন।';

  @override
  String get errNotListening =>
      'অন্য ডিভাইসটি এখন শেয়ার করছে না। তাদের \"শেয়ার শুরু করুন\" চাপতে বলুন।';

  @override
  String get errNoFiles => 'আগে অন্তত একটি ফাইল যোগ করুন।';

  @override
  String get errAddFiles => 'ফাইলগুলো যোগ করা যায়নি। আবার চেষ্টা করুন।';

  @override
  String get errStartSharing => 'শেয়ার শুরু করা যায়নি। আবার চেষ্টা করুন।';

  @override
  String errAutoStopped(int minutes) {
    return '$minutes মিনিট পরে শেয়ার বন্ধ হয়েছে।';
  }

  @override
  String get errUnreachable =>
      'ডিভাইসটিতে পৌঁছানো যাচ্ছে না। দুটি ডিভাইস একই ওয়াই-ফাই বা হটস্পটে আছে কিনা দেখুন।';

  @override
  String errUnreachableAt(String address) {
    return '$address-এ পৌঁছানো যাচ্ছে না। দুটি ডিভাইস একই ওয়াই-ফাই বা হটস্পটে আছে কিনা দেখুন।';
  }

  @override
  String get errFingerprint =>
      'এই ডিভাইসের নিরাপত্তা কোড মিলছে না। ওই ডিভাইসে LanShare রিসেট না করে থাকলে সংযোগ করবেন না।';

  @override
  String get errVersion =>
      'ওই ডিভাইসে LanShare-এর ভিন্ন সংস্করণ। দুটি অ্যাপই আপডেট করুন।';

  @override
  String get errFileChanged =>
      'প্রেরকের কাছে ফাইলটি বদলে গেছে। আবার ডাউনলোড করুন।';

  @override
  String get errVerifyFailed =>
      'ফাইলটি ক্ষতিগ্রস্ত অবস্থায় এসেছে। আবার ডাউনলোড করে দেখুন।';

  @override
  String get errStorage => 'এই ডিভাইসে যথেষ্ট জায়গা নেই।';

  @override
  String get errInterrupted => 'সংযোগ বিচ্ছিন্ন হয়েছে।';

  @override
  String get errBadResponse => 'প্রেরক একটি অপ্রত্যাশিত উত্তর পাঠিয়েছে।';

  @override
  String get errSessionEnded => 'আবার পিন লিখুন।';

  @override
  String errPinInvalid(int count) {
    return 'ভুল পিন। আর $count বার চেষ্টা করা যাবে।';
  }

  @override
  String errPinWait(int seconds) {
    return 'ভুল পিন। $seconds সেকেন্ড পরে আবার চেষ্টা করুন।';
  }

  @override
  String get errPinLockedOnHost =>
      'অনেকবার ভুল পিন। প্রেরককে নতুন পিন তৈরি করতে বলুন।';

  @override
  String get errQrInvalid =>
      'এই QR কোড আর বৈধ নয়। প্রেরকের কোড আবার স্ক্যান করুন।';

  @override
  String get errKicked => 'প্রেরক আপনাকে বিচ্ছিন্ন করেছে।';

  @override
  String get errServerBusy => 'প্রেরক ব্যস্ত। একটু পরে আবার চেষ্টা করুন।';

  @override
  String get errNotSharing =>
      'প্রেরক শেয়ার বন্ধ করেছে। আপনার অগ্রগতি ২৪ ঘণ্টা সংরক্ষিত থাকবে।';

  @override
  String get errFileGone => 'প্রেরক এই ফাইলটি সরিয়ে দিয়েছে।';

  @override
  String get errInternal =>
      'প্রেরকের দিকে কোনো সমস্যা হয়েছে। আবার চেষ্টা করুন।';
}
