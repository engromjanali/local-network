// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'LanShare';

  @override
  String get tabNearby => 'Nearby';

  @override
  String get tabShare => 'Share';

  @override
  String get tabTransfers => 'Transfers';

  @override
  String get tabSettings => 'Settings';

  @override
  String get sharingBar => 'Sharing';

  @override
  String sharingBarPin(String pin) {
    return 'Sharing · PIN $pin';
  }

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get clear => 'Clear';

  @override
  String get dismiss => 'Dismiss';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get refresh => 'Refresh';

  @override
  String get open => 'Open';

  @override
  String get resume => 'Resume';

  @override
  String get discard => 'Discard';

  @override
  String get tryAgain => 'Try again';

  @override
  String get removeFromHistory => 'Remove from history';

  @override
  String get next => 'Next';

  @override
  String get connect => 'Connect';

  @override
  String get address => 'Address';

  @override
  String get addressHint => '192.168.1.10:47213';

  @override
  String get yes => 'Yes';

  @override
  String get no => 'No';

  @override
  String securityCode(String code) {
    return 'Security code $code';
  }

  @override
  String connectedTo(String name) {
    return 'Connected to $name';
  }

  @override
  String get netWifi => 'Wi-Fi';

  @override
  String get netHotspot => 'Hotspot';

  @override
  String get netEthernet => 'Ethernet';

  @override
  String get netOther => 'Network';

  @override
  String netChip(String kind, String address) {
    return '$kind · $address';
  }

  @override
  String get noLocalNetwork => 'No local network';

  @override
  String get nearbyTitle => 'Nearby devices';

  @override
  String get lookAgain => 'Look again';

  @override
  String get looking => 'Looking for devices that are sharing…';

  @override
  String filesShared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files shared',
      one: '1 file shared',
    );
    return '$_temp0';
  }

  @override
  String peerSharingAt(String address) {
    return 'Sharing · $address';
  }

  @override
  String get peerNotSharing => 'Not sharing';

  @override
  String get scanQr => 'Scan QR code';

  @override
  String get enterAddress => 'Enter address';

  @override
  String get helpTitle => 'Can\'t find it?';

  @override
  String get helpSharing =>
      '• Make sure the other device tapped Start sharing.';

  @override
  String get helpSameNetwork =>
      '• Both devices must be on the same Wi-Fi or hotspot.';

  @override
  String get helpScan => '• Scan the QR code on the sender instead.';

  @override
  String get helpAddress =>
      '• Or enter the address shown on the sender\'s screen.';

  @override
  String get helpIsolation =>
      '• Campus, hotel and public Wi-Fi often block devices from seeing each other: use a phone hotspot instead.';

  @override
  String get enterPin => 'Enter PIN';

  @override
  String enterPinOf(String name) {
    return 'Enter the PIN shown on $name';
  }

  @override
  String checkSecurityCode(String code) {
    return 'Security code $code: check it matches the sender.';
  }

  @override
  String pinLockedFor(int seconds) {
    return 'Too many tries. Try again in $seconds s.';
  }

  @override
  String get checking => 'Checking…';

  @override
  String get unlock => 'Unlock';

  @override
  String get pinBoxesLabel => 'PIN, 6 digits';

  @override
  String get enterAddressTitle => 'Enter the address shown on the sender';

  @override
  String get kindAll => 'All';

  @override
  String get kindImages => 'Images';

  @override
  String get kindVideos => 'Videos';

  @override
  String get kindAudio => 'Audio';

  @override
  String get kindDocuments => 'Documents';

  @override
  String get kindApps => 'Apps';

  @override
  String get kindOther => 'Other';

  @override
  String get sortBy => 'Sort';

  @override
  String get sortByName => 'By name';

  @override
  String get sortBySize => 'By size';

  @override
  String get sortByType => 'By type';

  @override
  String get files => 'Files';

  @override
  String downloadingOne(String name) {
    return 'Downloading $name';
  }

  @override
  String downloadingMany(int count) {
    return 'Downloading $count files';
  }

  @override
  String get nothingShared =>
      'This device isn\'t sharing anything right now. Pull down to refresh.';

  @override
  String selectAll(int count) {
    return 'Select all ($count)';
  }

  @override
  String get unselectAll => 'Unselect all';

  @override
  String downloadSelected(int count, String size) {
    return 'Download ($count) · $size';
  }

  @override
  String get download => 'Download';

  @override
  String get scanNotLanShare => 'That isn\'t a LanShare code.';

  @override
  String get scanNoPermission =>
      'LanShare needs the camera to scan. Allow it in Settings, or connect another way.';

  @override
  String get scanNoCamera =>
      'The camera isn\'t available. Connect another way.';

  @override
  String get scanHint => 'Point at the QR code on the sending device.';

  @override
  String get shareTitle => 'Share files';

  @override
  String shareIntro(String name) {
    return 'People on the same Wi-Fi or hotspot will see \"$name\" and can download these files.';
  }

  @override
  String fileCountSize(int count, String size) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files',
      one: '1 file',
    );
    return '$_temp0 · $size';
  }

  @override
  String get addFiles => 'Add files';

  @override
  String get pickFiles => 'Pick files';

  @override
  String get pickFilesHint => 'Pick the files you want to share.';

  @override
  String get startSharing => 'Start sharing';

  @override
  String get stopSharing => 'Stop sharing';

  @override
  String removeFile(String name) {
    return 'Remove $name';
  }

  @override
  String get stopSharingQ => 'Stop sharing?';

  @override
  String stopSharingBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people are connected',
      one: '1 person is connected',
    );
    return '$_temp0. Their downloads will stop; they can resume if you share again.';
  }

  @override
  String get keepSharing => 'Keep sharing';

  @override
  String get stop => 'Stop';

  @override
  String get networkLostBody =>
      'Nobody can reach you right now. Reconnect to Wi-Fi or turn hotspot back on; sharing continues by itself.';

  @override
  String sharingAs(String name) {
    return 'Sharing as $name';
  }

  @override
  String stopsAt(String time) {
    return 'Stops by itself at $time.';
  }

  @override
  String filesCount(int count) {
    return 'Files ($count)';
  }

  @override
  String get pin => 'PIN';

  @override
  String pinSpoken(String digits) {
    return 'PIN $digits';
  }

  @override
  String get pinLockedHost =>
      'Too many wrong tries. Make a new PIN to let people in.';

  @override
  String get newPin => 'New PIN';

  @override
  String get orEnterAddress => 'Or enter this address';

  @override
  String get copyAddress => 'Copy address';

  @override
  String get addressCopied => 'Address copied';

  @override
  String theyShouldSee(String code) {
    return 'They should see security code $code.';
  }

  @override
  String connectedCount(int count) {
    return 'Connected ($count)';
  }

  @override
  String get waitingForReceivers => 'Waiting for someone to connect…';

  @override
  String receiverConnected(String address) {
    return 'Connected · $address';
  }

  @override
  String receiverDownloading(String names) {
    return 'Downloading $names';
  }

  @override
  String disconnectName(String name) {
    return 'Disconnect $name';
  }

  @override
  String get scanToConnect => 'Scan to connect';

  @override
  String get qrSemantics => 'QR code to connect to this device';

  @override
  String get noPinWhenScanning => 'No PIN needed when scanning.';

  @override
  String filesAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files added from another app',
      one: '1 file added from another app',
    );
    return '$_temp0';
  }

  @override
  String get filterAll => 'All';

  @override
  String get filterCompleted => 'Completed';

  @override
  String get filterFailed => 'Failed';

  @override
  String get clearHistoryQ => 'Clear history?';

  @override
  String get clearHistoryBody =>
      'This removes the list only. Downloaded files stay on your device.';

  @override
  String activeCount(int count) {
    return 'Active ($count)';
  }

  @override
  String get history => 'History';

  @override
  String get nothingHere => 'Nothing here.';

  @override
  String get noTransfers => 'No transfers yet.';

  @override
  String get noTransfersHint =>
      'Files you download from nearby devices show up here.';

  @override
  String get transferRemoved => 'This transfer was removed.';

  @override
  String get transfer => 'Transfer';

  @override
  String get detailFrom => 'From';

  @override
  String get detailSize => 'Size';

  @override
  String get detailReceived => 'Received';

  @override
  String get detailStarted => 'Started';

  @override
  String get detailFinished => 'Finished';

  @override
  String get detailCheck => 'Check';

  @override
  String get detailVerified => 'Verified (SHA-256 matched)';

  @override
  String get detailSizeOnly => 'Size checked only';

  @override
  String get detailSavedTo => 'Saved to';

  @override
  String get detailProblem => 'Problem';

  @override
  String statusQueued(String size) {
    return 'Queued · $size';
  }

  @override
  String get statusWaiting => 'Sender is busy. Waiting for a free slot…';

  @override
  String statusProgress(String done, String total, String speed) {
    return '$done / $total · $speed';
  }

  @override
  String statusTimeLeft(String time) {
    return '$time left';
  }

  @override
  String get statusVerifying => 'Checking the file…';

  @override
  String get statusRetrying => 'Connection lost. Retrying…';

  @override
  String statusSaved(String done, String total) {
    return '$done of $total saved';
  }

  @override
  String statusCompleted(String size, String check, String name) {
    return '$size · $check · from $name';
  }

  @override
  String get verified => 'verified';

  @override
  String get sizeChecked => 'size checked';

  @override
  String get statusCancelled => 'Cancelled';

  @override
  String get statusFailed => 'Download failed.';

  @override
  String durationSeconds(int n) {
    return '$n s';
  }

  @override
  String durationMinutes(int n) {
    return '$n min';
  }

  @override
  String durationHours(int h, int m) {
    return '$h h $m min';
  }

  @override
  String progressAnnounce(String name, int percent) {
    return '$name: $percent%';
  }

  @override
  String downloadDone(String name) {
    return '$name downloaded';
  }

  @override
  String get settingsDevice => 'This device';

  @override
  String get deviceName => 'Device name';

  @override
  String get deviceNameHelp => 'Nearby devices see this name.';

  @override
  String get nameEmpty => 'Enter a name.';

  @override
  String nameTooLong(int max) {
    return 'Use at most $max characters.';
  }

  @override
  String get securityCodeTitle => 'Security code';

  @override
  String get securityCodeHelp =>
      'Others check this code before entering your PIN.';

  @override
  String get settingsSharing => 'Sharing';

  @override
  String get visible => 'Visible to nearby devices';

  @override
  String get visibleHelp =>
      'Off: people connect only with your QR code or address.';

  @override
  String get autoStop => 'Stop sharing automatically';

  @override
  String get autoStopNever => 'Never';

  @override
  String get autoStop15 => 'After 15 minutes';

  @override
  String get autoStop60 => 'After 1 hour';

  @override
  String get settingsReceiving => 'Receiving';

  @override
  String get saveLocation => 'Save location';

  @override
  String get sameName => 'If a file with that name exists';

  @override
  String get sameNameTitle => 'Same name';

  @override
  String get conflictRename => 'Keep both (rename the new one)';

  @override
  String get conflictOverwrite => 'Replace the old file';

  @override
  String get settingsHelp => 'Help';

  @override
  String get diagnostics => 'Network diagnostics';

  @override
  String get diagnosticsHelp => 'When devices can\'t find each other';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System default';

  @override
  String get aboutBody =>
      'Files go straight from one device to the other over your local network, encrypted. Nothing is uploaded and no account is needed.';

  @override
  String get diagInterfaces => 'Interfaces';

  @override
  String get diagNoInterfaces => 'No IPv4 interfaces.';

  @override
  String diagUsed(String kind) {
    return 'Used for sharing ($kind)';
  }

  @override
  String get diagNotPrivate => 'Not used: not a local-network address';

  @override
  String get diagExcluded => 'Not used: VPN, mobile data or virtual interface';

  @override
  String get diagDiscovery => 'Discovery';

  @override
  String get diagMdns => 'mDNS works on this device';

  @override
  String get diagBrowsing => 'Looking for devices';

  @override
  String get diagAdvertising => 'Announcing this device';

  @override
  String get diagUdp => 'UDP fallback';

  @override
  String get diagUdpNa => 'Not on this platform';

  @override
  String get diagSeen => 'Devices seen';

  @override
  String get diagTest => 'Test a connection';

  @override
  String get diagTestButton => 'Test';

  @override
  String get diagTesting => 'Testing…';

  @override
  String diagOk(int ms, String name, String code, String state) {
    return 'OK in $ms ms: $name, security code $code, $state.';
  }

  @override
  String get diagSharing => 'sharing';

  @override
  String get diagNotSharing => 'not sharing';

  @override
  String diagFailed(int ms, String reason) {
    return 'Failed after $ms ms ($reason).';
  }

  @override
  String get obWelcomeTitle => 'Share files nearby';

  @override
  String get obWelcomeBody =>
      'Send photos, videos and documents to people on the same Wi-Fi or hotspot. No internet, no account, nothing uploaded.';

  @override
  String get obNameTitle => 'Name this device';

  @override
  String get obNameBody => 'Nearby devices will see this name.';

  @override
  String get obPermTitle => 'Permissions';

  @override
  String get obPermIos =>
      'iOS will ask to find devices on your local network. Tap Allow, or nearby devices won\'t show up.\n\nThe camera is used only when you scan a QR code.';

  @override
  String get obPermOther =>
      'LanShare only talks to devices on your own network.\n\nThe camera is used only when you scan a QR code.';

  @override
  String get obStart => 'Get started';

  @override
  String obStep(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get errInvalidAddress => 'Enter an address like 192.168.1.10:47213.';

  @override
  String get errNotQrCode => 'That isn\'t a LanShare QR code.';

  @override
  String errPeerNotSharing(String name) {
    return '$name isn\'t sharing right now.';
  }

  @override
  String get errPinFormat => 'The PIN has 6 digits.';

  @override
  String get errNoLan => 'Connect to Wi-Fi or turn on hotspot first.';

  @override
  String get errIsolation =>
      'This network doesn\'t let devices talk to each other (common on campus, hotel and public Wi-Fi). Turn on a hotspot on one phone and connect the other one to it.';

  @override
  String get errDifferentNetwork =>
      'That address isn\'t on your network. Make sure both devices are on the same Wi-Fi or hotspot.';

  @override
  String get errNotListening =>
      'The other device isn\'t sharing right now. Ask them to tap Start sharing.';

  @override
  String get errNoFiles => 'Add at least one file first.';

  @override
  String get errAddFiles => 'Couldn\'t add those files. Try again.';

  @override
  String get errStartSharing => 'Couldn\'t start sharing. Try again.';

  @override
  String errAutoStopped(int minutes) {
    return 'Sharing stopped after $minutes minutes.';
  }

  @override
  String get errUnreachable =>
      'Can\'t reach that device. Make sure both devices are on the same Wi-Fi or hotspot.';

  @override
  String errUnreachableAt(String address) {
    return 'Can\'t reach $address. Make sure both devices are on the same Wi-Fi or hotspot.';
  }

  @override
  String get errFingerprint =>
      'This device\'s security code doesn\'t match. If you didn\'t reset LanShare on that device, don\'t connect.';

  @override
  String get errVersion =>
      'That device uses a different LanShare version. Update both apps.';

  @override
  String get errFileChanged =>
      'The file changed on the sender. Download it again.';

  @override
  String get errVerifyFailed =>
      'The file arrived damaged. Try downloading it again.';

  @override
  String get errStorage => 'Not enough space on this device.';

  @override
  String get errInterrupted => 'Connection lost.';

  @override
  String get errBadResponse => 'The sender sent an unexpected reply.';

  @override
  String get errSessionEnded => 'Enter the PIN again.';

  @override
  String errPinInvalid(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Wrong PIN. $count tries left.',
      one: 'Wrong PIN. 1 try left.',
    );
    return '$_temp0';
  }

  @override
  String errPinWait(int seconds) {
    return 'Wrong PIN. Try again in $seconds s.';
  }

  @override
  String get errPinLockedOnHost =>
      'Too many wrong PINs. Ask the sender to make a new PIN.';

  @override
  String get errQrInvalid =>
      'This QR code is no longer valid. Scan the code on the sender again.';

  @override
  String get errKicked => 'The sender disconnected you.';

  @override
  String get errServerBusy => 'The sender is busy. Try again in a moment.';

  @override
  String get errNotSharing =>
      'The sender stopped sharing. Your progress is saved for 24 hours.';

  @override
  String get errFileGone => 'The sender removed this file.';

  @override
  String get errInternal => 'Something went wrong on the sender. Try again.';
}
