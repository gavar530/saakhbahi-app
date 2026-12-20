// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'SaakhBahi';

  @override
  String get appTagline => 'Private, Secure & Offline Ledger';

  @override
  String get onboardingWelcomeTitle => 'Welcome to SaakhBahi';

  @override
  String get onboardingWelcomeSubtitle =>
      'Keep a private, encrypted record of money you lend or borrow, interest, and repayments — 100% offline on your phone.';

  @override
  String get chooseLanguage => 'Choose Language';

  @override
  String get hindiLabel => 'हिंदी (Hindi)';

  @override
  String get englishLabel => 'English';

  @override
  String get continueBtn => 'Continue';

  @override
  String get skipBtn => 'Skip';

  @override
  String get backBtn => 'Back';

  @override
  String get finishBtn => 'Finish Setup';

  @override
  String get profileStepTitle => 'Your Profile (Optional)';

  @override
  String get profileStepSubtitle =>
      'Used to fill in your name on receipts and reminder messages. You can skip this and change it anytime in Settings.';

  @override
  String get fullNameLabel => 'Full Name';

  @override
  String get phoneLabel => 'Mobile Number';

  @override
  String get emailLabel => 'Email Address';

  @override
  String get addressLabel => 'Address';

  @override
  String get pickPhoto => 'Add Photo';

  @override
  String get changePhoto => 'Change Photo';

  @override
  String get securityStepTitle => 'App Lock & Security';

  @override
  String get securityStepSubtitle =>
      'Protect your private ledger with a PIN, fingerprint / face unlock, and auto-lock.';

  @override
  String get enterPinLabel => 'Create a 4 to 6 digit PIN';

  @override
  String get confirmPinLabel => 'Confirm PIN';

  @override
  String get pinTooShortError => 'PIN must be 4 to 6 digits.';

  @override
  String get pinMismatchError => 'PINs do not match.';

  @override
  String get enableBiometricLabel => 'Turn on fingerprint / face unlock';

  @override
  String get biometricUnavailable =>
      'No fingerprint or face unlock is set up on this phone';

  @override
  String get autoLockLabel => 'Lock the app automatically after';

  @override
  String get autoLockImmediate => 'Immediately';

  @override
  String get autoLock30s => 'After 30 seconds';

  @override
  String get autoLock1m => 'After 1 minute';

  @override
  String get autoLock5m => 'After 5 minutes';

  @override
  String get blockScreenshotsLabel => 'Block screenshots & screen recording';

  @override
  String get backupPasswordStepTitle => 'Backup Password';

  @override
  String get backupPasswordStepSubtitle =>
      'Your backups stay offline and are locked with strong encryption (Argon2id + AES-256-GCM).';

  @override
  String get backupPasswordLabel => 'Backup Password (min. 8 characters)';

  @override
  String get confirmBackupPasswordLabel => 'Confirm Backup Password';

  @override
  String get backupPasswordTooShort =>
      'Backup password must be at least 8 characters.';

  @override
  String get backupPasswordMismatch => 'Backup passwords do not match.';

  @override
  String get backupPasswordWarning =>
      'Important: SaakhBahi works 100% offline, so it cannot reset or recover your password. If you forget your backup password, your encrypted backups can NEVER be opened. Write it down and keep it somewhere safe.';

  @override
  String get backupPasswordAck =>
      'I understand that if I forget this password, my backups can never be opened.';

  @override
  String get lockScreenTitle => 'SaakhBahi Locked';

  @override
  String get lockScreenSubtitle => 'Enter your PIN to open your secure ledger';

  @override
  String get unlockWithBiometric => 'Unlock with fingerprint / face';

  @override
  String get wrongPinError => 'Incorrect PIN. Please try again.';

  @override
  String tooManyAttemptsError(int seconds) {
    return 'Too many wrong attempts. Please try again in $seconds seconds.';
  }

  @override
  String get navHome => 'Home';

  @override
  String get navPeople => 'People';

  @override
  String get navEntry => 'Entry';

  @override
  String get navReminders => 'Reminders';

  @override
  String get navSettings => 'Settings';

  @override
  String get moneyToReceive => 'To Receive';

  @override
  String get moneyToGive => 'To Give';

  @override
  String get encryptedOfflineBadge =>
      '100% Offline • Protected with AES-256 encryption';

  @override
  String get legalDisclaimer =>
      'This app is only for keeping your personal records and accounts. It does not give legal advice, and there is no guarantee that its records will be accepted as proof in court.';

  @override
  String get settingsTitle => 'Settings';

  @override
  String get settingsLanguage => 'App Language';

  @override
  String get settingsTheme => 'Appearance';

  @override
  String get themeDark => 'Dark Mode';

  @override
  String get themeLight => 'Light Mode';

  @override
  String get settingsLowRam => 'Low-RAM Mode (reduce blur)';

  @override
  String get settingsLowRamSubtitle =>
      'Makes the app run smoother on budget Android phones.';

  @override
  String get settingsLockNow => 'Lock App Now';

  @override
  String get phase1ReadyBanner =>
      'The core features are ready: encrypted database, secure key storage (Keystore), setup and app lock are active. Ledger and interest features will be added in the next phase.';

  @override
  String get peopleTitle => 'People';

  @override
  String get addPersonBtn => 'Add Person';

  @override
  String get editPersonTitle => 'Edit Person';

  @override
  String get searchPeopleHint => 'Search by name, phone, or shop...';

  @override
  String get emptyPeopleTitle =>
      'No people added yet. Tap “Add Person” to create your first account.';

  @override
  String get detailedProfileTitle => 'Detailed Profile';

  @override
  String get detailedProfileSubtitle =>
      'Optional. These private details are never shared with other users or included in .sbahi files.';

  @override
  String get fatherSpouseLabel => 'Father / Spouse Name';

  @override
  String get workShopLabel => 'Work / Shop Name';

  @override
  String get guarantorNameLabel => 'Guarantor Name';

  @override
  String get guarantorPhoneLabel => 'Guarantor Mobile Number';

  @override
  String get witnessNameLabel => 'Witness Name';

  @override
  String get witnessPhoneLabel => 'Witness Mobile Number';

  @override
  String get additionalReferenceLabel => 'Additional ID / Reference Note';

  @override
  String get privateNotesLabel => 'Private Notes';

  @override
  String get idConsentLabel =>
      'ID or sensitive details are added with this person’s consent';

  @override
  String get requiredFieldError => 'This field is required.';

  @override
  String get invalidAmountError => 'Enter a valid amount greater than zero.';

  @override
  String get saveBtn => 'Save';

  @override
  String get newEntryBtn => 'New Entry';

  @override
  String get entryDetailTitle => 'Entry Details';

  @override
  String get moneyGivenLabel => 'Money Given';

  @override
  String get moneyTakenLabel => 'Money Taken';

  @override
  String get selectPersonLabel => 'Select Person';

  @override
  String get amountLabel => 'Amount';

  @override
  String get reasonLabel => 'Reason / Purpose';

  @override
  String get dateLabel => 'Date';

  @override
  String get dueDateLabel => 'Due Date';

  @override
  String get interestModeLabel => 'Interest Method';

  @override
  String get interestNone => 'No Interest';

  @override
  String get interestPer100Month => 'Saikda (₹ per ₹100 every month)';

  @override
  String get interestAnnualPercent => 'Yearly rate (% per year)';

  @override
  String get ratePer100Hint => 'Interest per ₹100 per month (e.g. 2)';

  @override
  String get rateAnnualHint => 'Yearly rate in % (e.g. 12)';

  @override
  String get interestTypeLabel => 'Interest Type';

  @override
  String get interestSimple => 'Simple Interest';

  @override
  String get interestCompound => 'Compound Interest (interest on interest)';

  @override
  String get timeCalcLabel => 'Count Time By';

  @override
  String get timeFullMonths => 'Full Months';

  @override
  String get timeDays => 'Exact Days';

  @override
  String get estimatedInterestLabel =>
      'Estimated Interest (till due date, or 1 month if no due date)';

  @override
  String get paymentModeLabel => 'Payment Method';

  @override
  String get modeCash => 'Cash';

  @override
  String get modeBank => 'Bank Transfer';

  @override
  String get collateralLabel => 'Collateral / Pledged Item (Optional)';

  @override
  String get entrySavedMsg => 'Entry saved to your encrypted ledger.';

  @override
  String get transactionsHistoryTitle => 'Transaction History';

  @override
  String get emptyLoansTitle => 'No transactions recorded yet.';

  @override
  String get principalShort => 'Principal';

  @override
  String get interestShort => 'Interest';

  @override
  String get statusPending => 'Pending';

  @override
  String get statusPartiallyPaid => 'Partly Paid';

  @override
  String get statusOverdue => 'Overdue';

  @override
  String get statusPaid => 'Fully Paid';

  @override
  String get addPaymentBtn => 'Add Payment';

  @override
  String get fullPaymentBtn => 'Full Payment';

  @override
  String get originalPrincipalLabel => 'Original Principal';

  @override
  String get remainingPrincipalLabel => 'Remaining Principal';

  @override
  String get remainingInterestLabel => 'Remaining Interest';

  @override
  String get totalPaidLabel => 'Total Paid So Far';

  @override
  String get totalOutstandingLabel => 'Total Outstanding';

  @override
  String get waiverLabel => 'Discount / Interest Waiver';

  @override
  String get allocationModeLabel => 'Apply Payment First To';

  @override
  String get allocateInterestFirst => 'Interest First';

  @override
  String get allocatePrincipalFirst => 'Principal First';

  @override
  String get paymentHistoryTitle => 'Payment History';

  @override
  String get emptyPaymentsTitle => 'No payments recorded yet.';

  @override
  String get thisMonthInterestLabel => 'Interest This Month';

  @override
  String get recentTransactionsTitle => 'Recent Transactions';

  @override
  String get emptyDueDatesTitle => 'No upcoming or overdue dates.';

  @override
  String get recycleBinTitle => 'Recycle Bin (30 Days)';

  @override
  String get recycleBinSubtitle =>
      'Deleted accounts and entries are kept here safely for 30 days, then removed permanently.';

  @override
  String get recycleBinEmpty => 'Recycle Bin is empty.';

  @override
  String get restoreBtn => 'Restore';

  @override
  String get attachmentsTitle => 'Encrypted Attachments';

  @override
  String get attachPhoto => 'Photo';

  @override
  String get attachVideo => 'Video (max 25 MB)';

  @override
  String get attachDocument => 'Document';

  @override
  String get attachAudio => 'Audio Note';

  @override
  String get stopRecording => 'Stop Recording';

  @override
  String get attachSignature => 'Signature';

  @override
  String get emptyAttachmentsHint =>
      'All photos, videos, audio notes, documents, and signatures are protected with AES-256-GCM encryption on your phone.';

  @override
  String get digitalSignatureTitle => 'Sign with Your Finger';

  @override
  String get digitalSignatureHint =>
      'Sign inside the box below. It will be encrypted and saved securely.';

  @override
  String get clearBtn => 'Clear';

  @override
  String get cancelBtn => 'Cancel';

  @override
  String get consentDialogTitle => 'Confirm Consent';

  @override
  String get reminderTimeLabel => 'Reminder Time';

  @override
  String get reminderScheduleSummary =>
      '7, 3 and 1 day before, on the due date, and when overdue';

  @override
  String get notificationPermissionOk =>
      'Notifications are on • Names and amounts stay hidden on the lock screen';

  @override
  String get notificationPermissionMissing =>
      'Notification permission not granted — everything else still works offline.';

  @override
  String get exactAlarmBtn => 'Allow Exact Alarms';

  @override
  String get rescheduleAllBtn => 'Reset All Reminders';

  @override
  String get remindersScheduledMsg => 'Reminders scheduled (offline)';

  @override
  String get batteryGuideTitle =>
      'Battery Settings Guide (for on-time reminders)';

  @override
  String get batteryGuideBody =>
      'Some Android phones (Xiaomi/MIUI, Samsung, Vivo, Oppo, OnePlus) block background reminders to save battery. Tap the button below and set SaakhBahi to Unrestricted / No restrictions, so reminders arrive on time even after a restart.';

  @override
  String get openBatterySettingsBtn => 'Open Battery Settings';

  @override
  String get sendMessageTitle => 'Send Message (SMS / WhatsApp / Email)';

  @override
  String get templateLabel => 'Choose a Message Template';

  @override
  String get templatePoliteBalance => 'Polite Balance Notice';

  @override
  String get templateDueReminder => 'Due Date Reminder';

  @override
  String get templatePaymentThanks => 'Payment Received — Thank You';

  @override
  String get emailSubjectLabel => 'Email Subject';

  @override
  String get messageBodyLabel => 'Message (you can edit this)';

  @override
  String get manualSendHint =>
      'Opens your phone’s SMS, WhatsApp, or Email app with the message already filled in. You press the final Send button yourself.';

  @override
  String get openEmailAppBtn => 'Open Email App';

  @override
  String get reportsTitle => 'Reports & Exports';

  @override
  String get filterByPerson => 'Filter by Person';

  @override
  String get filterByYear => 'Filter by Year';

  @override
  String get allOption => 'All';

  @override
  String get reportChartTitle => 'Financial Summary Chart';

  @override
  String get optionalUpiIdLabel =>
      'UPI ID (optional, for the QR on PDF receipts — e.g. name@upi)';

  @override
  String get exportPdfStatementBtn => 'Export PDF Statement';

  @override
  String get exportPdfReceiptBtn => 'PDF Receipt';

  @override
  String get exportCsvBtn => 'Export Excel / CSV';

  @override
  String get unencryptedExportTitle => 'Export Privacy Notice';

  @override
  String get unencryptedExportWarning =>
      'Exported PDF and CSV files are not encrypted automatically. Store them in a safe place and share them only with people you trust.';

  @override
  String get exportProceedBtn => 'I Understand, Export';

  @override
  String get backupScreenTitle => 'Encrypted Backup & Restore';

  @override
  String get offDeviceCopyReminder =>
      'Safety tip: Keep an extra copy of your encrypted .sbak backup outside your phone (computer, pen drive, or another safe place) in case your phone is lost or damaged.';

  @override
  String get backupFolderLabel => 'Backup Folder';

  @override
  String get changeBtn => 'Change';

  @override
  String get autoBackupScheduleLabel => 'Automatic Backup';

  @override
  String get autoBackupOff => 'Off (manual backups only)';

  @override
  String get autoBackupDaily => 'Daily automatic backup';

  @override
  String get autoBackupWeekly => 'Weekly automatic backup';

  @override
  String get backupRetentionInfo =>
      'Only the 5 most recent backups (.sbak) are kept. They are encrypted with Argon2id + AES-256-GCM.';

  @override
  String get createBackupBtn => 'Create Encrypted Backup Now';

  @override
  String get restoreBackupBtn => 'Restore from Backup (.sbak)';

  @override
  String get savedBackupsTitle => 'Backups in This Folder';

  @override
  String get noBackupsYet => 'No backups in this folder yet.';

  @override
  String get backupCreatedMsg => 'Encrypted backup created';

  @override
  String get backupRestoredMsg => 'Backup checked and restored successfully';

  @override
  String get backupWrongPasswordError =>
      'Incorrect backup password. The backup could not be opened.';

  @override
  String get backupCorruptedError => 'The backup file is damaged or not valid';

  @override
  String get connectQrTitle => 'Connect (QR) & .sbahi';

  @override
  String get myQrTab => 'My QR';

  @override
  String get scanQrTab => 'Scan QR';

  @override
  String get sbahiInboxTab => 'Inbox';

  @override
  String get myQrSubtitle =>
      'Ask another SaakhBahi user to scan this QR code. This sets up a secure connection without any server.';

  @override
  String get peerConnectedTitle => 'User Connected';

  @override
  String get securityCodeLabel => 'Security Code';

  @override
  String get verifySecurityCodeHint =>
      'To confirm the connection is secure, match this 12-digit code with the one on the other person’s phone.';

  @override
  String get importSbahiBtn => 'Import .sbahi File';

  @override
  String get sbahiImportedPendingMsg =>
      'A verified .sbahi file was received. Choose Accept or Reject below.';

  @override
  String get pendingImportsTitle => 'Waiting for Your Approval (.sbahi)';

  @override
  String get acceptBtn => 'Accept';

  @override
  String get rejectBtn => 'Reject';

  @override
  String get connectedPeersTitle => 'Connected SaakhBahi Users';

  @override
  String get noPeersConnected =>
      'No users connected yet. Scan a QR code to connect securely.';

  @override
  String get verifiedBadge => 'Verified';

  @override
  String get markVerifiedBtn => 'Verify';

  @override
  String get calendarViewTitle => 'Due Date Calendar';

  @override
  String get shareSbahiToPeerBtn => 'Send .sbahi to Connected User';

  @override
  String get selectPeerDialogTitle => 'Choose Connected User';

  @override
  String get noPeersForShareMsg =>
      'First connect a SaakhBahi user by scanning a QR code in Settings > Connect (QR).';

  @override
  String get altPhoneLabel => 'Alternate Phone Number (Optional)';
}
