import 'package:uuid/uuid.dart';

class NoteData
{
  final String id;
  final String title;
  final String description;
  final int createdOn;
  final int priority;
  final int isValid;
  final String lastModifiedBy;
  final String createdBy;
  final int isDeleted;
  final int lastModified;

  NoteData({required this.id, required this.title, required this.description, required this.createdOn, required this.priority,
      required this.isValid, required this.lastModifiedBy, required this.createdBy, required this.isDeleted, required this.lastModified});

  factory NoteData.createNew({required String title, required String description, required int priority, required int isValid, required String lastModifiedBy, required String createdBy, required int isDeleted})
  {
    final uuid = Uuid();
    return NoteData
      (
        id: uuid.v4(),
        title: title,
        description: description,
        createdOn: DateTime.now().millisecondsSinceEpoch,
        priority: priority,
        isValid: isValid,
        lastModifiedBy: lastModifiedBy,
        createdBy: createdBy,
        isDeleted: isDeleted,
        lastModified: DateTime.now().millisecondsSinceEpoch);
  }

  factory NoteData.fromJson(Map<String, dynamic> json)
  {
    return NoteData
    (
        id: json['id'],
        title: json['title'],
        description: json['description'],
        createdOn: json['createdOn'],
        priority: json['priority'],
        isValid: json['isValid'],
        lastModifiedBy: json['lastModifiedBy'],
        createdBy: json['createdBy'],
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
        'createdOn': createdOn,
        'priority': priority,
        'isValid': isValid,
        'lastModifiedBy': lastModifiedBy,
        'createdBy': createdBy,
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
          'createdOn': createdOn,
          'priority': priority,
          'isValid': isValid,
          'lastModifiedBy': lastModifiedBy,
          'createdBy': createdBy,
          'isDeleted': isDeleted,
          'lastModified': lastModified
        };
  }

  factory NoteData.fromMap(Map<String, dynamic> map)
  {
    return NoteData
    (
        id: map['id'],
        title: map['title'],
        description: map['description'],
        createdOn: map['createdOn'],
        priority: map['priority'],
        isValid: map['isValid'],
        lastModifiedBy: map['lastModifiedBy'],
        createdBy: map['createdBy'],
        isDeleted: map['isDeleted'],
        lastModified: map['lastModified']
    );
  }
}

