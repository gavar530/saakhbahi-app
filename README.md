# SaakhBahi

**SaakhBahi** is a 100% offline-first, end-to-end encrypted personal ledger, lending, and payment management app built with Flutter for Android. Designed for complete financial privacy, it strips the `INTERNET` permission at the Android manifest level so your accounting data never leaves your device without your explicit action.

---

## Key Highlights (v1.2.0)

### 1. Zero-Internet Privacy & Security
* **Hard Offline Guarantee:** `android.permission.INTERNET` and `android.permission.SEND_SMS` are explicitly removed via `tools:node="remove"` in `AndroidManifest.xml`.
* **Encrypted Database:** Local SQLite database encrypted with SQLite3MultipleCiphers (`temp_store=MEMORY`, `secure_delete=ON`).
* **Strong Cryptography:** AES-256-GCM encryption for attachments, backups, and vaults; Ed25519 / X25519 keys for offline peer verification; Android Keystore-backed key management.
* **App Lock & Screen Security:** Custom PIN keypad with lockout countdown, biometric unlock, one-tap balance privacy masking, and `FLAG_SECURE` screenshot/screen-recording blocking.
* **Append-Only Audit Trail:** Database-level triggers protect audit logs, peer keys, and messages from tampering.

### 2. Database Engine (Schema v2)
* **Automatic Pre-Migration Backup:** Creates a safety copy before upgrading schemas (`v1 -> v2`).
* **Integrity Triggers & Indexed SQL Search:** Validates entries at the DB layer and searches across name, phone, address, shop, and father/husband name.
* **Safe Recycle Bin & Cleanup:** Cascades person/loan deletions, supports bulk restore, and returns orphaned encrypted attachment paths during purge.

### 3. Accounting, Dashboard & Modern UI
* **Exact Integer-Paise Engine:** Zero rounding errors across principal, simple/compound interest, discounts, and partial repayments.
* **Aurora Dashboard & Glass Navigation:** Net balance hero card with receive/give split bar, overdue badges, state-preserving tabs, and privacy toggle.
* **Fast Entries & Payments:** Searchable person picker with inline person creation, quick-amount chips, due-date presets, overpayment guard, and full/half/interest-only/principal-only shortcuts.
* **Bilingual Interface:** Switch between English and Hindi inside Settings while keeping the app branded as **SaakhBahi**.

### 4. Reports, Calendar & Reminders
* **Branded PDF Receipts & CSV Export:** Embedded Noto Sans and Noto Sans Devanagari fonts for crisp `₹` currency symbols and Hindi/English text, status badges, repayment bars, and detailed CSV spreadsheets.
* **Calendar & Reminders:** Month-swipe calendar highlighting overdue dates, summary totals, and ready-to-share WhatsApp/SMS reminder templates.

### 5. Attachments, Contacts, Sync & Vaults
* **Encrypted Attachments:** Photos, videos, PDFs, and voice notes (up to 5 min) with immediate cache cleanup, image zoom, and external PDF/video viewing via `open_filex`.
* **Native Contact Picker & Encrypted Contacts Vault:** Pick contacts via the system picker with zero extra permissions, or manage contacts in an isolated encrypted vault with last-10-digit matching.
* **Offline QR Sync, Self Profile Vault & Backup Hub:** Cryptographically signed `.sbahi` peer sync, encrypted personal/income/EMI profile vault, and password-protected `.sbak` backups with manual export workflows.

---

## Tech Stack

| Layer | Technology |
| :--- | :--- |
| **Framework** | Flutter (Dart 3) |
| **State Management** | Riverpod |
| **Database** | Drift + SQLite3MultipleCiphers (Schema v2) |
| **Security** | AES-256-GCM, Ed25519/X25519, Biometrics, Secure Storage |
| **Exports & Media** | `pdf`, Noto Fonts, `open_filex`, `file_picker`, `mobile_scanner` |
| **CI/CD** | GitHub Actions Automated Release APK Pipeline |

---

## Build & Release

Run local verification before releasing:

    flutter pub get
    flutter gen-l10n
    dart run build_runner build
    flutter analyze --no-fatal-infos --no-fatal-warnings lib

To trigger an automated APK release via `.github/workflows/release.yml`, bump `version:` in `pubspec.yaml` and push a new `v*` tag:

    git add .
    git commit -m "Release v1.2.0"
    git push origin main
    git tag v1.2.0
    git push origin v1.2.0

---

## License

See [LICENSE](LICENSE) for full license terms.
