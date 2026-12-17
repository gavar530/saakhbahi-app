import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:saakhbahi/core/database/app_database.dart';
import 'package:saakhbahi/core/security/crypto_service.dart';
import 'package:saakhbahi/core/security/key_manager.dart';
import 'package:saakhbahi/core/security/secure_kv_store.dart';
import 'package:saakhbahi/services/sync/peer_identity_service.dart';
import 'package:saakhbahi/services/sync/sbahi_sync_service.dart';

class _MemStore implements SecureKvStore {
  final Map<String, String> _data = {};
  @override
  Future<void> delete(String key) async => _data.remove(key);
  @override
  Future<String?> read(String key) async => _data[key];
  @override
  Future<void> write(String key, String value) async => _data[key] = value;
}

void main() {
  test('full serverless Alice -> Bob QR + Security Code + .sbahi E2EE + Accept/Replay flow', () async {
    final aliceIdSvc = PeerIdentityService(
      keyManager: KeyManager(store: _MemStore(), pinParams: Argon2Params.fastTest),
    );
    final bobIdSvc = PeerIdentityService(
      keyManager: KeyManager(store: _MemStore(), pinParams: Argon2Params.fastTest),
    );

    final alicePub = await aliceIdSvc.getMyPublicIdentity('Alice');
    final bobPub = await bobIdSvc.getMyPublicIdentity('Bob');

    // 1. QR round-trip & symmetric Security Code verification
    final parsedAlice = DevicePublicIdentity.parseQrPayload(alicePub.toQrPayload());
    expect(parsedAlice.displayName, 'Alice');

    final codeOnAlice = await PeerIdentityService.computeMutualSecurityCode(
      myEdPub: alicePub.ed25519PublicKey,
      peerEdPub: bobPub.ed25519PublicKey,
      myXPub: alicePub.x25519PublicKey,
      peerXPub: bobPub.x25519PublicKey,
    );
    final codeOnBob = await PeerIdentityService.computeMutualSecurityCode(
      myEdPub: bobPub.ed25519PublicKey,
      peerEdPub: alicePub.ed25519PublicKey,
      myXPub: bobPub.x25519PublicKey,
      peerXPub: alicePub.x25519PublicKey,
    );
    expect(codeOnAlice, equals(codeOnBob));

    // 2. Register Alice as a peer in Bob's encrypted DB
    final bobDb = AppDatabase.forTesting();
    addTearDown(bobDb.close);
    await bobDb.upsertPeer(
      displayName: 'Alice',
      publicKeyEd25519: base64Encode(alicePub.ed25519PublicKey),
      publicKeyX25519: base64Encode(alicePub.x25519PublicKey),
      securityCodeFingerprint: codeOnBob,
    );

    // 3. Alice creates encrypted & signed .sbahi file for Bob
    final aliceSync = SbahiSyncService(identityService: aliceIdSvc);
    final bobSync = SbahiSyncService(identityService: bobIdSvc);

    final payload = SharedLoanEntryPayload(
      senderName: 'Alice',
      direction: 'given',
      principalPaise: 500000, // ₹5,000
      transactionDate: DateTime(2026, 12, 10),
      reason: 'Festival Advance',
      interestMode: 'none',
      interestType: 'simple',
      interestRateBps: 0,
      timeCalcMode: 'full_months',
      paymentMode: 'upi',
    );
    // Privacy guarantee: no privateNotes or detailedProfileJson keys exist in payload
    final payloadKeys = payload.toJson().keys;
    expect(payloadKeys, isNot(contains('privateNotes')));
    expect(payloadKeys, isNot(contains('detailedProfileJson')));

    final sbahiBytes = await aliceSync.createSignedSbahiBytes(
      payload: payload,
      recipientX25519PublicKey: bobPub.x25519PublicKey,
    );

    // Plaintext reason must NEVER appear in .sbahi file
    expect(utf8.decode(sbahiBytes, allowMalformed: true), isNot(contains('Festival Advance')));

    // 4. Tampered .sbahi file must fail Ed25519 signature verification
    final tampered = Uint8List.fromList(sbahiBytes);
    tampered[tampered.length - 10] ^= 0xFF;
    await expectLater(
      () => bobSync.importSbahiFile(db: bobDb, sbahiBytes: tampered),
      throwsA(isA<SbahiInvalidSignatureException>()),
    );

    // 5. Valid import queues as PENDING (does NOT auto-insert into Bob's loans!)
    await bobSync.importSbahiFile(db: bobDb, sbahiBytes: sbahiBytes);
    expect(await bobDb.watchActiveLoans().first, isEmpty);
    final pendingMsgs = await bobDb.watchPendingMessages().first;
    expect(pendingMsgs.length, 1);

    // 6. Duplicate import of the exact same .sbahi file is blocked
    await expectLater(
      () => bobSync.importSbahiFile(db: bobDb, sbahiBytes: sbahiBytes),
      throwsA(isA<SbahiDuplicateImportException>()),
    );

    // 7. Bob explicitly accepts -> loan appears in Bob's ledger with flipped direction ('taken')
    final peer = (await bobDb.watchPeers().first).single;
    await bobSync.acceptIncomingEntry(
      db: bobDb,
      message: pendingMsgs.single,
      peer: peer,
    );
    final bobLoans = await bobDb.watchActiveLoans().first;
    expect(bobLoans.length, 1);
    expect(bobLoans.single.direction, 'taken');
    expect(bobLoans.single.principalPaise, 500000);
  });
}
