import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:house_management_app/interfaces/database_interface.dart';
import 'package:house_management_app/models/device_data.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../models/attachment_data.dart';
import '../models/connection_data_types.dart';

class SyncService
{
  final Socket socket;
  final EncryptionData encryptionData;
  Map<String,dynamic> _selfData = {};
  Map<String, dynamic> _otherData = {};

  List<AttachmentData>? _attachmentFilesToSend;
  int _attachmentFilesSent = 0;
  bool _sentData = false;
  bool _receivedData = false;
  bool _sentFiles = false;
  bool _receivedFiles = false;

  Completer<bool> syncCompleter;
  void Function(String status)? displaySyncingStatus;

  SyncService({required this.socket, required this.encryptionData, required this.syncCompleter, this.displaySyncingStatus});

  Future<String> _getAppFilesDir(String parentId, String parentType) async {
    final dir = await getApplicationDocumentsDirectory();
    final filesDir = Directory(p.join(dir.path, "${parentType}_attachments", parentId));
    if (!await filesDir.exists()) {
      await filesDir.create(recursive: true);
    }
    return filesDir.path;
  }

  String _compressAndBase64(String jsonInput)
  {
    final bytes = utf8.encode(jsonInput);
    final List<int> compressed = GZipEncoder().encode(bytes);
    return base64.encode(compressed);
  }

  String _decompressAndDebase64(String compressedInput)
  {
    final List<int> compressedBytes = base64.decode(compressedInput);
    final List<int> decompressedBytes = GZipDecoder().decodeBytes(compressedBytes);
    return utf8.decode(decompressedBytes);
  }

  Future<void> handleMessages(Map<String, dynamic> header, List<int> payloadBytes) async
  {
    print("TCP: Handling incoming message of type: ${header['type']}");
    try {
      final String type = header['type'];

      if (type == 'data')
      {
        await _handleDataMessage(payloadBytes);
        await _sendAck('data');
      }
      else if (type == 'file')
      {
        await _handleFileMessage(header, payloadBytes);
        if (_receivedFiles) {
          await _sendAck('file');
        }
        else
        {
          await _sendReady('file');
        }
      }
      else if(type == 'ready')
      {
        String readyType = header['readyType'];

        if (readyType == "data") {
          await sendData();
        }
        else if (readyType == "file") {
          if (_attachmentFilesToSend == null)
          {
            print("TCP: Starting to send files...");
            final attachmentsTemp = _selfData['attachments'] ?? [];
            _attachmentFilesToSend = attachmentsTemp.map<AttachmentData>((item) => AttachmentData.fromMap(item)).toList();
          }
          await _sendFiles();
        }
      }
      else if (type == 'ack')
      {
        String ackType = header['ackType'];

        if (ackType == 'data')
        {
          print("Received data ack");
          _sentData = true;

          if (displaySyncingStatus != null)
          {
            displaySyncingStatus!("Data have been sent!");
          }

          if (_sentData && !_receivedData)
          {
            await _sendReady("data");
          }
          else if (_sentData && _receivedData && !_receivedFiles)
          {
            await _sendReady("file");
          }
        }
        else if (ackType == 'file')
        {
          print("Received file ack");
          _sentFiles = true;

          if (displaySyncingStatus != null)
          {
            displaySyncingStatus!("Files have been sent!");
          }

          if (_sentFiles && !_receivedFiles)
          {
            await _sendReady("file");
          }
          else if (_sentFiles && _receivedFiles)
          {
            await _sendAck("final");
          }
        }
        else if(ackType == 'final')
        {
          print("Received final ack");
          if (displaySyncingStatus != null)
          {
            displaySyncingStatus!("Sync completed!");
          }

          _finalize(header['timestamp'] ?? 0);
        }
      }
    }
    catch (e, st)
    {
      print("Error in receive loop: $e");
      print("Stack trace: $st");
      rethrow;
    }
  }

