class DeviceData {
  final String id;
  final String name;
  final String groupId;
  final String publicAuthKey;
  final String publicEncKey;
  final int isDeleted;
  final int lastSynced;

  DeviceData({required this.id, required this.name, required this.groupId, required this.publicAuthKey, required this.publicEncKey, required this.isDeleted, required this.lastSynced});

  factory DeviceData.fromJson(Map<String, dynamic> json)
  {
    return DeviceData(
      id: json['id'],
      name: json['name'],
      groupId: json['groupId'],
      publicAuthKey: json['publicAuthKey'],
      publicEncKey: json['publicEncKey'],
      isDeleted: json['isDeleted'],
      lastSynced: json['lastSynced']
    );
  }

  Map<String, dynamic> toMap()
  {
    return
      {
        'id': id,
        'name': name,
        'groupId': groupId,
        'publicAuthKey': publicAuthKey,
        'publicEncKey': publicEncKey,
        'isDeleted': isDeleted,
        'lastSynced': lastSynced
      };
  }

  factory DeviceData.fromMap(Map<String, dynamic> map)
  {
    return DeviceData(
        id: map['id'],
        name: map['name'],
        groupId: map['groupId'],
        publicAuthKey: map['publicAuthKey'],
        publicEncKey: map['publicEncKey'],
        isDeleted: map['isDeleted'],
        lastSynced: map['lastSynced']
    );
  }
}
