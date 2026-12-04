import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';

/// Local-first Encrypted Backup & Sync Service (Phase 6).
/// Pure-Dart PBKDF2-HMAC-SHA256 + ChaCha20 + HMAC-SHA256 (Encrypt-then-MAC).
class BackupService {
  static const String _magicHeader = 'RFENCv1:';
  static const int _pbkdf2Iterations = 100000;

  static Uint8List _randomBytes(int length) {
    final rng = Random.secure();
    return Uint8List.fromList(List<int>.generate(length, (_) => rng.nextInt(256)));
  }

  static int _rotr32(int x, int n) => ((x & 0xFFFFFFFF) >>> n) | ((x << (32 - n)) & 0xFFFFFFFF);
  static int _rotl32(int x, int n) => ((x << n) & 0xFFFFFFFF) | ((x & 0xFFFFFFFF) >>> (32 - n));

  static const List<int> _sha256K = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  static Uint8List _sha256(List<int> input) {
    final h = [
      0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
      0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
    ];
    final bitLen = input.length * 8;
    final padLen = ((input.length + 8) ~/ 64 + 1) * 64;
    final padded = Uint8List(padLen)..setAll(0, input);
    padded[input.length] = 0x80;
    final bd = ByteData.sublistView(padded);
    bd.setUint64(padLen - 8, bitLen, Endian.big);

    final w = Uint32List(64);
    for (var offset = 0; offset < padLen; offset += 64) {
      for (var i = 0; i < 16; i++) {
        w[i] = bd.getUint32(offset + i * 4, Endian.big);
      }
      for (var i = 16; i < 64; i++) {
        final s0 = _rotr32(w[i - 15], 7) ^ _rotr32(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 = _rotr32(w[i - 2], 17) ^ _rotr32(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xFFFFFFFF;
      }
      var a = h[0], b = h[1], c = h[2], d = h[3], e = h[4], f = h[5], g = h[6], hh = h[7];
      for (var i = 0; i < 64; i++) {
        final s1 = _rotr32(e, 6) ^ _rotr32(e, 11) ^ _rotr32(e, 25);
        final ch = (e & f) ^ ((~e & 0xFFFFFFFF) & g);
        final temp1 = (hh + s1 + ch + _sha256K[i] + w[i]) & 0xFFFFFFFF;
        final s0 = _rotr32(a, 2) ^ _rotr32(a, 13) ^ _rotr32(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xFFFFFFFF;
        hh = g; g = f; f = e; e = (d + temp1) & 0xFFFFFFFF;
        d = c; c = b; b = a; a = (temp1 + temp2) & 0xFFFFFFFF;
      }
      h[0] = (h[0] + a) & 0xFFFFFFFF; h[1] = (h[1] + b) & 0xFFFFFFFF;
      h[2] = (h[2] + c) & 0xFFFFFFFF; h[3] = (h[3] + d) & 0xFFFFFFFF;
      h[4] = (h[4] + e) & 0xFFFFFFFF; h[5] = (h[5] + f) & 0xFFFFFFFF;
      h[6] = (h[6] + g) & 0xFFFFFFFF; h[7] = (h[7] + hh) & 0xFFFFFFFF;
    }

    final out = Uint8List(32);
    final outBd = ByteData.sublistView(out);
    for (var i = 0; i < 8; i++) {
      outBd.setUint32(i * 4, h[i], Endian.big);
    }
    return out;
  }

  static Uint8List _hmacSha256(List<int> key, List<int> data) {
    final k = key.length > 64 ? _sha256(key) : key;
    final kPad = Uint8List(64)..setAll(0, k);
    final iPad = Uint8List(64 + data.length);
    final oPad = Uint8List(64 + 32);
    for (var i = 0; i < 64; i++) {
      iPad[i] = kPad[i] ^ 0x36;
      oPad[i] = kPad[i] ^ 0x5c;
    }
    iPad.setAll(64, data);
    oPad.setAll(64, _sha256(iPad));
    return _sha256(oPad);
  }

  static Uint8List _pbkdf2Sha256(String passphrase, List<int> salt, int iterations, int dkLen) {
    final passBytes = utf8.encode(passphrase);
    final out = Uint8List(dkLen);
    var blocks = (dkLen + 31) ~/ 32;
    for (var block = 1; block <= blocks; block++) {
      final saltBlock = Uint8List(salt.length + 4)..setAll(0, salt);
      ByteData.sublistView(saltBlock).setUint32(salt.length, block, Endian.big);
      var u = _hmacSha256(passBytes, saltBlock);
      final t = Uint8List.fromList(u);
      for (var i = 1; i < iterations; i++) {
        u = _hmacSha256(passBytes, u);
        for (var j = 0; j < 32; j++) {
          t[j] ^= u[j];
        }
      }
      final offset = (block - 1) * 32;
      final copyLen = min(32, dkLen - offset);
      out.setRange(offset, offset + copyLen, t);
    }
    return out;
  }

  static void _qr(Uint32List s, int a, int b, int c, int d) {
    s[a] = (s[a] + s[b]) & 0xFFFFFFFF; s[d] = _rotl32(s[d] ^ s[a], 16);
    s[c] = (s[c] + s[d]) & 0xFFFFFFFF; s[b] = _rotl32(s[b] ^ s[c], 12);
    s[a] = (s[a] + s[b]) & 0xFFFFFFFF; s[d] = _rotl32(s[d] ^ s[a], 8);
    s[c] = (s[c] + s[d]) & 0xFFFFFFFF; s[b] = _rotl32(s[b] ^ s[c], 7);
  }

  static Uint8List _chacha20Xor(Uint8List key32, Uint8List nonce12, List<int> input) {
    final out = Uint8List(input.length);
    final keyBd = ByteData.sublistView(key32);
    final nonceBd = ByteData.sublistView(nonce12);
    final state = Uint32List(16);
    final work = Uint32List(16);
    final blockBytes = Uint8List(64);
    final blockBd = ByteData.sublistView(blockBytes);

    for (var offset = 0; offset < input.length; offset += 64) {
      final counter = offset ~/ 64;
      state[0] = 0x61707865; state[1] = 0x3320646e;
      state[2] = 0x79622d32; state[3] = 0x6b206574;
      for (var i = 0; i < 8; i++) {
        state[4 + i] = keyBd.getUint32(i * 4, Endian.little);
      }
      state[12] = counter;
      for (var i = 0; i < 3; i++) {
        state[13 + i] = nonceBd.getUint32(i * 4, Endian.little);
      }
      work.setAll(0, state);
      for (var i = 0; i < 10; i++) {
        _qr(work, 0, 4, 8, 12); _qr(work, 1, 5, 9, 13);
        _qr(work, 2, 6, 10, 14); _qr(work, 3, 7, 11, 15);
        _qr(work, 0, 5, 10, 15); _qr(work, 1, 6, 11, 12);
        _qr(work, 2, 7, 8, 13); _qr(work, 3, 4, 9, 14);
      }
      for (var i = 0; i < 16; i++) {
        blockBd.setUint32(i * 4, (work[i] + state[i]) & 0xFFFFFFFF, Endian.little);
      }
      final chunk = min(64, input.length - offset);
      for (var i = 0; i < chunk; i++) {
        out[offset + i] = input[offset + i] ^ blockBytes[i];
      }
    }
    return out;
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  /// Exports current settings, protected apps, and stats into an encrypted string.
  static Future<String> createEncryptedBackup(String passphrase) async {
    final prefs = await SharedPreferences.getInstance();
    final allKeys = prefs.getKeys();
    final Map<String, dynamic> data = {};

    for (final key in allKeys) {
      final val = prefs.get(key);
      if (val != null) {
        data[key] = val;
      }
    }

    final payload = jsonEncode({
      'version': 1,
      'createdAt': DateTime.now().toIso8601String(),
      'payload': data,
    });

    final payloadBytes = utf8.encode(payload);
    final salt = _randomBytes(16);
    final nonce = _randomBytes(12);
    final derived = _pbkdf2Sha256(passphrase, salt, _pbkdf2Iterations, 64);
    final encKey = Uint8List.sublistView(derived, 0, 32);
    final macKey = Uint8List.sublistView(derived, 32, 64);

    final cipherBytes = _chacha20Xor(encKey, nonce, payloadBytes);
    final macInput = Uint8List(salt.length + nonce.length + cipherBytes.length)
      ..setAll(0, salt)
      ..setAll(salt.length, nonce)
      ..setAll(salt.length + nonce.length, cipherBytes);
    final tag = _hmacSha256(macKey, macInput);

    final combined = {
      'v': 2,
      'salt': base64Encode(salt),
      'nonce': base64Encode(nonce),
      'tag': base64Encode(tag),
      'body': base64Encode(cipherBytes),
    };

    return '$_magicHeader${base64Encode(utf8.encode(jsonEncode(combined)))}';
  }

  /// Restores settings and state from an encrypted backup string.
  /// Returns true if successful, false if corrupted or wrong passphrase.
  static Future<bool> restoreFromBackup(
    String backupStr,
    String passphrase,
  ) async {
    try {
      if (!backupStr.startsWith(_magicHeader)) return false;
      final rawBase64 = backupStr.substring(_magicHeader.length);
      final jsonStr = utf8.decode(base64Decode(rawBase64));
      final combined = jsonDecode(jsonStr);
      if (combined is! Map<String, dynamic>) return false;

      final salt = base64Decode(combined['salt'] as String);
      final nonce = base64Decode(combined['nonce'] as String);
      final expectedTag = base64Decode(combined['tag'] as String);
      final cipherBytes = base64Decode(combined['body'] as String);
      if (salt.length != 16 || nonce.length != 12 || expectedTag.length != 32) {
        return false;
      }

      final derived = _pbkdf2Sha256(passphrase, salt, _pbkdf2Iterations, 64);
      final encKey = Uint8List.sublistView(derived, 0, 32);
      final macKey = Uint8List.sublistView(derived, 32, 64);

      final macInput = Uint8List(salt.length + nonce.length + cipherBytes.length)
        ..setAll(0, salt)
        ..setAll(salt.length, nonce)
        ..setAll(salt.length + nonce.length, cipherBytes);
      final actualTag = _hmacSha256(macKey, macInput);
      if (!_constantTimeEquals(actualTag, expectedTag)) return false;

      final plainBytes = _chacha20Xor(encKey, nonce, cipherBytes);
      final root = jsonDecode(utf8.decode(plainBytes));
      if (root is! Map<String, dynamic>) return false;
      final rawPayload = root['payload'];
      if (rawPayload is! Map<String, dynamic>) return false;

      // Validate all entries in memory before clearing existing preferences.
      final validated = <String, Object>{};
      for (final entry in rawPayload.entries) {
        final val = entry.value;
        if (val is int || val is bool || val is double || val is String) {
          validated[entry.key] = val;
        } else if (val is List && val.every((e) => e is String)) {
          validated[entry.key] = val.cast<String>();
        } else {
          return false;
        }
      }

      final prefs = await SharedPreferences.getInstance();
      await prefs.clear();
      for (final entry in validated.entries) {
        final val = entry.value;
        if (val is int) {
          await prefs.setInt(entry.key, val);
        } else if (val is bool) {
          await prefs.setBool(entry.key, val);
        } else if (val is double) {
          await prefs.setDouble(entry.key, val);
        } else if (val is String) {
          await prefs.setString(entry.key, val);
        } else if (val is List<String>) {
          await prefs.setStringList(entry.key, val);
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Generates a lightweight cross-device sync payload for focus sessions.
  static String createSyncToken({
    required int focusSecondsRemaining,
    required bool isFocusActive,
  }) {
    final payload = {
      'timestamp': DateTime.now().millisecondsSinceEpoch,
      'remaining': focusSecondsRemaining,
      'active': isFocusActive,
    };
    return base64UrlEncode(utf8.encode(jsonEncode(payload)));
  }
}
