import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart' show Value;

import '../../core/database/app_database.dart';
import '../../core/security/crypto_service.dart';
import 'peer_identity_service.dart';

class SbahiInvalidSignatureException implements Exception {
  final String message;
  const SbahiInvalidSignatureException([
    this.message = 'Signature verification failed — file may be forged or tampered.',
  ]);
  @override
  String toString() => message;
}

class SbahiDuplicateImportException implements Exception {
  final String message;
  const SbahiDuplicateImportException([
    this.message = 'This .sbahi file has already been imported.',
  ]);
  @override
  String toString() => message;
}

class SbahiUnknownPeerException implements Exception {
  final String message;
  const SbahiUnknownPeerException([
    this.message = 'Sender is not a connected peer. Scan their QR code first.',
  ]);
  @override
  String toString() => message;
}

/// Strictly allowlisted accounting payload for .sbahi sharing.
/// NEVER contains privateNotes, detailedProfileJson (पूरी कुंडली), or unrelated entries.
class SharedLoanEntryPayload {
  final String senderName;
  final String direction; // Sender's direction ('given' or 'taken')
  final int principalPaise;
  final DateTime transactionDate;
  final String? reason;
  final String interestMode;
  final String interestType;
  final int interestRateBps;
  final String timeCalcMode;
  final DateTime? dueDate;
  final String paymentMode;
  final String? noteForPeer;

  const SharedLoanEntryPayload({
    required this.senderName,
    required this.direction,
    required this.principalPaise,
    required this.transactionDate,
    this.reason,
    required this.interestMode,
    required this.interestType,
    required this.interestRateBps,
    required this.timeCalcMode,
    this.dueDate,
    required this.paymentMode,
    this.noteForPeer,
  });

  Map<String, dynamic> toJson() => {
        'v': 1,
        'senderName': senderName,
        'direction': direction,
        'principalPaise': principalPaise,
        'transactionDate': transactionDate.toUtc().toIso8601String(),
        'reason': reason,
        'interestMode': interestMode,
        'interestType': interestType,
        'interestRateBps': interestRateBps,
        'timeCalcMode': timeCalcMode,
        'dueDate': dueDate?.toUtc().toIso8601String(),
        'paymentMode': paymentMode,
        'noteForPeer': noteForPeer,
      };

  static SharedLoanEntryPayload fromJson(Map<String, dynamic> map) {
    return SharedLoanEntryPayload(
      senderName: map['senderName'] as String,
      direction: map['direction'] as String,
      principalPaise: map['principalPaise'] as int,
      transactionDate: DateTime.parse(map['transactionDate'] as String).toLocal(),
      reason: map['reason'] as String?,
      interestMode: map['interestMode'] as String,
      interestType: map['interestType'] as String,
      interestRateBps: map['interestRateBps'] as int,
      timeCalcMode: map['timeCalcMode'] as String,
      dueDate: map['dueDate'] != null
          ? DateTime.parse(map['dueDate'] as String).toLocal()
          : null,
      paymentMode: map['paymentMode'] as String,
      noteForPeer: map['noteForPeer'] as String?,
    );
  }
}

/// Serverless end-to-end encrypted & signed `.sbahi` sharing engine.
///
/// Wire format:
/// `[4B magic "SBAH" | 4B headerLen | UTF-8 header JSON | 4B cipherLen | AES-256-GCM blob | 64B Ed25519 signature]`
class SbahiSyncService {
  static const List<int> _magic = [0x53, 0x42, 0x41, 0x48]; // "SBAH"

  final PeerIdentityService _identityService;
  final CryptoService _crypto;
  final X25519 _x25519 = X25519();
  final Ed25519 _ed25519 = Ed25519();

  SbahiSyncService({
    required PeerIdentityService identityService,
    CryptoService? crypto,
  })  : _identityService = identityService,
        _crypto = crypto ?? CryptoService();

