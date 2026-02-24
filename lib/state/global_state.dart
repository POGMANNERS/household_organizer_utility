import 'package:flutter/cupertino.dart';
import 'package:house_management_app/models/device_data.dart';
import 'package:house_management_app/models/user_data.dart';

import '../interfaces/database_interface.dart';
import '../models/group_data.dart';

class GlobalState extends ChangeNotifier
{
  UserData? currentUser;
  GroupData? currentGroup;
  List<DeviceData> devices = [];

  Future<void> loadData() async
  {
    currentUser = await DatabaseInterface.instance.getUser(false);
    currentGroup = await DatabaseInterface.instance.getGroup(false);
    devices = await DatabaseInterface.instance.getAllDevices(false);
    notifyListeners();
  }

  void setUser(UserData user)
  {
    currentUser = user;
    notifyListeners();
  }

  void setGroup(GroupData group)
  {
    currentGroup = group;
    notifyListeners();
  }

  void addDevices(DeviceData device)
  {
    devices.add(device);
    notifyListeners();
  }

  String getNameById(String id)
  {
    String name = "Unknown Device";
    if (currentUser == null || id.isEmpty) return name;
    if (currentUser?.id == id) return currentUser!.name;

    for (var device in devices)
    {
      if (device.id == id)
      {
        name = device.name;
        break;
      }
    }
    return name;
  }
}