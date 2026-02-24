import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

import '../models/connection_data_types.dart';
import 'encryption_services.dart';

class ChallengeService
{
  RawDatagramSocket socket;
  final bool includePubKeys;
  int sentChallengeNumber = 0;
  late SecretKey? _sharedSecret;

  Completer<bool>? _userConfirmedChallengeCompleter;

  ChallengeService({required this.socket, required this.includePubKeys});

  SecretKey? getSharedSecret()
  {
    return _sharedSecret;
  }

  Future<void> sendChallenge(PeerData peerData, EncryptionData encryptionData, void Function(int challengeNumber)? onChallengeSent) async
  {
    try
    {
     final random = Random.secure();
     sentChallengeNumber = random.nextInt(9000)+1000;

     final Map<String,dynamic> payloadMap = {
        "type": "challengePayload",
        "from": encryptionData.selfId,
        "to": encryptionData.otherId,
        "name": encryptionData.selfName,
        "groupId": encryptionData.groupId,
        "challenge": sentChallengeNumber,
        "timestamp": DateTime.now().millisecondsSinceEpoch,
      };
      final payloadJson = jsonEncode(payloadMap);

      if (encryptionData.otherEncPubKeyBase64.isEmpty) {
        throw Exception("Other party's public encryption key is not set.");
      }

      _sharedSecret = await EncryptionServices.deriveSharedSecret(encryptionData.otherEncPubKeyBase64);
      if (_sharedSecret == null) {
        throw Exception("Failed to derive shared secret.");
      }
      print("Derived shared secret for challenge sending: $_sharedSecret");

      final encryptedPayload = await EncryptionServices.encryptWithSharedSecret(_sharedSecret!, payloadJson);

      final Uint8List signTarget = utf8.encode(jsonEncode(encryptedPayload));
      final Uint8List signatureBytes = await EncryptionServices.signData(signTarget);
      final signatureBase64 = base64Encode(signatureBytes);

      final Map<String, dynamic> message;
      if (includePubKeys)
      {
        message = {
          "type": "challenge",
          "pubAuthKey": encryptionData.selfAuthPubKeyBase64,
          "pubEncKey": encryptionData.selfEncPubKeyBase64,
          "payload": encryptedPayload,
          "signature": signatureBase64,
        };
      }
      else
      {
        message = {
          "type": "challenge",
          "payload": encryptedPayload,
          "signature": signatureBase64,
        };
      }

      if (includePubKeys && onChallengeSent != null)
      {
        onChallengeSent(sentChallengeNumber);
      }

      socket.send(utf8.encode(jsonEncode(message)), peerData.address, peerData.port);
      print("Sent challenge to ${encryptionData.otherId} at ${peerData.address.address}:${peerData.port} with challenge number $sentChallengeNumber");

      //return sentChallengeNumber;
    }
    catch (e)
    {
      print("Error sending challenge: $e");
      rethrow;
    }
  }

  Future<void> handleChallenge(Map<String, dynamic> message, PeerData peerData, EncryptionData encryptionData, Future<bool> Function(int)? onChallengeReceived) async
  {
    try
    {
      if (!message.containsKey('type') || !message.containsKey('payload') || !message.containsKey('signature')) {
        throw Exception('Invalid challenge message format');
      }

      if (includePubKeys && message.containsKey('pubAuthKey') && message['pubAuthKey'] != "") encryptionData.otherAuthPubKeyBase64 = message['pubAuthKey'] as String;
      if (includePubKeys && message.containsKey('pubEncKey')  && message['pubEncKey'] != "") encryptionData.otherEncPubKeyBase64 = message['pubEncKey'] as String;

      if (encryptionData.otherEncPubKeyBase64.isEmpty) {
        throw Exception('Missing senderEncPubKey; cannot derive shared secret');
      }
      if (encryptionData.otherAuthPubKeyBase64.isEmpty) {
        throw Exception('Missing senderAuthPubKey; cannot verify signature');
      }

      final Map<String, String> encryptedPayload = Map<String, String>.from(message['payload']);
      final String signatureBase64 = message['signature'] as String;

      final Uint8List verifyTarget = utf8.encode(jsonEncode(encryptedPayload));
      final bool isSignatureValid = await EncryptionServices.verifySignature(verifyTarget, signatureBase64, encryptionData.otherAuthPubKeyBase64);
      if (!isSignatureValid) {
        throw Exception('Signature verification failed for challenge');
      }

      _sharedSecret = await EncryptionServices.deriveSharedSecret(encryptionData.otherEncPubKeyBase64);
      if (_sharedSecret == null) {
        throw Exception('Failed to derive shared secret');
      }
      print("Derived shared secret for challenge handling: $_sharedSecret");

      final String decryptedPayloadJson = await EncryptionServices.decryptWithSharedSecret(_sharedSecret!, encryptedPayload);
      final Map<String, dynamic> decryptedPayload = jsonDecode(decryptedPayloadJson);

      if (decryptedPayload['type'] != 'challengePayload') {
        throw Exception('Unexpected payload type: ${decryptedPayload['type']}');
      }

      final String receivedFrom = decryptedPayload['from'] as String;
      if (encryptionData.otherId.isEmpty) encryptionData.otherId = receivedFrom;
      final String receivedTo = decryptedPayload['to'] as String;

      if (receivedTo != encryptionData.selfId) {
        throw Exception('Challenge ($receivedTo) not intended for this recipient (${encryptionData.selfId})');
      }

      if (receivedFrom != encryptionData.otherId) {
        throw Exception('Challenge sender ($receivedFrom) does not match expected otherId (${encryptionData.otherId})');
      }

      encryptionData.otherName = decryptedPayload['name'] as String;
      encryptionData.groupId = decryptedPayload['groupId'] as String;

      final int challengeNumber = decryptedPayload['challenge'] as int;
      print('Received valid challenge number: $challengeNumber from $receivedFrom');

      if (includePubKeys && onChallengeReceived!=null)
      {
        _userConfirmedChallengeCompleter = Completer<bool>();

        Future( () async {
          bool confirmed = await onChallengeReceived(challengeNumber);
          if (confirmed) {
            _userConfirmedChallengeCompleter?.complete(true);
          } else {
            _userConfirmedChallengeCompleter?.complete(false);
          }
        });

        bool? completerResult = await _userConfirmedChallengeCompleter?.future;

        if (completerResult == false) {
          print('User did not confirm challenge');
          throw Exception('User did not confirm challenge');
        }
      }

      await _sendChallengeAck(encryptionData, peerData, challengeNumber);
    }
    catch (e)
    {
      print('Error handling challenge: $e');
      rethrow;
    }
  }

