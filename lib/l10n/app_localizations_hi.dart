// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'साखबही';

  @override
  String get appTagline => 'निजी, सुरक्षित और ऑफलाइन हिसाब-किताब';

  @override
  String get onboardingWelcomeTitle => 'साखबही में आपका स्वागत है';

  @override
  String get onboardingWelcomeSubtitle =>
      'अपने उधार, लेन-देन, ब्याज और भुगतान का सुरक्षित व एन्क्रिप्टेड निजी रिकॉर्ड रखें — पूरी तरह ऑफलाइन।';

  @override
  String get chooseLanguage => 'भाषा चुनें';

  @override
  String get hindiLabel => 'हिन्दी';

  @override
  String get englishLabel => 'English';

  @override
  String get continueBtn => 'आगे बढ़ें';

  @override
  String get skipBtn => 'छोड़ें (Skip)';

  @override
  String get backBtn => 'पीछे';

  @override
  String get finishBtn => 'सेटअप पूरा करें';

  @override
  String get profileStepTitle => 'आपकी प्रोफाइल (वैकल्पिक)';

  @override
  String get profileStepSubtitle =>
      'रसीद और विनम्र संदेशों में आपका नाम भरने के लिए। आप इसे छोड़ सकते हैं और बाद में Settings में बदल सकते हैं।';

  @override
  String get fullNameLabel => 'पूरा नाम';

  @override
  String get phoneLabel => 'मोबाइल नंबर';

  @override
  String get emailLabel => 'ईमेल';

  @override
  String get addressLabel => 'पता';

  @override
  String get pickPhoto => 'फोटो चुनें';

  @override
  String get changePhoto => 'फोटो बदलें';

  @override
  String get securityStepTitle => 'ऐप लॉक और सुरक्षा';

  @override
  String get securityStepSubtitle =>
      'अपने निजी हिसाब को PIN, फिंगरप्रिंट और ऑटो-लॉक से सुरक्षित करें।';

  @override
  String get enterPinLabel => '4 से 6 अंकों का PIN बनाएँ';

  @override
  String get confirmPinLabel => 'PIN दोबारा दर्ज करें';

  @override
  String get pinTooShortError =>
      'PIN कम से कम 4 और अधिकतम 6 अंकों का होना चाहिए।';

  @override
  String get pinMismatchError => 'दोनों PIN मेल नहीं खाते।';

  @override
  String get enableBiometricLabel => 'फिंगरप्रिंट / बायोमेट्रिक लॉक चालू करें';

  @override
  String get biometricUnavailable => 'इस फोन पर बायोमेट्रिक सेट नहीं है';

  @override
  String get autoLockLabel => 'ऑटो-लॉक समय';

  @override
  String get autoLockImmediate => 'तुरंत';

  @override
  String get autoLock30s => '30 सेकंड बाद';

  @override
  String get autoLock1m => '1 मिनट बाद';

  @override
  String get autoLock5m => '5 मिनट बाद';

  @override
  String get blockScreenshotsLabel => 'स्क्रीनशॉट और स्क्रीन रिकॉर्डिंग रोकें';

  @override
  String get backupPasswordStepTitle => 'बैकअप पासवर्ड';

  @override
  String get backupPasswordStepSubtitle =>
      'आपका ऑफलाइन बैकअप Argon2id + AES-256-GCM से एन्क्रिप्ट होगा।';

  @override
  String get backupPasswordLabel => 'बैकअप पासवर्ड (कम से कम 8 अक्षर)';

  @override
  String get confirmBackupPasswordLabel => 'बैकअप पासवर्ड दोबारा दर्ज करें';

  @override
  String get backupPasswordTooShort =>
      'बैकअप पासवर्ड कम से कम 8 अक्षरों का होना चाहिए।';

  @override
  String get backupPasswordMismatch => 'बैकअप पासवर्ड मेल नहीं खाते।';

  @override
  String get backupPasswordWarning =>
      'महत्वपूर्ण चेतावनी: साखबही पूरी तरह ऑफलाइन है और पासवर्ड रीसेट नहीं कर सकता। यदि आप यह पासवर्ड भूल गए, तो आपका एन्क्रिप्टेड बैकअप कभी नहीं खुलेगा।';

  @override
  String get backupPasswordAck =>
      'मैं समझता/समझती हूँ कि पासवर्ड भूलने पर एन्क्रिप्टेड बैकअप नहीं खुलेगा।';

  @override
  String get lockScreenTitle => 'साखबही लॉक है';

  @override
  String get lockScreenSubtitle =>
      'अपना एन्क्रिप्टेड खाता खोलने के लिए PIN दर्ज करें';

  @override
  String get unlockWithBiometric => 'फिंगरप्रिंट से खोलें';

  @override
  String get wrongPinError => 'गलत PIN। कृपया फिर से प्रयास करें।';

  @override
  String tooManyAttemptsError(int seconds) {
    return 'बहुत अधिक गलत प्रयास। कृपया $seconds सेकंड बाद प्रयास करें।';
  }

  @override
  String get navHome => 'होम';

  @override
  String get navPeople => 'लोग';

  @override
  String get navEntry => 'एंट्री';

  @override
  String get navReminders => 'रिमाइंडर';

  @override
  String get navSettings => 'सेटिंग्स';

  @override
  String get moneyToReceive => 'पैसा लेना है';

  @override
  String get moneyToGive => 'पैसा देना है';

  @override
  String get encryptedOfflineBadge => '100% ऑफलाइन • AES-256 एन्क्रिप्टेड';

  @override
  String get legalDisclaimer =>
      'यह ऐप केवल निजी रिकॉर्ड और हिसाब-किताब रखने के लिए है। यह कानूनी सलाह नहीं देता और रिकॉर्ड को पक्के कानूनी सबूत के रूप में स्वीकार किए जाने की गारंटी नहीं देता।';

  @override
  String get settingsTitle => 'सेटिंग्स';

  @override
  String get settingsLanguage => 'ऐप की भाषा';

  @override
  String get settingsTheme => 'थीम (रंग-रूप)';

  @override
  String get themeDark => 'डार्क मोड';

  @override
  String get themeLight => 'लाइट मोड';

  @override
  String get settingsLowRam => 'ब्लर कम करें (कम RAM मोड)';

  @override
  String get settingsLowRamSubtitle =>
      'कम RAM वाले Android फोन पर ऐप को और तेज चलाता है';

  @override
  String get settingsLockNow => 'ऐप अभी लॉक करें';

  @override
  String get phase1ReadyBanner =>
      'Phase 1 फाउंडेशन सक्रिय है: एन्क्रिप्टेड डेटाबेस, Keystore सुरक्षा, ऑनबोर्डिंग और ऐप लॉक तैयार हैं। हिसाब-किताब और ब्याज मॉड्यूल Phase 2 में जुड़ेंगे।';

  @override
  String get peopleTitle => 'लोग (खाते)';

  @override
  String get addPersonBtn => 'व्यक्ति जोड़ें';

  @override
  String get editPersonTitle => 'व्यक्ति संपादित करें';

  @override
  String get searchPeopleHint => 'नाम, मोबाइल या दुकान से खोजें...';

  @override
  String get emptyPeopleTitle =>
      'अभी कोई व्यक्ति नहीं जोड़ा गया है। पहला खाता बनाने के लिए \'व्यक्ति जोड़ें\' दबाएँ।';

  @override
  String get detailedProfileTitle => 'पूरी कुंडली (विस्तृत प्रोफाइल)';

  @override
  String get detailedProfileSubtitle =>
      'वैकल्पिक निजी जानकारी — यह कभी दूसरे यूज़र को शेयर नहीं होती';

  @override
  String get fatherSpouseLabel => 'पिता / पति का नाम';

  @override
  String get workShopLabel => 'काम या दुकान का नाम';

  @override
  String get guarantorNameLabel => 'गारंटर का नाम';

  @override
  String get guarantorPhoneLabel => 'गारंटर का मोबाइल';

  @override
  String get witnessNameLabel => 'गवाह का नाम';

  @override
  String get witnessPhoneLabel => 'गवाह का मोबाइल';

  @override
  String get additionalReferenceLabel => 'अतिरिक्त संदर्भ / पहचान नोट';

  @override
  String get privateNotesLabel => 'निजी नोट';

  @override
  String get idConsentLabel =>
      'पहचान-पत्र या संवेदनशील जानकारी संबंधित व्यक्ति की सहमति से जोड़ी गई है';

  @override
  String get requiredFieldError => 'यह जानकारी भरना ज़रूरी है।';

  @override
  String get invalidAmountError => 'सही रकम दर्ज करें।';

  @override
  String get saveBtn => 'सहेजें (Save)';

  @override
  String get newEntryBtn => 'नई एंट्री';

  @override
  String get entryDetailTitle => 'एंट्री विवरण';

  @override
  String get moneyGivenLabel => 'पैसा दिया';

  @override
  String get moneyTakenLabel => 'पैसा लिया';

  @override
  String get selectPersonLabel => 'व्यक्ति चुनें';

  @override
  String get amountLabel => 'रकम';

  @override
  String get reasonLabel => 'लेन-देन का कारण';

  @override
  String get dateLabel => 'तारीख';

  @override
  String get dueDateLabel => 'वापसी की तारीख';

  @override
  String get interestModeLabel => 'ब्याज का तरीका';

  @override
  String get interestNone => 'बिना ब्याज';

  @override
  String get interestPer100Month => '₹ सैकड़ा प्रति महीना (₹100 पर)';

  @override
  String get interestAnnualPercent => 'सालाना प्रतिशत (%)';

  @override
  String get ratePer100Hint => '₹100 पर प्रति महीना दर (जैसे 2)';

  @override
  String get rateAnnualHint => 'सालाना दर % (जैसे 12)';

  @override
  String get interestTypeLabel => 'ब्याज का प्रकार';

  @override
  String get interestSimple => 'साधारण ब्याज';

  @override
  String get interestCompound => 'चक्रवृद्धि ब्याज';

  @override
  String get timeCalcLabel => 'समय की गणना';

  @override
  String get timeFullMonths => 'पूरे महीने';

  @override
  String get timeDays => 'दिनों के हिसाब से';

  @override
  String get estimatedInterestLabel => 'अनुमानित ब्याज (वापसी तारीख / 1 माह)';

  @override
  String get paymentModeLabel => 'भुगतान का तरीका';

  @override
  String get modeCash => 'नकद';

  @override
  String get modeBank => 'बैंक ट्रांसफर';

  @override
  String get collateralLabel => 'गिरवी रखा गया सामान (वैकल्पिक)';

  @override
  String get entrySavedMsg => 'एंट्री एन्क्रिप्टेड खाते में सहेजी गई।';

  @override
  String get transactionsHistoryTitle => 'लेन-देन इतिहास';

  @override
  String get emptyLoansTitle => 'अभी कोई लेन-देन दर्ज नहीं है।';

  @override
  String get principalShort => 'मूलधन';

  @override
  String get interestShort => 'ब्याज';

  @override
  String get statusPending => 'बाकी';

  @override
  String get statusPartiallyPaid => 'आंशिक भुगतान';

  @override
  String get statusOverdue => 'तारीख निकल गई';

  @override
  String get statusPaid => 'पूरा भुगतान';

  @override
  String get addPaymentBtn => 'भुगतान दर्ज करें';

  @override
  String get fullPaymentBtn => 'पूरा भुगतान';

  @override
  String get originalPrincipalLabel => 'कुल मूलधन';

  @override
  String get remainingPrincipalLabel => 'बाकी मूलधन';

  @override
  String get remainingInterestLabel => 'बाकी ब्याज';

  @override
  String get totalPaidLabel => 'कुल भुगतान प्राप्त';

  @override
  String get totalOutstandingLabel => 'कुल बकाया रकम';

  @override
  String get waiverLabel => 'छूट / ब्याज माफी';

  @override
  String get allocationModeLabel => 'भुगतान पहले कहाँ कटे';

  @override
  String get allocateInterestFirst => 'पहले ब्याज में';

  @override
  String get allocatePrincipalFirst => 'पहले मूलधन में';

  @override
  String get paymentHistoryTitle => 'भुगतान इतिहास';

  @override
  String get emptyPaymentsTitle => 'अभी कोई भुगतान दर्ज नहीं है।';

  @override
  String get thisMonthInterestLabel => 'इस महीने का ब्याज';

  @override
  String get recentTransactionsTitle => 'हाल के लेन-देन';

  @override
  String get emptyDueDatesTitle => 'आने वाली या निकली हुई कोई तारीख नहीं है।';

  @override
  String get recycleBinTitle => 'रिसाइकिल बिन (30 दिन)';

  @override
  String get recycleBinSubtitle =>
      'डिलीट की गई एंट्री 30 दिनों तक यहाँ सुरक्षित रहती हैं।';

  @override
  String get recycleBinEmpty => 'रिसाइकिल बिन खाली है।';

  @override
  String get restoreBtn => 'वापस लाएँ';

  @override
  String get attachmentsTitle => 'एन्क्रिप्टेड अटैचमेंट्स';

  @override
  String get attachPhoto => 'फोटो';

  @override
  String get attachVideo => 'वीडियो (अधिकतम 25MB)';

  @override
  String get attachDocument => 'दस्तावेज़';

  @override
  String get attachAudio => 'ऑडियो नोट';

  @override
  String get stopRecording => 'रिकॉर्डिंग रोकें';

  @override
  String get attachSignature => 'हस्ताक्षर';

  @override
  String get emptyAttachmentsHint =>
      'सभी फोटो, वीडियो, ऑडियो नोट, दस्तावेज़ और हस्ताक्षर आपके फोन पर AES-256-GCM से एन्क्रिप्ट होकर सुरक्षित रहते हैं।';

  @override
  String get digitalSignatureTitle => 'उंगली से डिजिटल हस्ताक्षर';

  @override
  String get digitalSignatureHint =>
      'नीचे बॉक्स में हस्ताक्षर करें। यह एन्क्रिप्टेड रूप में सहेजा जाएगा।';

  @override
  String get clearBtn => 'साफ़ करें';

  @override
  String get cancelBtn => 'रद्द करें';

  @override
  String get consentDialogTitle => 'सहमति की पुष्टि';

  @override
  String get reminderTimeLabel => 'रिमाइंडर का समय';

  @override
  String get reminderScheduleSummary =>
      '7 दिन, 3 दिन, 1 दिन पहले, उसी दिन और तारीख निकलने पर';

  @override
  String get notificationPermissionOk =>
      'नोटिफिकेशन चालू है • लॉक स्क्रीन पर नाम व रकम छिपी रहेगी';

  @override
  String get notificationPermissionMissing =>
      'नोटिफिकेशन परमिशन नहीं मिली — बाकी सभी फीचर्स सामान्य काम करते रहेंगे।';

  @override
  String get exactAlarmBtn => 'Exact Alarm दें';

  @override
  String get rescheduleAllBtn => 'सभी रिमाइंडर री-शेड्यूल करें';

  @override
  String get remindersScheduledMsg => 'ऑफलाइन रिमाइंडर शेड्यूल हुए';

  @override
  String get batteryGuideTitle =>
      'बैटरी ऑप्टिमाइज़ेशन गाइड (समय पर रिमाइंडर के लिए)';

  @override
  String get batteryGuideBody =>
      'कुछ Android फोन (Xiaomi/MIUI, Samsung, Vivo, Oppo, OnePlus) बैटरी बचाने के लिए बैकग्राउंड रिमाइंडर रोक देते हैं। फोन रीस्टार्ट होने के बाद भी समय पर रिमाइंडर पाने के लिए नीचे बटन दबाकर साखबही को Unrestricted / No Restrictions पर सेट करें।';

  @override
  String get openBatterySettingsBtn => 'बैटरी सेटिंग्स खोलें';

  @override
  String get sendMessageTitle => 'संदेश भेजें (SMS / WhatsApp / Email)';

  @override
  String get templateLabel => 'विनम्र टेम्पलेट चुनें';

  @override
  String get templatePoliteBalance => 'विनम्र बकाया सूचना';

  @override
  String get templateDueReminder => 'भुगतान तारीख स्मरण';

  @override
  String get templatePaymentThanks => 'भुगतान प्राप्ति धन्यवाद';

  @override
  String get emailSubjectLabel => 'ईमेल विषय (Subject)';

  @override
  String get messageBodyLabel => 'संदेश (आप इसे बदल सकते हैं)';

  @override
  String get manualSendHint =>
      'यह आपके फोन का SMS, WhatsApp या Email ऐप पहले से भरे संदेश के साथ खोलेगा। अंतिम Send बटन आप खुद दबाएँगे।';

  @override
  String get openEmailAppBtn => 'Email ऐप में खोलें';

  @override
  String get reportsTitle => 'रिपोर्ट्स और एक्सपोर्ट';

  @override
  String get filterByPerson => 'व्यक्ति के अनुसार फ़िल्टर';

  @override
  String get filterByYear => 'वर्ष के अनुसार फ़िल्टर';

  @override
  String get allOption => 'सभी';

  @override
  String get reportChartTitle => 'वित्तीय सारांश चार्ट';

  @override
  String get optionalUpiIdLabel => 'वैकल्पिक UPI ID (PDF रसीद QR के लिए)';

  @override
  String get exportPdfStatementBtn => 'PDF स्टेटमेंट एक्सपोर्ट करें';

  @override
  String get exportPdfReceiptBtn => 'PDF रसीद';

  @override
  String get exportCsvBtn => 'Excel / CSV एक्सपोर्ट करें';

  @override
  String get unencryptedExportTitle => 'एक्सपोर्ट सुरक्षा सूचना';

  @override
  String get unencryptedExportWarning =>
      'एक्सपोर्ट की गई PDF या CSV फ़ाइलें अपने-आप Encrypted नहीं होंगी। कृपया इन्हें सुरक्षित स्थान पर ही रखें या भेजें।';

  @override
  String get exportProceedBtn => 'समझ गया, एक्सपोर्ट करें';

  @override
  String get backupScreenTitle => 'एन्क्रिप्टेड बैकअप और रिस्टोर';

  @override
  String get offDeviceCopyReminder =>
      'सुरक्षा सलाह: फोन खोने या खराब होने की स्थिति से बचने के लिए अपने एन्क्रिप्टेड .sbak बैकअप की एक अतिरिक्त कॉपी फोन से बाहर (कंप्यूटर, पेनड्राइव या अन्य सुरक्षित जगह) ज़रूर रखें।';

  @override
  String get backupFolderLabel => 'बैकअप फ़ोल्डर';

  @override
  String get changeBtn => 'बदलें';

  @override
  String get autoBackupScheduleLabel => 'ऑटोमैटिक बैकअप समय';

  @override
  String get autoBackupOff => 'बंद (केवल मैनुअल)';

  @override
  String get autoBackupDaily => 'दैनिक (Daily) ऑटो बैकअप';

  @override
  String get autoBackupWeekly => 'साप्ताहिक (Weekly) ऑटो बैकअप';

  @override
  String get backupRetentionInfo =>
      'Argon2id + AES-256-GCM के साथ अधिकतम अंतिम 5 एन्क्रिप्टेड बैकअप (.sbak) सुरक्षित रखे जाते हैं।';

  @override
  String get createBackupBtn => 'अभी एन्क्रिप्टेड बैकअप बनाएँ';

  @override
  String get restoreBackupBtn => 'बैकअप से रिस्टोर करें (.sbak)';

  @override
  String get savedBackupsTitle => 'फ़ोल्डर में सहेजे गए बैकअप';

  @override
  String get noBackupsYet => 'इस फ़ोल्डर में अभी कोई बैकअप नहीं है।';

  @override
  String get backupCreatedMsg => 'एन्क्रिप्टेड बैकअप तैयार हो गया';

  @override
  String get backupRestoredMsg => 'बैकअप सत्यापित और सफलतापूर्वक रिस्टोर हुआ';

  @override
  String get backupWrongPasswordError =>
      'गलत बैकअप पासवर्ड। बैकअप फ़ाइल नहीं खुल सकी।';

  @override
  String get backupCorruptedError =>
      'बैकअप फ़ाइल खराब (Corrupted) या अमान्य है';

  @override
  String get connectQrTitle => 'कनेक्ट (QR) और .sbahi';

  @override
  String get myQrTab => 'मेरा QR';

  @override
  String get scanQrTab => 'QR स्कैन';

  @override
  String get sbahiInboxTab => 'इनबॉक्स';

  @override
  String get myQrSubtitle =>
      'बिना किसी सर्वर के पब्लिक की एक्सचेंज करने के लिए दूसरे साखबही यूज़र को यह QR स्कैन करने दें।';

  @override
  String get peerConnectedTitle => 'यूज़र कनेक्ट हुआ';

  @override
  String get securityCodeLabel => 'सुरक्षा कोड';

  @override
  String get verifySecurityCodeHint =>
      'सुरक्षित कनेक्शन की पुष्टि के लिए यह 12-अंकों का कोड दूसरे यूज़र से मिलाएँ।';

  @override
  String get importSbahiBtn => '.sbahi फ़ाइल इम्पोर्ट करें';

  @override
  String get sbahiImportedPendingMsg =>
      'सत्यापित .sbahi फ़ाइल प्राप्त हुई। नीचे Accept या Reject चुनें।';

  @override
  String get pendingImportsTitle => 'मंजूरी के लिए लंबित (.sbahi)';

  @override
  String get acceptBtn => 'स्वीकार करें (Accept)';

  @override
  String get rejectBtn => 'अस्वीकार करें (Reject)';

  @override
  String get connectedPeersTitle => 'कनेक्ट किए गए साखबही यूज़र';

  @override
  String get noPeersConnected =>
      'अभी कोई यूज़र कनेक्ट नहीं है। सुरक्षित कनेक्शन के लिए QR स्कैन करें।';

  @override
  String get verifiedBadge => 'सत्यापित';

  @override
  String get markVerifiedBtn => 'सत्यापित करें';

  @override
  String get calendarViewTitle => 'भुगतान कैलेंडर';

  @override
  String get shareSbahiToPeerBtn => 'कनेक्टेड यूज़र को .sbahi भेजें';

  @override
  String get selectPeerDialogTitle => 'कनेक्टेड यूज़र चुनें';

  @override
  String get noPeersForShareMsg =>
      'पहले Settings > कनेक्ट (QR) में जाकर किसी साखबही यूज़र को जोड़ें।';

  @override
  String get altPhoneLabel => 'वैकल्पिक फ़ोन';
}
