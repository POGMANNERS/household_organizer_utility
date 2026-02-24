import 'dart:io';

class PeerData {
  final InternetAddress address;
  final int port;
  final String appName;
  final int appVersion;
  final int receivedAt;

  PeerData(
      {
        required this.address,
        required this.receivedAt,
        required this.port,
        required this.appName,
        required this.appVersion
      }
      );
}

class EncryptionData {
  final String selfId;
  String otherId;
  final String selfName;
  String otherName;
  String groupId;
  final String selfAuthPubKeyBase64;
  final String selfEncPubKeyBase64;
  String otherAuthPubKeyBase64;
  String otherEncPubKeyBase64;
  int lastSyncTimestamp;

  EncryptionData(
      {
        required this.selfId,
        this.otherId = "",
        required this.selfName,
        this.otherName = "",
        this.groupId = "",
        required this.selfAuthPubKeyBase64,
        required this.selfEncPubKeyBase64,
        this.otherAuthPubKeyBase64 = "",
        this.otherEncPubKeyBase64 = "",
        this.lastSyncTimestamp = 0,
      }
      );
}