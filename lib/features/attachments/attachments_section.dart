import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/database/app_database.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/ui_helpers.dart';
import '../../l10n/app_localizations.dart';
import '../../services/attachments/encrypted_attachment_service.dart';
import '../../widgets/glass_card/glass_card.dart';
import '../../widgets/inputs/signature_pad_dialog.dart';

final attachmentServiceProvider = Provider<EncryptedAttachmentService>((ref) {
  return EncryptedAttachmentService(
    keyManager: ref.watch(keyManagerProvider),
    crypto: ref.watch(cryptoServiceProvider),
  );
});

/// One shared stream per (entityType, entityId).
/// Creating the stream inside build() (old code) re-subscribed on every
/// rebuild and made the list flicker, so it lives in a provider now.
final attachmentsForEntityProvider = StreamProvider.autoDispose
    .family<List<Attachment>, (String, int)>((ref, key) async* {
  final db = await ref.watch(appDatabaseProvider.future);
  yield* db.watchAttachmentsForEntity(key.$1, key.$2);
});

class AttachmentsSection extends ConsumerStatefulWidget {
  final String entityType; // 'person' or 'loan'
  final int entityId;
  final bool requireConsentForDocs;

  const AttachmentsSection({
    super.key,
    required this.entityType,
    required this.entityId,
    this.requireConsentForDocs = false,
  });

  @override
  ConsumerState<AttachmentsSection> createState() => _AttachmentsSectionState();
}

class _AttachmentsSectionState extends ConsumerState<AttachmentsSection> {
  static const MethodChannel _audioChannel =
      MethodChannel('com.saakhbahi.app/audio');
  static const int _maxRecordSeconds = 300; // 5 minutes
  static const String _viewCacheDir = 'saakh_view';

  final ImagePicker _picker = ImagePicker();
  final AudioPlayer _audioPlayer = AudioPlayer();
  StreamSubscription<void>? _playerDoneSub;
  Timer? _recTimer;

  bool _recording = false;
  int _recSeconds = 0;
  bool _busy = false;
  int? _playingId;

