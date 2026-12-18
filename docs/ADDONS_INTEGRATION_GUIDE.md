# SaakhBahi v2 Add-On Modules — Zero-Overwrite Integration Guide

इस ज़िप में **केवल नई फ़ाइलें** हैं। आपकी GitHub रिपॉज़िटरी की कोई भी पुरानी फ़ाइल रिप्लेस या ओवरराइट नहीं होगी।

## 1. ज़िप को सीधे अपने प्रोजेक्ट रूट में अनज़िप करें
कोई भी पुरानी फ़ाइल ओवरराइट नहीं होगी। ये 4 नए मॉड्यूल सीधे जुड़ जाएँगे:
- `lib/features/self_profile/` (6 अलग-अलग अपग्रेडेबल फ़ाइलें)
- `lib/services/cloud_backup/` + `lib/features/cloud_backup/` (Internal + Google Drive + Gmail/Email + Self-Server)
- `lib/services/app_share/` + `lib/features/app_share/` (App Share + Desktop / Second-Mobile QR Pairing)
- `lib/services/contacts/` + `lib/features/contacts/` (AES-256-GCM एन्क्रिप्टेड कॉन्टैक्ट्स — बैकअप से पूर्णतः अलग)
- `test/addons/` (3 नई यूनिट टेस्ट फ़ाइलें)

## 2. वैकल्पिक छोटे हुक (जब आप इन नई स्क्रीन्स को ऐप में एक्टिव करें)

### A. `pubspec.yaml` में 2 नए सत्यापित पैकेज जोड़ें:
```yaml
dependencies:
  flutter_contacts: ^2.0.2   # Encrypted phonebook import (READ_CONTACTS)
  http: ^1.7.0               # Google Drive & Self-Server HTTPS backup
```

### B. `android/app/src/main/AndroidManifest.xml`:
- कॉन्टैक्ट इम्पोर्ट के लिए जोड़ें:
  ```xml
  <uses-permission android:name="android.permission.READ_CONTACTS" />
  ```
- **महत्वपूर्ण नोट (Cloud / Self-Server Backup के लिए):** v1 में हमने `INTERNET` परमिशन हटाई थी। यदि आप Google Drive या Self-Server पर ऑनलाइन बैकअप चालू करना चाहते हैं, तो `AndroidManifest.xml` से `INTERNET` की `tools:node="remove"` लाइन हटाकर `<uses-permission android:name="android.permission.INTERNET" />` जोड़ें (और Play Store Data Safety फॉर्म अपडेट करें)।

### C. अपनी `SettingsScreen` या `HomeShell` से नई स्क्रीन्स खोलने के लिए 4 नेविगेशन एंट्री:
- `SelfProfileScreen()` — मेरी सेल्फ प्रोफाइल
- `CloudBackupHubScreen()` — Google Drive / Gmail / Self-Server बैकअप
- `AppShareAndDevicesScreen(githubReleaseUrl: 'YOUR_GITHUB_RELEASE_URL')` — ऐप शेयर व डेस्कटॉप/मोबाइल पेयरिंग
- `EncryptedContactsPickerScreen()` — एन्क्रिप्टेड फोन कॉन्टैक्ट्स से प्रोफाइल बनाना

## 3. नए यूनिट टेस्ट्स चलाएँ
```bash
flutter pub get
flutter test test/addons/
```
