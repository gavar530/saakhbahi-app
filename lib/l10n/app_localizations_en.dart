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
  String get appTagline => 'Private Offline Ledger & Interest Tracker';

  @override
  String get onboardingWelcomeTitle => 'Welcome to SaakhBahi';

  @override
  String get onboardingWelcomeSubtitle =>
      'Keep private, encrypted records of money lent, borrowed, interest, and repayments — 100% offline on your device.';

  @override
  String get chooseLanguage => 'Choose Language';

  @override
  String get hindiLabel => 'हिन्दी (Hindi)';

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
      'Used to personalize receipts and polite reminder templates. You can skip and edit anytime in Settings.';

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
      'Protect your private ledger with a PIN, biometrics, and automatic lock.';

  @override
  String get enterPinLabel => 'Create 4 to 6 digit PIN';

  @override
  String get confirmPinLabel => 'Confirm PIN';

  @override
  String get pinTooShortError => 'PIN must be 4 to 6 digits.';

  @override
  String get pinMismatchError => 'PINs do not match.';

  @override
  String get enableBiometricLabel => 'Enable Fingerprint / Biometric Unlock';

  @override
  String get biometricUnavailable =>
      'Biometric hardware not enrolled on this device';

  @override
  String get autoLockLabel => 'Auto-Lock Timer';

  @override
  String get autoLockImmediate => 'Immediately';

  @override
  String get autoLock30s => 'After 30 seconds';

  @override
  String get autoLock1m => 'After 1 minute';

  @override
  String get autoLock5m => 'After 5 minutes';

  @override
  String get blockScreenshotsLabel => 'Block Screenshots & Screen Recording';

  @override
  String get backupPasswordStepTitle => 'Backup Password';

  @override
  String get backupPasswordStepSubtitle =>
      'Used to encrypt your offline backups with Argon2id + AES-256-GCM.';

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
      'Important: SaakhBahi is 100% offline and cannot recover forgotten passwords. If you forget your backup password, your encrypted backup files can NEVER be opened.';

  @override
  String get backupPasswordAck =>
      'I understand that forgetting this password makes backups unrecoverable.';

  @override
  String get lockScreenTitle => 'SaakhBahi Locked';

  @override
  String get lockScreenSubtitle =>
      'Enter your PIN to unlock your encrypted ledger';

  @override
  String get unlockWithBiometric => 'Unlock with Biometrics';

  @override
  String get wrongPinError => 'Incorrect PIN. Please try again.';

  @override
  String tooManyAttemptsError(int seconds) {
    return 'Too many failed attempts. Try again in ${seconds}s.';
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
  String get encryptedOfflineBadge => '100% Offline • AES-256 Encrypted';

  @override
  String get legalDisclaimer =>
      'This app is strictly for personal record-keeping and accounting. It does not provide legal advice and does not guarantee that records will be accepted as binding legal proof.';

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
  String get settingsLowRam => 'Reduce Blur (Low-RAM Mode)';

  @override
  String get settingsLowRamSubtitle =>
      'Improves smoothness on budget Android devices';

  @override
  String get settingsLockNow => 'Lock App Now';

  @override
  String get phase1ReadyBanner =>
      'Phase 1 Foundation Active: Encrypted Database, Keystore, Onboarding & App Lock are live. Accounting & Ledger modules unlock in Phase 2.';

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
      'No people added yet. Tap Add Person to create your first account.';

  @override
  String get detailedProfileTitle => 'Detailed Profile (Puri Kundli)';

  @override
  String get detailedProfileSubtitle =>
      'Optional private details — never shared in .sbahi exports';

  @override
  String get fatherSpouseLabel => 'Father / Spouse Name';

  @override
  String get workShopLabel => 'Work / Shop Name';

  @override
  String get guarantorNameLabel => 'Guarantor Name';

  @override
  String get guarantorPhoneLabel => 'Guarantor Mobile';

  @override
  String get witnessNameLabel => 'Witness Name';

  @override
  String get witnessPhoneLabel => 'Witness Mobile';

  @override
  String get additionalReferenceLabel => 'Additional Reference / ID Note';

  @override
  String get privateNotesLabel => 'Private Notes';

  @override
  String get idConsentLabel =>
      'ID / sensitive details added with this person\'s explicit consent';

  @override
  String get requiredFieldError => 'This field is required.';

  @override
  String get invalidAmountError => 'Enter a valid positive amount.';

  @override
  String get saveBtn => 'Save';

  @override
  String get newEntryBtn => 'New Entry';

  @override
  String get entryDetailTitle => 'Entry Detail';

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
  String get interestModeLabel => 'Interest Calculation';

  @override
  String get interestNone => 'No Interest';

  @override
  String get interestPer100Month => '₹ per ₹100 / month (Saikda)';

  @override
  String get interestAnnualPercent => 'Annual Percentage (% p.a.)';

  @override
  String get ratePer100Hint => '₹ per ₹100 per month (e.g. 2)';

  @override
  String get rateAnnualHint => 'Annual rate % (e.g. 12)';

  @override
  String get interestTypeLabel => 'Interest Type';

  @override
  String get interestSimple => 'Simple Interest';

  @override
  String get interestCompound => 'Compound Interest';

  @override
  String get timeCalcLabel => 'Time Basis';

  @override
  String get timeFullMonths => 'Full Months';

  @override
  String get timeDays => 'Exact Days';

  @override
  String get estimatedInterestLabel =>
      'Estimated Interest (to due date / 1 mo)';

  @override
  String get paymentModeLabel => 'Payment Mode';

  @override
  String get modeCash => 'Cash';

  @override
  String get modeBank => 'Bank Transfer';

  @override
  String get collateralLabel => 'Collateral / Pledged Item (Optional)';

  @override
  String get entrySavedMsg => 'Entry saved to encrypted ledger.';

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
  String get statusPartiallyPaid => 'Partially Paid';

  @override
  String get statusOverdue => 'Overdue';

  @override
  String get statusPaid => 'Paid';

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
  String get totalPaidLabel => 'Total Paid';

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
  String get thisMonthInterestLabel => 'This Month Interest';

  @override
  String get recentTransactionsTitle => 'Recent Transactions';

  @override
  String get emptyDueDatesTitle => 'No upcoming or overdue due dates.';

  @override
  String get recycleBinTitle => 'Recycle Bin (30 Days)';

  @override
  String get recycleBinSubtitle =>
      'Deleted accounts and entries stay here safely for 30 days before permanent removal.';

  @override
  String get recycleBinEmpty => 'Recycle Bin is empty.';

  @override
  String get restoreBtn => 'Restore';

  @override
  String get attachmentsTitle => 'Encrypted Attachments';

  @override
  String get attachPhoto => 'Photo';

  @override
  String get attachVideo => 'Video (max 25MB)';

  @override
  String get attachDocument => 'Document';

  @override
  String get attachAudio => 'Audio Note';

  @override
  String get stopRecording => 'Stop Rec';

  @override
  String get attachSignature => 'Signature';

  @override
  String get emptyAttachmentsHint =>
      'All photos, videos, audio notes, documents, and signatures are AES-256-GCM encrypted on device.';

  @override
  String get digitalSignatureTitle => 'Finger Digital Signature';

  @override
  String get digitalSignatureHint =>
      'Sign inside the box below. Saved encrypted inside your private ledger.';

  @override
  String get clearBtn => 'Clear';

  @override
  String get cancelBtn => 'Cancel';

  @override
  String get consentDialogTitle => 'Person Consent Confirmation';

  @override
  String get reminderTimeLabel => 'Daily Reminder Time';

  @override
  String get reminderScheduleSummary => '7d, 3d, 1d before, due day & overdue';

  @override
  String get notificationPermissionOk =>
      'Notifications enabled • Lock screen hides names & amounts';

  @override
  String get notificationPermissionMissing =>
      'Notification permission not granted — app still works fully offline.';

  @override
  String get exactAlarmBtn => 'Allow Exact';

  @override
  String get rescheduleAllBtn => 'Sync & Reschedule All Reminders';

  @override
  String get remindersScheduledMsg => 'Offline reminders scheduled';

  @override
  String get batteryGuideTitle =>
      'Battery Optimization Guide (Fix Delayed Reminders)';

  @override
  String get batteryGuideBody =>
      'Some Android phones (Xiaomi/MIUI, Samsung, Vivo, Oppo, OnePlus) restrict background alarms to save battery. Tap below to allow SaakhBahi unrestricted battery usage so reminders fire on time even after phone restart.';

  @override
  String get openBatterySettingsBtn => 'Open Battery Settings';

  @override
  String get sendMessageTitle => 'Send Reminder Message';

  @override
  String get templateLabel => 'Polite Template';

  @override
  String get templatePoliteBalance => 'Polite Balance Update';

  @override
  String get templateDueReminder => 'Due Date Gentle Reminder';

  @override
  String get templatePaymentThanks => 'Payment Received Thanks';

  @override
  String get emailSubjectLabel => 'Email Subject';

  @override
  String get messageBodyLabel => 'Message (Editable)';

  @override
  String get manualSendHint =>
      'Opens your phone\'s SMS, WhatsApp, or Email app with prefilled text. You always press the final Send button.';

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
      'Optional UPI ID for Receipt QR (e.g. name@upi)';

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
      'Exported PDF and CSV files are NOT automatically encrypted. Share or store them carefully.';

  @override
  String get exportProceedBtn => 'Understand & Export';

  @override
  String get backupScreenTitle => 'Encrypted Backup & Restore';

  @override
  String get offDeviceCopyReminder =>
      'Safety Tip: Keep an extra copy of your encrypted .sbak backup outside your phone (PC, USB drive, or another safe storage) in case your phone is lost or damaged.';

  @override
  String get backupFolderLabel => 'Backup Folder';

  @override
  String get changeBtn => 'Change';

  @override
  String get autoBackupScheduleLabel => 'Automatic Backup Schedule';

  @override
  String get autoBackupOff => 'Off (Manual Only)';

  @override
  String get autoBackupDaily => 'Daily Auto-Backup';

  @override
  String get autoBackupWeekly => 'Weekly Auto-Backup';

  @override
  String get backupRetentionInfo =>
      'Automatically keeps up to the latest 5 encrypted backups (.sbak) using Argon2id + AES-256-GCM.';

  @override
  String get createBackupBtn => 'Create Encrypted Backup Now';

  @override
  String get restoreBackupBtn => 'Restore from Backup (.sbak)';

  @override
  String get savedBackupsTitle => 'Saved Backups in Folder';

  @override
  String get noBackupsYet => 'No encrypted backups saved in this folder yet.';

  @override
  String get backupCreatedMsg => 'Encrypted backup created';

  @override
  String get backupRestoredMsg => 'Backup verified and restored successfully';

  @override
  String get backupWrongPasswordError =>
      'Incorrect backup password. Cannot decrypt backup.';

  @override
  String get backupCorruptedError => 'Backup file is corrupted or invalid';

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
      'Let another SaakhBahi user scan this QR to exchange public keys offline (no server required).';

  @override
  String get peerConnectedTitle => 'Peer Connected';

  @override
  String get securityCodeLabel => 'Security Code';

  @override
  String get verifySecurityCodeHint =>
      'Compare this 12-digit code with the other person to confirm a secure connection.';

  @override
  String get importSbahiBtn => 'Import .sbahi File';

  @override
  String get sbahiImportedPendingMsg =>
      'Verified .sbahi file imported. Review and Accept or Reject below.';

  @override
  String get pendingImportsTitle => 'Pending Approval (.sbahi)';

  @override
  String get acceptBtn => 'Accept';

  @override
  String get rejectBtn => 'Reject';

  @override
  String get connectedPeersTitle => 'Connected SaakhBahi Peers';

  @override
  String get noPeersConnected =>
      'No peers connected yet. Scan a QR code to connect securely.';

  @override
  String get verifiedBadge => 'Verified';

  @override
  String get markVerifiedBtn => 'Verify';

  @override
  String get calendarViewTitle => 'Due Date Calendar';

  @override
  String get shareSbahiToPeerBtn => 'Share .sbahi to Connected Peer';

  @override
  String get selectPeerDialogTitle => 'Select Connected Peer';

  @override
  String get noPeersForShareMsg =>
      'Connect a SaakhBahi peer via QR first in Settings > Connect (QR).';

  @override
  String get altPhoneLabel => 'Alternate Phone';
}
