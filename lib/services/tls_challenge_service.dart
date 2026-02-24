import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import '../models/connection_data_types.dart';
import 'encryption_services.dart';

class TlsChallengeService
{
  SecureSocket socket;
  final bool includePubKeys;
  EncryptionData encryptionData;
  int sentChallengeNumber = 0;

  Completer<bool>? _userConfirmedChallengeCompleter;
  Future<bool> Function(int)? onChallengeReceived;

  TlsChallengeService({required this.socket, required this.encryptionData, required this.includePubKeys, this.onChallengeReceived});
  

  Future<void> listenForMessages(EncryptionData encryptionData, Completer<bool> challengeCompleter, Future<bool> Function(int)? onChallengeReceived) async
  {
    final List<int> messageBuffer = <int>[];
    print("CHL: Starting to listen for messages...");
    await for (final part in socket)
    {
      print("CHL: Received ${part.length} bytes");
      try
      {
        messageBuffer.addAll(part);
        print("CHL: Buffer size: ${messageBuffer.length}");
        while (true)
        {
          final int newlineIndex = messageBuffer.indexOf(10);
          if (newlineIndex == -1) break;

          final List<int> messageBytes = messageBuffer.sublist(0, newlineIndex);
          messageBuffer.removeRange(0, newlineIndex + 1);

          final Map<String, dynamic> message = jsonDecode(utf8.decode(messageBytes));

          final type = message['type'];

          if (type == 'challenge')
          {
            int challengeNumber = await _handleChallenge(message);
            await _sendChallengeAck(challengeNumber);
            challengeCompleter.complete(true);
          }
          else if (type == 'challenge_ack')
          {
            await _handleChallengeAck(message);
            challengeCompleter.complete(true);
          }
          if (challengeCompleter.isCompleted) {
            break; // stop listening after challenge done
          }
        }
        if (challengeCompleter.isCompleted) {
          break; // stop listening after challenge done
        }
      }
      catch (e)
      {
        print("Error listening for messages: $e");
        rethrow;
      }
    }
  }

  Future<void> handleMessages(Map<String, dynamic> message, Completer<bool> challengeCompleter) async
  {
      if (message['type'] == 'challenge')
      {
        int challengeNumber = await _handleChallenge(message);
        await _sendChallengeAck(challengeNumber);
        challengeCompleter.complete(true);
      }
      else if (message['type'] == 'challenge_ack')
      {
        await _handleChallengeAck(message);
        challengeCompleter.complete(true);
      }
  }

  Future<void> sendChallenge(void Function(int challengeNumber)? onChallengeSent) async
  {
    try
    {
     final random = Random.secure();
     sentChallengeNumber = random.nextInt(9000)+1000;

     final String certificate = await EncryptionServices.generateCertificate(encryptionData.selfId);

     final Map<String,dynamic> payloadMap = {
       "type": "challengePayload",
       "from": encryptionData.selfId,
       "to": encryptionData.otherId,
       "name": encryptionData.selfName,
       "groupId": encryptionData.groupId,
       "challenge": sentChallengeNumber,
       "timestamp": DateTime.now().millisecondsSinceEpoch,
       "certificate": certificate,
     };

     final List<int> signatureBytes = await EncryptionServices.signData(utf8.encode(jsonEncode(payloadMap)));
     final String signatureBase64 = base64Encode(signatureBytes);


     final Map<String, dynamic> message;
     if (includePubKeys)
     {
       message = {
         "type": "challenge",
         "pubAuthKey": encryptionData.selfAuthPubKeyBase64,
         "pubEncKey": encryptionData.selfEncPubKeyBase64,
         "payload": payloadMap,
         "signature": signatureBase64,
       };
     }
     else
     {
       message = {
         "type": "challenge",
         "payload": payloadMap,
         "signature": signatureBase64,
       };
     }

     if (includePubKeys && onChallengeSent != null)
     {
       onChallengeSent(sentChallengeNumber);
     }

     socket.add(utf8.encode("${jsonEncode(message)}\n"));
     await socket.flush();
     print("Sent challenge to ${encryptionData.otherId} at ${socket.address.address}:${socket.port} with challenge number $sentChallengeNumber");
    }
    catch (e)
    {
      print("Error sending challenge: $e");
      rethrow;
    }
  }

