# साखबही (SaakhBahi) — v1.0.0 Release Ready

**100% ऑफलाइन, एन्क्रिप्टेड निजी उधार, ब्याज, भुगतान और लेन-देन रिकॉर्ड Android ऐप।**

> **अस्वीकरण (Disclaimer):** यह ऐप केवल निजी रिकॉर्ड और हिसाब-किताब रखने के लिए है। यह कानूनी सलाह नहीं देता और रिकॉर्ड को पक्के कानूनी सबूत के रूप में स्वीकार किए जाने की गारंटी नहीं देता। यह कोई लोन ऐप नहीं है।

## प्रमुख विशेषताएँ (Phases 1–7 Complete)
- **Zero Internet & Zero Tracking**: `INTERNET` और `SEND_SMS` परमिशन सख़्ती से हटाई गई हैं। कोई सर्वर, Firebase, विज्ञापन या एनालिटिक्स नहीं।
- **Bank-Grade Local Security**: Drift + **SQLite3MultipleCiphers** (AES-256), Android Keystore (`flutter_secure_storage`), AES-256-GCM अटैचमेंट वॉल्ट, Argon2id PIN/बैकअप KDF, बायोमेट्रिक लॉक, ऑटो-लॉक, `FLAG_SECURE` स्क्रीनशॉट सुरक्षा, और `android:allowBackup="false"`।
- **सटीक हिसाब-किताब (Integer Paise)**: शून्य फ़्लोटिंग-पॉइंट त्रुटि; ₹ सैकड़ा प्रति माह व सालाना %; साधारण व चक्रवृद्धि ब्याज; दिन व पूरे महीने; आंशिक भुगतान (पहले ब्याज / पहले मूलधन); ब्याज माफी; 30-दिन Recycle Bin।
- **एन्क्रिप्टेड अटैचमेंट्स व स्मार्ट रिमाइंडर**: फोटो, वीडियो (25 MB लिमिट), दस्तावेज़, ऑडियो नोट, उंगली से डिजिटल हस्ताक्षर; 7d/3d/1d/उसी दिन/Overdue रिमाइंडर; रीबूट/अपडेट सपोर्ट; लॉक-स्क्रीन प्राइवेसी; बैटरी ऑप्टिमाइज़ेशन गाइड।
- **कम्युनिकेशन व रिपोर्ट्स**: SMS/WhatsApp/Email विनम्र टेम्पलेट्स, PDF Receipt (वैकल्पिक UPI QR सहित), PDF Statement, Excel/CSV Export (अनएन्क्रिप्टेड चेतावनी सहित), Calendar View और विज़ुअल चार्ट।
- **ऑफलाइन बैकअप व `.sbahi` पीयर शेयरिंग**: Argon2id + AES-256-GCM `.sbak` बैकअप (5-बैकअप रोटेशन), नॉन-डिस्ट्रक्टिव माइग्रेशन, QR पब्लिक की एक्सचेंज, 12-अंकों का Security Code, और Ed25519+X25519 साइन्ड `.sbahi` शेयरिंग (Accept/Reject व डुप्लिकेट रोकथाम)।

## बिल्ड और टेस्ट कमांड्स
```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
flutter analyze
flutter test
flutter build appbundle --release
```

देखें: `docs/PRIVACY_POLICY.md` और `docs/PLAY_STORE_DECLARATIONS.md`।
