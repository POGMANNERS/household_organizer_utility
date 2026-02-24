import 'package:flutter/material.dart';
import 'package:house_management_app/interfaces/database_interface.dart';
import 'package:house_management_app/models/utilities/meter_data.dart';
import 'package:house_management_app/models/utilities/meter_stat_data.dart';
import 'package:house_management_app/models/utilities/utility_data.dart';
import 'package:house_management_app/tabs/utility_tab.dart';
import '../forms/utility_form.dart';
import '../l10n/app_localizations.dart';

class UtilitiesPage extends StatefulWidget
{
  const UtilitiesPage({super.key});

  @override
  State<UtilitiesPage> createState() => _UtilitiesPageState();
}

class _UtilitiesPageState extends State<UtilitiesPage> with TickerProviderStateMixin
{
  TabController? _tabController;
  bool _isLoading = true;

  List<UtilityData> _allUtilities = [];
  Map<String, List<MeterData>> _allMeters = {};
  Map<String, List<MeterStatData>> _allMeterStats = {};

  @override
  void initState()
  {
    super.initState();
    _loadData();
  }


  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context)
  {
    if (_isLoading)
    {
      return Center(child: CircularProgressIndicator(),);
    }
    if (_tabController == null)
    {
      return Center(child: Text(AppLocalizations.of(context)!.utilities_page_no_utilities_found),);
    }
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton.icon(
            icon: Icon(Icons.add),
            label: Text(AppLocalizations.of(context)!.utilities_page_new_utility),
            onPressed: () async {
              final result = await showModalBottomSheet
              (
                context: context,
                isScrollControlled: true,
                builder: (context) => UtilityForm()
              );

              if (result is UtilityData || result is String)
              {
                await _loadData();
                print('New utility: $result');
                //saveUtility(result);
              }
            },
          ),
          if(_allUtilities.isNotEmpty) TextButton.icon(
            icon: Icon(Icons.delete_outline),
            label: Text(AppLocalizations.of(context)!.utilities_page_remove_utility),
            onPressed: () async {
              final result = await _showRemoveUtilityDialog(context);
              print("RESULT OF REMOVE: $result");
              if (result is String)
              {
                print("TIME TO REMOVE: $result");
                await DatabaseInterface.instance.deleteUtility(result);
                await _loadData();
              }
            }
          )
        ],
        bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: _allUtilities.map((u) => Tab(text: u.name)).toList(),
        )
      ),
      body: TabBarView(
        controller: _tabController,
        children: _allUtilities.map((utility)
        {
          final List<MeterData> meters = _allMeters[utility.id] ?? [];
          final Map<String, List<MeterStatData>> meterStats = {
            for (final meter in meters)
              if (_allMeterStats.containsKey(meter.id))
                meter.id: _allMeterStats[meter.id]!
          };
          return UtilityTab(utility: utility, meters: meters, meterStats: meterStats);
        }).toList(),
      ),
    );
  }

  Future<String?> _showRemoveUtilityDialog(BuildContext context) async
  {
    return showDialog(
        context: context,
        builder: (context)
        {
          return AlertDialog(
            title: Text(AppLocalizations.of(context)!.utilities_page_remove_a_utility),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _allUtilities.length,
                itemBuilder: (context, index)
                {
                  final UtilityData utility = _allUtilities[index];
                  return ListTile(
                    title: Text(utility.name),
                    subtitle: Text(utility.provider),
                    trailing: const Icon(Icons.delete_outline),
                    onTap: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (BuildContext ctx) => AlertDialog(
                          title: Text(utility.name),
                          content: Text(AppLocalizations.of(context)!.utilities_page_are_you_sure_remove),
                          actions: [
                            TextButton.icon(onPressed: () => Navigator.pop(ctx, false), label: Text(AppLocalizations.of(context)!.common_cancel), icon: Icon(Icons.close),),
                            TextButton.icon(onPressed: () => Navigator.pop(ctx, true), label: Text(AppLocalizations.of(context)!.common_remove), icon: Icon(Icons.delete_outline),),
                          ],
                        ),
                      );
                      if (confirm == true)
                      {
                        if(context.mounted) Navigator.pop(context, utility.id);
                      }
                    }
                  );
                }
              ),
            ),
            actions: [
              TextButton.icon(onPressed: () => Navigator.pop(context), label: Text(AppLocalizations.of(context)!.common_cancel), icon: Icon(Icons.close),)
            ],
          );
        }
    );
  }

  Future<void> _loadData() async
  {
    setState(() {
      _isLoading = true;
    });

    List<UtilityData> dbUtilities = [];
    List<MeterData> dbMeters = [];
    List<MeterStatData> dbMeterStats = [];

    List<UtilityData> allUtilities = [];
    Map<String, List<MeterData>> allMeters = {};
    Map<String, List<MeterStatData>> allMeterStats = {};

    try {
      dbUtilities = await DatabaseInterface.instance.getAllUtilities(false);
      print('Utilities loaded');
    } catch (e) {
      print('Failed to load utilities: $e');
    }

    try {
      dbMeters = await DatabaseInterface.instance.getAllMeters(false);
      print('Meters loaded');
    } catch (e) {
      print('Failed to load meters: $e');
    }

    try {
      dbMeterStats = await DatabaseInterface.instance.getAllMeterStats(false);
      print('Meter stats loaded');
    } catch (e) {
      print('Failed to load meter stats: $e');
    }


    if(dbUtilities.isNotEmpty)
    {
      allUtilities = dbUtilities;

      for (MeterData meter in dbMeters)
      {
        allMeters.putIfAbsent(meter.utilityId, () => []).add(meter);
      }

      for (MeterStatData stat in dbMeterStats)
      {
        allMeterStats.putIfAbsent(stat.meterId, () => []).add(stat);
      }
    }

    _tabController?.dispose();
    _tabController = TabController(length: allUtilities.length, vsync: this);

    setState(() {
      _allUtilities = allUtilities;
      _allMeters = allMeters;
      _allMeterStats = allMeterStats;
      _isLoading = false;
    });
  }
}
