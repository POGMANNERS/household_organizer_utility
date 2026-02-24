import 'package:uuid/uuid.dart';

class UserData {
  final String id;
  final String name;
  final int isDeleted;
  final int createdAt;

  UserData({required this.id, required this.name, required this.isDeleted, required this.createdAt});

  factory UserData.createNew({required String name})
  {
    final uuid = Uuid();
    return UserData
      (
        id: uuid.v4(),
        name: name,
        isDeleted: 0,
        createdAt: DateTime.now().millisecondsSinceEpoch
      );
  }

  factory UserData.fromJson(Map<String, dynamic> json)
  {
    return UserData(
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

  factory UserData.fromMap(Map<String, dynamic> map)
  {
    return UserData(
        id: map['id'],
        name: map['name'],
        isDeleted: map['isDeleted'],
        createdAt: map['createdAt']
    );
  }
}