  @override
  void initState() {
    super.initState();
    _playerDoneSub = _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingId = null);
    });
    unawaited(_cleanViewCache());
  }

  @override
  void dispose() {
    _recTimer?.cancel();
    _playerDoneSub?.cancel();
    if (_recording) unawaited(_discardRecording());
    _audioPlayer.dispose();
    super.dispose();
  }

  // ───────────────────────── small utilities ─────────────────────────

  void _toast(String message, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: error ? SaakhColors.dangerRed : null,
        content: Text(message),
      ));
  }

  String _mimeFor(String path, {String fallback = 'application/octet-stream'}) {
    switch (p.extension(path).toLowerCase()) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.png':
        return 'image/png';
      case '.webp':
        return 'image/webp';
      case '.heic':
        return 'image/heic';
      case '.pdf':
        return 'application/pdf';
      case '.mp4':
        return 'video/mp4';
      case '.mov':
        return 'video/quicktime';
      case '.3gp':
        return 'video/3gpp';
      case '.webm':
        return 'video/webm';
      case '.m4a':
        return 'audio/mp4';
      default:
        return fallback;
    }
  }

  String _fmtSize(int bytes) {
    if (bytes >= 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }

  String _fmtClock(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _typeLabel(String dbType) {
    switch (dbType) {
      case 'photo':
        return context.tr('Photo', 'फ़ोटो');
      case 'video':
        return context.tr('Video', 'वीडियो');
      case 'audio':
        return context.tr('Voice note', 'आवाज़ नोट');
      case 'signature':
        return context.tr('Signature', 'हस्ताक्षर');
      default:
        return context.tr('Document', 'दस्तावेज़');
    }
  }

  IconData _iconForType(String type) {
    return switch (type) {
      'photo' => Icons.image_outlined,
      'video' => Icons.video_file_outlined,
      'audio' => Icons.audiotrack_outlined,
      'signature' => Icons.draw_outlined,
      _ => Icons.insert_drive_file_outlined,
    };
  }

  /// Files that image_picker / file_picker hand us live in the cache folder
  /// as *plaintext copies*. After encrypting we must delete them, but never
  /// touch a user's original file outside the cache.
  Future<bool> _isInTemp(String path) async {
    try {
      final tmp = await getTemporaryDirectory();
      return p.isWithin(tmp.path, path);
    } catch (_) {
      return false;
    }
  }

  Future<void> _deleteQuiet(File f) async {
    try {
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  Future<void> _cleanViewCache() async {
    try {
      final tmp = await getTemporaryDirectory();
      final dir = Directory(p.join(tmp.path, _viewCacheDir));
      if (await dir.exists()) await dir.delete(recursive: true);
    } catch (_) {}
  }

  // ───────────────────────── consent + pickers ─────────────────────────

  Future<bool> _confirmConsentIfRequired() async {
    if (!widget.requireConsentForDocs) return true;
    final l10n = AppLocalizations.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.consentDialogTitle),
        content: Text(l10n.idConsentLabel),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancelBtn),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.continueBtn),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<ImageSource?> _chooseSource() {
    return showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: Text(ctx.tr('Camera', 'कैमरा')),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: Text(ctx.tr('Gallery', 'गैलरी')),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addPhotoOrVideo({required bool isVideo}) async {
    if (!await _confirmConsentIfRequired() || !mounted) return;
    final source = await _chooseSource();
    if (source == null) return;

    try {
      final picked = isVideo
          ? await _picker.pickVideo(
              source: source,
              maxDuration: const Duration(minutes: 2),
            )
          : await _picker.pickImage(source: source, imageQuality: 85);
      if (picked == null) return;

      await _store(
        type: isVideo ? AttachmentType.video : AttachmentType.photo,
        mimeType: _mimeFor(
          picked.path,
          fallback: isVideo ? 'video/mp4' : 'image/jpeg',
        ),
        file: File(picked.path),
        deleteSource: await _isInTemp(picked.path),
      );
    } on PlatformException catch (e) {
      _toast(e.message ?? e.code, error: true);
    }
  }

  Future<void> _addDocument() async {
    if (!await _confirmConsentIfRequired() || !mounted) return;
    try {
      // file_picker 12+/13+: static API, pickFile() returns a PlatformFile?.
      final picked = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      );
      final path = picked?.path;
      if (path == null) return;

      await _store(
        type: AttachmentType.document,
        mimeType: _mimeFor(path),
        file: File(path),
        deleteSource: await _isInTemp(path),
      );
    } on PlatformException catch (e) {
      _toast(e.message ?? e.code, error: true);
    }
  }

  Future<void> _addSignature() async {
    final pngBytes = await SignaturePadDialog.show(context);
    if (pngBytes == null) return;
    await _store(
      type: AttachmentType.signature,
      mimeType: 'image/png',
      bytes: pngBytes,
      fileName: 'signature_${DateTime.now().millisecondsSinceEpoch}.png',
    );
  }

  // ───────────────────────── encrypt + save ─────────────────────────

  Future<void> _store({
    required AttachmentType type,
    required String mimeType,
    File? file,
    Uint8List? bytes,
    String? fileName,
    bool deleteSource = false,
  }) async {
    assert(file != null || bytes != null);
    if (!mounted) return;
    setState(() => _busy = true);

    try {
      final service = ref.read(attachmentServiceProvider);
      final meta = file != null
          ? await service.encryptAndStoreFile(
              sourceFile: file,
              entityType: widget.entityType,
              entityId: widget.entityId,
              fileType: type,
              mimeType: mimeType,
              deleteSourceAfterEncrypt: deleteSource,
            )
          : await service.encryptAndStoreBytes(
              plaintextBytes: bytes!,
              entityType: widget.entityType,
              entityId: widget.entityId,
              fileType: type,
              originalFileName:
                  fileName ?? 'file_${DateTime.now().millisecondsSinceEpoch}',
              mimeType: mimeType,
            );

      try {
        final db = await ref.read(appDatabaseProvider.future);
        await db.createAttachment(
          AttachmentsCompanion.insert(
            entityType: widget.entityType,
            entityId: widget.entityId,
            fileType: type.dbValue,
            encryptedFilePath: meta.encryptedFilePath,
            originalFileName: meta.originalFileName,
            mimeType: meta.mimeType,
            sizeBytes: meta.sizeBytes,
            sha256Checksum: meta.sha256Checksum,
            consentGiven: const Value(true),
          ),
        );
      } catch (_) {
        // DB insert failed: don't leave an orphaned encrypted file behind.
        try {
          await service.deleteEncryptedFile(meta.encryptedFilePath);
        } catch (_) {}
        rethrow;
      }
      HapticFeedback.lightImpact();
    } on AttachmentSizeExceededException catch (e) {
      _toast(e.toString(), error: true);
    } catch (_) {
      _toast(
        context.tr('Could not save the attachment. Please try again.',
            'अटैचमेंट सेव नहीं हो सका। दोबारा कोशिश करें।'),
        error: true,
      );
    } finally {
      // if encryption failed the plaintext cache copy must not linger
      if (deleteSource && file != null) await _deleteQuiet(file);
      if (mounted) setState(() => _busy = false);
    }
  }

  // ───────────────────────── audio recording ─────────────────────────

  Future<void> _startRecording() async {
    try {
      final tmp = await getTemporaryDirectory();
      final outPath = p.join(
        tmp.path,
        'voice_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );
      await _audioChannel.invokeMethod<bool>('startRecording', {
        'outputPath': outPath,
      });
      if (!mounted) {
        await _discardRecording();
        return;
      }
      await _audioPlayer.stop();
      _recSeconds = 0;
      _recTimer?.cancel();
      _recTimer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) {
          t.cancel();
          return;
        }
        setState(() => _recSeconds++);
        if (_recSeconds >= _maxRecordSeconds) _stopRecording();
      });
      HapticFeedback.mediumImpact();
      setState(() {
        _recording = true;
        _playingId = null;
      });
    } on PlatformException catch (e) {
      _toast(e.message ?? e.code, error: true);
    } catch (e) {
      _toast(e.toString(), error: true);
    }
  }

  Future<void> _stopRecording() async {
    if (!_recording) return; // also guards timer + button double-calls
    _recTimer?.cancel();
    _recTimer = null;
    if (mounted) setState(() => _recording = false);

    try {
      final path = await _audioChannel.invokeMethod<String>('stopRecording');
      if (path == null) return;
      final f = File(path);
      if (!await f.exists()) return;
      await _store(
        type: AttachmentType.audio,
        mimeType: 'audio/mp4',
        file: f,
        deleteSource: true,
      );
    } on PlatformException catch (e) {
      _toast(e.message ?? e.code, error: true);
    }
  }

  /// Stops the recorder and throws the plaintext file away (used on dispose).
  Future<void> _discardRecording() async {
    try {
      final path = await _audioChannel.invokeMethod<String>('stopRecording');
      if (path != null) await _deleteQuiet(File(path));
    } catch (_) {}
  }

  // ───────────────────────── preview / playback ─────────────────────────

  Future<Uint8List?> _decrypt(Attachment att) async {
    try {
      return await ref.read(attachmentServiceProvider).decryptToBytes(
            encryptedFilePath: att.encryptedFilePath,
            entityType: att.entityType,
            entityId: att.entityId,
            fileType: AttachmentType.fromDb(att.fileType),
            expectedSha256: att.sha256Checksum,
          );
    } catch (_) {
      _toast(
        context.tr(
          'Could not open this file. It may be damaged.',
          'यह फ़ाइल खुल नहीं सकी। हो सकता है यह ख़राब हो।',
        ),
        error: true,
      );
      return null;
    }
  }

  Future<void> _previewAttachment(Attachment att) async {
    if (_busy || _recording) return;
    final type = AttachmentType.fromDb(att.fileType);

    if (type == AttachmentType.audio) {
      await _toggleAudioPlayback(att);
      return;
    }

    setState(() => _busy = true);
    try {
      final bytes = await _decrypt(att);
      if (bytes == null || !mounted) return;
      if (type == AttachmentType.photo || type == AttachmentType.signature) {
        await _showImageViewer(
          bytes,
          whiteBackground: type == AttachmentType.signature,
        );
      } else {
        await _openExternally(att, bytes);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleAudioPlayback(Attachment att) async {
    try {
      if (_playingId == att.id) {
        await _audioPlayer.stop();
        if (mounted) setState(() => _playingId = null);
        return;
      }
      final bytes = await _decrypt(att);
      if (bytes == null || !mounted) return;
      await _audioPlayer.stop();
      await _audioPlayer.play(BytesSource(bytes));
      if (mounted) setState(() => _playingId = att.id);
    } catch (e) {
      _toast(e.toString(), error: true);
    }
  }

  Future<void> _showImageViewer(
    Uint8List bytes, {
    required bool whiteBackground,
  }) {
    final bg = whiteBackground ? Colors.white : Colors.black;
    final fg = whiteBackground ? Colors.black : Colors.white;
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: bg,
        child: Stack(
          children: [
            Positioned.fill(
              child: InteractiveViewer(
                minScale: 0.8,
                maxScale: 5,
                child: Center(
                  child: Image.memory(
                    bytes,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: IconButton(
                  tooltip: ctx.tr('Close', 'बंद करें'),
                  icon: Icon(Icons.close, color: fg),
                  onPressed: () => Navigator.of(ctx).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// PDFs and videos: decrypt into a short-lived cache file and hand it to
  /// the phone's own viewer. The folder is wiped the next time this section
  /// is created.
  Future<void> _openExternally(Attachment att, Uint8List bytes) async {
    File? out;
    try {
      final tmp = await getTemporaryDirectory();
      final dir = Directory(p.join(tmp.path, _viewCacheDir));
      await dir.create(recursive: true);
      out = File(p.join(
        dir.path,
        '${DateTime.now().millisecondsSinceEpoch}_${p.basename(att.originalFileName)}',
      ));
      await out.writeAsBytes(bytes, flush: true);
      final result = await OpenFilex.open(out.path, type: att.mimeType);
      if (result.type != ResultType.done) {
        _toast(
          context.tr('No app found to open this file.',
              'इस फ़ाइल को खोलने वाला कोई ऐप नहीं मिला।'),
          error: true,
        );
        await _deleteQuiet(out);
      }
    } catch (e) {
      _toast(e.toString(), error: true);
      if (out != null) await _deleteQuiet(out);
    }
  }

  // ───────────────────────── delete ─────────────────────────

  Future<void> _deleteAttachment(Attachment att) async {
    final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(ctx.tr('Delete attachment?', 'अटैचमेंट हटाएँ?')),
            content: Text(att.originalFileName),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(AppLocalizations.of(ctx).cancelBtn),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: SaakhColors.dangerRed),
                onPressed: () => Navigator.of(ctx).pop(true),
                child: Text(ctx.tr('Delete', 'हटाएँ')),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok || !mounted) return;

    try {
      if (_playingId == att.id) {
        await _audioPlayer.stop();
        if (mounted) setState(() => _playingId = null);
      }
      final db = await ref.read(appDatabaseProvider.future);
      await db.deleteAttachment(att.id);
      try {
        await ref
            .read(attachmentServiceProvider)
            .deleteEncryptedFile(att.encryptedFilePath);
      } catch (_) {}
      HapticFeedback.lightImpact();
    } catch (_) {
      _toast(context.tr('Could not delete.', 'हटाया नहीं जा सका।'),
          error: true);
    }
  }

  // ───────────────────────── UI ─────────────────────────

  Widget _recordingBanner() {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: SaakhColors.dangerRed.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border:
            Border.all(color: SaakhColors.dangerRed.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: [
          const Icon(Icons.fiber_manual_record,
              size: 14, color: SaakhColors.dangerRed),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${context.tr('Recording', 'रिकॉर्ड हो रहा है')}  '
              '${_fmtClock(_recSeconds)} / ${_fmtClock(_maxRecordSeconds)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          IconButton(
            tooltip: AppLocalizations.of(context).stopRecording,
            icon: const Icon(Icons.stop_circle, color: SaakhColors.dangerRed),
            onPressed: _stopRecording,
          ),
        ],
      ),
    );
  }

  Widget _tile(Attachment att) {
    final isAudio = att.fileType == 'audio';
    final playing = _playingId == att.id;
    return ListTile(
      key: ValueKey(att.id),
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: SaakhColors.accentTeal.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(
          isAudio
              ? (playing ? Icons.stop_rounded : Icons.play_arrow_rounded)
              : _iconForType(att.fileType),
          color: SaakhColors.accentTeal,
        ),
      ),
      title: Text(
        att.originalFileName,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        '${_typeLabel(att.fileType)} • ${_fmtSize(att.sizeBytes)} • AES-256',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      onTap: () => _previewAttachment(att),
      trailing: IconButton(
        tooltip: context.tr('Delete', 'हटाएँ'),
        icon: const Icon(Icons.delete_outline, size: 22),
        onPressed: (_busy || _recording) ? null : () => _deleteAttachment(att),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final itemsAsync = ref.watch(
      attachmentsForEntityProvider((widget.entityType, widget.entityId)),
    );
    final theme = Theme.of(context);
    final locked = _busy || _recording;

    return GlassCard(
      lowRamMode: prefs.lowRamMode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lock_outline,
                  size: 18, color: SaakhColors.accentTeal),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.attachmentsTitle,
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              if (_busy)
                const SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            context.tr(
              'Everything is encrypted on this phone with AES-256.',
              'सब कुछ इसी फ़ोन पर AES-256 से एन्क्रिप्ट होकर रखा जाता है।',
            ),
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          if (_recording) _recordingBanner(),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.photo_outlined, size: 18),
                label: Text(l10n.attachPhoto),
                onPressed: locked ? null : () => _addPhotoOrVideo(isVideo: false),
              ),
              ActionChip(
                avatar: const Icon(Icons.videocam_outlined, size: 18),
                label: Text(l10n.attachVideo),
                onPressed: locked ? null : () => _addPhotoOrVideo(isVideo: true),
              ),
              ActionChip(
                avatar: const Icon(Icons.description_outlined, size: 18),
                label: Text(l10n.attachDocument),
                onPressed: locked ? null : _addDocument,
              ),
              ActionChip(
                avatar: Icon(
                  _recording ? Icons.stop_circle : Icons.mic_none_outlined,
                  size: 18,
                  color: _recording ? SaakhColors.dangerRed : null,
                ),
                label: Text(_recording ? l10n.stopRecording : l10n.attachAudio),
                onPressed: _busy
                    ? null
                    : (_recording ? _stopRecording : _startRecording),
              ),
              ActionChip(
                avatar: const Icon(Icons.draw_outlined, size: 18),
                label: Text(l10n.attachSignature),
                onPressed: locked ? null : _addSignature,
              ),
            ],
          ),
          const SizedBox(height: 12),
          itemsAsync.when(
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: LinearProgressIndicator(minHeight: 2),
            ),
            error: (_, __) => Text(
              context.tr('Could not load attachments.',
                  'अटैचमेंट लोड नहीं हो सके।'),
              style: theme.textTheme.bodySmall,
            ),
            data: (items) {
              if (items.isEmpty) {
                return Text(
                  l10n.emptyAttachmentsHint,
                  style: theme.textTheme.bodySmall,
                );
              }
              return Column(children: [for (final att in items) _tile(att)]);
            },
          ),
        ],
      ),
    );
  }
}
