import 'package:uuid/uuid.dart';

class MeterStatData {
  final String id;
  final int date;
  final double amount;
  final String unit;
  final String meterId;
  final int isDeleted;
  final int lastModified;

  MeterStatData({required this.id, required this.date, required this.amount, required this.unit, required this.meterId, required this.isDeleted, required this.lastModified});

  factory MeterStatData.createNew({required int date, required double amount, required String unit, required String meterId, required int isDeleted})
  {
    return MeterStatData(
        id: Uuid().v4(),
        date: date,
        amount: amount,
        unit: unit,
        meterId: meterId,
        isDeleted: isDeleted,
        lastModified: DateTime.now().millisecondsSinceEpoch);
  }

  factory MeterStatData.fromJson(Map<String, dynamic> json)
  {
    return MeterStatData(
      id: json['id'],
      date: json['date'],
      amount: json['amount'],
      unit: json['unit'],
      meterId: json['meterId'],
      isDeleted: json['isDeleted'],
      lastModified: json['lastModified'],
    );
  }

  Map<String, dynamic> toJson()
  {
    return
        {
          'id': id,
          'date': date,
          'amount': amount,
          'unit': unit,
          'meterId': meterId,
          'isDeleted': isDeleted,
          'lastModified': lastModified,
        };
  }

  Map<String, dynamic> toMap()
  {
    return
      {
        'id': id,
        'date': date,
        'amount': amount,
        'unit': unit,
        'meterId': meterId,
        'isDeleted': isDeleted,
        'lastModified': lastModified
      };
  }

  factory MeterStatData.fromMap(Map<String, dynamic> map)
  {
    return MeterStatData(
      id: map['id'],
      date: map['date'],
      amount: map['amount'],
      unit: map['unit'],
      meterId: map['meterId'],
      isDeleted: map['isDeleted'],
      lastModified: map['lastModified'],
    );
  }
}