  Future<int> _handleChallenge(Map<String, dynamic> message) async
  {
    try
    {
      if (!message.containsKey('type') || !message.containsKey('payload') || !message.containsKey('signature')) {
        throw Exception('Invalid challenge message format');
      }

      if (includePubKeys && message.containsKey('pubAuthKey') && message['pubAuthKey'] != "") encryptionData.otherAuthPubKeyBase64 = message['pubAuthKey'] as String;
      if (includePubKeys && message.containsKey('pubEncKey')  && message['pubEncKey'] != "") encryptionData.otherEncPubKeyBase64 = message['pubEncKey'] as String;

      final Map<String, dynamic> payload = Map<String, dynamic>.from(message['payload']);
      final String signatureBase64 = message['signature'] as String;

      final Uint8List verifyTarget = utf8.encode(jsonEncode(payload));
      final bool isSignatureValid = await EncryptionServices.verifySignature(verifyTarget, signatureBase64, encryptionData.otherAuthPubKeyBase64);

      if (!isSignatureValid) throw Exception('Signature verification failed for challenge');

      final String receivedFrom = payload['from'] as String;
      if (encryptionData.otherId.isEmpty) encryptionData.otherId = receivedFrom;
      final String receivedTo = payload['to'] as String;

      if (payload.containsKey("certificate")) {
        final bool certValid = await EncryptionServices.verifyCertificate(payload["certificate"], payload["from"], encryptionData.otherAuthPubKeyBase64);
        if (!certValid) throw Exception("Certificate verification failed");
        print("Certificate verified for ${payload["from"]}");
      }

      if (receivedTo != encryptionData.selfId) throw Exception('Challenge ($receivedTo) not intended for this recipient (${encryptionData.selfId})');

      if (receivedFrom != encryptionData.otherId) throw Exception('Challenge sender ($receivedFrom) does not match expected otherId (${encryptionData.otherId})');

      encryptionData.otherName = payload['name'] as String;
      String groupId = payload['groupId'] as String;
      if (groupId.isNotEmpty) encryptionData.groupId = groupId;
      print('Challenge intended for group: ${encryptionData.groupId}');

      final int challengeNumber = payload['challenge'] as int;
      print('Received valid challenge number: $challengeNumber from $receivedFrom');

      if (onChallengeReceived!=null)
      {
        _userConfirmedChallengeCompleter = Completer<bool>();

        Future( () async {
          bool confirmed = await onChallengeReceived!(challengeNumber);
          _userConfirmedChallengeCompleter?.complete(confirmed);
        });
        bool? completerResult = await _userConfirmedChallengeCompleter?.future;
        if (completerResult == false) {
          print('User did not confirm challenge');
          throw Exception('User did not confirm challenge');
        }
      }
      return challengeNumber;
    }
    catch (e)
    {
      print('Error handling challenge: $e');
      rethrow;
    }
  }

  Future<void> _sendChallengeAck(int challengeNumber) async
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

      final ackSignatureBytes = await EncryptionServices.signData(utf8.encode(jsonEncode(ackPayload)));
      final ackSignatureBase64 = base64Encode(ackSignatureBytes);

      final ackMessage = {
        "type": "challenge_ack",
        "payload": ackPayload,
        "signature": ackSignatureBase64,
      };

      socket.add(utf8.encode("${jsonEncode(ackMessage)}\n"));
      await socket.flush();
      print("Sent Challenge ACK with code $challengeNumber to ${encryptionData.otherId} at ${socket.address.address}:${socket.port}");
    }
    catch (e)
    {
      print("Error sending challenge ACK: $e");
      rethrow;
    }
  }

  Future<void> _handleChallengeAck(Map<String, dynamic> message) async
  {
    try
    {
      if (!message.containsKey('type') || !message.containsKey('payload') || !message.containsKey('signature')) {
        throw Exception('Invalid challenge ACK message format');
      }

      final Map<String, dynamic> payload = Map<String, dynamic>.from(message['payload']);
      final String signatureBase64 = message['signature'] as String;

      final Uint8List verifyTarget = utf8.encode(jsonEncode(payload));
      final bool isSignatureValid = await EncryptionServices.verifySignature(verifyTarget, signatureBase64, encryptionData.otherAuthPubKeyBase64);
      if (!isSignatureValid) {
        throw Exception('Signature verification failed for challenge ACK');
      }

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