  /// Encrypts and signs a single allowlisted entry for [recipientPeer] into a `.sbahi` file.
  Future<Uint8List> createSignedSbahiBytes({
    required SharedLoanEntryPayload payload,
    required Uint8List recipientX25519PublicKey,
  }) async {
    final myKeys = await _identityService.getOrCreateDeviceKeys();

    final sharedSecret = await _x25519.sharedSecretKey(
      keyPair: myKeys.x25519KeyPair,
      remotePublicKey: SimplePublicKey(
        recipientX25519PublicKey,
        type: KeyPairType.x25519,
      ),
    );

    final salt = _crypto.randomBytes(16);
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final derivedKey = await hkdf.deriveKey(
      secretKey: sharedSecret,
      nonce: salt,
      info: utf8.encode('saakhbahi-sbahi-v1'),
    );
    final keyBytes = Uint8List.fromList(await derivedKey.extractBytes());

    final headerMap = {
      'v': 1,
      'senderEdPub': base64Encode(myKeys.ed25519KeyPair.publicKey.bytes),
      'senderXPub': base64Encode(myKeys.x25519KeyPair.publicKey.bytes),
      'salt': base64Encode(salt),
      'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
    };
    final headerBytes = Uint8List.fromList(utf8.encode(jsonEncode(headerMap)));

    final plaintext = Uint8List.fromList(utf8.encode(jsonEncode(payload.toJson())));
    final cipherBlob = await _crypto.encryptAes256Gcm(
      plaintext: plaintext,
      keyBytes: keyBytes,
      aad: headerBytes,
    );

    // Sign headerBytes || cipherBlob with Sender's Ed25519 private key
    final signInput = BytesBuilder(copy: false)
      ..add(headerBytes)
      ..add(cipherBlob);
    final signature = await _ed25519.sign(
      signInput.toBytes(),
      keyPair: myKeys.ed25519KeyPair,
    );

    final hLen = ByteData(4)..setUint32(0, headerBytes.length, Endian.big);
    final cLen = ByteData(4)..setUint32(0, cipherBlob.length, Endian.big);

    final out = BytesBuilder(copy: false)
      ..add(_magic)
      ..add(hLen.buffer.asUint8List())
      ..add(headerBytes)
      ..add(cLen.buffer.asUint8List())
      ..add(cipherBlob)
      ..add(signature.bytes);
    return out.toBytes();
  }

