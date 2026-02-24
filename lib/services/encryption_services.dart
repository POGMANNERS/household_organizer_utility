import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class EncryptionServices {
  static const String _userAuthPrivateKey = "userAuthPrivateKey";
  static const String _userEncPrivateKey = "userEncPrivateKey";
  static final FlutterSecureStorage _storage = const FlutterSecureStorage(aOptions: AndroidOptions(encryptedSharedPreferences: true),);

//AUTHORIZATION KEYPAIR ED25519
  /// Generate a new Ed25519 keypair and store private key securely.
  static Future<void> generateAndStoreAuthKeyPair() async {
    final Ed25519 authAlgorithm = Ed25519();

    // Generate a new key pair
    final SimpleKeyPair keyPair = await authAlgorithm.newKeyPair();

    // Export private key in raw form for storage
    final List<int> privateKeyBytes = await keyPair.extractPrivateKeyBytes();
    final String privateKeyBase64 = base64Encode(privateKeyBytes);

    await _storage.write(key: _userAuthPrivateKey, value: privateKeyBase64);
  }

  /// Load previously stored identity keypair
  static Future<SimpleKeyPair?> loadAuthKeyPair() async {
    final String? privateKeyBase64 = await _storage.read(key: _userAuthPrivateKey);
    if (privateKeyBase64 == null) return null;

    final Ed25519 authAlgorithm = Ed25519();

    final List<int> privateKeyBytes = base64Decode(privateKeyBase64);
    return authAlgorithm.newKeyPairFromSeed(privateKeyBytes);
  }

  /// Get the public key in base64
  static Future<String?> getAuthPublicKeyBase64() async {
    final SimpleKeyPair? keyPair = await loadAuthKeyPair();
    if (keyPair == null) return null;

    final SimplePublicKey publicKey = await keyPair.extractPublicKey();
    return base64Encode(publicKey.bytes);
  }

  static Future<Uint8List> signData(Uint8List data) async
  {
    final SimpleKeyPair? keyPair = await loadAuthKeyPair();
    if (keyPair == null) throw Exception("No auth key pair available");

    final Ed25519 authAlgorithm = Ed25519();
    final Signature signature = await authAlgorithm.sign(data, keyPair: keyPair);
    return Uint8List.fromList(signature.bytes);
  }

  static Future<bool> verifySignature(Uint8List data, String signatureBase64, String authPubKeyBase64) async
  {
    final Ed25519 authAlgorithm = Ed25519();
    final signatureBytes = base64Decode(signatureBase64);
    final SimplePublicKey authPubKey = SimplePublicKey(base64Decode(authPubKeyBase64), type: KeyPairType.ed25519);

    return await authAlgorithm.verify(data, signature: Signature(signatureBytes, publicKey: authPubKey));
  }

//ENCRYPTION KEYPAIR X25519
  static Future<void> generateAndStoreEncKeyPair() async {
    final X25519 encAlgorithm = X25519();

    // Generate a new key pair
    final SimpleKeyPair keyPair = await encAlgorithm.newKeyPair();

    // Export private key in raw form for storage
    final List<int> privateKeyBytes = await keyPair.extractPrivateKeyBytes();
    final String privateKeyBase64 = base64Encode(privateKeyBytes);

    await _storage.write(key: _userEncPrivateKey, value: privateKeyBase64);
  }

  /// Load previously stored identity keypair
  static Future<SimpleKeyPair?> loadEncKeyPair() async {
    final String? privateKeyBase64 = await _storage.read(key: _userEncPrivateKey);
    if (privateKeyBase64 == null) return null;

    final X25519 encAlgorithm = X25519();

    final List<int> privateKeyBytes = base64Decode(privateKeyBase64);
    return encAlgorithm.newKeyPairFromSeed(privateKeyBytes);
  }

  /// Get the public key in base64
  static Future<String?> getEncPublicKeyBase64() async {
    final SimpleKeyPair? keyPair = await loadEncKeyPair();
    if (keyPair == null) return null;

    final SimplePublicKey publicKey = await keyPair.extractPublicKey();
    return base64Encode(publicKey.bytes);
  }

//SESSION KEY DERIVATION X25519
  static Future<SecretKey?> deriveSharedSecret(String remotePublicKeyBase64) async
  {
    final X25519 sessionAlgorithm = X25519();

    final SimpleKeyPair? myKeyPair = await loadEncKeyPair();
    if (myKeyPair == null) return null;

    final Uint8List remotePublicKeyBytes = base64Decode(remotePublicKeyBase64);
    final SimplePublicKey remotePublicKey = SimplePublicKey(remotePublicKeyBytes, type: KeyPairType.x25519);

    return await sessionAlgorithm.sharedSecretKey(keyPair: myKeyPair, remotePublicKey: remotePublicKey);
  }

//SYMMETRIC ENCRYPTION CHACHA20-POLY1305
  static final sessionEncAlgorithm = Chacha20.poly1305Aead();

  static Future<Map<String, String>> encryptWithSharedSecret(SecretKey secretKey, String plainText) async
  {
    final nonce = sessionEncAlgorithm.newNonce();
    final secretBox = await sessionEncAlgorithm.encrypt(utf8.encode(plainText), secretKey: secretKey, nonce: nonce);
    return {
      'nonce': base64Encode(secretBox.nonce),
      'cipherText': base64Encode(secretBox.cipherText),
      'mac': base64Encode(secretBox.mac.bytes)
    };
  }

  static Future<String> decryptWithSharedSecret(SecretKey secretKey, Map<String, String> payload) async
  {
    final nonce = base64Decode(payload['nonce']!);
    final cipherText = base64Decode(payload['cipherText']!);
    final mac = Mac(base64Decode(payload['mac']!));

    final clearBytes = await sessionEncAlgorithm.decrypt(SecretBox(cipherText, nonce: nonce, mac: mac),secretKey: secretKey);
    return utf8.decode(clearBytes);
  }

  static Future<String> generateCertificate(String selfId) async
  {
    final String? authPubKeyBase64 = await getAuthPublicKeyBase64();
    final String? encPubKeyBase64 = await getEncPublicKeyBase64();
    if (authPubKeyBase64 == null || encPubKeyBase64 == null) throw Exception("Key pairs not available for certificate generation.");

    final Map<String, dynamic> certMap = {
      "deviceId": selfId,
      "authPubKey": authPubKeyBase64,
      "encPubKey": encPubKeyBase64,
      "timestamp": DateTime.now().millisecondsSinceEpoch,
    };

    final Uint8List signatureBytes = await signData(utf8.encode(jsonEncode(certMap)));
    certMap["signature"] = base64Encode(signatureBytes);

    return jsonEncode(certMap);
  }

  static Future<bool> verifyCertificate(String certificateJson, String expectedId, String otherAuthPubKeyBase64) async
  {
    final Map<String, dynamic> certMap = jsonDecode(certificateJson);
    final String deviceId = certMap["deviceId"];
    if (deviceId != expectedId) return false;

    final String signatureBase64 = certMap["signature"];
    final Map<String, dynamic> unsignedCertMap = Map<String, dynamic>.from(certMap)..remove("signature");

    if (otherAuthPubKeyBase64.isNotEmpty) {
      return await verifySignature(utf8.encode(jsonEncode(unsignedCertMap)), signatureBase64, otherAuthPubKeyBase64);
    }

    final String remoteAuthPubKeyBase64 = certMap["authPubKey"];
    return await verifySignature(utf8.encode(jsonEncode(unsignedCertMap)), signatureBase64, remoteAuthPubKeyBase64);
  }
}