import 'package:flutter/material.dart';
import 'package:house_management_app/models/utilities/meter_data.dart';
import 'package:house_management_app/models/utilities/meter_stat_data.dart';
import 'package:intl/intl.dart';
import '../models/utilities/utility_data.dart';

class UtilityMeterMeterStatsForm extends StatefulWidget
{
  final UtilityData? utility;
  final List<MeterData>? meters;
  final Map <String, List<MeterStatData>>? meterStats;

  const UtilityMeterMeterStatsForm({this.utility,this.meters,this.meterStats, super.key});

  @override
  State<StatefulWidget> createState() => _UtilityMeterMeterStatsFormState();
}

class _UtilityMeterMeterStatsFormState extends State<UtilityMeterMeterStatsForm>
{
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _providerController;

  late List<MeterData> _meters;
  late Map<String, List<MeterStatData>> _meterStats;

  @override
  void initState()
  {
    super.initState();
    _nameController = TextEditingController(text: widget.utility?.name ?? '');
    _providerController = TextEditingController(text: widget.utility?.provider ?? '');

    _meters = widget.meters ?? [];
    _meterStats = widget.meterStats ?? {};

  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.utility != null;
    
    return Padding(
      padding: EdgeInsets.only(
          left: 16.0,
          right: 16.0,
          top: 16.0,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16.0,
      ),
      child: Wrap(
        children: [
          Text(isEditing ? 'Edit Utility' : 'New Utility', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),),
          Form(
              key: _formKey,
              child: Column(
            children: [
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(labelText: 'Utility Name'),
                validator: (value) => value==null || value.isEmpty ? 'Required' : null,
              ),
              TextFormField(
                controller: _providerController,
                decoration: InputDecoration(labelText: 'Provider Name'),
              ),
              SizedBox(height: 16,),
              Text('Meters:', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),),
              SizedBox(height: 8,),

              ..._meters.map((meter) {
                final stats = _meterStats[meter.id] ?? [];
                return Card(
                  shape: ContinuousRectangleBorder(
                      borderRadius: BorderRadius.circular(7),
                      side: BorderSide(color: Theme.of(context).colorScheme.outline)),
                  child: ExpansionTile
                    (
                      title: Text(meter.name),
                      subtitle: Text(meter.description),
                      trailing: IconButton(onPressed: () => _showMeterDialog(context, existingMeter: meter), icon: Icon(Icons.edit)),
                      children:
                        stats.map((stat) => ListTile(
                          title: Text('Date: ${convertDate(stat.date)}'),
                          subtitle: Text('Amount: ${stat.amount}'),
                          trailing: IconButton(onPressed: () => _showMeterStatDialog(context, meterId: meter.id, existingStat: stat), icon: Icon(Icons.edit)),
                        )).toList()
                        ..add(ListTile
                              (
                                title: TextButton.icon(onPressed: () => _showMeterStatDialog(context, meterId: meter.id, existingStat: null), icon: Icon(Icons.add), label: Text("Add meter stat")),
                              )
                             )
                    ),
                );
              }),
              
              TextButton.icon(onPressed: () => _showMeterDialog(context), icon: Icon(Icons.add), label: Text("Add Meter")),

              Row(
                children: [
                  TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel')),
                  SizedBox(height: 8,),
                  ElevatedButton(onPressed: () {
                    if (_formKey.currentState!.validate())
                      {
                        final utility = UtilityData(
                          id: widget.utility?.id ?? "",
                          name: _nameController.text.trim(),
                          provider: _providerController.text.trim(),
                          type: 'default',
                          isDeleted: 0,
                          lastModified: DateTime.now().millisecondsSinceEpoch
                        );
                  
                        Navigator.pop(context, utility);
                      }
                  }, child: Text(isEditing ? 'Update' : 'Create')),
                ],
              )
            ],
          ))
        ],
      ),
    );
  }

  void _showMeterDialog(BuildContext context, {MeterData? existingMeter})
  {
    final nameController = TextEditingController(text: existingMeter?.name ?? "");
    final descriptionController = TextEditingController(text: existingMeter?.description ?? "");
    bool isMonthly = existingMeter != null ? existingMeter.billingType == "monthly" : true;

    showDialog
      (
        context: context,
        builder: (context) {
          return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(existingMeter==null ? 'Add Meter' : 'Modify Meter'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: nameController,
                    decoration: InputDecoration(labelText: 'Name'),
                  ),
                  TextField(
                    controller: descriptionController,
                    decoration: InputDecoration(labelText: 'Description'),
                  ),
                  SwitchListTile(
                      title: Text(isMonthly ? "Monthly billing" : "Yearly billing"),
                      secondary: Icon(isMonthly ? Icons.calendar_month : Icons.event),
                      value: isMonthly,
                      onChanged: (bool value) {
                        setState(() {
                          isMonthly = value;
                        });
                      }),
                ],
              ),
              actions: [
                TextButton(onPressed: () => Navigator.pop(context), child: (Text('Cancel'))),
                ElevatedButton(onPressed: () {
                  if (nameController.text.trim().isEmpty) return;

                  MeterData newMeter = MeterData(
                      id: existingMeter?.id ??"",
                      name: nameController.text.trim(),
                      billingType: isMonthly ? "monthly" : "yearly",
                      billingDay: existingMeter?.billingDay ?? 1,
                      utilityId: existingMeter?.utilityId ?? widget.utility?.id ?? "",
                      description: descriptionController.text.trim(),
                      isDeleted: 0,
                      lastModified: DateTime.now().millisecondsSinceEpoch
                  );

                  setState(()
                  {
                    if (existingMeter==null)
                    {
                      _meters.add(newMeter);
                    }
                    else
                    {
                      final index = _meters.indexWhere((m) => m.id == existingMeter.id);
                      if (index != -1)
                      {
                        _meters[index] = newMeter;
                      }
                      _meterStats.putIfAbsent(newMeter.id, () => []);
                    }
                  });
                  Navigator.pop(context);
                }, child: Text("Save"),)
              ],
            );
          }
        );
      }
    );
  }

  void _showMeterStatDialog(BuildContext context, {required String meterId, required MeterStatData? existingStat})
  {
    DateTime statDate = existingStat != null ? DateTime.fromMillisecondsSinceEpoch(existingStat.date) : DateTime.now();
    final amountController = TextEditingController(text: existingStat?.amount.toString() ?? '');

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(existingStat == null ? 'Add MeterStat' : 'Edit MeterStat'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ElevatedButton(
              onPressed: () async {
                  final result = await _pickDate(context, statDate);
                  if (result != null)
                  {
                    setState(()
                    {
                      statDate = result;
                    });
                  }
                },
              child: Text(DateFormat('yyyy. MM. dd.').format(statDate)),
            ),
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(labelText: 'Amount'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (amountController.text.trim().isEmpty) return;

              final MeterStatData newStat;
              if (existingStat != null)
              {
                newStat = MeterStatData(
                  id: existingStat.id,
                  meterId: meterId,
                  date: statDate.millisecondsSinceEpoch,
                  amount: double.tryParse(amountController.text.trim()) ?? 0,
                  unit: "awesome",
                  isDeleted: 0,
                  lastModified: DateTime.now().millisecondsSinceEpoch,
                );
              }
              else
              {
                 newStat = MeterStatData.createNew(
                  meterId: meterId,
                  date: statDate.millisecondsSinceEpoch,
                  amount: double.tryParse(amountController.text.trim()) ?? 0,
                  unit: "awesome",
                  isDeleted: 0,
                 );
              }

              setState(() 
              {
                final stats = _meterStats[meterId] ?? [];
                if (existingStat == null) 
                {
                  stats.add(newStat);
                } 
                else 
                {
                  final index = stats.indexWhere((s) => s.id == existingStat.id);
                  if (index != -1) stats[index] = newStat;
                }
                _meterStats[meterId] = stats;
              });

              Navigator.pop(context);
            },
            child: Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<DateTime?> _pickDate(BuildContext context, DateTime date) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null)
    {
      return picked;
    }
    return null;
  }
}

void saveData (MeterStatData stat)
{
  // Implement saving logic here
}

String convertDate(int millisecondsSinceEpoch)
{
  DateTime date = DateTime.fromMillisecondsSinceEpoch(millisecondsSinceEpoch);
  String dateText (DateTime a, DateTime b)
  {
    if (a.year == b.year && a.month == b.month && a.day == b.day)
    {
      return DateFormat('HH:mm').format(date);
    }
    else
    {
      return DateFormat('yyyy. MM. dd.').format(date);
    }
  }
  return dateText(date, DateTime.now());
}