  Future<void> sendData() async
  {
    print("TCP: Sending data - START");
    try {
      if (_sentData)
      {
        print("TCP: Already sent data, returning");
        return;
      }

      _selfData = await DatabaseInterface.instance.getDataForSync(encryptionData.lastSyncTimestamp);
      print("TCP: Got data from DB");

      if (displaySyncingStatus != null)
      {
        displaySyncingStatus!("Preparing data to send...");
      }

      if (_receivedData)
      {
        await _differentiateData();
      }

      Map<String, dynamic> dataToSend = _selfData;

      final Map<String, dynamic> dataMap = {
        "type": "data",
        "from": encryptionData.selfId,
        "to": encryptionData.otherId,
        "groups": dataToSend["groups"],
        "devices": dataToSend["devices"],
        "notes": dataToSend["notes"],
        "tags": dataToSend["tags"],
        "noteTags": dataToSend["noteTags"],
        "attachments": dataToSend["attachments"],
        "appliances": dataToSend["appliances"],
      };

      print("TCP: Encrypting data...");
      final String compressedData = _compressAndBase64(jsonEncode(dataMap));
      //final Map<String, String> encryptedDataMap = await EncryptionServices.encryptWithSharedSecret(sharedSecret, compressedData);
      //final Uint8List encryptedData = utf8.encode(jsonEncode(encryptedDataMap));
      final Uint8List dataBytes = utf8.encode(compressedData);

      final Map<String, dynamic> headerMap = {
        "type": "data",
        "length": dataBytes.length,
      };

      final String headerJson = jsonEncode(headerMap);

      print("TCP: Writing to socket (${dataBytes.length} bytes)...");
      socket.add(utf8.encode('$headerJson\n'));
      await socket.flush();
      socket.add(dataBytes);
      await socket.flush();
      print("TCP: Data sent successfully");
    }
    catch (e, st)
    {
      print("Error sending data: $e");
      print("Stack trace: $st");
      rethrow;
    }
  }

  Future<void> _sendFiles() async
  {
    print("TCP: Sendign file $_attachmentFilesSent of ${_attachmentFilesToSend?.length}");
    try
    {
      if(_attachmentFilesToSend == null)
      {
        print("TCP: Files haven't been looked at yet, returning");
        return;
      }

      if (_attachmentFilesToSend!.isEmpty)
      {
        print("TCP: All files sent");
        final Map<String, dynamic> headerMap = {
          "type": "file",
          "count": 0,
          "total": 0,
          "attachmentId": 0,
          "length": 0,
        };
        socket.add(utf8.encode('${jsonEncode(headerMap)}\n'));
        await socket.flush();
        return;
      }

      if (_attachmentFilesSent < _attachmentFilesToSend!.length)
      {
        File file = File(_attachmentFilesToSend![_attachmentFilesSent].path);

        final List<int> fileBytes = await file.readAsBytes();
        //final String encryptedJson = await _bytesToEncryptedJson(fileBytes);
        //Uint8List encryptedFile = utf8.encode(encryptedJson);
        print ("TCP: Sending file ${_attachmentFilesSent+1} of ${_attachmentFilesToSend!.length} id: ${_attachmentFilesToSend![_attachmentFilesSent].id} size: ${fileBytes.length} bytes)");
        final Map<String, dynamic> headerMap = {
          "type": "file",
          "count": _attachmentFilesSent+1,
          "total": _attachmentFilesToSend!.length,
          "attachmentId": _attachmentFilesToSend![_attachmentFilesSent].id,//EncryptionServices.encryptWithSharedSecret(sharedSecret, _attachmentFilesToSend![_attachmentFilesSent].id),
          "length": fileBytes.length,
        };
        socket.add(utf8.encode('${jsonEncode(headerMap)}\n'));
        await socket.flush();
        socket.add(fileBytes);
        await socket.flush();
        _attachmentFilesSent++;
      }
    }
    catch (e, st)
    {
      print("Error sending file: $e");
      print("Stack trace: $st");
      rethrow;
    }
  }

  Future<void> _sendAck(String type) async
  {
    print("TCP: Sending ack: $type");
    try
    {
      if (displaySyncingStatus != null)
      {
        displaySyncingStatus!("Sending ack: $type");
      }

      final Map<String, dynamic> ackMap = {
        "type": "ack",
        "ackType": type,
        "from": encryptionData.selfId,
        "to": encryptionData.otherId,
        "timestamp": DateTime.now().millisecondsSinceEpoch,
        "length": 0,
      };

      final String ackJson = jsonEncode(ackMap);

      socket.add(utf8.encode('$ackJson\n'));
      await socket.flush();

      if (type == "final")
      {
        _finalize(ackMap['timestamp'] ?? 0);
      }
    }
    catch (e, st)
    {
      print("Error sending ack: $e");
      print("Stack trace: $st");
      rethrow;
    }
  }

