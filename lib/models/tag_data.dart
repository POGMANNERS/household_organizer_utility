
import 'package:uuid/uuid.dart';

class TagData
{
  final String id;
  final String title;
  final String description;
  final int isDeleted;
  final int lastModified;

  TagData({required this.id,required this.title, required this.description, required this.isDeleted, required this.lastModified});

  factory TagData.createNew({required String title, required String description, required int isDeleted, required int lastModified})
  {
    return TagData(
        id: Uuid().v4(),
        title: title,
        description: description,
        isDeleted: isDeleted,
        lastModified: lastModified);
  }

  factory TagData.fromJson(Map<String, dynamic> json)
  {
    return TagData
      (
        id: json['id'],
        title: json['title'],
        description: json['description'],
        isDeleted: json['isDeleted'],
        lastModified: json['lastModified']
    );
  }

  Map<String, dynamic> toJson()
  {
    return
      {
        'id': id,
        'title': title,
        'description': description,
        'isDeleted': isDeleted,
        'lastModified': lastModified,
      };
  }

  Map<String, dynamic> toMap()
  {
    return
      {
        'id': id,
        'title': title,
        'description': description,
        'isDeleted': isDeleted,
        'lastModified': lastModified
      };
  }

  factory TagData.fromMap(Map<String, dynamic> map)
  {
    return TagData
      (
        id: map['id'],
        title: map['title'],
        description: map['description'],
        isDeleted: map['isDeleted'],
        lastModified: map['lastModified']
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
          other is TagData && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

