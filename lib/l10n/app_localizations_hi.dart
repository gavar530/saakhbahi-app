// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'SaakhBahi';

  @override
  String get appTagline => 'निजी, सुरक्षित और ऑफ़लाइन हिसाब-किताब';

  @override
  String get onboardingWelcomeTitle => 'SaakhBahi में आपका स्वागत है';

  @override
  String get onboardingWelcomeSubtitle =>
      'अपने उधार, लेन-देन, ब्याज और भुगतान का निजी रिकॉर्ड सुरक्षित (एन्क्रिप्टेड) रखें — पूरी तरह ऑफ़लाइन।';

  @override
  String get chooseLanguage => 'भाषा चुनें';

  @override
  String get hindiLabel => 'हिंदी';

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
  String get profileStepTitle => 'आपकी प्रोफ़ाइल (ज़रूरी नहीं)';

  @override
  String get profileStepSubtitle =>
      'रसीद और संदेशों में आपका नाम अपने-आप भरने के लिए। आप इसे छोड़ सकते हैं और बाद में सेटिंग्स में बदल सकते हैं।';

  @override
  String get fullNameLabel => 'पूरा नाम';

  @override
  String get phoneLabel => 'मोबाइल नंबर';

  @override
  String get emailLabel => 'ईमेल';

  @override
  String get addressLabel => 'पता';

  @override
  String get pickPhoto => 'फ़ोटो चुनें';

  @override
  String get changePhoto => 'फ़ोटो बदलें';

  @override
  String get securityStepTitle => 'ऐप लॉक और सुरक्षा';

  @override
  String get securityStepSubtitle =>
      'अपने निजी हिसाब को PIN, फ़िंगरप्रिंट और ऑटो-लॉक से सुरक्षित रखें।';

  @override
  String get enterPinLabel => '4 से 6 अंकों का PIN बनाएँ';

  @override
  String get confirmPinLabel => 'PIN दोबारा डालें';

  @override
  String get pinTooShortError =>
      'PIN में कम से कम 4 और ज़्यादा से ज़्यादा 6 अंक होने चाहिए।';

  @override
  String get pinMismatchError => 'दोनों PIN एक जैसे नहीं हैं।';

  @override
  String get enableBiometricLabel => 'फ़िंगरप्रिंट / फ़ेस लॉक चालू करें';

  @override
  String get biometricUnavailable =>
      'इस फ़ोन में फ़िंगरप्रिंट या फ़ेस लॉक सेट नहीं है';

  @override
  String get autoLockLabel => 'ऐप कितनी देर बाद अपने-आप लॉक हो';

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
      'आपका बैकअप ऑफ़लाइन रहेगा और मज़बूत एन्क्रिप्शन (Argon2id + AES-256-GCM) से लॉक होगा।';

  @override
  String get backupPasswordLabel => 'बैकअप पासवर्ड (कम से कम 8 अक्षर)';

  @override
  String get confirmBackupPasswordLabel => 'बैकअप पासवर्ड दोबारा डालें';

  @override
  String get backupPasswordTooShort =>
      'बैकअप पासवर्ड कम से कम 8 अक्षर का होना चाहिए।';

  @override
  String get backupPasswordMismatch => 'दोनों बैकअप पासवर्ड एक जैसे नहीं हैं।';

  @override
  String get backupPasswordWarning =>
      'ज़रूरी चेतावनी: SaakhBahi पूरी तरह ऑफ़लाइन है, इसलिए पासवर्ड रीसेट नहीं हो सकता। अगर आप यह पासवर्ड भूल गए, तो आपका एन्क्रिप्टेड बैकअप कभी नहीं खुलेगा। इसे किसी सुरक्षित जगह लिखकर रखें।';

  @override
  String get backupPasswordAck =>
      'मुझे पता है कि पासवर्ड भूलने पर एन्क्रिप्टेड बैकअप कभी नहीं खुलेगा।';

  @override
  String get lockScreenTitle => 'SaakhBahi लॉक है';

  @override
  String get lockScreenSubtitle => 'अपना सुरक्षित हिसाब खोलने के लिए PIN डालें';

  @override
  String get unlockWithBiometric => 'फ़िंगरप्रिंट / फ़ेस से खोलें';

  @override
  String get wrongPinError => 'PIN गलत है। कृपया दोबारा कोशिश करें।';

  @override
  String tooManyAttemptsError(int seconds) {
    return 'बहुत ज़्यादा गलत कोशिशें हो गईं। कृपया $seconds सेकंड बाद फिर कोशिश करें।';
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
  String get encryptedOfflineBadge =>
      '100% ऑफ़लाइन • AES-256 से सुरक्षित (एन्क्रिप्टेड)';

  @override
  String get legalDisclaimer =>
      'यह ऐप सिर्फ़ आपके निजी हिसाब-किताब का रिकॉर्ड रखने के लिए है। यह कानूनी सलाह नहीं देता, और इसके रिकॉर्ड को अदालत में पक्का सबूत माना जाएगा, इसकी कोई गारंटी नहीं है।';

  @override
  String get settingsTitle => 'सेटिंग्स';

  @override
  String get settingsLanguage => 'ऐप की भाषा';

  @override
  String get settingsTheme => 'ऐप का रंग-रूप (थीम)';

  @override
  String get themeDark => 'डार्क मोड (गहरा रंग)';

  @override
  String get themeLight => 'लाइट मोड (हल्का रंग)';

  @override
  String get settingsLowRam => 'कम RAM मोड (ब्लर कम करें)';

  @override
  String get settingsLowRamSubtitle =>
      'कम RAM वाले Android फ़ोन पर ऐप को ज़्यादा तेज़ चलाता है।';

  @override
  String get settingsLockNow => 'ऐप अभी लॉक करें';

  @override
  String get phase1ReadyBanner =>
      'ऐप की बुनियादी सुविधाएँ तैयार हैं: सुरक्षित डेटाबेस, फ़ोन की सुरक्षा (Keystore), शुरुआती सेटअप और ऐप लॉक चालू हैं। हिसाब-किताब और ब्याज की सुविधाएँ अगले चरण में जुड़ेंगी।';

  @override
  String get peopleTitle => 'लोग (खाते)';

  @override
  String get addPersonBtn => 'व्यक्ति जोड़ें';

  @override
  String get editPersonTitle => 'व्यक्ति की जानकारी बदलें';

  @override
  String get searchPeopleHint => 'नाम, मोबाइल या दुकान से खोजें...';

  @override
  String get emptyPeopleTitle =>
      'अभी कोई व्यक्ति नहीं जुड़ा है। पहला खाता बनाने के लिए “व्यक्ति जोड़ें” दबाएँ।';

  @override
  String get detailedProfileTitle => 'पूरी जानकारी (विस्तृत प्रोफ़ाइल)';

  @override
  String get detailedProfileSubtitle =>
      'ज़रूरी नहीं। यह निजी जानकारी कभी किसी दूसरे यूज़र के साथ शेयर नहीं की जाती।';

  @override
  String get fatherSpouseLabel => 'पिता / जीवनसाथी का नाम';

  @override
  String get workShopLabel => 'काम या दुकान का नाम';

  @override
  String get guarantorNameLabel => 'गारंटर का नाम';

  @override
  String get guarantorPhoneLabel => 'गारंटर का मोबाइल नंबर';

  @override
  String get witnessNameLabel => 'गवाह का नाम';

  @override
  String get witnessPhoneLabel => 'गवाह का मोबाइल नंबर';

  @override
  String get additionalReferenceLabel => 'पहचान के लिए अतिरिक्त जानकारी';

  @override
  String get privateNotesLabel => 'निजी नोट';

  @override
  String get idConsentLabel =>
      'पहचान-पत्र या निजी जानकारी उस व्यक्ति की मंज़ूरी से जोड़ी गई है';

  @override
  String get requiredFieldError => 'यह जानकारी भरना ज़रूरी है।';

  @override
  String get invalidAmountError => 'सही रकम डालें।';

  @override
  String get saveBtn => 'सहेजें (Save)';

  @override
  String get newEntryBtn => 'नई एंट्री';

  @override
  String get entryDetailTitle => 'एंट्री की जानकारी';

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
  String get interestModeLabel => 'ब्याज कैसे लगेगा';

  @override
  String get interestNone => 'बिना ब्याज';

  @override
  String get interestPer100Month => 'सैकड़ा (हर महीने ₹100 पर ब्याज)';

  @override
  String get interestAnnualPercent => 'सालाना ब्याज दर (%)';

  @override
  String get ratePer100Hint => 'हर महीने ₹100 पर कितना ब्याज (जैसे 2)';

  @override
  String get rateAnnualHint => 'सालाना दर % में (जैसे 12)';

  @override
  String get interestTypeLabel => 'ब्याज किस तरह का';

  @override
  String get interestSimple => 'साधारण ब्याज';

  @override
  String get interestCompound => 'चक्रवृद्धि ब्याज (ब्याज पर भी ब्याज)';

  @override
  String get timeCalcLabel => 'समय कैसे गिना जाए';

  @override
  String get timeFullMonths => 'पूरे महीनों के हिसाब से';

  @override
  String get timeDays => 'दिनों के हिसाब से';

  @override
  String get estimatedInterestLabel =>
      'अनुमानित ब्याज (वापसी की तारीख तक; तारीख न हो तो 1 महीने का)';

  @override
  String get paymentModeLabel => 'भुगतान का तरीका';

  @override
  String get modeCash => 'नकद';

  @override
  String get modeBank => 'बैंक ट्रांसफ़र';

  @override
  String get collateralLabel => 'गिरवी रखा सामान (ज़रूरी नहीं)';

  @override
  String get entrySavedMsg => 'एंट्री सुरक्षित खाते में सहेज ली गई।';

  @override
  String get transactionsHistoryTitle => 'लेन-देन का इतिहास';

  @override
  String get emptyLoansTitle => 'अभी कोई लेन-देन दर्ज नहीं है।';

  @override
  String get principalShort => 'मूलधन';

  @override
  String get interestShort => 'ब्याज';

  @override
  String get statusPending => 'बाकी';

  @override
  String get statusPartiallyPaid => 'कुछ भुगतान हुआ';

  @override
  String get statusOverdue => 'तारीख निकल गई';

  @override
  String get statusPaid => 'पूरा भुगतान हुआ';

  @override
  String get addPaymentBtn => 'भुगतान दर्ज करें';

  @override
  String get fullPaymentBtn => 'पूरा भुगतान';

  @override
  String get originalPrincipalLabel => 'कुल मूलधन (शुरुआती रकम)';

  @override
  String get remainingPrincipalLabel => 'बाकी मूलधन';

  @override
  String get remainingInterestLabel => 'बाकी ब्याज';

  @override
  String get totalPaidLabel => 'अब तक कुल भुगतान हुआ';

  @override
  String get totalOutstandingLabel => 'कुल बकाया रकम';

  @override
  String get waiverLabel => 'छूट (ब्याज माफ़ी)';

  @override
  String get allocationModeLabel => 'भुगतान की रकम पहले कहाँ जोड़ी जाए';

  @override
  String get allocateInterestFirst => 'पहले ब्याज चुकाएँ';

  @override
  String get allocatePrincipalFirst => 'पहले मूलधन चुकाएँ';

  @override
  String get paymentHistoryTitle => 'भुगतान का इतिहास';

  @override
  String get emptyPaymentsTitle => 'अभी कोई भुगतान दर्ज नहीं है।';

  @override
  String get thisMonthInterestLabel => 'इस महीने का ब्याज';

  @override
  String get recentTransactionsTitle => 'हाल के लेन-देन';

  @override
  String get emptyDueDatesTitle => 'कोई आने वाली या निकली हुई तारीख नहीं है।';

  @override
  String get recycleBinTitle => 'रिसाइकिल बिन (30 दिन)';

  @override
  String get recycleBinSubtitle =>
      'हटाई गई एंट्री 30 दिन तक यहाँ सुरक्षित रहती हैं।';

  @override
  String get recycleBinEmpty => 'रिसाइकिल बिन खाली है।';

  @override
  String get restoreBtn => 'वापस लाएँ';

  @override
  String get attachmentsTitle => 'सुरक्षित अटैचमेंट (एन्क्रिप्टेड)';

  @override
  String get attachPhoto => 'फ़ोटो';

  @override
  String get attachVideo => 'वीडियो (ज़्यादा से ज़्यादा 25MB)';

  @override
  String get attachDocument => 'दस्तावेज़';

  @override
  String get attachAudio => 'आवाज़ का नोट (ऑडियो)';

  @override
  String get stopRecording => 'रिकॉर्डिंग रोकें';

  @override
  String get attachSignature => 'हस्ताक्षर';

  @override
  String get emptyAttachmentsHint =>
      'सभी फ़ोटो, वीडियो, ऑडियो नोट, दस्तावेज़ और हस्ताक्षर आपके फ़ोन में AES-256-GCM एन्क्रिप्शन से सुरक्षित रहते हैं।';

  @override
  String get digitalSignatureTitle => 'उंगली से डिजिटल हस्ताक्षर';

  @override
  String get digitalSignatureHint =>
      'नीचे बने बॉक्स में हस्ताक्षर करें। इसे एन्क्रिप्ट करके सुरक्षित रखा जाएगा।';

  @override
  String get clearBtn => 'साफ़ करें';

  @override
  String get cancelBtn => 'रद्द करें';

  @override
  String get consentDialogTitle => 'मंज़ूरी की पुष्टि';

  @override
  String get reminderTimeLabel => 'रिमाइंडर का समय';

  @override
  String get reminderScheduleSummary =>
      'तारीख से 7 दिन, 3 दिन और 1 दिन पहले, उसी दिन और तारीख निकल जाने पर';

  @override
  String get notificationPermissionOk =>
      'नोटिफ़िकेशन चालू हैं • लॉक स्क्रीन पर नाम और रकम छिपी रहेगी';

  @override
  String get notificationPermissionMissing =>
      'नोटिफ़िकेशन की इजाज़त नहीं मिली — बाकी सभी सुविधाएँ ठीक से चलती रहेंगी।';

  @override
  String get exactAlarmBtn => 'सही समय पर अलार्म की इजाज़त दें';

  @override
  String get rescheduleAllBtn => 'सभी रिमाइंडर दोबारा सेट करें';

  @override
  String get remindersScheduledMsg => 'रिमाइंडर सेट हो गए (ऑफ़लाइन)';

  @override
  String get batteryGuideTitle =>
      'बैटरी सेटिंग गाइड (रिमाइंडर समय पर पाने के लिए)';

  @override
  String get batteryGuideBody =>
      'कुछ Android फ़ोन (Xiaomi/MIUI, Samsung, Vivo, Oppo, OnePlus) बैटरी बचाने के लिए बैकग्राउंड में चलने वाले रिमाइंडर रोक देते हैं। फ़ोन रीस्टार्ट होने के बाद भी रिमाइंडर समय पर पाने के लिए नीचे का बटन दबाएँ और SaakhBahi को Unrestricted / No restrictions पर सेट करें।';

  @override
  String get openBatterySettingsBtn => 'बैटरी सेटिंग्स खोलें';

  @override
  String get sendMessageTitle => 'संदेश भेजें (SMS / WhatsApp / Email)';

  @override
  String get templateLabel => 'तैयार संदेश चुनें';

  @override
  String get templatePoliteBalance => 'बकाया रकम की विनम्र सूचना';

  @override
  String get templateDueReminder => 'भुगतान की तारीख की याद';

  @override
  String get templatePaymentThanks => 'भुगतान मिलने पर धन्यवाद';

  @override
  String get emailSubjectLabel => 'ईमेल का विषय (Subject)';

  @override
  String get messageBodyLabel => 'संदेश (आप इसे बदल सकते हैं)';

  @override
  String get manualSendHint =>
      'यह आपके फ़ोन का SMS, WhatsApp या Email ऐप पहले से लिखे संदेश के साथ खोलेगा। आख़िरी Send (भेजें) बटन आप खुद दबाएँगे।';

  @override
  String get openEmailAppBtn => 'Email ऐप में खोलें';

  @override
  String get reportsTitle => 'रिपोर्ट और एक्सपोर्ट';

  @override
  String get filterByPerson => 'व्यक्ति के हिसाब से छाँटें';

  @override
  String get filterByYear => 'साल के हिसाब से छाँटें';

  @override
  String get allOption => 'सभी';

  @override
  String get reportChartTitle => 'हिसाब का सारांश (चार्ट)';

  @override
  String get optionalUpiIdLabel =>
      'UPI ID (ज़रूरी नहीं — PDF रसीद के QR के लिए)';

  @override
  String get exportPdfStatementBtn => 'PDF स्टेटमेंट एक्सपोर्ट करें';

  @override
  String get exportPdfReceiptBtn => 'PDF रसीद';

  @override
  String get exportCsvBtn => 'Excel / CSV फ़ाइल एक्सपोर्ट करें';

  @override
  String get unencryptedExportTitle => 'एक्सपोर्ट की सुरक्षा सूचना';

  @override
  String get unencryptedExportWarning =>
      'एक्सपोर्ट की गई PDF या CSV फ़ाइलें अपने-आप एन्क्रिप्ट (सुरक्षित) नहीं होतीं। इन्हें सिर्फ़ सुरक्षित जगह पर रखें या भरोसेमंद व्यक्ति को ही भेजें।';

  @override
  String get exportProceedBtn => 'समझ गया, एक्सपोर्ट करें';

  @override
  String get backupScreenTitle => 'एन्क्रिप्टेड बैकअप और रिस्टोर';

  @override
  String get offDeviceCopyReminder =>
      'सुरक्षा सलाह: फ़ोन खो जाने या खराब होने से बचने के लिए अपने एन्क्रिप्टेड .sbak बैकअप की एक कॉपी फ़ोन के बाहर (कंप्यूटर, पेनड्राइव या किसी और सुरक्षित जगह) ज़रूर रखें।';

  @override
  String get backupFolderLabel => 'बैकअप फ़ोल्डर';

  @override
  String get changeBtn => 'बदलें';

  @override
  String get autoBackupScheduleLabel => 'अपने-आप बैकअप कब बने';

  @override
  String get autoBackupOff => 'बंद (बैकअप खुद बनाएँ)';

  @override
  String get autoBackupDaily => 'हर दिन अपने-आप बैकअप';

  @override
  String get autoBackupWeekly => 'हर हफ़्ते अपने-आप बैकअप';

  @override
  String get backupRetentionInfo =>
      'सबसे नए 5 बैकअप (.sbak) ही रखे जाते हैं। ये Argon2id + AES-256-GCM से एन्क्रिप्ट होते हैं।';

  @override
  String get createBackupBtn => 'अभी एन्क्रिप्टेड बैकअप बनाएँ';

  @override
  String get restoreBackupBtn => 'बैकअप से रिस्टोर करें (.sbak)';

  @override
  String get savedBackupsTitle => 'इस फ़ोल्डर में रखे बैकअप';

  @override
  String get noBackupsYet => 'इस फ़ोल्डर में अभी कोई बैकअप नहीं है।';

  @override
  String get backupCreatedMsg => 'एन्क्रिप्टेड बैकअप बन गया';

  @override
  String get backupRestoredMsg =>
      'बैकअप की जाँच हुई और वह सफलतापूर्वक रिस्टोर हो गया';

  @override
  String get backupWrongPasswordError =>
      'बैकअप पासवर्ड गलत है। बैकअप फ़ाइल नहीं खुल सकी।';

  @override
  String get backupCorruptedError => 'बैकअप फ़ाइल खराब है या सही नहीं है';

  @override
  String get connectQrTitle => 'कनेक्ट (QR) और .sbahi';

  @override
  String get myQrTab => 'मेरा QR';

  @override
  String get scanQrTab => 'QR स्कैन करें';

  @override
  String get sbahiInboxTab => 'इनबॉक्स';

  @override
  String get myQrSubtitle =>
      'बिना सर्वर के सुरक्षित कनेक्शन बनाने के लिए दूसरे SaakhBahi यूज़र से यह QR स्कैन करवाएँ।';

  @override
  String get peerConnectedTitle => 'यूज़र जुड़ गया';

  @override
  String get securityCodeLabel => 'सुरक्षा कोड';

  @override
  String get verifySecurityCodeHint =>
      'कनेक्शन सुरक्षित है, यह पक्का करने के लिए यह 12 अंकों का कोड दूसरे यूज़र के कोड से मिलाएँ।';

  @override
  String get importSbahiBtn => '.sbahi फ़ाइल इम्पोर्ट करें';

  @override
  String get sbahiImportedPendingMsg =>
      'जाँची हुई .sbahi फ़ाइल मिल गई है। नीचे “स्वीकार करें” या “मना करें” चुनें।';

  @override
  String get pendingImportsTitle => 'मंज़ूरी के इंतज़ार में (.sbahi)';

  @override
  String get acceptBtn => 'स्वीकार करें';

  @override
  String get rejectBtn => 'मना करें';

  @override
  String get connectedPeersTitle => 'जुड़े हुए SaakhBahi यूज़र';

  @override
  String get noPeersConnected =>
      'अभी कोई यूज़र जुड़ा नहीं है। सुरक्षित कनेक्शन के लिए QR स्कैन करें।';

  @override
  String get verifiedBadge => 'सत्यापित';

  @override
  String get markVerifiedBtn => 'सत्यापित करें';

  @override
  String get calendarViewTitle => 'भुगतान कैलेंडर';

  @override
  String get shareSbahiToPeerBtn => 'जुड़े यूज़र को .sbahi भेजें';

  @override
  String get selectPeerDialogTitle => 'जुड़ा हुआ यूज़र चुनें';

  @override
  String get noPeersForShareMsg =>
      'पहले सेटिंग्स > कनेक्ट (QR) में जाकर किसी SaakhBahi यूज़र को जोड़ें।';

  @override
  String get altPhoneLabel => 'दूसरा फ़ोन नंबर (ज़रूरी नहीं)';
}
