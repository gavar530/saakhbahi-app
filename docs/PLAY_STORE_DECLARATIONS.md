# Google Play Store Submission & Release Checklist

## 1. Data Safety Form (Play Console)
- **Does your app collect or share any of the required user data types?** → **No**
- **Is all of the user data collected by your app encrypted in transit?** → N/A (No network transmission; `INTERNET` permission removed)
- **On-device encryption:** Database encrypted with SQLite3MultipleCiphers + Android Keystore; attachments encrypted with AES-256-GCM.

## 2. Financial Features Declaration
- Select **"My app doesn't provide any financial features"** (or declare strictly as a personal offline ledger/calculator if prompted).
- **Mandatory Clarification Statement:**
  > SaakhBahi is a 100% offline personal notebook/ledger app for individuals to track their own private records. It is NOT a personal loan app, does NOT lend money, does NOT connect to lenders/NBFCs, does NOT process UPI/bank transfers, and does NOT request `INTERNET` or `SEND_SMS` permissions.

## 3. Release Signing & Key Management
1. Generate a single release keystore once:
   ```bash
   keytool -genkey -v -keystore saakhbahi-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias saakhbahi_release
   ```
2. Copy `android/key.properties.example` → `android/key.properties` and fill in your local path & passwords.
3. **NEVER commit `android/key.properties` or `*.jks` to GitHub.**
4. Keep `applicationId = "com.saakhbahi.app"` unchanged in every release and increment `versionCode` in `android/app/build.gradle.kts` (`1`, `2`, `3`, ...).
5. Opt into **Google Play App Signing** and upload the same upload key / signing key backup securely offline so GitHub APK and Play Store AAB upgrades remain compatible.

## 4. Closed Testing Requirement (New Personal Developer Accounts)
- Recruit at least **12 testers** opted into your Closed Testing track continuously for **14 days** before applying for Production access.
- Verify during closed testing:
  - Fresh install onboarding (Hindi + English)
  - PIN + Biometric unlock & Auto-Lock
  - Interest calculation accuracy (`₹10,000 @ ₹2/₹100/month x 3m = ₹600`)
  - Offline backup `.sbak` create & restore
  - QR Peer connect & `.sbahi` Accept/Reject flow
  - Upgrade test (`versionCode 1` → `versionCode 2`) preserving all user data

## 5. Release Build Commands
```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter gen-l10n
flutter analyze
flutter test
flutter build appbundle --release   # For Google Play Store (.aab)
flutter build apk --release         # For GitHub Releases (.apk)
```