  Future<void> _sendReady(String type) async
  {
    print("TCP: Sending ready: $type");
    try
    {
      if (displaySyncingStatus != null)
      {
        displaySyncingStatus!("Sending ready: $type");
      }

      final Map<String, dynamic> readyMap = {
        "type": "ready",
        "readyType": type,
        "from": encryptionData.selfId,
        "to": encryptionData.otherId,
        "timestamp": DateTime.now().millisecondsSinceEpoch,
        "length": 0
      };

      final String readyJson = jsonEncode(readyMap);

      socket.add(utf8.encode('$readyJson\n'));
      await socket.flush();
    }
    catch (e, st)
    {
      print("Error sending ack: $e");
      print("Stack trace: $st");
      rethrow;
    }
  }

  Future<void> _handleDataMessage(List<int> payloadBytes) async
  {
    try
    {
      print("TCP: Handling data message");
      if (displaySyncingStatus != null)
      {
        displaySyncingStatus!("Receiving data...");
      }

      final String decompressedJson = _decompressAndDebase64(utf8.decode(payloadBytes));

      final Map<String, dynamic> dataMap = jsonDecode(decompressedJson);

      String toId = dataMap["to"] ?? "";
      if (toId != encryptionData.selfId)
      {
        print("Received data not intended for us: $toId");
        //continue;
        return;
      }

      String fromId = dataMap["from"] ?? "";
      if (fromId != encryptionData.otherId)
      {
        print("Received data from unexpected sender: $fromId");
        //continue;
        return;
      }

      _otherData = {
        "groups": dataMap["groups"] ?? [],
        "devices": dataMap["devices"] ?? [],
        "notes": dataMap["notes"] ?? [],
        "tags": dataMap["tags"] ?? [],
        "noteTags": dataMap["noteTags"] ?? [],
        "appliances": dataMap["appliances"] ?? [],
        "attachments": dataMap["attachments"] ?? [],
      };

      _receivedData = true;

      if (_sentData && _receivedData)
      {
        await _differentiateData();
      }
    }
    catch (e, st)
    {
      print("Error handling data message: $e");
      print("Stack trace: $st");
      rethrow;
    }
  }

  Future<void> _handleFileMessage(Map<String, dynamic> header, List<int> payloadBytes) async
  {
    try
    {
      print("TCP: Handling file message");
      int count = header['count'] ?? 0;
      int total = header['total'] ?? 0;

      if (total == 0)
      {
        print("No files to receive");
        _receivedFiles = true;
        return;
      }

      String attachmentId = header['attachmentId'];//await EncryptionServices.decryptWithSharedSecret(sharedSecret,header['attachmentId'] ?? "");

      if (displaySyncingStatus != null)
      {
        displaySyncingStatus!("Receiving files: $count/$total");
      }

      final List<int> fileBytes = payloadBytes;

      AttachmentData attachment = await DatabaseInterface.instance.getAttachmentById(attachmentId);
      final appDir = await _getAppFilesDir(attachment.parentId , attachment.parentType);
      final String fileName = p.basename(attachment.path);
      final String wholePath = p.join(appDir, fileName);

      File savedFile = File(wholePath);
      await savedFile.writeAsBytes(fileBytes);

      String md5hash = await AttachmentData.calculateHash(savedFile.path);
      await DatabaseInterface.instance.insertAttachment(AttachmentData(id: attachment.id, filename: attachment.filename, path: savedFile.path, md5hash: md5hash, parentType: attachment.parentType, parentId: attachment.parentId, isDeleted: attachment.isDeleted, lastModified: attachment.lastModified));

      print("Received file $count of $total: $wholePath");

      if (count == total)
      {
        _receivedFiles = true;
      }
    }
    catch (e, st)
    {
      print("Error handling file message: $e");
      print("Stack trace: $st");
      rethrow;
    }
  }

