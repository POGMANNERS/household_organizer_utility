import 'package:uuid/uuid.dart';

class MeterData {
  final String id;
  final String name;
  final String description;
  final String billingType;
  final int billingDay;
  final String utilityId;
  final int isDeleted;
  final int lastModified;

  MeterData({required this.id, required this.name, required this.description,  required this.billingType, required this.billingDay, required this.utilityId, required this.isDeleted, required this.lastModified});

  factory MeterData.createNew({required String name, required String description, required String billingType, required int billingDay, required String utilityId, required int isDeleted})
  {
    return MeterData(
        id: Uuid().v4(),
        name: name,
        description: description,
        billingType: billingType,
        billingDay: billingDay,
        utilityId: utilityId,
        isDeleted: isDeleted,
        lastModified: DateTime.now().millisecondsSinceEpoch);
  }

  factory MeterData.fromJson(Map<String, dynamic> json)
  {
    return MeterData(
      id: json['id'],
      name: json['name'],
      description: json['description'],
      billingType: json['billingType'],
      billingDay: json['billingDay'],
      utilityId: json['utilityId'],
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
          'description': description,
          'billingType': billingType,
          'billingDay': billingDay,
          'utilityId': utilityId,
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
        'description': description,
        'billingType': billingType,
        'billingDay': billingDay,
        'utilityId': utilityId,
        'isDeleted': isDeleted,
        'lastModified': lastModified,
      };
  }

  factory MeterData.fromMap(Map<String, dynamic> map)
  {
    return MeterData(
      id: map['id'],
      name: map['name'],
      description: map['description'],
      billingType: map['billingType'],
      billingDay: map['billingDay'],
      utilityId: map['utilityId'],
      isDeleted: map['isDeleted'],
      lastModified: map['lastModified'],
    );
  }
}
