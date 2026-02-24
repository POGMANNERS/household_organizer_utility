import 'dart:convert';
import 'dart:io';

import 'package:house_management_app/interfaces/database_interface.dart';
import 'package:house_management_app/models/attachment_data.dart';
import 'package:house_management_app/models/group_data.dart';
import 'package:house_management_app/services/encryption_services.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';
import 'package:http_parser/http_parser.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../models/device_data.dart';
import '../models/user_data.dart';

class ServerServices
{
  final HttpClient _client = HttpClient();

  ServerServices()
  {
    _client.badCertificateCallback = (X509Certificate cert, String host, int port) => true;
  }

  Future<String> _getAppFilesDir(String parentId, String parentType) async {
    final dir = await getApplicationDocumentsDirectory();
    final filesDir = Directory(p.join(dir.path, "${parentType}_attachments", parentId));
    if (!await filesDir.exists()) {
      await filesDir.create(recursive: true);
    }
    return filesDir.path;
  }

  Future<String> sayHello(String name) async
  {
    final String baseURL = "https://192.168.0.100:58008";
    String route = "connect";
    final Uri serverUri = Uri.parse("$baseURL/$route");

    final request = await _client.getUrl(serverUri);
    final response = await request.close();

    if (response.statusCode == HttpStatus.ok)
    {
      return await response.transform(utf8.decoder).join();
    }
    else
    {
      throw Exception('Failed to connect to server: ${response.statusCode}');
    }
  }

  Future<String> sendPostRequest(String ipWithPort, String route, Map<String, dynamic>? body, bool shouldSign, [Map<String, String>? queryParameters]) async
  {
    print("POST: $ipWithPort/$route");
    print("BODY: $body");
    print("QUERY: $queryParameters");
    final serverUri = Uri.https(ipWithPort, route, queryParameters);
    print("SERVERURI:$serverUri");

    final request = await _client.postUrl(serverUri);
    request.headers.set('Content-Type', 'application/json; charset=UTF-8');
    String bodyJson = jsonEncode(body);
    if (shouldSign && body != null)
    {
      List<int> signature = await EncryptionServices.signData(utf8.encode(bodyJson));
      request.write(jsonEncode({"data": bodyJson, "signature": base64Encode(signature)}));
    }
    else if (body != null)
    {
      request.write(jsonEncode(body));
    }
    final response = await request.close();

    if (response.statusCode == HttpStatus.ok)
    {
      return await response.transform(utf8.decoder).join();
    }
    else
    {
      throw Exception('Failed to connect to server: ${response.statusCode}');
    }
  }

  Future<String> uploadFile(String ipWithPort, String route, AttachmentData attachment, [Map<String, dynamic>? requestParameters]) async {
    final serverUri = Uri.https(ipWithPort, route);

    var request = http.MultipartRequest('POST', serverUri);
    request.files.add(await http.MultipartFile.fromPath(
        'file', // This is the field name the server will look for
        attachment.path
    ));

    Map<String, dynamic> metadata = {"attachment":attachment, "md5": attachment.md5hash};
    List<int> signature = await EncryptionServices.signData(utf8.encode(jsonEncode(metadata)));

    if (requestParameters != null)
    {
      for (String key in requestParameters.keys)
      {
        request.fields[key] = requestParameters[key]!;
      }
    }
    request.fields["metadata"] = jsonEncode(metadata);
    request.fields["signature"] = base64Encode(signature);


    try {
      // This is the key change: Wrap your existing client.
      final httpClient = IOClient(_client);

      final streamedResponse = await httpClient.send(request);
      final response = await http.Response.fromStream(streamedResponse);
      // httpClient.close(); // This line is removed to prevent "Broken pipe" errors

      if (response.statusCode == 200) {
        return response.body;
      } else {
        throw Exception('Failed to upload file: ${response.statusCode} ${response.reasonPhrase}');
      }
    } catch (e) {
      throw Exception('An error occurred during file upload: $e');
    }
  }

  Future<String> downloadFile(String ipWithPort, String route, AttachmentData attachment, String groupId, String deviceId) async {
    List<int> signatureBytes = await EncryptionServices.signData(utf8.encode(attachment.id));
    String signature = base64Encode(signatureBytes);

    final queryParameters = {
      'groupId': groupId,
      'deviceId': deviceId,
      'attachmentId': attachment.id,
      'signature': signature,
    };
    final serverUri = Uri.https(ipWithPort, route, queryParameters);

    try {
      final request = await _client.getUrl(serverUri);
      final response = await request.close();

      if (response.statusCode == HttpStatus.ok)
      {
        final appDir = await _getAppFilesDir(attachment.parentId , attachment.parentType);
        print("ATTACHMENTPATH: ${attachment.path}");
        String filename = attachment.filename;
        print("FILENAME: $filename");

        // 4. Try to get the real filename from the Content-Disposition header
        /*final dispositionHeader = response.headers.value('content-disposition');
        print("DISPOSITIONHEADER: $dispositionHeader");
        if (dispositionHeader != null) {
          // Using http_parser to robustly handle the header format
          final contentType = HeaderValue.parse(dispositionHeader);
          print("CONTENTTYPE: ${contentType.parameters["filename"]}");
          filename = contentType.parameters['filename'] ?? p.basename(attachment.path);
        }*/

        final filePath = p.join(appDir, filename);
        final file = File(filePath);

        // 5. Stream the response body directly to the file
        await response.pipe(file.openWrite());

        print('File downloaded successfully to: $filePath');
        await DatabaseInterface.instance.insertAttachment(AttachmentData(
            id: attachment.id,
            filename: filename,
            path: filePath,
            md5hash: attachment.md5hash,
            parentType: attachment.parentType,
            parentId: attachment.parentId,
            isDeleted: 0,
            lastModified: attachment.lastModified)
        );
        return filePath; // 6. Return the local path
      } else {
        throw Exception('Failed to download file: ${response.statusCode} ${response.reasonPhrase}');
      }
    } catch (e) {
      throw Exception('An error occurred during file download: $e');
    }
  }

  Future<(List<AttachmentData>, List<AttachmentData>)> processData(Map<String,dynamic> sentData, Map<String, dynamic> receivedData, int lastSyncTimestamp, String selfId) async
  {
    try {
      print("Differentiating data");
      Map<String, dynamic> selfData = {};
      Map<String, dynamic> otherData = {};

      for (String key in sentData.keys)
      {
        List<dynamic> selfList = List.from(sentData[key] ?? []);
        List<dynamic> otherList = List.from(receivedData[key] ?? []);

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

      print("Differentiating completed");
      await DatabaseInterface.instance.insertDataFromSync(otherData, selfId);
      List<AttachmentData> attachmentsToUpload = selfData["attachments"].map<AttachmentData>((item) => AttachmentData.fromMap(item)).toList();
      List<AttachmentData> attachmentsToDownload = otherData["attachments"].map<AttachmentData>((item) => AttachmentData.fromMap(item)).toList();
      return (attachmentsToUpload, attachmentsToDownload);
    }
    catch (e, st)
    {
      print("Error differentiating data: $e");
      print("Stack trace: $st");
      rethrow;
    }
  }

  void close() => _client.close();
}