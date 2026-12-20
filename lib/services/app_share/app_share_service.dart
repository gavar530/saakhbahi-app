import 'package:share_plus/share_plus.dart';

/// Shares SaakhBahi's official download / GitHub release link with friends & family.
class AppShareService {
  static Future<void> shareApp({
    required String appDownloadUrl,
    required bool isHindi,
  }) async {
    final text = isHindi
        ? 'SaakhBahi — 100% सुरक्षित व एन्क्रिप्टेड निजी उधार और ब्याज हिसाब-किताब ऐप। डाउनलोड करें: $appDownloadUrl'
        : 'SaakhBahi — 100% private, encrypted offline ledger & interest tracker. Download: $appDownloadUrl';
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: isHindi ? 'SaakhBahi ऐप शेयर करें' : 'Share SaakhBahi App',
      ),
    );
  }
}
