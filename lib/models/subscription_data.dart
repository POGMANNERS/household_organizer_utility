import 'package:uuid/uuid.dart';

class SubscriptionData {
  final String id;
  final String provider;
  final String plan;
  final int beginDate;
  final String billingType;
  final int billingDay;
  final int isActive;
  final double price;
  final int isDeleted;
  final int lastModified;

  SubscriptionData({required this.id, required this.provider,required this.plan,required this.beginDate, required this.billingType, required this.billingDay, required this.isActive, required this.price, required this.isDeleted, required this.lastModified});

  factory SubscriptionData.createNew({required String provider, required String plan, required int beginDate, required String billingType, required int billingDay, required int isActive, required double price, required int isDeleted})
  {
    return SubscriptionData(
      id: Uuid().v4(),
      provider:  provider,
      plan: plan,
      beginDate: beginDate,
      billingType: billingType,
      billingDay: billingDay,
      isActive: isActive,
      price: price,
      isDeleted: isDeleted,
      lastModified: DateTime.now().millisecondsSinceEpoch
    );
  }

  factory SubscriptionData.fromJson(Map<String, dynamic> json)
  {
    return SubscriptionData(
      id: json['id'],
      provider: json['provider'],
      plan: json['plan'],
      beginDate: json['beginDate'],
      billingType: json['billingType'],
      billingDay: json['billingDay'],
      isActive: json['isActive'],
      price: json['price'],
      isDeleted: json['isDeleted'],
      lastModified: json['lastModified']
    );
  }

  Map<String, dynamic> toMap()
  {
    return
      {
        'id': id,
        'provider': provider,
        'plan': plan,
        'beginDate': beginDate,
        'billingType': billingType,
        'billingDay': billingDay,
        'isActive': isActive,
        'price': price,
        'isDeleted': isDeleted,
        'lastModified': lastModified
      };
  }

  factory SubscriptionData.fromMap(Map<String, dynamic> map)
  {
    return SubscriptionData(
      id: map['id'],
      provider: map['provider'],
      plan: map['plan'],
      beginDate: map['beginDate'],
      billingType: map['billingType'],
      billingDay: map['billingDay'],
      isActive: map['isActive'],
      price: map['price'],
      isDeleted: map['isDeleted'],
      lastModified: map['lastModified']
    );
  }
}