  Future<void> _differentiateData() async
  {
    try {
      print("Differentiating data");
      Map<String, dynamic> selfData = {};
      Map<String, dynamic> otherData = {};

      for (String key in _selfData.keys)
      {
        List<dynamic> selfList = List.from(_selfData[key] ?? []);
        List<dynamic> otherList = List.from(_otherData[key] ?? []);

        if (key == 'groups')
        {
          if (selfList.isEmpty && otherList.isNotEmpty)
          {
            selfList.add(otherList.first);
          }
          else if (otherList.isEmpty && selfList.isNotEmpty)
          {
            otherList.add(selfList.first);
          }
          else
          {
            selfList = [];
            otherList = [];
          }
        }
        else if(key == 'devices')
        {
          selfList.removeWhere((selfItem) {
            final match = otherList.firstWhere(
                  (otherItem) => otherItem['id'] == selfItem['id'],
              orElse: () => <String, dynamic>{},
            );
            if (match.isEmpty) return false;
            return (selfItem['lastSynced'] ?? 0) <= (match['lastSynced'] ?? 0);
          });

          otherList.removeWhere((otherItem) {
            final match = selfList.firstWhere(
                  (selfItem) => selfItem['id'] == otherItem['id'],
              orElse: () => <String, dynamic>{},
            );
            if (match.isEmpty) return false;
            return (otherItem['lastSynced'] ?? 0) <= (match['lastSynced'] ?? 0);
          });
        }
        else if(key == 'noteTags')
        {
          final List<int> selfIndexesToRemove = [];
          final List<int> otherIndexesToRemove = [];

          for (int i = 0;i < selfList.length;i++ )
          {
            int j = 0;
            while(j < otherList.length && selfList[i]['tagId'] != otherList[j]['tagId'] && selfList[i]['noteId'] != otherList[j]['noteId'])
            {
              j++;
            }
            if (j < otherList.length)
            {
              selfIndexesToRemove.add(i);
              otherIndexesToRemove.add(j);
            }
          }

          for (int i = selfIndexesToRemove.length - 1 ; i >= 0 ; i--)
          {
            selfList.removeAt(i);
          }
          for (int j = otherIndexesToRemove.length - 1 ; j >= 0 ; j--)
          {
            otherList.removeAt(j);
          }
        }
        else
        {
          final Map<dynamic, Map<String, dynamic>> otherMap = {
            for (var item in otherList) item['id']: item
          };

          final List<int> selfIndexesToRemove = [];
          final List<int> otherIndexesToRemove = [];

          for (int i = 0;i < selfList.length;i++ )
          {
            final selfItem = selfList[i];
            final otherItem = otherMap[selfItem['id']];
            if (otherItem != null)
            {
              if ((selfItem['lastModified'] ?? "") <= (otherItem['lastModified'] ?? ""))
              {
                selfIndexesToRemove.add(i);
              }
              else
              {
                final otherIndex = otherList.indexWhere((x) => x['id'] == selfItem['id']);
                if (otherIndex != -1) otherIndexesToRemove.add(otherList.indexOf(otherItem));
              }
            }
          }

          for (int i = selfIndexesToRemove.length - 1 ; i >= 0 ; i--)
          {
            selfList.removeAt(i);
          }
          for (int j = otherIndexesToRemove.length - 1 ; j >= 0 ; j--)
          {
            otherList.removeAt(j);
          }
        }
        selfData[key] = selfList;
        otherData[key] = otherList;
      }
      _selfData = selfData;
      _otherData = otherData;
      print("Differentiation completed");
      await DatabaseInterface.instance.insertDataFromSync(_otherData, encryptionData.selfId);
    }
    catch (e, st)
    {
      print("Error differentiating data: $e");
      print("Stack trace: $st");
      rethrow;
    }
  }
  
  Future<void> _finalize(int timestamp) async
  {
    try {
      if (displaySyncingStatus != null)
      {
        displaySyncingStatus!("Sync completed!");
      }

      DeviceData otherDevice = DeviceData(
        id: encryptionData.otherId,
        name: encryptionData.otherName,
        groupId: encryptionData.groupId,
        publicAuthKey: encryptionData.otherAuthPubKeyBase64,
        publicEncKey: encryptionData.otherEncPubKeyBase64,
        isDeleted: 0,
        lastSynced: timestamp,
      );
      print("Inserted received data into database");
      await DatabaseInterface.instance.insertDevice(otherDevice);
      if (!syncCompleter.isCompleted)
      {
        syncCompleter.complete(true);
      }
    }
    catch (e, st)
    {
      print("Error finalizing sync: $e");
      print("Stack trace: $st");
      if (!syncCompleter.isCompleted)
      {
        syncCompleter.completeError(e);
      }
      rethrow;
    }
  }
}