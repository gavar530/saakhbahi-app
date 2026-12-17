# Privacy Policy — साखबही (SaakhBahi)

**Effective Date:** December 2026

## 1. 100% Offline, Zero Data Collection
**SaakhBahi (साखबही)** is a strictly offline personal accounting and record-keeping application.
- We **do not** operate any backend servers or cloud databases.
- We **do not** collect, transmit, sell, or share any personal or financial data.
- Version 1 explicitly removes Android `INTERNET` and `SEND_SMS` permissions from the app manifest.
- There are **no advertisements**, **no Firebase**, and **no analytics or tracking SDKs**.

## 2. On-Device Security & Encryption
All data you enter stays exclusively on your Android device:
- The local SQLite database is encrypted using **SQLite3MultipleCiphers (AES-256)** with keys protected in **Android Keystore**.
- All attachments (photos, videos, documents, audio notes, digital signatures) are encrypted with **AES-256-GCM**.
- Offline backups (`.sbak`) are encrypted with your password using **Argon2id + AES-256-GCM**.
- Android cloud auto-backup (`android:allowBackup="false"`) is disabled.

## 3. User-Initiated Sharing & Exports
- **PDF / CSV Exports:** Created locally only when you tap Export. Exported PDF/CSV files are **not automatically encrypted**, and the app warns you before sharing.
- **SMS / Email / WhatsApp:** Opens your device's native messaging app with prefilled text. You always press Send manually.
- **`.sbahi` Peer Sharing:** Encrypted and signed with Ed25519 + X25519 + AES-256-GCM for a peer you explicitly connected via QR code. Private notes and Detailed Profile (पूरी कुंडली) are never included.

## 4. Disclaimer
> यह ऐप केवल निजी रिकॉर्ड और हिसाब-किताब रखने के लिए है। यह कानूनी सलाह नहीं देता और रिकॉर्ड को पक्के कानूनी सबूत के रूप में स्वीकार किए जाने की गारंटी नहीं देता।
>
> *This app is strictly for personal record-keeping and accounting. It does not provide legal advice and does not guarantee that records will be accepted as binding legal proof. SaakhBahi is NOT a loan provider and does not facilitate financial transactions.*
