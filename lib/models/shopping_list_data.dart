import 'package:uuid/uuid.dart';

class ShoppingListData
{
  final String id;
  final String type;
  final String name;
  final double quantity;
  final double fulfilledQuantity;
  final String unit;
  final String shop;
  final int createdOn;
  final String lastModifiedBy;
  final String createdBy;
  final int isDeleted;
  final int lastModified;

  ShoppingListData({required this.id, required this.type, required this.name, required this.quantity, required this.fulfilledQuantity, required this.unit, required this.shop, required this.createdOn, required this.lastModifiedBy, required this.createdBy, required this.isDeleted, required this.lastModified});

  factory ShoppingListData.createNew({required String type, required String name, required double quantity, required double fulfilledQuantity, required String unit, required String shop, required int createdOn, required String lastModifiedBy, required String createdBy, required int isDeleted})
  {
    final uuid = Uuid();
    return ShoppingListData
    (
      id: uuid.v4(),
      type: type,
      name: name,
      quantity: quantity,
      fulfilledQuantity: fulfilledQuantity,
      unit: unit,
      shop: shop,
      createdOn: createdOn,
      lastModifiedBy: lastModifiedBy,
      createdBy: createdBy,
      isDeleted: isDeleted,
      lastModified: DateTime.now().millisecondsSinceEpoch,
    );
  }

  factory ShoppingListData.fromJson(Map<String, dynamic> json)
  {
    return ShoppingListData
    (
      id: json['id'],
      type: json['type'],
      name: json['name'],
      quantity: json['quantity'],
      fulfilledQuantity: json['fulfilledQuantity'],
      unit: json['unit'],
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
      'quantity': quantity,
      'fulfilledQuantity': fulfilledQuantity,
      'unit': unit,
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
      'quantity': quantity,
      'fulfilledQuantity': fulfilledQuantity,
      'unit': unit,
      'shop': shop,
      'createdOn': createdOn,
      'lastModifiedBy': lastModifiedBy,
      'createdBy': createdBy,
      'isDeleted': isDeleted,
      'lastModified': lastModified
    };
  }

  factory ShoppingListData.fromMap(Map<String, dynamic> map)
  {
    return ShoppingListData
    (
      id: map['id'],
      type: map['type'],
      name: map['name'],
      quantity: map['quantity'],
      fulfilledQuantity: map['fulfilledQuantity'],
      unit: map['unit'],
      shop: map['shop'],
      createdOn: map['createdOn'],
      lastModifiedBy: map['lastModifiedBy'],
      createdBy: map['createdBy'],
      isDeleted: map['isDeleted'],
      lastModified: map['lastModified']
    );
  }
}

