import 'package:uuid/uuid.dart';

class UtilityData {
  final String id;
  final String name;
  final String type;
  final String provider;
  final int isDeleted;
  final int lastModified;

  UtilityData({required this.id, required this.name, required this.type, required this.provider, required this.isDeleted, required this.lastModified});

  factory UtilityData.createNew({required String name, required String type, required String provider, required int isDeleted})
  {
    return UtilityData(
        id: Uuid().v4(),
        name: name,
        type: type,
        provider: provider,
        isDeleted: isDeleted,
        lastModified: DateTime.now().millisecondsSinceEpoch);
  }

  factory UtilityData.fromJson(Map<String, dynamic> json)
  {
    return UtilityData(
      id: json['id'],
      name: json['name'],
      type: json['type'],
      provider: json['provider'],
      isDeleted: json['isDeleted'],
      lastModified: json['lastModified'],
    );
  }

  Map<String, dynamic> toJson()
  {
    return
        {
          'id': id,
          'name': name,
          'type': type,
          'provider': provider,
          'isDeleted': isDeleted,
          'lastModified': lastModified,
        };
  }

  Map<String, dynamic> toMap()
  {
    return
      {
        'id': id,
        'name': name,
        'type': type,
        'provider': provider,
        'isDeleted': isDeleted,
        'lastModified': lastModified,
      };
  }

  factory UtilityData.fromMap(Map<String, dynamic> map)
  {
    return UtilityData(
      id: map['id'],
      name: map['name'],
      type: map['type'],
      provider: map['provider'],
      isDeleted: map['isDeleted'],
      lastModified: map['lastModified'],
    );
  }
}
