import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/database/app_database.dart';
import '../../core/security/app_providers.dart';
import '../../core/theme/app_theme.dart';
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
  static const MethodChannel _audioChannel = MethodChannel('com.saakhbahi.app/audio');
  final ImagePicker _picker = ImagePicker();
  final AudioPlayer _audioPlayer = AudioPlayer();
  bool _recording = false;
  bool _busy = false;

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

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

  Future<void> _addPhotoOrVideo({required bool isVideo}) async {
    if (!await _confirmConsentIfRequired()) return;
    final picked = isVideo
        ? await _picker.pickVideo(
            source: ImageSource.gallery,
            maxDuration: const Duration(minutes: 2),
          )
        : await _picker.pickImage(
            source: ImageSource.gallery,
            imageQuality: 85,
          );
    if (picked == null) return;

    await _encryptAndSaveFile(
      File(picked.path),
      fileType: isVideo ? AttachmentType.video : AttachmentType.photo,
      mimeType: isVideo ? 'video/mp4' : 'image/jpeg',
    );
  }

  Future<void> _addDocument() async {
    if (!await _confirmConsentIfRequired()) return;
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png'],
    );
    final path = (result?.isNotEmpty ?? false) ? result!.first.path : null;
    if (path == null) return;

    final ext = p.extension(path).toLowerCase();
    final mime = ext == '.pdf' ? 'application/pdf' : 'image/jpeg';
    await _encryptAndSaveFile(
      File(path),
      fileType: AttachmentType.document,
      mimeType: mime,
    );
  }

  Future<void> _addSignature() async {
    final pngBytes = await SignaturePadDialog.show(context);
    if (pngBytes == null) return;

    setState(() => _busy = true);
    try {
      final service = ref.read(attachmentServiceProvider);
      final meta = await service.encryptAndStoreBytes(
        plaintextBytes: pngBytes,
        entityType: widget.entityType,
        entityId: widget.entityId,
        fileType: AttachmentType.signature,
        originalFileName: 'signature_${DateTime.now().millisecondsSinceEpoch}.png',
        mimeType: 'image/png',
      );
      final db = await ref.read(appDatabaseProvider.future);
      await db.createAttachment(
        AttachmentsCompanion.insert(
          entityType: widget.entityType,
          entityId: widget.entityId,
          fileType: AttachmentType.signature.dbValue,
          encryptedFilePath: meta.encryptedFilePath,
          originalFileName: meta.originalFileName,
          mimeType: meta.mimeType,
          sizeBytes: meta.sizeBytes,
          sha256Checksum: meta.sha256Checksum,
          consentGiven: const Value(true),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleAudioRecording() async {
    if (_recording) {
      final recordedPath =
          await _audioChannel.invokeMethod<String>('stopRecording');
      setState(() => _recording = false);
      if (recordedPath != null && await File(recordedPath).exists()) {
        await _encryptAndSaveFile(
          File(recordedPath),
          fileType: AttachmentType.audio,
          mimeType: 'audio/mp4',
          deleteSource: true,
        );
      }
      return;
    }

    try {
      final tmp = await getTemporaryDirectory();
      final outPath = p.join(
        tmp.path,
        'voice_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );
      await _audioChannel.invokeMethod<bool>('startRecording', {
        'outputPath': outPath,
      });
      setState(() => _recording = true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _encryptAndSaveFile(
    File file, {
    required AttachmentType fileType,
    required String mimeType,
    bool deleteSource = false,
  }) async {
    setState(() => _busy = true);
    try {
      final service = ref.read(attachmentServiceProvider);
      final meta = await service.encryptAndStoreFile(
        sourceFile: file,
        entityType: widget.entityType,
        entityId: widget.entityId,
        fileType: fileType,
        mimeType: mimeType,
        deleteSourceAfterEncrypt: deleteSource,
      );
      final db = await ref.read(appDatabaseProvider.future);
      await db.createAttachment(
        AttachmentsCompanion.insert(
          entityType: widget.entityType,
          entityId: widget.entityId,
          fileType: fileType.dbValue,
          encryptedFilePath: meta.encryptedFilePath,
          originalFileName: meta.originalFileName,
          mimeType: meta.mimeType,
          sizeBytes: meta.sizeBytes,
          sha256Checksum: meta.sha256Checksum,
          consentGiven: const Value(true),
        ),
      );
    } on AttachmentSizeExceededException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _previewAttachment(Attachment att) async {
    final service = ref.read(attachmentServiceProvider);
    final fileType = AttachmentType.fromDb(att.fileType);
    try {
      final bytes = await service.decryptToBytes(
        encryptedFilePath: att.encryptedFilePath,
        entityType: att.entityType,
        entityId: att.entityId,
        fileType: fileType,
        expectedSha256: att.sha256Checksum,
      );
      if (!mounted) return;
      if (fileType == AttachmentType.photo ||
          fileType == AttachmentType.signature) {
        await showDialog<void>(
          context: context,
          builder: (_) => Dialog(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Image.memory(bytes),
            ),
          ),
        );
      } else if (fileType == AttachmentType.audio) {
        await _audioPlayer.play(BytesSource(bytes));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${att.originalFileName} (${(bytes.length / 1024).toStringAsFixed(1)} KB) — AES-256-GCM verified',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final prefs = ref.watch(appPreferencesProvider);
    final dbAsync = ref.watch(appDatabaseProvider);

    return GlassCard(
      lowRamMode: prefs.lowRamMode,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.lock_outline, size: 18, color: SaakhColors.accentTeal),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.attachmentsTitle,
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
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
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.photo_outlined, size: 18),
                label: Text(l10n.attachPhoto),
                onPressed: _busy ? null : () => _addPhotoOrVideo(isVideo: false),
              ),
              ActionChip(
                avatar: const Icon(Icons.videocam_outlined, size: 18),
                label: Text(l10n.attachVideo),
                onPressed: _busy ? null : () => _addPhotoOrVideo(isVideo: true),
              ),
              ActionChip(
                avatar: const Icon(Icons.description_outlined, size: 18),
                label: Text(l10n.attachDocument),
                onPressed: _busy ? null : _addDocument,
              ),
              ActionChip(
                avatar: Icon(
                  _recording ? Icons.stop_circle : Icons.mic_none_outlined,
                  size: 18,
                  color: _recording ? SaakhColors.dangerRed : null,
                ),
                label: Text(_recording ? l10n.stopRecording : l10n.attachAudio),
                onPressed: _busy ? null : _toggleAudioRecording,
              ),
              ActionChip(
                avatar: const Icon(Icons.draw_outlined, size: 18),
                label: Text(l10n.attachSignature),
                onPressed: _busy ? null : _addSignature,
              ),
            ],
          ),
          const SizedBox(height: 12),
          dbAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, __) => const SizedBox.shrink(),
            data: (db) => StreamBuilder<List<Attachment>>(
              stream: db.watchAttachmentsForEntity(
                widget.entityType,
                widget.entityId,
              ),
              builder: (context, snapshot) {
                final items = snapshot.data ?? const <Attachment>[];
                if (items.isEmpty) {
                  return Text(
                    l10n.emptyAttachmentsHint,
                    style: Theme.of(context).textTheme.bodySmall,
                  );
                }
                return Column(
                  children: items.map((att) {
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(_iconForType(att.fileType),
                          color: SaakhColors.accentTeal),
                      title: Text(att.originalFileName),
                      subtitle: Text(
                        '${att.fileType.toUpperCase()} • ${(att.sizeBytes / 1024).toStringAsFixed(1)} KB • AES-256',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      onTap: () => _previewAttachment(att),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 20),
                        onPressed: () async {
                          await ref
                              .read(attachmentServiceProvider)
                              .deleteEncryptedFile(att.encryptedFilePath);
                          await db.deleteAttachment(att.id);
                        },
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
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
}
