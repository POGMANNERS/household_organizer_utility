import 'package:uuid/uuid.dart';

class GroupData {
  final String id;
  final String name;
  final int isDeleted;
  final int createdAt;

  GroupData({required this.id, required this.name,required this.isDeleted, required this.createdAt});

  factory GroupData.createNew({required String name})
  {
    final uuid = Uuid();
    return GroupData
      (
        id: uuid.v4(),
        name: name,
        isDeleted: 0,
        createdAt: DateTime.now().millisecondsSinceEpoch
      );
  }
  
  factory GroupData.fromJson(Map<String, dynamic> json)
  {
    return GroupData(
      id: json['id'],
      name: json['name'],
      isDeleted: json['isDeleted'],
      createdAt: json['createdAt']
    );
  }

  Map<String, dynamic> toMap()
  {
    return
      {
        'id': id,
        'name': name,
        'isDeleted': isDeleted,
        'createdAt': createdAt
      };
  }

  factory GroupData.fromMap(Map<String, dynamic> map)
  {
    return GroupData(
        id: map['id'],
        name: map['name'],
        isDeleted: map['isDeleted'],
        createdAt: map['createdAt']
    );
  }
}
