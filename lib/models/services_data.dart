import 'package:house_management_app/models/subscription_data.dart';
import 'package:house_management_app/models/utilities/utility_data.dart';

import 'utilities/meter_data.dart';
import 'utilities/meter_stat_data.dart';

abstract class ServiceItem
{
  String get name;
}

class UtilityItem implements ServiceItem
{
  final UtilityData data;
  final List<MeterData> meters;
  final Map<String, List<MeterStatData>> meterStats;

  UtilityItem(this.data, this.meters, this.meterStats);

  @override
  String get name => data.name;
}

class SubscriptionItem implements ServiceItem
{
  final SubscriptionData data;

  SubscriptionItem(this.data);

  @override
  String get name => '${data.provider} ${data.plan}';
}