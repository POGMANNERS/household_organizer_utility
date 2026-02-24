import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

class AttachmentData
{
  final String id;
  final String filename;
  final String parentType;
  final String parentId;
  final String md5hash;
  final String path;
  final int isDeleted;
  final int lastModified;

  AttachmentData({
    required this.id,
    required this.filename,
    required this.path,
    required this.md5hash,
    required this.parentType,
    required this.parentId,
    required this.isDeleted,
    required this.lastModified
  });

  factory AttachmentData.createNew({required String filename, required String path, required String md5hash, required String parentType, required String parentId, required int isDeleted})
  {
    final uuid = Uuid();
    return AttachmentData
      (
        id: uuid.v4(),
        filename: filename,
        path: path,
        md5hash: md5hash,
        parentType:  parentType,
        parentId: parentId,
        isDeleted: isDeleted,
        lastModified: DateTime.now().millisecondsSinceEpoch);
  }

  static Future<String> calculateHash(String filePath) async
  {
    final file = File(filePath);
    final bytes = await file.readAsBytes();
    return md5.convert(bytes).toString();
  }

  factory AttachmentData.fromJson(Map<String, dynamic> json)
  {
    return AttachmentData
      (
        id: json['id'],
        filename: json['filename'],
        path: json['path'],
        md5hash: json['md5hash'],
        parentType: json['parentType'],
        parentId: json['parentId'],
        isDeleted: json['isDeleted'],
        lastModified: json['lastModified']
    );
  }

  Map<String, dynamic> toJson()
  {
    return
      {
        'id': id,
        'filename': filename,
        'path': path,
        'md5hash': md5hash,
        'parentType': parentType,
        'parentId': parentId,
        'isDeleted': isDeleted,
        'lastModified': lastModified,
      };
  }

  Map<String, dynamic> toMap()
  {
    return
      {
        'id': id,
        'filename': filename,
        'path': path,
        'md5hash': md5hash,
        'parentType': parentType,
        'parentId': parentId,
        'isDeleted': isDeleted,
        'lastModified': lastModified,
      };
  }

  factory AttachmentData.fromMap(Map<String, dynamic> map)
  {
    return AttachmentData
      (
        id: map['id'],
        filename: map['filename'],
        path: map['path'],
        md5hash: map['md5hash'],
        parentType: map['parentType'],
        parentId: map['parentId'],
        isDeleted: map['isDeleted'],
        lastModified: map['lastModified']
    );
  }
}

