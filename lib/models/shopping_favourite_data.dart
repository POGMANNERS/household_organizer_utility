import 'package:uuid/uuid.dart';

class ShoppingFavouriteData
{
  final String id;
  final String type;
  final String name;
  final String shop;
  final int createdOn;
  final String lastModifiedBy;
  final String createdBy;
  final int isDeleted;
  final int lastModified;

  ShoppingFavouriteData({required this.id, required this.type, required this.name, required this.shop, required this.createdOn, required this.lastModifiedBy, required this.createdBy, required this.isDeleted, required this.lastModified});

  factory ShoppingFavouriteData.createNew({required String type, required String name, required String shop, required int createdOn, required String lastModifiedBy, required String createdBy, required int isDeleted})
  {
    final uuid = Uuid();
    return ShoppingFavouriteData
    (
      id: uuid.v4(),
      type: type,
      name: name,
      shop: shop,
      createdOn: createdOn,
      lastModifiedBy: lastModifiedBy.toString(),
      createdBy: createdBy,
      isDeleted: isDeleted,
      lastModified: DateTime.now().millisecondsSinceEpoch,
    );
  }

  factory ShoppingFavouriteData.fromJson(Map<String, dynamic> json)
  {
    return ShoppingFavouriteData
    (
      id: json['id'],
      type: json['type'],
      name: json['name'],
      shop: json['shop'],
      createdOn: json['createdOn'],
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
      'type': type,
      'name': name,
      'shop': shop,
      'createdOn': createdOn,
      'lastModifiedBy': lastModifiedBy,
      'createdBy': createdBy,
      'isDeleted': isDeleted,
      'lastModified': lastModified
    };
  }

  Map<String, dynamic> toMap()
  {
    return
    {
      'id': id,
      'type': type,
      'name': name,
      'shop': shop,
      'createdOn': createdOn,
      'lastModifiedBy': lastModifiedBy,
      'createdBy': createdBy,
      'isDeleted': isDeleted,
      'lastModified': lastModified
    };
  }

  factory ShoppingFavouriteData.fromMap(Map<String, dynamic> map)
  {
    return ShoppingFavouriteData
    (
      id: map['id'],
      type: map['type'],
      name: map['name'],
      shop: map['shop'],
      createdOn: map['createdOn'],
      lastModifiedBy: map['lastModifiedBy'],
      createdBy: map['createdBy'],
      isDeleted: map['isDeleted'],
      lastModified: map['lastModified']
    );
  }
}

