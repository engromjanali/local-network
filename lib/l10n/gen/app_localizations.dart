import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_bn.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'gen/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('bn'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'LanShare'**
  String get appTitle;

  /// No description provided for @tabNearby.
  ///
  /// In en, this message translates to:
  /// **'Nearby'**
  String get tabNearby;

  /// No description provided for @tabShare.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get tabShare;

  /// No description provided for @tabTransfers.
  ///
  /// In en, this message translates to:
  /// **'Transfers'**
  String get tabTransfers;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @sharingBar.
  ///
  /// In en, this message translates to:
  /// **'Sharing'**
  String get sharingBar;

  /// No description provided for @sharingBarPin.
  ///
  /// In en, this message translates to:
  /// **'Sharing · PIN {pin}'**
  String sharingBarPin(String pin);

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @clear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clear;

  /// No description provided for @dismiss.
  ///
  /// In en, this message translates to:
  /// **'Dismiss'**
  String get dismiss;

  /// No description provided for @disconnect.
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get disconnect;

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @open.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get open;

  /// No description provided for @resume.
  ///
  /// In en, this message translates to:
  /// **'Resume'**
  String get resume;

  /// No description provided for @discard.
  ///
  /// In en, this message translates to:
  /// **'Discard'**
  String get discard;

  /// No description provided for @tryAgain.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get tryAgain;

  /// No description provided for @removeFromHistory.
  ///
  /// In en, this message translates to:
  /// **'Remove from history'**
  String get removeFromHistory;

  /// No description provided for @next.
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get next;

  /// No description provided for @connect.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get connect;

  /// No description provided for @address.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get address;

  /// No description provided for @addressHint.
  ///
  /// In en, this message translates to:
  /// **'192.168.1.10:47213'**
  String get addressHint;

  /// No description provided for @yes.
  ///
  /// In en, this message translates to:
  /// **'Yes'**
  String get yes;

  /// No description provided for @no.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get no;

  /// No description provided for @securityCode.
  ///
  /// In en, this message translates to:
  /// **'Security code {code}'**
  String securityCode(String code);

  /// No description provided for @connectedTo.
  ///
  /// In en, this message translates to:
  /// **'Connected to {name}'**
  String connectedTo(String name);

  /// No description provided for @netWifi.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi'**
  String get netWifi;

  /// No description provided for @netHotspot.
  ///
  /// In en, this message translates to:
  /// **'Hotspot'**
  String get netHotspot;

  /// No description provided for @netEthernet.
  ///
  /// In en, this message translates to:
  /// **'Ethernet'**
  String get netEthernet;

  /// No description provided for @netOther.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get netOther;

  /// No description provided for @netChip.
  ///
  /// In en, this message translates to:
  /// **'{kind} · {address}'**
  String netChip(String kind, String address);

  /// No description provided for @noLocalNetwork.
  ///
  /// In en, this message translates to:
  /// **'No local network'**
  String get noLocalNetwork;

  /// No description provided for @nearbyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nearby devices'**
  String get nearbyTitle;

  /// No description provided for @lookAgain.
  ///
  /// In en, this message translates to:
  /// **'Look again'**
  String get lookAgain;

  /// No description provided for @looking.
  ///
  /// In en, this message translates to:
  /// **'Looking for devices that are sharing…'**
  String get looking;

  /// No description provided for @filesShared.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file shared} other{{count} files shared}}'**
  String filesShared(int count);

  /// No description provided for @peerSharingAt.
  ///
  /// In en, this message translates to:
  /// **'Sharing · {address}'**
  String peerSharingAt(String address);

  /// No description provided for @peerNotSharing.
  ///
  /// In en, this message translates to:
  /// **'Not sharing'**
  String get peerNotSharing;

  /// No description provided for @scanQr.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get scanQr;

  /// No description provided for @enterAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter address'**
  String get enterAddress;

  /// No description provided for @helpTitle.
  ///
  /// In en, this message translates to:
  /// **'Can\'t find it?'**
  String get helpTitle;

  /// No description provided for @helpSharing.
  ///
  /// In en, this message translates to:
  /// **'• Make sure the other device tapped Start sharing.'**
  String get helpSharing;

  /// No description provided for @helpSameNetwork.
  ///
  /// In en, this message translates to:
  /// **'• Both devices must be on the same Wi-Fi or hotspot.'**
  String get helpSameNetwork;

  /// No description provided for @helpScan.
  ///
  /// In en, this message translates to:
  /// **'• Scan the QR code on the sender instead.'**
  String get helpScan;

  /// No description provided for @helpAddress.
  ///
  /// In en, this message translates to:
  /// **'• Or enter the address shown on the sender\'s screen.'**
  String get helpAddress;

  /// No description provided for @helpIsolation.
  ///
  /// In en, this message translates to:
  /// **'• Campus, hotel and public Wi-Fi often block devices from seeing each other: use a phone hotspot instead.'**
  String get helpIsolation;

  /// No description provided for @enterPin.
  ///
  /// In en, this message translates to:
  /// **'Enter PIN'**
  String get enterPin;

  /// No description provided for @enterPinOf.
  ///
  /// In en, this message translates to:
  /// **'Enter the PIN shown on {name}'**
  String enterPinOf(String name);

  /// No description provided for @checkSecurityCode.
  ///
  /// In en, this message translates to:
  /// **'Security code {code}: check it matches the sender.'**
  String checkSecurityCode(String code);

  /// No description provided for @pinLockedFor.
  ///
  /// In en, this message translates to:
  /// **'Too many tries. Try again in {seconds} s.'**
  String pinLockedFor(int seconds);

  /// No description provided for @checking.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get checking;

  /// No description provided for @unlock.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get unlock;

  /// No description provided for @pinBoxesLabel.
  ///
  /// In en, this message translates to:
  /// **'PIN, 6 digits'**
  String get pinBoxesLabel;

  /// No description provided for @enterAddressTitle.
  ///
  /// In en, this message translates to:
  /// **'Enter the address shown on the sender'**
  String get enterAddressTitle;

  /// No description provided for @kindAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get kindAll;

  /// No description provided for @kindImages.
  ///
  /// In en, this message translates to:
  /// **'Images'**
  String get kindImages;

  /// No description provided for @kindVideos.
  ///
  /// In en, this message translates to:
  /// **'Videos'**
  String get kindVideos;

  /// No description provided for @kindAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio'**
  String get kindAudio;

  /// No description provided for @kindDocuments.
  ///
  /// In en, this message translates to:
  /// **'Documents'**
  String get kindDocuments;

  /// No description provided for @kindApps.
  ///
  /// In en, this message translates to:
  /// **'Apps'**
  String get kindApps;

  /// No description provided for @kindOther.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get kindOther;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort'**
  String get sortBy;

  /// No description provided for @sortByName.
  ///
  /// In en, this message translates to:
  /// **'By name'**
  String get sortByName;

  /// No description provided for @sortBySize.
  ///
  /// In en, this message translates to:
  /// **'By size'**
  String get sortBySize;

  /// No description provided for @sortByType.
  ///
  /// In en, this message translates to:
  /// **'By type'**
  String get sortByType;

  /// No description provided for @files.
  ///
  /// In en, this message translates to:
  /// **'Files'**
  String get files;

  /// No description provided for @downloadingOne.
  ///
  /// In en, this message translates to:
  /// **'Downloading {name}'**
  String downloadingOne(String name);

  /// No description provided for @downloadingMany.
  ///
  /// In en, this message translates to:
  /// **'Downloading {count} files'**
  String downloadingMany(int count);

  /// No description provided for @nothingShared.
  ///
  /// In en, this message translates to:
  /// **'This device isn\'t sharing anything right now. Pull down to refresh.'**
  String get nothingShared;

  /// No description provided for @selectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all ({count})'**
  String selectAll(int count);

  /// No description provided for @unselectAll.
  ///
  /// In en, this message translates to:
  /// **'Unselect all'**
  String get unselectAll;

  /// No description provided for @downloadSelected.
  ///
  /// In en, this message translates to:
  /// **'Download ({count}) · {size}'**
  String downloadSelected(int count, String size);

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @scanNotLanShare.
  ///
  /// In en, this message translates to:
  /// **'That isn\'t a LanShare code.'**
  String get scanNotLanShare;

  /// No description provided for @scanNoPermission.
  ///
  /// In en, this message translates to:
  /// **'LanShare needs the camera to scan. Allow it in Settings, or connect another way.'**
  String get scanNoPermission;

  /// No description provided for @scanNoCamera.
  ///
  /// In en, this message translates to:
  /// **'The camera isn\'t available. Connect another way.'**
  String get scanNoCamera;

  /// No description provided for @scanHint.
  ///
  /// In en, this message translates to:
  /// **'Point at the QR code on the sending device.'**
  String get scanHint;

  /// No description provided for @shareTitle.
  ///
  /// In en, this message translates to:
  /// **'Share files'**
  String get shareTitle;

  /// No description provided for @shareIntro.
  ///
  /// In en, this message translates to:
  /// **'People on the same Wi-Fi or hotspot will see \"{name}\" and can download these files.'**
  String shareIntro(String name);

  /// No description provided for @fileCountSize.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file} other{{count} files}} · {size}'**
  String fileCountSize(int count, String size);

  /// No description provided for @addFiles.
  ///
  /// In en, this message translates to:
  /// **'Add files'**
  String get addFiles;

  /// No description provided for @pickFiles.
  ///
  /// In en, this message translates to:
  /// **'Pick files'**
  String get pickFiles;

  /// No description provided for @pickFilesHint.
  ///
  /// In en, this message translates to:
  /// **'Pick the files you want to share.'**
  String get pickFilesHint;

  /// No description provided for @startSharing.
  ///
  /// In en, this message translates to:
  /// **'Start sharing'**
  String get startSharing;

  /// No description provided for @stopSharing.
  ///
  /// In en, this message translates to:
  /// **'Stop sharing'**
  String get stopSharing;

  /// No description provided for @removeFile.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}'**
  String removeFile(String name);

  /// No description provided for @stopSharingQ.
  ///
  /// In en, this message translates to:
  /// **'Stop sharing?'**
  String get stopSharingQ;

  /// No description provided for @stopSharingBody.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person is connected} other{{count} people are connected}}. Their downloads will stop; they can resume if you share again.'**
  String stopSharingBody(int count);

  /// No description provided for @keepSharing.
  ///
  /// In en, this message translates to:
  /// **'Keep sharing'**
  String get keepSharing;

  /// No description provided for @stop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get stop;

  /// No description provided for @networkLostBody.
  ///
  /// In en, this message translates to:
  /// **'Nobody can reach you right now. Reconnect to Wi-Fi or turn hotspot back on; sharing continues by itself.'**
  String get networkLostBody;

  /// No description provided for @sharingAs.
  ///
  /// In en, this message translates to:
  /// **'Sharing as {name}'**
  String sharingAs(String name);

  /// No description provided for @stopsAt.
  ///
  /// In en, this message translates to:
  /// **'Stops by itself at {time}.'**
  String stopsAt(String time);

  /// No description provided for @filesCount.
  ///
  /// In en, this message translates to:
  /// **'Files ({count})'**
  String filesCount(int count);

  /// No description provided for @pin.
  ///
  /// In en, this message translates to:
  /// **'PIN'**
  String get pin;

  /// No description provided for @pinSpoken.
  ///
  /// In en, this message translates to:
  /// **'PIN {digits}'**
  String pinSpoken(String digits);

  /// No description provided for @pinLockedHost.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong tries. Make a new PIN to let people in.'**
  String get pinLockedHost;

  /// No description provided for @newPin.
  ///
  /// In en, this message translates to:
  /// **'New PIN'**
  String get newPin;

  /// No description provided for @orEnterAddress.
  ///
  /// In en, this message translates to:
  /// **'Or enter this address'**
  String get orEnterAddress;

  /// No description provided for @copyAddress.
  ///
  /// In en, this message translates to:
  /// **'Copy address'**
  String get copyAddress;

  /// No description provided for @addressCopied.
  ///
  /// In en, this message translates to:
  /// **'Address copied'**
  String get addressCopied;

  /// No description provided for @theyShouldSee.
  ///
  /// In en, this message translates to:
  /// **'They should see security code {code}.'**
  String theyShouldSee(String code);

  /// No description provided for @connectedCount.
  ///
  /// In en, this message translates to:
  /// **'Connected ({count})'**
  String connectedCount(int count);

  /// No description provided for @waitingForReceivers.
  ///
  /// In en, this message translates to:
  /// **'Waiting for someone to connect…'**
  String get waitingForReceivers;

  /// No description provided for @receiverConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected · {address}'**
  String receiverConnected(String address);

  /// No description provided for @receiverDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading {names}'**
  String receiverDownloading(String names);

  /// No description provided for @disconnectName.
  ///
  /// In en, this message translates to:
  /// **'Disconnect {name}'**
  String disconnectName(String name);

  /// No description provided for @scanToConnect.
  ///
  /// In en, this message translates to:
  /// **'Scan to connect'**
  String get scanToConnect;

  /// No description provided for @qrSemantics.
  ///
  /// In en, this message translates to:
  /// **'QR code to connect to this device'**
  String get qrSemantics;

  /// No description provided for @noPinWhenScanning.
  ///
  /// In en, this message translates to:
  /// **'No PIN needed when scanning.'**
  String get noPinWhenScanning;

  /// No description provided for @filesAdded.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 file added from another app} other{{count} files added from another app}}'**
  String filesAdded(int count);

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterCompleted.
  ///
  /// In en, this message translates to:
  /// **'Completed'**
  String get filterCompleted;

  /// No description provided for @filterFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed'**
  String get filterFailed;

  /// No description provided for @clearHistoryQ.
  ///
  /// In en, this message translates to:
  /// **'Clear history?'**
  String get clearHistoryQ;

  /// No description provided for @clearHistoryBody.
  ///
  /// In en, this message translates to:
  /// **'This removes the list only. Downloaded files stay on your device.'**
  String get clearHistoryBody;

  /// No description provided for @activeCount.
  ///
  /// In en, this message translates to:
  /// **'Active ({count})'**
  String activeCount(int count);

  /// No description provided for @history.
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get history;

  /// No description provided for @nothingHere.
  ///
  /// In en, this message translates to:
  /// **'Nothing here.'**
  String get nothingHere;

  /// No description provided for @noTransfers.
  ///
  /// In en, this message translates to:
  /// **'No transfers yet.'**
  String get noTransfers;

  /// No description provided for @noTransfersHint.
  ///
  /// In en, this message translates to:
  /// **'Files you download from nearby devices show up here.'**
  String get noTransfersHint;

  /// No description provided for @transferRemoved.
  ///
  /// In en, this message translates to:
  /// **'This transfer was removed.'**
  String get transferRemoved;

  /// No description provided for @transfer.
  ///
  /// In en, this message translates to:
  /// **'Transfer'**
  String get transfer;

  /// No description provided for @detailFrom.
  ///
  /// In en, this message translates to:
  /// **'From'**
  String get detailFrom;

  /// No description provided for @detailSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get detailSize;

  /// No description provided for @detailReceived.
  ///
  /// In en, this message translates to:
  /// **'Received'**
  String get detailReceived;

  /// No description provided for @detailStarted.
  ///
  /// In en, this message translates to:
  /// **'Started'**
  String get detailStarted;

  /// No description provided for @detailFinished.
  ///
  /// In en, this message translates to:
  /// **'Finished'**
  String get detailFinished;

  /// No description provided for @detailCheck.
  ///
  /// In en, this message translates to:
  /// **'Check'**
  String get detailCheck;

  /// No description provided for @detailVerified.
  ///
  /// In en, this message translates to:
  /// **'Verified (SHA-256 matched)'**
  String get detailVerified;

  /// No description provided for @detailSizeOnly.
  ///
  /// In en, this message translates to:
  /// **'Size checked only'**
  String get detailSizeOnly;

  /// No description provided for @detailSavedTo.
  ///
  /// In en, this message translates to:
  /// **'Saved to'**
  String get detailSavedTo;

  /// No description provided for @detailProblem.
  ///
  /// In en, this message translates to:
  /// **'Problem'**
  String get detailProblem;

  /// No description provided for @statusQueued.
  ///
  /// In en, this message translates to:
  /// **'Queued · {size}'**
  String statusQueued(String size);

  /// No description provided for @statusWaiting.
  ///
  /// In en, this message translates to:
  /// **'Sender is busy. Waiting for a free slot…'**
  String get statusWaiting;

  /// No description provided for @statusProgress.
  ///
  /// In en, this message translates to:
  /// **'{done} / {total} · {speed}'**
  String statusProgress(String done, String total, String speed);

  /// No description provided for @statusTimeLeft.
  ///
  /// In en, this message translates to:
  /// **'{time} left'**
  String statusTimeLeft(String time);

  /// No description provided for @statusVerifying.
  ///
  /// In en, this message translates to:
  /// **'Checking the file…'**
  String get statusVerifying;

  /// No description provided for @statusRetrying.
  ///
  /// In en, this message translates to:
  /// **'Connection lost. Retrying…'**
  String get statusRetrying;

  /// No description provided for @statusSaved.
  ///
  /// In en, this message translates to:
  /// **'{done} of {total} saved'**
  String statusSaved(String done, String total);

  /// No description provided for @statusCompleted.
  ///
  /// In en, this message translates to:
  /// **'{size} · {check} · from {name}'**
  String statusCompleted(String size, String check, String name);

  /// No description provided for @verified.
  ///
  /// In en, this message translates to:
  /// **'verified'**
  String get verified;

  /// No description provided for @sizeChecked.
  ///
  /// In en, this message translates to:
  /// **'size checked'**
  String get sizeChecked;

  /// No description provided for @statusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled'**
  String get statusCancelled;

  /// No description provided for @statusFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed.'**
  String get statusFailed;

  /// No description provided for @durationSeconds.
  ///
  /// In en, this message translates to:
  /// **'{n} s'**
  String durationSeconds(int n);

  /// No description provided for @durationMinutes.
  ///
  /// In en, this message translates to:
  /// **'{n} min'**
  String durationMinutes(int n);

  /// No description provided for @durationHours.
  ///
  /// In en, this message translates to:
  /// **'{h} h {m} min'**
  String durationHours(int h, int m);

  /// No description provided for @progressAnnounce.
  ///
  /// In en, this message translates to:
  /// **'{name}: {percent}%'**
  String progressAnnounce(String name, int percent);

  /// No description provided for @downloadDone.
  ///
  /// In en, this message translates to:
  /// **'{name} downloaded'**
  String downloadDone(String name);

  /// No description provided for @settingsDevice.
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get settingsDevice;

  /// No description provided for @deviceName.
  ///
  /// In en, this message translates to:
  /// **'Device name'**
  String get deviceName;

  /// No description provided for @deviceNameHelp.
  ///
  /// In en, this message translates to:
  /// **'Nearby devices see this name.'**
  String get deviceNameHelp;

  /// No description provided for @nameEmpty.
  ///
  /// In en, this message translates to:
  /// **'Enter a name.'**
  String get nameEmpty;

  /// No description provided for @nameTooLong.
  ///
  /// In en, this message translates to:
  /// **'Use at most {max} characters.'**
  String nameTooLong(int max);

  /// No description provided for @securityCodeTitle.
  ///
  /// In en, this message translates to:
  /// **'Security code'**
  String get securityCodeTitle;

  /// No description provided for @securityCodeHelp.
  ///
  /// In en, this message translates to:
  /// **'Others check this code before entering your PIN.'**
  String get securityCodeHelp;

  /// No description provided for @settingsSharing.
  ///
  /// In en, this message translates to:
  /// **'Sharing'**
  String get settingsSharing;

  /// No description provided for @visible.
  ///
  /// In en, this message translates to:
  /// **'Visible to nearby devices'**
  String get visible;

  /// No description provided for @visibleHelp.
  ///
  /// In en, this message translates to:
  /// **'Off: people connect only with your QR code or address.'**
  String get visibleHelp;

  /// No description provided for @autoStop.
  ///
  /// In en, this message translates to:
  /// **'Stop sharing automatically'**
  String get autoStop;

  /// No description provided for @autoStopNever.
  ///
  /// In en, this message translates to:
  /// **'Never'**
  String get autoStopNever;

  /// No description provided for @autoStop15.
  ///
  /// In en, this message translates to:
  /// **'After 15 minutes'**
  String get autoStop15;

  /// No description provided for @autoStop60.
  ///
  /// In en, this message translates to:
  /// **'After 1 hour'**
  String get autoStop60;

  /// No description provided for @settingsReceiving.
  ///
  /// In en, this message translates to:
  /// **'Receiving'**
  String get settingsReceiving;

  /// No description provided for @saveLocation.
  ///
  /// In en, this message translates to:
  /// **'Save location'**
  String get saveLocation;

  /// No description provided for @sameName.
  ///
  /// In en, this message translates to:
  /// **'If a file with that name exists'**
  String get sameName;

  /// No description provided for @sameNameTitle.
  ///
  /// In en, this message translates to:
  /// **'Same name'**
  String get sameNameTitle;

  /// No description provided for @conflictRename.
  ///
  /// In en, this message translates to:
  /// **'Keep both (rename the new one)'**
  String get conflictRename;

  /// No description provided for @conflictOverwrite.
  ///
  /// In en, this message translates to:
  /// **'Replace the old file'**
  String get conflictOverwrite;

  /// No description provided for @settingsHelp.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get settingsHelp;

  /// No description provided for @diagnostics.
  ///
  /// In en, this message translates to:
  /// **'Network diagnostics'**
  String get diagnostics;

  /// No description provided for @diagnosticsHelp.
  ///
  /// In en, this message translates to:
  /// **'When devices can\'t find each other'**
  String get diagnosticsHelp;

  /// No description provided for @language.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystem;

  /// No description provided for @aboutBody.
  ///
  /// In en, this message translates to:
  /// **'Files go straight from one device to the other over your local network, encrypted. Nothing is uploaded and no account is needed.'**
  String get aboutBody;

  /// No description provided for @diagInterfaces.
  ///
  /// In en, this message translates to:
  /// **'Interfaces'**
  String get diagInterfaces;

  /// No description provided for @diagNoInterfaces.
  ///
  /// In en, this message translates to:
  /// **'No IPv4 interfaces.'**
  String get diagNoInterfaces;

  /// No description provided for @diagUsed.
  ///
  /// In en, this message translates to:
  /// **'Used for sharing ({kind})'**
  String diagUsed(String kind);

  /// No description provided for @diagNotPrivate.
  ///
  /// In en, this message translates to:
  /// **'Not used: not a local-network address'**
  String get diagNotPrivate;

  /// No description provided for @diagExcluded.
  ///
  /// In en, this message translates to:
  /// **'Not used: VPN, mobile data or virtual interface'**
  String get diagExcluded;

  /// No description provided for @diagDiscovery.
  ///
  /// In en, this message translates to:
  /// **'Discovery'**
  String get diagDiscovery;

  /// No description provided for @diagMdns.
  ///
  /// In en, this message translates to:
  /// **'mDNS works on this device'**
  String get diagMdns;

  /// No description provided for @diagBrowsing.
  ///
  /// In en, this message translates to:
  /// **'Looking for devices'**
  String get diagBrowsing;

  /// No description provided for @diagAdvertising.
  ///
  /// In en, this message translates to:
  /// **'Announcing this device'**
  String get diagAdvertising;

  /// No description provided for @diagUdp.
  ///
  /// In en, this message translates to:
  /// **'UDP fallback'**
  String get diagUdp;

  /// No description provided for @diagUdpNa.
  ///
  /// In en, this message translates to:
  /// **'Not on this platform'**
  String get diagUdpNa;

  /// No description provided for @diagSeen.
  ///
  /// In en, this message translates to:
  /// **'Devices seen'**
  String get diagSeen;

  /// No description provided for @diagTest.
  ///
  /// In en, this message translates to:
  /// **'Test a connection'**
  String get diagTest;

  /// No description provided for @diagTestButton.
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get diagTestButton;

  /// No description provided for @diagTesting.
  ///
  /// In en, this message translates to:
  /// **'Testing…'**
  String get diagTesting;

  /// No description provided for @diagOk.
  ///
  /// In en, this message translates to:
  /// **'OK in {ms} ms: {name}, security code {code}, {state}.'**
  String diagOk(int ms, String name, String code, String state);

  /// No description provided for @diagSharing.
  ///
  /// In en, this message translates to:
  /// **'sharing'**
  String get diagSharing;

  /// No description provided for @diagNotSharing.
  ///
  /// In en, this message translates to:
  /// **'not sharing'**
  String get diagNotSharing;

  /// No description provided for @diagFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed after {ms} ms ({reason}).'**
  String diagFailed(int ms, String reason);

  /// No description provided for @obWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Share files nearby'**
  String get obWelcomeTitle;

  /// No description provided for @obWelcomeBody.
  ///
  /// In en, this message translates to:
  /// **'Send photos, videos and documents to people on the same Wi-Fi or hotspot. No internet, no account, nothing uploaded.'**
  String get obWelcomeBody;

  /// No description provided for @obNameTitle.
  ///
  /// In en, this message translates to:
  /// **'Name this device'**
  String get obNameTitle;

  /// No description provided for @obNameBody.
  ///
  /// In en, this message translates to:
  /// **'Nearby devices will see this name.'**
  String get obNameBody;

  /// No description provided for @obPermTitle.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get obPermTitle;

  /// No description provided for @obPermIos.
  ///
  /// In en, this message translates to:
  /// **'iOS will ask to find devices on your local network. Tap Allow, or nearby devices won\'t show up.\n\nThe camera is used only when you scan a QR code.'**
  String get obPermIos;

  /// No description provided for @obPermOther.
  ///
  /// In en, this message translates to:
  /// **'LanShare only talks to devices on your own network.\n\nThe camera is used only when you scan a QR code.'**
  String get obPermOther;

  /// No description provided for @obStart.
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get obStart;

  /// No description provided for @obStep.
  ///
  /// In en, this message translates to:
  /// **'Step {step} of {total}'**
  String obStep(int step, int total);

  /// No description provided for @errInvalidAddress.
  ///
  /// In en, this message translates to:
  /// **'Enter an address like 192.168.1.10:47213.'**
  String get errInvalidAddress;

  /// No description provided for @errNotQrCode.
  ///
  /// In en, this message translates to:
  /// **'That isn\'t a LanShare QR code.'**
  String get errNotQrCode;

  /// No description provided for @errPeerNotSharing.
  ///
  /// In en, this message translates to:
  /// **'{name} isn\'t sharing right now.'**
  String errPeerNotSharing(String name);

  /// No description provided for @errPinFormat.
  ///
  /// In en, this message translates to:
  /// **'The PIN has 6 digits.'**
  String get errPinFormat;

  /// No description provided for @errNoLan.
  ///
  /// In en, this message translates to:
  /// **'Connect to Wi-Fi or turn on hotspot first.'**
  String get errNoLan;

  /// No description provided for @errIsolation.
  ///
  /// In en, this message translates to:
  /// **'This network doesn\'t let devices talk to each other (common on campus, hotel and public Wi-Fi). Turn on a hotspot on one phone and connect the other one to it.'**
  String get errIsolation;

  /// No description provided for @errDifferentNetwork.
  ///
  /// In en, this message translates to:
  /// **'That address isn\'t on your network. Make sure both devices are on the same Wi-Fi or hotspot.'**
  String get errDifferentNetwork;

  /// No description provided for @errNotListening.
  ///
  /// In en, this message translates to:
  /// **'The other device isn\'t sharing right now. Ask them to tap Start sharing.'**
  String get errNotListening;

  /// No description provided for @errNoFiles.
  ///
  /// In en, this message translates to:
  /// **'Add at least one file first.'**
  String get errNoFiles;

  /// No description provided for @errAddFiles.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t add those files. Try again.'**
  String get errAddFiles;

  /// No description provided for @errStartSharing.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t start sharing. Try again.'**
  String get errStartSharing;

  /// No description provided for @errAutoStopped.
  ///
  /// In en, this message translates to:
  /// **'Sharing stopped after {minutes} minutes.'**
  String errAutoStopped(int minutes);

  /// No description provided for @errUnreachable.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach that device. Make sure both devices are on the same Wi-Fi or hotspot.'**
  String get errUnreachable;

  /// No description provided for @errUnreachableAt.
  ///
  /// In en, this message translates to:
  /// **'Can\'t reach {address}. Make sure both devices are on the same Wi-Fi or hotspot.'**
  String errUnreachableAt(String address);

  /// No description provided for @errFingerprint.
  ///
  /// In en, this message translates to:
  /// **'This device\'s security code doesn\'t match. If you didn\'t reset LanShare on that device, don\'t connect.'**
  String get errFingerprint;

  /// No description provided for @errVersion.
  ///
  /// In en, this message translates to:
  /// **'That device uses a different LanShare version. Update both apps.'**
  String get errVersion;

  /// No description provided for @errFileChanged.
  ///
  /// In en, this message translates to:
  /// **'The file changed on the sender. Download it again.'**
  String get errFileChanged;

  /// No description provided for @errVerifyFailed.
  ///
  /// In en, this message translates to:
  /// **'The file arrived damaged. Try downloading it again.'**
  String get errVerifyFailed;

  /// No description provided for @errStorage.
  ///
  /// In en, this message translates to:
  /// **'Not enough space on this device.'**
  String get errStorage;

  /// No description provided for @errInterrupted.
  ///
  /// In en, this message translates to:
  /// **'Connection lost.'**
  String get errInterrupted;

  /// No description provided for @errBadResponse.
  ///
  /// In en, this message translates to:
  /// **'The sender sent an unexpected reply.'**
  String get errBadResponse;

  /// No description provided for @errSessionEnded.
  ///
  /// In en, this message translates to:
  /// **'Enter the PIN again.'**
  String get errSessionEnded;

  /// No description provided for @errPinInvalid.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Wrong PIN. 1 try left.} other{Wrong PIN. {count} tries left.}}'**
  String errPinInvalid(int count);

  /// No description provided for @errPinWait.
  ///
  /// In en, this message translates to:
  /// **'Wrong PIN. Try again in {seconds} s.'**
  String errPinWait(int seconds);

  /// No description provided for @errPinLockedOnHost.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong PINs. Ask the sender to make a new PIN.'**
  String get errPinLockedOnHost;

  /// No description provided for @errQrInvalid.
  ///
  /// In en, this message translates to:
  /// **'This QR code is no longer valid. Scan the code on the sender again.'**
  String get errQrInvalid;

  /// No description provided for @errKicked.
  ///
  /// In en, this message translates to:
  /// **'The sender disconnected you.'**
  String get errKicked;

  /// No description provided for @errServerBusy.
  ///
  /// In en, this message translates to:
  /// **'The sender is busy. Try again in a moment.'**
  String get errServerBusy;

  /// No description provided for @errNotSharing.
  ///
  /// In en, this message translates to:
  /// **'The sender stopped sharing. Your progress is saved for 24 hours.'**
  String get errNotSharing;

  /// No description provided for @errFileGone.
  ///
  /// In en, this message translates to:
  /// **'The sender removed this file.'**
  String get errFileGone;

  /// No description provided for @errInternal.
  ///
  /// In en, this message translates to:
  /// **'Something went wrong on the sender. Try again.'**
  String get errInternal;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['bn', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'bn':
      return AppLocalizationsBn();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
