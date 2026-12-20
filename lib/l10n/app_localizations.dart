import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_hi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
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
    Locale('en'),
    Locale('hi'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'SaakhBahi'**
  String get appTitle;

  /// No description provided for @appTagline.
  ///
  /// In en, this message translates to:
  /// **'Private, Secure & Offline Ledger'**
  String get appTagline;

  /// No description provided for @onboardingWelcomeTitle.
  ///
  /// In en, this message translates to:
  /// **'Welcome to SaakhBahi'**
  String get onboardingWelcomeTitle;

  /// No description provided for @onboardingWelcomeSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Keep a private, encrypted record of money you lend or borrow, interest, and repayments — 100% offline on your phone.'**
  String get onboardingWelcomeSubtitle;

  /// No description provided for @chooseLanguage.
  ///
  /// In en, this message translates to:
  /// **'Choose Language'**
  String get chooseLanguage;

  /// No description provided for @hindiLabel.
  ///
  /// In en, this message translates to:
  /// **'हिंदी (Hindi)'**
  String get hindiLabel;

  /// No description provided for @englishLabel.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get englishLabel;

  /// No description provided for @continueBtn.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get continueBtn;

  /// No description provided for @skipBtn.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get skipBtn;

  /// No description provided for @backBtn.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get backBtn;

  /// No description provided for @finishBtn.
  ///
  /// In en, this message translates to:
  /// **'Finish Setup'**
  String get finishBtn;

  /// No description provided for @profileStepTitle.
  ///
  /// In en, this message translates to:
  /// **'Your Profile (Optional)'**
  String get profileStepTitle;

  /// No description provided for @profileStepSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Used to fill in your name on receipts and reminder messages. You can skip this and change it anytime in Settings.'**
  String get profileStepSubtitle;

  /// No description provided for @fullNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Full Name'**
  String get fullNameLabel;

  /// No description provided for @phoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Mobile Number'**
  String get phoneLabel;

  /// No description provided for @emailLabel.
  ///
  /// In en, this message translates to:
  /// **'Email Address'**
  String get emailLabel;

  /// No description provided for @addressLabel.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get addressLabel;

  /// No description provided for @pickPhoto.
  ///
  /// In en, this message translates to:
  /// **'Add Photo'**
  String get pickPhoto;

  /// No description provided for @changePhoto.
  ///
  /// In en, this message translates to:
  /// **'Change Photo'**
  String get changePhoto;

  /// No description provided for @securityStepTitle.
  ///
  /// In en, this message translates to:
  /// **'App Lock & Security'**
  String get securityStepTitle;

  /// No description provided for @securityStepSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Protect your private ledger with a PIN, fingerprint / face unlock, and auto-lock.'**
  String get securityStepSubtitle;

  /// No description provided for @enterPinLabel.
  ///
  /// In en, this message translates to:
  /// **'Create a 4 to 6 digit PIN'**
  String get enterPinLabel;

  /// No description provided for @confirmPinLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm PIN'**
  String get confirmPinLabel;

  /// No description provided for @pinTooShortError.
  ///
  /// In en, this message translates to:
  /// **'PIN must be 4 to 6 digits.'**
  String get pinTooShortError;

  /// No description provided for @pinMismatchError.
  ///
  /// In en, this message translates to:
  /// **'PINs do not match.'**
  String get pinMismatchError;

  /// No description provided for @enableBiometricLabel.
  ///
  /// In en, this message translates to:
  /// **'Turn on fingerprint / face unlock'**
  String get enableBiometricLabel;

  /// No description provided for @biometricUnavailable.
  ///
  /// In en, this message translates to:
  /// **'No fingerprint or face unlock is set up on this phone'**
  String get biometricUnavailable;

  /// No description provided for @autoLockLabel.
  ///
  /// In en, this message translates to:
  /// **'Lock the app automatically after'**
  String get autoLockLabel;

  /// No description provided for @autoLockImmediate.
  ///
  /// In en, this message translates to:
  /// **'Immediately'**
  String get autoLockImmediate;

  /// No description provided for @autoLock30s.
  ///
  /// In en, this message translates to:
  /// **'After 30 seconds'**
  String get autoLock30s;

  /// No description provided for @autoLock1m.
  ///
  /// In en, this message translates to:
  /// **'After 1 minute'**
  String get autoLock1m;

  /// No description provided for @autoLock5m.
  ///
  /// In en, this message translates to:
  /// **'After 5 minutes'**
  String get autoLock5m;

  /// No description provided for @blockScreenshotsLabel.
  ///
  /// In en, this message translates to:
  /// **'Block screenshots & screen recording'**
  String get blockScreenshotsLabel;

  /// No description provided for @backupPasswordStepTitle.
  ///
  /// In en, this message translates to:
  /// **'Backup Password'**
  String get backupPasswordStepTitle;

  /// No description provided for @backupPasswordStepSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Your backups stay offline and are locked with strong encryption (Argon2id + AES-256-GCM).'**
  String get backupPasswordStepSubtitle;

  /// No description provided for @backupPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Backup Password (min. 8 characters)'**
  String get backupPasswordLabel;

  /// No description provided for @confirmBackupPasswordLabel.
  ///
  /// In en, this message translates to:
  /// **'Confirm Backup Password'**
  String get confirmBackupPasswordLabel;

  /// No description provided for @backupPasswordTooShort.
  ///
  /// In en, this message translates to:
  /// **'Backup password must be at least 8 characters.'**
  String get backupPasswordTooShort;

  /// No description provided for @backupPasswordMismatch.
  ///
  /// In en, this message translates to:
  /// **'Backup passwords do not match.'**
  String get backupPasswordMismatch;

  /// No description provided for @backupPasswordWarning.
  ///
  /// In en, this message translates to:
  /// **'Important: SaakhBahi works 100% offline, so it cannot reset or recover your password. If you forget your backup password, your encrypted backups can NEVER be opened. Write it down and keep it somewhere safe.'**
  String get backupPasswordWarning;

  /// No description provided for @backupPasswordAck.
  ///
  /// In en, this message translates to:
  /// **'I understand that if I forget this password, my backups can never be opened.'**
  String get backupPasswordAck;

  /// No description provided for @lockScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'SaakhBahi Locked'**
  String get lockScreenTitle;

  /// No description provided for @lockScreenSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Enter your PIN to open your secure ledger'**
  String get lockScreenSubtitle;

  /// No description provided for @unlockWithBiometric.
  ///
  /// In en, this message translates to:
  /// **'Unlock with fingerprint / face'**
  String get unlockWithBiometric;

  /// No description provided for @wrongPinError.
  ///
  /// In en, this message translates to:
  /// **'Incorrect PIN. Please try again.'**
  String get wrongPinError;

  /// No description provided for @tooManyAttemptsError.
  ///
  /// In en, this message translates to:
  /// **'Too many wrong attempts. Please try again in {seconds} seconds.'**
  String tooManyAttemptsError(int seconds);

  /// No description provided for @navHome.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// No description provided for @navPeople.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get navPeople;

  /// No description provided for @navEntry.
  ///
  /// In en, this message translates to:
  /// **'Entry'**
  String get navEntry;

  /// No description provided for @navReminders.
  ///
  /// In en, this message translates to:
  /// **'Reminders'**
  String get navReminders;

  /// No description provided for @navSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// No description provided for @moneyToReceive.
  ///
  /// In en, this message translates to:
  /// **'To Receive'**
  String get moneyToReceive;

  /// No description provided for @moneyToGive.
  ///
  /// In en, this message translates to:
  /// **'To Give'**
  String get moneyToGive;

  /// No description provided for @encryptedOfflineBadge.
  ///
  /// In en, this message translates to:
  /// **'100% Offline • Protected with AES-256 encryption'**
  String get encryptedOfflineBadge;

  /// No description provided for @legalDisclaimer.
  ///
  /// In en, this message translates to:
  /// **'This app is only for keeping your personal records and accounts. It does not give legal advice, and there is no guarantee that its records will be accepted as proof in court.'**
  String get legalDisclaimer;

  /// No description provided for @settingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settingsTitle;

  /// No description provided for @settingsLanguage.
  ///
  /// In en, this message translates to:
  /// **'App Language'**
  String get settingsLanguage;

  /// No description provided for @settingsTheme.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsTheme;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark Mode'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light Mode'**
  String get themeLight;

  /// No description provided for @settingsLowRam.
  ///
  /// In en, this message translates to:
  /// **'Low-RAM Mode (reduce blur)'**
  String get settingsLowRam;

  /// No description provided for @settingsLowRamSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Makes the app run smoother on budget Android phones.'**
  String get settingsLowRamSubtitle;

  /// No description provided for @settingsLockNow.
  ///
  /// In en, this message translates to:
  /// **'Lock App Now'**
  String get settingsLockNow;

  /// No description provided for @phase1ReadyBanner.
  ///
  /// In en, this message translates to:
  /// **'The core features are ready: encrypted database, secure key storage (Keystore), setup and app lock are active. Ledger and interest features will be added in the next phase.'**
  String get phase1ReadyBanner;

  /// No description provided for @peopleTitle.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get peopleTitle;

  /// No description provided for @addPersonBtn.
  ///
  /// In en, this message translates to:
  /// **'Add Person'**
  String get addPersonBtn;

  /// No description provided for @editPersonTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit Person'**
  String get editPersonTitle;

  /// No description provided for @searchPeopleHint.
  ///
  /// In en, this message translates to:
  /// **'Search by name, phone, or shop...'**
  String get searchPeopleHint;

  /// No description provided for @emptyPeopleTitle.
  ///
  /// In en, this message translates to:
  /// **'No people added yet. Tap “Add Person” to create your first account.'**
  String get emptyPeopleTitle;

  /// No description provided for @detailedProfileTitle.
  ///
  /// In en, this message translates to:
  /// **'Detailed Profile'**
  String get detailedProfileTitle;

  /// No description provided for @detailedProfileSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Optional. These private details are never shared with other users or included in .sbahi files.'**
  String get detailedProfileSubtitle;

  /// No description provided for @fatherSpouseLabel.
  ///
  /// In en, this message translates to:
  /// **'Father / Spouse Name'**
  String get fatherSpouseLabel;

  /// No description provided for @workShopLabel.
  ///
  /// In en, this message translates to:
  /// **'Work / Shop Name'**
  String get workShopLabel;

  /// No description provided for @guarantorNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Guarantor Name'**
  String get guarantorNameLabel;

  /// No description provided for @guarantorPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Guarantor Mobile Number'**
  String get guarantorPhoneLabel;

  /// No description provided for @witnessNameLabel.
  ///
  /// In en, this message translates to:
  /// **'Witness Name'**
  String get witnessNameLabel;

  /// No description provided for @witnessPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Witness Mobile Number'**
  String get witnessPhoneLabel;

  /// No description provided for @additionalReferenceLabel.
  ///
  /// In en, this message translates to:
  /// **'Additional ID / Reference Note'**
  String get additionalReferenceLabel;

  /// No description provided for @privateNotesLabel.
  ///
  /// In en, this message translates to:
  /// **'Private Notes'**
  String get privateNotesLabel;

  /// No description provided for @idConsentLabel.
  ///
  /// In en, this message translates to:
  /// **'ID or sensitive details are added with this person’s consent'**
  String get idConsentLabel;

  /// No description provided for @requiredFieldError.
  ///
  /// In en, this message translates to:
  /// **'This field is required.'**
  String get requiredFieldError;

  /// No description provided for @invalidAmountError.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid amount greater than zero.'**
  String get invalidAmountError;

  /// No description provided for @saveBtn.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get saveBtn;

  /// No description provided for @newEntryBtn.
  ///
  /// In en, this message translates to:
  /// **'New Entry'**
  String get newEntryBtn;

  /// No description provided for @entryDetailTitle.
  ///
  /// In en, this message translates to:
  /// **'Entry Details'**
  String get entryDetailTitle;

  /// No description provided for @moneyGivenLabel.
  ///
  /// In en, this message translates to:
  /// **'Money Given'**
  String get moneyGivenLabel;

  /// No description provided for @moneyTakenLabel.
  ///
  /// In en, this message translates to:
  /// **'Money Taken'**
  String get moneyTakenLabel;

  /// No description provided for @selectPersonLabel.
  ///
  /// In en, this message translates to:
  /// **'Select Person'**
  String get selectPersonLabel;

  /// No description provided for @amountLabel.
  ///
  /// In en, this message translates to:
  /// **'Amount'**
  String get amountLabel;

  /// No description provided for @reasonLabel.
  ///
  /// In en, this message translates to:
  /// **'Reason / Purpose'**
  String get reasonLabel;

  /// No description provided for @dateLabel.
  ///
  /// In en, this message translates to:
  /// **'Date'**
  String get dateLabel;

  /// No description provided for @dueDateLabel.
  ///
  /// In en, this message translates to:
  /// **'Due Date'**
  String get dueDateLabel;

  /// No description provided for @interestModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Interest Method'**
  String get interestModeLabel;

  /// No description provided for @interestNone.
  ///
  /// In en, this message translates to:
  /// **'No Interest'**
  String get interestNone;

  /// No description provided for @interestPer100Month.
  ///
  /// In en, this message translates to:
  /// **'Saikda (₹ per ₹100 every month)'**
  String get interestPer100Month;

  /// No description provided for @interestAnnualPercent.
  ///
  /// In en, this message translates to:
  /// **'Yearly rate (% per year)'**
  String get interestAnnualPercent;

  /// No description provided for @ratePer100Hint.
  ///
  /// In en, this message translates to:
  /// **'Interest per ₹100 per month (e.g. 2)'**
  String get ratePer100Hint;

  /// No description provided for @rateAnnualHint.
  ///
  /// In en, this message translates to:
  /// **'Yearly rate in % (e.g. 12)'**
  String get rateAnnualHint;

  /// No description provided for @interestTypeLabel.
  ///
  /// In en, this message translates to:
  /// **'Interest Type'**
  String get interestTypeLabel;

  /// No description provided for @interestSimple.
  ///
  /// In en, this message translates to:
  /// **'Simple Interest'**
  String get interestSimple;

  /// No description provided for @interestCompound.
  ///
  /// In en, this message translates to:
  /// **'Compound Interest (interest on interest)'**
  String get interestCompound;

  /// No description provided for @timeCalcLabel.
  ///
  /// In en, this message translates to:
  /// **'Count Time By'**
  String get timeCalcLabel;

  /// No description provided for @timeFullMonths.
  ///
  /// In en, this message translates to:
  /// **'Full Months'**
  String get timeFullMonths;

  /// No description provided for @timeDays.
  ///
  /// In en, this message translates to:
  /// **'Exact Days'**
  String get timeDays;

  /// No description provided for @estimatedInterestLabel.
  ///
  /// In en, this message translates to:
  /// **'Estimated Interest (till due date, or 1 month if no due date)'**
  String get estimatedInterestLabel;

  /// No description provided for @paymentModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Payment Method'**
  String get paymentModeLabel;

  /// No description provided for @modeCash.
  ///
  /// In en, this message translates to:
  /// **'Cash'**
  String get modeCash;

  /// No description provided for @modeBank.
  ///
  /// In en, this message translates to:
  /// **'Bank Transfer'**
  String get modeBank;

  /// No description provided for @collateralLabel.
  ///
  /// In en, this message translates to:
  /// **'Collateral / Pledged Item (Optional)'**
  String get collateralLabel;

  /// No description provided for @entrySavedMsg.
  ///
  /// In en, this message translates to:
  /// **'Entry saved to your encrypted ledger.'**
  String get entrySavedMsg;

  /// No description provided for @transactionsHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Transaction History'**
  String get transactionsHistoryTitle;

  /// No description provided for @emptyLoansTitle.
  ///
  /// In en, this message translates to:
  /// **'No transactions recorded yet.'**
  String get emptyLoansTitle;

  /// No description provided for @principalShort.
  ///
  /// In en, this message translates to:
  /// **'Principal'**
  String get principalShort;

  /// No description provided for @interestShort.
  ///
  /// In en, this message translates to:
  /// **'Interest'**
  String get interestShort;

  /// No description provided for @statusPending.
  ///
  /// In en, this message translates to:
  /// **'Pending'**
  String get statusPending;

  /// No description provided for @statusPartiallyPaid.
  ///
  /// In en, this message translates to:
  /// **'Partly Paid'**
  String get statusPartiallyPaid;

  /// No description provided for @statusOverdue.
  ///
  /// In en, this message translates to:
  /// **'Overdue'**
  String get statusOverdue;

  /// No description provided for @statusPaid.
  ///
  /// In en, this message translates to:
  /// **'Fully Paid'**
  String get statusPaid;

  /// No description provided for @addPaymentBtn.
  ///
  /// In en, this message translates to:
  /// **'Add Payment'**
  String get addPaymentBtn;

  /// No description provided for @fullPaymentBtn.
  ///
  /// In en, this message translates to:
  /// **'Full Payment'**
  String get fullPaymentBtn;

  /// No description provided for @originalPrincipalLabel.
  ///
  /// In en, this message translates to:
  /// **'Original Principal'**
  String get originalPrincipalLabel;

  /// No description provided for @remainingPrincipalLabel.
  ///
  /// In en, this message translates to:
  /// **'Remaining Principal'**
  String get remainingPrincipalLabel;

  /// No description provided for @remainingInterestLabel.
  ///
  /// In en, this message translates to:
  /// **'Remaining Interest'**
  String get remainingInterestLabel;

  /// No description provided for @totalPaidLabel.
  ///
  /// In en, this message translates to:
  /// **'Total Paid So Far'**
  String get totalPaidLabel;

  /// No description provided for @totalOutstandingLabel.
  ///
  /// In en, this message translates to:
  /// **'Total Outstanding'**
  String get totalOutstandingLabel;

  /// No description provided for @waiverLabel.
  ///
  /// In en, this message translates to:
  /// **'Discount / Interest Waiver'**
  String get waiverLabel;

  /// No description provided for @allocationModeLabel.
  ///
  /// In en, this message translates to:
  /// **'Apply Payment First To'**
  String get allocationModeLabel;

  /// No description provided for @allocateInterestFirst.
  ///
  /// In en, this message translates to:
  /// **'Interest First'**
  String get allocateInterestFirst;

  /// No description provided for @allocatePrincipalFirst.
  ///
  /// In en, this message translates to:
  /// **'Principal First'**
  String get allocatePrincipalFirst;

  /// No description provided for @paymentHistoryTitle.
  ///
  /// In en, this message translates to:
  /// **'Payment History'**
  String get paymentHistoryTitle;

  /// No description provided for @emptyPaymentsTitle.
  ///
  /// In en, this message translates to:
  /// **'No payments recorded yet.'**
  String get emptyPaymentsTitle;

  /// No description provided for @thisMonthInterestLabel.
  ///
  /// In en, this message translates to:
  /// **'Interest This Month'**
  String get thisMonthInterestLabel;

  /// No description provided for @recentTransactionsTitle.
  ///
  /// In en, this message translates to:
  /// **'Recent Transactions'**
  String get recentTransactionsTitle;

  /// No description provided for @emptyDueDatesTitle.
  ///
  /// In en, this message translates to:
  /// **'No upcoming or overdue dates.'**
  String get emptyDueDatesTitle;

  /// No description provided for @recycleBinTitle.
  ///
  /// In en, this message translates to:
  /// **'Recycle Bin (30 Days)'**
  String get recycleBinTitle;

  /// No description provided for @recycleBinSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Deleted accounts and entries are kept here safely for 30 days, then removed permanently.'**
  String get recycleBinSubtitle;

  /// No description provided for @recycleBinEmpty.
  ///
  /// In en, this message translates to:
  /// **'Recycle Bin is empty.'**
  String get recycleBinEmpty;

  /// No description provided for @restoreBtn.
  ///
  /// In en, this message translates to:
  /// **'Restore'**
  String get restoreBtn;

  /// No description provided for @attachmentsTitle.
  ///
  /// In en, this message translates to:
  /// **'Encrypted Attachments'**
  String get attachmentsTitle;

  /// No description provided for @attachPhoto.
  ///
  /// In en, this message translates to:
  /// **'Photo'**
  String get attachPhoto;

  /// No description provided for @attachVideo.
  ///
  /// In en, this message translates to:
  /// **'Video (max 25 MB)'**
  String get attachVideo;

  /// No description provided for @attachDocument.
  ///
  /// In en, this message translates to:
  /// **'Document'**
  String get attachDocument;

  /// No description provided for @attachAudio.
  ///
  /// In en, this message translates to:
  /// **'Audio Note'**
  String get attachAudio;

  /// No description provided for @stopRecording.
  ///
  /// In en, this message translates to:
  /// **'Stop Recording'**
  String get stopRecording;

  /// No description provided for @attachSignature.
  ///
  /// In en, this message translates to:
  /// **'Signature'**
  String get attachSignature;

  /// No description provided for @emptyAttachmentsHint.
  ///
  /// In en, this message translates to:
  /// **'All photos, videos, audio notes, documents, and signatures are protected with AES-256-GCM encryption on your phone.'**
  String get emptyAttachmentsHint;

  /// No description provided for @digitalSignatureTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign with Your Finger'**
  String get digitalSignatureTitle;

  /// No description provided for @digitalSignatureHint.
  ///
  /// In en, this message translates to:
  /// **'Sign inside the box below. It will be encrypted and saved securely.'**
  String get digitalSignatureHint;

  /// No description provided for @clearBtn.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearBtn;

  /// No description provided for @cancelBtn.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancelBtn;

  /// No description provided for @consentDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Confirm Consent'**
  String get consentDialogTitle;

  /// No description provided for @reminderTimeLabel.
  ///
  /// In en, this message translates to:
  /// **'Reminder Time'**
  String get reminderTimeLabel;

  /// No description provided for @reminderScheduleSummary.
  ///
  /// In en, this message translates to:
  /// **'7, 3 and 1 day before, on the due date, and when overdue'**
  String get reminderScheduleSummary;

  /// No description provided for @notificationPermissionOk.
  ///
  /// In en, this message translates to:
  /// **'Notifications are on • Names and amounts stay hidden on the lock screen'**
  String get notificationPermissionOk;

  /// No description provided for @notificationPermissionMissing.
  ///
  /// In en, this message translates to:
  /// **'Notification permission not granted — everything else still works offline.'**
  String get notificationPermissionMissing;

  /// No description provided for @exactAlarmBtn.
  ///
  /// In en, this message translates to:
  /// **'Allow Exact Alarms'**
  String get exactAlarmBtn;

  /// No description provided for @rescheduleAllBtn.
  ///
  /// In en, this message translates to:
  /// **'Reset All Reminders'**
  String get rescheduleAllBtn;

  /// No description provided for @remindersScheduledMsg.
  ///
  /// In en, this message translates to:
  /// **'Reminders scheduled (offline)'**
  String get remindersScheduledMsg;

  /// No description provided for @batteryGuideTitle.
  ///
  /// In en, this message translates to:
  /// **'Battery Settings Guide (for on-time reminders)'**
  String get batteryGuideTitle;

  /// No description provided for @batteryGuideBody.
  ///
  /// In en, this message translates to:
  /// **'Some Android phones (Xiaomi/MIUI, Samsung, Vivo, Oppo, OnePlus) block background reminders to save battery. Tap the button below and set SaakhBahi to Unrestricted / No restrictions, so reminders arrive on time even after a restart.'**
  String get batteryGuideBody;

  /// No description provided for @openBatterySettingsBtn.
  ///
  /// In en, this message translates to:
  /// **'Open Battery Settings'**
  String get openBatterySettingsBtn;

  /// No description provided for @sendMessageTitle.
  ///
  /// In en, this message translates to:
  /// **'Send Message (SMS / WhatsApp / Email)'**
  String get sendMessageTitle;

  /// No description provided for @templateLabel.
  ///
  /// In en, this message translates to:
  /// **'Choose a Message Template'**
  String get templateLabel;

  /// No description provided for @templatePoliteBalance.
  ///
  /// In en, this message translates to:
  /// **'Polite Balance Notice'**
  String get templatePoliteBalance;

  /// No description provided for @templateDueReminder.
  ///
  /// In en, this message translates to:
  /// **'Due Date Reminder'**
  String get templateDueReminder;

  /// No description provided for @templatePaymentThanks.
  ///
  /// In en, this message translates to:
  /// **'Payment Received — Thank You'**
  String get templatePaymentThanks;

  /// No description provided for @emailSubjectLabel.
  ///
  /// In en, this message translates to:
  /// **'Email Subject'**
  String get emailSubjectLabel;

  /// No description provided for @messageBodyLabel.
  ///
  /// In en, this message translates to:
  /// **'Message (you can edit this)'**
  String get messageBodyLabel;

  /// No description provided for @manualSendHint.
  ///
  /// In en, this message translates to:
  /// **'Opens your phone’s SMS, WhatsApp, or Email app with the message already filled in. You press the final Send button yourself.'**
  String get manualSendHint;

  /// No description provided for @openEmailAppBtn.
  ///
  /// In en, this message translates to:
  /// **'Open Email App'**
  String get openEmailAppBtn;

  /// No description provided for @reportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Reports & Exports'**
  String get reportsTitle;

  /// No description provided for @filterByPerson.
  ///
  /// In en, this message translates to:
  /// **'Filter by Person'**
  String get filterByPerson;

  /// No description provided for @filterByYear.
  ///
  /// In en, this message translates to:
  /// **'Filter by Year'**
  String get filterByYear;

  /// No description provided for @allOption.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allOption;

  /// No description provided for @reportChartTitle.
  ///
  /// In en, this message translates to:
  /// **'Financial Summary Chart'**
  String get reportChartTitle;

  /// No description provided for @optionalUpiIdLabel.
  ///
  /// In en, this message translates to:
  /// **'UPI ID (optional, for the QR on PDF receipts — e.g. name@upi)'**
  String get optionalUpiIdLabel;

  /// No description provided for @exportPdfStatementBtn.
  ///
  /// In en, this message translates to:
  /// **'Export PDF Statement'**
  String get exportPdfStatementBtn;

  /// No description provided for @exportPdfReceiptBtn.
  ///
  /// In en, this message translates to:
  /// **'PDF Receipt'**
  String get exportPdfReceiptBtn;

  /// No description provided for @exportCsvBtn.
  ///
  /// In en, this message translates to:
  /// **'Export Excel / CSV'**
  String get exportCsvBtn;

  /// No description provided for @unencryptedExportTitle.
  ///
  /// In en, this message translates to:
  /// **'Export Privacy Notice'**
  String get unencryptedExportTitle;

  /// No description provided for @unencryptedExportWarning.
  ///
  /// In en, this message translates to:
  /// **'Exported PDF and CSV files are not encrypted automatically. Store them in a safe place and share them only with people you trust.'**
  String get unencryptedExportWarning;

  /// No description provided for @exportProceedBtn.
  ///
  /// In en, this message translates to:
  /// **'I Understand, Export'**
  String get exportProceedBtn;

  /// No description provided for @backupScreenTitle.
  ///
  /// In en, this message translates to:
  /// **'Encrypted Backup & Restore'**
  String get backupScreenTitle;

  /// No description provided for @offDeviceCopyReminder.
  ///
  /// In en, this message translates to:
  /// **'Safety tip: Keep an extra copy of your encrypted .sbak backup outside your phone (computer, pen drive, or another safe place) in case your phone is lost or damaged.'**
  String get offDeviceCopyReminder;

  /// No description provided for @backupFolderLabel.
  ///
  /// In en, this message translates to:
  /// **'Backup Folder'**
  String get backupFolderLabel;

  /// No description provided for @changeBtn.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeBtn;

  /// No description provided for @autoBackupScheduleLabel.
  ///
  /// In en, this message translates to:
  /// **'Automatic Backup'**
  String get autoBackupScheduleLabel;

  /// No description provided for @autoBackupOff.
  ///
  /// In en, this message translates to:
  /// **'Off (manual backups only)'**
  String get autoBackupOff;

  /// No description provided for @autoBackupDaily.
  ///
  /// In en, this message translates to:
  /// **'Daily automatic backup'**
  String get autoBackupDaily;

  /// No description provided for @autoBackupWeekly.
  ///
  /// In en, this message translates to:
  /// **'Weekly automatic backup'**
  String get autoBackupWeekly;

  /// No description provided for @backupRetentionInfo.
  ///
  /// In en, this message translates to:
  /// **'Only the 5 most recent backups (.sbak) are kept. They are encrypted with Argon2id + AES-256-GCM.'**
  String get backupRetentionInfo;

  /// No description provided for @createBackupBtn.
  ///
  /// In en, this message translates to:
  /// **'Create Encrypted Backup Now'**
  String get createBackupBtn;

  /// No description provided for @restoreBackupBtn.
  ///
  /// In en, this message translates to:
  /// **'Restore from Backup (.sbak)'**
  String get restoreBackupBtn;

  /// No description provided for @savedBackupsTitle.
  ///
  /// In en, this message translates to:
  /// **'Backups in This Folder'**
  String get savedBackupsTitle;

  /// No description provided for @noBackupsYet.
  ///
  /// In en, this message translates to:
  /// **'No backups in this folder yet.'**
  String get noBackupsYet;

  /// No description provided for @backupCreatedMsg.
  ///
  /// In en, this message translates to:
  /// **'Encrypted backup created'**
  String get backupCreatedMsg;

  /// No description provided for @backupRestoredMsg.
  ///
  /// In en, this message translates to:
  /// **'Backup checked and restored successfully'**
  String get backupRestoredMsg;

  /// No description provided for @backupWrongPasswordError.
  ///
  /// In en, this message translates to:
  /// **'Incorrect backup password. The backup could not be opened.'**
  String get backupWrongPasswordError;

  /// No description provided for @backupCorruptedError.
  ///
  /// In en, this message translates to:
  /// **'The backup file is damaged or not valid'**
  String get backupCorruptedError;

  /// No description provided for @connectQrTitle.
  ///
  /// In en, this message translates to:
  /// **'Connect (QR) & .sbahi'**
  String get connectQrTitle;

  /// No description provided for @myQrTab.
  ///
  /// In en, this message translates to:
  /// **'My QR'**
  String get myQrTab;

  /// No description provided for @scanQrTab.
  ///
  /// In en, this message translates to:
  /// **'Scan QR'**
  String get scanQrTab;

  /// No description provided for @sbahiInboxTab.
  ///
  /// In en, this message translates to:
  /// **'Inbox'**
  String get sbahiInboxTab;

  /// No description provided for @myQrSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Ask another SaakhBahi user to scan this QR code. This sets up a secure connection without any server.'**
  String get myQrSubtitle;

  /// No description provided for @peerConnectedTitle.
  ///
  /// In en, this message translates to:
  /// **'User Connected'**
  String get peerConnectedTitle;

  /// No description provided for @securityCodeLabel.
  ///
  /// In en, this message translates to:
  /// **'Security Code'**
  String get securityCodeLabel;

  /// No description provided for @verifySecurityCodeHint.
  ///
  /// In en, this message translates to:
  /// **'To confirm the connection is secure, match this 12-digit code with the one on the other person’s phone.'**
  String get verifySecurityCodeHint;

  /// No description provided for @importSbahiBtn.
  ///
  /// In en, this message translates to:
  /// **'Import .sbahi File'**
  String get importSbahiBtn;

  /// No description provided for @sbahiImportedPendingMsg.
  ///
  /// In en, this message translates to:
  /// **'A verified .sbahi file was received. Choose Accept or Reject below.'**
  String get sbahiImportedPendingMsg;

  /// No description provided for @pendingImportsTitle.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Your Approval (.sbahi)'**
  String get pendingImportsTitle;

  /// No description provided for @acceptBtn.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get acceptBtn;

  /// No description provided for @rejectBtn.
  ///
  /// In en, this message translates to:
  /// **'Reject'**
  String get rejectBtn;

  /// No description provided for @connectedPeersTitle.
  ///
  /// In en, this message translates to:
  /// **'Connected SaakhBahi Users'**
  String get connectedPeersTitle;

  /// No description provided for @noPeersConnected.
  ///
  /// In en, this message translates to:
  /// **'No users connected yet. Scan a QR code to connect securely.'**
  String get noPeersConnected;

  /// No description provided for @verifiedBadge.
  ///
  /// In en, this message translates to:
  /// **'Verified'**
  String get verifiedBadge;

  /// No description provided for @markVerifiedBtn.
  ///
  /// In en, this message translates to:
  /// **'Verify'**
  String get markVerifiedBtn;

  /// No description provided for @calendarViewTitle.
  ///
  /// In en, this message translates to:
  /// **'Due Date Calendar'**
  String get calendarViewTitle;

  /// No description provided for @shareSbahiToPeerBtn.
  ///
  /// In en, this message translates to:
  /// **'Send .sbahi to Connected User'**
  String get shareSbahiToPeerBtn;

  /// No description provided for @selectPeerDialogTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose Connected User'**
  String get selectPeerDialogTitle;

  /// No description provided for @noPeersForShareMsg.
  ///
  /// In en, this message translates to:
  /// **'First connect a SaakhBahi user by scanning a QR code in Settings > Connect (QR).'**
  String get noPeersForShareMsg;

  /// No description provided for @altPhoneLabel.
  ///
  /// In en, this message translates to:
  /// **'Alternate Phone Number (Optional)'**
  String get altPhoneLabel;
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
      <String>['en', 'hi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'hi':
      return AppLocalizationsHi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