  /// Verifies signature, checks replay/duplicate hash, decrypts `.sbahi` bytes,
  /// and queues the incoming entry in `messages` as `pending` (NEVER auto-imports into `loans`).
  Future<int> importSbahiFile({
    required AppDatabase db,
    required Uint8List sbahiBytes,
  }) async {
    final fileDigest = await Sha256().hash(sbahiBytes);
    final fileHashHex =
        CryptoService.bytesToHex(Uint8List.fromList(fileDigest.bytes));

    if (await db.hasImportedFileHash(fileHashHex)) {
      throw const SbahiDuplicateImportException();
    }

    if (sbahiBytes.length < 16 + 64) {
      throw const FormatException('Invalid or truncated .sbahi file.');
    }
    for (int i = 0; i < 4; i++) {
      if (sbahiBytes[i] != _magic[i]) {
        throw const FormatException('Not a valid .sbahi file.');
      }
    }

    final headerLen =
        ByteData.sublistView(sbahiBytes, 4, 8).getUint32(0, Endian.big);
    final headerEnd = 8 + headerLen;
    if (headerLen <= 0 || headerEnd + 4 + 64 > sbahiBytes.length) {
      throw const FormatException('Corrupted .sbahi header.');
    }
    final headerBytes = sbahiBytes.sublist(8, headerEnd);

    final cipherLen = ByteData.sublistView(sbahiBytes, headerEnd, headerEnd + 4)
        .getUint32(0, Endian.big);
    final cipherStart = headerEnd + 4;
    final cipherEnd = cipherStart + cipherLen;
    if (cipherLen <= 0 || cipherEnd + 64 != sbahiBytes.length) {
      throw const FormatException('Corrupted .sbahi ciphertext or signature.');
    }
    final cipherBlob = sbahiBytes.sublist(cipherStart, cipherEnd);
    final sigBytes = sbahiBytes.sublist(cipherEnd);

    final headerMap =
        jsonDecode(utf8.decode(headerBytes)) as Map<String, dynamic>;
    final senderEdB64 = headerMap['senderEdPub'] as String;
    final senderXPub = base64Decode(headerMap['senderXPub'] as String);
    final salt = base64Decode(headerMap['salt'] as String);

    final peer = await db.findPeerByEd25519Key(senderEdB64);
    if (peer == null) {
      throw const SbahiUnknownPeerException();
    }

    // 1. Verify Ed25519 signature BEFORE decryption
    final signInput = BytesBuilder(copy: false)
      ..add(headerBytes)
      ..add(cipherBlob);
    final validSig = await _ed25519.verify(
      signInput.toBytes(),
      signature: Signature(
        sigBytes,
        publicKey: SimplePublicKey(
          base64Decode(peer.publicKeyEd25519),
          type: KeyPairType.ed25519,
        ),
      ),
    );
    if (!validSig) {
      throw const SbahiInvalidSignatureException();
    }

    // 2. Decrypt via X25519 + HKDF-SHA256 + AES-256-GCM
    final myKeys = await _identityService.getOrCreateDeviceKeys();
    final sharedSecret = await _x25519.sharedSecretKey(
      keyPair: myKeys.x25519KeyPair,
      remotePublicKey: SimplePublicKey(senderXPub, type: KeyPairType.x25519),
    );
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final derivedKey = await hkdf.deriveKey(
      secretKey: sharedSecret,
      nonce: salt,
      info: utf8.encode('saakhbahi-sbahi-v1'),
    );
    final keyBytes = Uint8List.fromList(await derivedKey.extractBytes());

    final plaintext = await _crypto.decryptAes256Gcm(
      encryptedBlob: cipherBlob,
      keyBytes: keyBytes,
      aad: headerBytes,
    );

    // Validate JSON structure
    final payloadJson = utf8.decode(plaintext);
    SharedLoanEntryPayload.fromJson(
      jsonDecode(payloadJson) as Map<String, dynamic>,
    );

    // 3. Queue as PENDING for user's explicit Accept or Reject
    return db.queueIncomingMessage(
      peerId: peer.id,
      payloadJson: payloadJson,
      importedFileHash: fileHashHex,
    );
  }

  /// Accepts a pending `.sbahi` entry and writes it into the recipient's ledger
  /// with direction inverted (sender's 'given' becomes recipient's 'taken').
  Future<int> acceptIncomingEntry({
    required AppDatabase db,
    required Message message,
    required Peer peer,
  }) async {
    final payload = SharedLoanEntryPayload.fromJson(
      jsonDecode(message.payloadJson) as Map<String, dynamic>,
    );
    final recipientDirection =
        payload.direction == 'given' ? 'taken' : 'given';

    return db.transaction(() async {
      // Find or create matching Person account for this peer
      final existingPersons = await db.watchActivePersons().first;
      int personId;
      final match = existingPersons
          .where((p) => p.name.toLowerCase() == peer.displayName.toLowerCase())
          .firstOrNull;
      if (match != null) {
        personId = match.id;
      } else {
        personId = await db.createPerson(
          PersonsCompanion.insert(name: peer.displayName),
        );
      }

      final loanId = await db.createLoan(
        LoansCompanion.insert(
          personId: personId,
          direction: recipientDirection,
          principalPaise: payload.principalPaise,
          transactionDate: payload.transactionDate,
          reason: Value(payload.reason),
          interestMode: Value(payload.interestMode),
          interestType: Value(payload.interestType),
          interestRateBps: Value(payload.interestRateBps),
          timeCalcMode: Value(payload.timeCalcMode),
          dueDate: Value(payload.dueDate),
          paymentMode: Value(payload.paymentMode),
        ),
      );

      await db.updateMessageStatus(message.id, 'accepted');
      return loanId;
    });
  }

  Future<void> rejectIncomingEntry({
    required AppDatabase db,
    required int messageId,
  }) async {
    await db.updateMessageStatus(messageId, 'rejected');
  }
}
