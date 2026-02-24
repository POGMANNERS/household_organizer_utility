import 'package:uuid/uuid.dart';

class ApplianceData
{
  final String id;
  final String name;
  final String make;
  final String type;
  final String description;
  final int dateOfPurchase;
  final int warrantyLength;
  final String store;
  final int isDeleted;
  final int lastModified;

  ApplianceData({
    required this.id,
    required this.name,
    required this.make,
    required this.type,
    required this.description,
    required this.dateOfPurchase,
    required this.warrantyLength,
    required this.store,
    required this.isDeleted,
    required this.lastModified
  });

  factory ApplianceData.createNew({required String name, required String make, required String type, required String description, required int dateOfPurchase, required int warrantyLength, required String store, required int isDeleted})
  {
    final uuid = Uuid();
    return ApplianceData
      (
        id: uuid.v4(),
        name: name,
        make: make,
        type: type,
        description: description,
        dateOfPurchase: dateOfPurchase,
        warrantyLength: warrantyLength,
        store: store,
        isDeleted: isDeleted,
        lastModified: DateTime.now().millisecondsSinceEpoch);
  }

  factory ApplianceData.fromJson(Map<String, dynamic> json)
  {
    return ApplianceData
      (
        id: json['id'],
        name: json['name'],
        make: json['make'],
        type: json['type'],
        description: json['description'],
        dateOfPurchase: json['dateOfPurchase'],
        warrantyLength: json['warrantyLength'],
        store: json['store'],
        isDeleted: json['isDeleted'],
        lastModified: json['lastModified']
    );
  }

  Map<String, dynamic> toJson()
  {
    return
      {
        'id': id,
        'name': name,
        'make': make,
        'type': type,
        'description': description,
        'dateOfPurchase': dateOfPurchase,
        'warrantyLength': warrantyLength,
        'store': store,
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
        'make': make,
        'type': type,
        'description': description,
        'dateOfPurchase': dateOfPurchase,
        'warrantyLength': warrantyLength,
        'store': store,
        'isDeleted': isDeleted,
        'lastModified': lastModified,
      };
  }

  factory ApplianceData.fromMap(Map<String, dynamic> map)
  {
    return ApplianceData
      (
        id: map['id'],
        name: map['name'],
        make: map['make'],
        type: map['type'],
        description: map['description'],
        dateOfPurchase: map['dateOfPurchase'],
        warrantyLength: map['warrantyLength'],
        store: map['store'],
        isDeleted: map['isDeleted'],
        lastModified: map['lastModified']
    );
  }
}