  Future<void> _sendChallengeAck(EncryptionData encryptionData, PeerData peerData, int challengeNumber) async
  {
    try
    {
      final Map<String, dynamic> ackPayload = {
        "type": "challengeAckPayload",
        "from": encryptionData.selfId,
        "to": encryptionData.otherId,
        "name": encryptionData.selfName,
        "challenge": challengeNumber,
        "timestamp": DateTime.now().millisecondsSinceEpoch,
      };

      if(_sharedSecret == null)
      {
        _sharedSecret = await EncryptionServices.deriveSharedSecret(encryptionData.otherEncPubKeyBase64);
        if (_sharedSecret == null) {
          throw Exception('Failed to derive shared secret for challenge ACK');
        }
      }

      final encryptedAckPayload = await EncryptionServices.encryptWithSharedSecret(_sharedSecret!, jsonEncode(ackPayload));
      final signatureAckBytes = await EncryptionServices.signData(utf8.encode(jsonEncode(encryptedAckPayload)));
      final signatureAckBase64 = base64Encode(signatureAckBytes);

      final ackMessage = {
        "type": "challenge_ack",
        "payload": encryptedAckPayload,
        "signature": signatureAckBase64,
      };

      socket.send(utf8.encode(jsonEncode(ackMessage)), peerData.address, peerData.port);
      print("Sent Challenge ACK with code $challengeNumber to ${encryptionData.otherId} at ${peerData.address.address}:${peerData.port}");
    }
    catch (e)
    {
      print("Error sending challenge ACK: $e");
      rethrow;
    }
  }

  Future<void> handleChallengeAck(Map<String, dynamic> message, EncryptionData encryptionData) async
  {
    try
    {
      if (!message.containsKey('type') || !message.containsKey('payload') || !message.containsKey('signature')) {
        throw Exception('Invalid challenge ACK message format');
      }

      if (_sharedSecret == null)
      {
        _sharedSecret = await EncryptionServices.deriveSharedSecret(encryptionData.otherEncPubKeyBase64);
        if (_sharedSecret == null) {
          throw Exception('Failed to derive shared secret for challenge ACK');
        }
      }

      final Map<String, String> encryptedPayload = Map<String, String>.from(message['payload']);
      final String decryptedPayloadJson = await EncryptionServices.decryptWithSharedSecret(_sharedSecret!, encryptedPayload);
      final Map<String, dynamic> payload = jsonDecode(decryptedPayloadJson);

      if (payload['type'] != 'challengeAckPayload') {
        throw Exception('Unexpected payload type in challenge ACK: ${payload['type']}');
      }

      encryptionData.otherName = payload['name'] as String;

      final int receivedChallengeNumber = payload['challenge'] as int;

      if (receivedChallengeNumber != sentChallengeNumber) {
        throw Exception('Challenge number mismatch in ACK: expected $sentChallengeNumber, got $receivedChallengeNumber');
      }
    }
    catch (e)
    {
      print('Error handling challenge ACK: $e');
      rethrow;
    }
  }
}