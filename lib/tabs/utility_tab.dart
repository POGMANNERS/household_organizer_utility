import 'package:flutter/material.dart';
import 'package:house_management_app/forms/meterstat_form.dart';
import 'package:house_management_app/models/utilities/meter_data.dart';
import 'package:house_management_app/models/utilities/meter_stat_data.dart';
import 'package:house_management_app/services/show_error_service.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;

import '../forms/meter_form.dart';
import '../forms/utility_form.dart';
import '../interfaces/database_interface.dart';
import '../l10n/app_localizations.dart';
import '../models/attachment_data.dart';
import '../models/utilities/utility_data.dart';
import '../services/attachment_services.dart';


class UtilityTab extends StatefulWidget {
  final UtilityData utility;
  final List<MeterData> meters;
  final Map<String, List<MeterStatData>> meterStats;
  const UtilityTab({super.key, required this.utility, required this.meters, required this.meterStats});


  @override
  State<UtilityTab> createState() => UtilityTabState();
}

class UtilityTabState extends State<UtilityTab>
{
  late AppLocalizations l10n;
  late UtilityData _utility;
  late List<MeterData> _meters;
  late Map<String, List<MeterStatData>> _meterStats;
  late List<AttachmentData> _attachments;
  late AttachmentService _attachmentService;
  late String _nextBillingDay;

  bool _isLoading = true;
  String? errorMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState()
  {
    super.initState();
    _utility = widget.utility;
    _meters = widget.meters;
    _meterStats = widget.meterStats;
    _nextBillingDay = _getNextBillingDay(_meters);

    _attachmentService = AttachmentService(parentType: "utilities", parentId: _utility.id);
    _attachments = [];
    _loadAttachments();
  }

  Future<void> _addAttachment(List<AttachmentData> attachments) async
  {
    for (AttachmentData attachment in attachments)
    {
      if (!_attachments.any((item)
      {
        print("ADDATTACHMENT: ${p.basename(item.path)} ${p.basename(attachment.path)}");
        return item.md5hash == attachment.md5hash;
      })
      )
      {
        try
        {
          await _attachmentService.saveAttachmentsToDatabase(context, [attachment], "utilities", widget.utility.id);
          await _loadAttachments();
        }
        catch (e)
        {
          if(mounted) showError(context, l10n.utility_tab_failed_to_add_attachment(e.toString()));
          continue;
        }
      }
    }
    await _loadAttachments();
  }

  Future<void> _removeAttachment(AttachmentData attachment) async
  {
    try
    {
      await DatabaseInterface.instance.deleteAttachment(attachment.id);
      await _loadAttachments();
    }
    catch (e)
    {
      if(mounted) showError(context, l10n.utility_tab_failed_to_delete_attachment(e.toString()));
    }
  }

  @override
  Widget build(BuildContext context)
  {
    if (errorMessage != null) {
      return Center(child: Text(errorMessage!, style: TextStyle(color: Colors.red)));
    }

    if (_isLoading)
    {
      return Center(child: CircularProgressIndicator());
    }

    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: ListView(
          children: [
            Card(
              shape: ContinuousRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                  side: BorderSide(color: Theme.of(context).colorScheme.outline),
              ),
              child: Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.utility_tab_provider(_utility.provider), style: TextStyle(fontSize: 18 ),),
                        Text(l10n.utility_tab_next_billing_day(_nextBillingDay), style: TextStyle(fontSize: 18 ),),
                      ],
                    ),
                    IconButton(onPressed: () async {
                      final result = await showModalBottomSheet(
                        context: context,
                        isScrollControlled: true,
                        builder: (_) {
                          return UtilityForm(utility: widget.utility);
                        },
                      );
                      if (result is UtilityData) {
                        setState(() {
                          _utility = result;
                        });
                        print('Updated Utility: $result');
                      }
                    }, icon: Icon(Icons.edit_outlined)
                    ),
                  ],
                ),
              ),
            ),

            ..._meters.map((meter)
            {
              return Card(
                shape: ContinuousRectangleBorder(
                    borderRadius: BorderRadius.circular(7),
                    side: BorderSide(color: Theme
                        .of(context)
                        .colorScheme
                        .outline)
                ),
                margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
                child: InkWell(
                  onLongPress: () async {
                    final result = await showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) {
                        return MeterForm(meter: meter, utilityId: _utility.id);
                      },
                    );
                    if (result is MeterData) {
                      setState(() {
                        _meters[_meters.indexWhere((m) => m.id == result.id)] = result;
                        _nextBillingDay = _getNextBillingDay(_meters);
                      });
                      //await _loadData();
                      print('Updated Meter: $result');
                    }
                    else if (result is String)
                    {
                      setState(() {
                        _meters.removeWhere((m) => m.id == result);
                        _nextBillingDay = _getNextBillingDay(_meters);
                      });
                    }
                  },
                  child: ExpansionTile(
                      title: Text(meter.name,
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(l10n.utility_tab_billing_day(convertBillingDay(
                          meter.billingType, meter.billingDay))),
                      children: [
                      ...?_meterStats[meter.id]?.map((stat) => InkWell(
                        onLongPress: () async {
                          final result = await showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) {
                              return MeterStatForm(meterId: meter.id, meterStat: stat,);
                            },
                          );
                          if (result is MeterStatData) {
                            setState(() {
                              _meterStats[meter.id]?.add(result);
                            });
                            print('Added Meter: $result');
                          }
                          else if (result is String)
                          {
                            setState(() {
                              _meterStats[meter.id]?.removeWhere((s) => s.id == result);
                            });
                          }
                        },
                        child: Padding(
                            padding: const EdgeInsets.only(left: 12),
                            child: ListTile(
                              trailing: Text(convertDate(stat.date)),
                              title: Text("${stat.amount.toString()} ${stat.unit}",
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w500)),
                            ),
                          ),
                      )
                      ),
                      ListTile
                      (
                        title: TextButton.icon(onPressed: () async {
                          final result = await showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            builder: (_) {
                              return MeterStatForm(meterId: meter.id);
                            },
                          );
                          if (result is MeterStatData) {
                            setState(() {
                              _meterStats.putIfAbsent(meter.id, () => []).add(result);
                            });
                            print('Added Meter: $result');
                          }
                        }, icon: Icon(Icons.add), label: Text(l10n.utility_tab_add_meter_stat)),
                      )
                    ]
                  ),
                ),
              );
            }),
            ListTile
              (
              title: TextButton.icon(onPressed: () async {
                final result = await showModalBottomSheet(
                  context: context,
                  isScrollControlled: true,
                  builder: (_) {
                    return MeterForm(utilityId: _utility.id);
                  },
                );
                if (result is MeterData) {
                  setState(() {
                    _meters.add(result);
                    _nextBillingDay = _getNextBillingDay(_meters);
                  });
                  print('Added Meter: $result');
                }
              }, icon: Icon(Icons.add), label: Text(l10n.utility_tab_add_meter)),
            ),
            Card (
              shape: ContinuousRectangleBorder(
                borderRadius: BorderRadius.circular(7),
                side: BorderSide(color: Theme.of(context).colorScheme.outline)
              ),
              child: ExpansionTile(
                      title: Text(l10n.common_attachments, style: TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Text(l10n.common_tap_to_view_files(_attachments.length)),
                      children:[ ..._attachments.map((attachment) {
                        if (attachment.isDeleted == 1) return SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(left: 16, right: 4 , bottom: 8),
                            child: Card(
                              elevation: 5,
                              child: InkWell(
                                onTap: () async {
                                  _attachmentService.isImageFile(attachment.path) ? ImageViewer.show(context, attachment.path) : await OpenFilex.open(attachment.path);
                                },
                                onLongPress: () async
                                {
                                  final bool? confirmDelete = await showDialog<bool>
                                    (
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: Text(l10n.common_confirm_delete_attachment),
                                        actions: [
                                          IconButton(onPressed: () => Navigator.pop(context, false), icon: Icon(Icons.close_outlined)),
                                          IconButton(onPressed: () => Navigator.pop(context, true), icon: Icon(Icons.check))
                                        ],
                                      ));
                                  if (confirmDelete == true)
                                  {
                                    setState(() {
                                      _removeAttachment(attachment);
                                    });
                                  }
                                },
                                child: Container
                                (
                                  decoration: BoxDecoration(border: Border.all(color: Theme.of(context).colorScheme.onPrimary, width: 2),borderRadius: BorderRadius.circular(8)),
                                  child: Padding
                                  (
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                    child: Row
                                    (
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Icon(Icons.insert_drive_file_outlined),
                                        Flexible(
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                            child: Text(
                                              p.basename(attachment.path),
                                              overflow: TextOverflow.ellipsis, // or TextOverflow.fade
                                              softWrap: false,
                                            ),
                                          ),
                                        ),
                                        Text(p.basename(convertDate(attachment.lastModified)), style: TextStyle(color: Theme.of(context).colorScheme.outline.withAlpha(150)),),
                                      ],
                                    ),
                                  )
                                ),
                              ),
                            )
                          );
                        }),
                        ListTile
                          (
                          title: TextButton.icon(onPressed: () async {
                            final List<AttachmentData> result = await _attachmentService.showAttachmentOptions(context);
                            if (result.isNotEmpty)
                            {
                              setState(() {
                                _addAttachment(result);
                              });
                            }
                          }, icon: Icon(Icons.add), label: Text(l10n.common_add_attachment)),
                        ),
                      ]
                    )
            ),
          ],
        ),
    );
  }

  Future<void> _loadAttachments() async
  {
    List<AttachmentData> attachments = [];

    attachments = await DatabaseInterface.instance.getAllAttachmentsOf("utilities",_utility.id,false);

    setState(() {
      _attachments = attachments;
      _isLoading = false;
    });
  }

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

String convertBillingDay(String type, int billingDay)
{
  if (type == "monthly")
  {
    return "$billingDay.";
  }
  else
  {
    int month = billingDay ~/ 100;
    int day = billingDay % 100;
    return "$month/$day";
  }
}

MeterData _getClosestBillingDay(List<MeterData> meters)
{
  int today = DateTime.now().day;
  int thisMonth = DateTime.now().month;
  int closestDay = 31;
  int closestMonth = 12;
  MeterData closestMeter = meters.first;

  for (MeterData meter in meters)
  {
    int billDay;
    int billMonth;
    (billMonth, billDay) = _calculateBillingDate(meter.billingDay);
    print("THISMONTH: $thisMonth THISDAY: $today");
    print("BILLMONTH: $billMonth BILLDAY: $billDay");

    if (billMonth == 0) // monthly
    {
      if (billDay >= today && billDay < closestDay)
      {
        closestDay = billDay;
        closestMonth = billDay <= today ? thisMonth+1 : thisMonth;
        closestMeter = meter;
      }
    }
    else // yearly this month
    {
      if (billDay >= today && billDay < closestDay && closestMonth == billMonth)
      {
        closestDay = billDay;
        closestMeter = meter;
      }
    }
  }
  print("CLOSESTMETER: ${closestMeter.billingDay}");
  return closestMeter;
}

String _getNextBillingDay(List<MeterData> meters)
{
  if (meters.isEmpty) return "N/A";
  MeterData closestMeter = _getClosestBillingDay(meters);

  DateTime now = DateTime.now();
  DateTime nextBillingDate;

  if (closestMeter.billingDay < 100)
  {
    nextBillingDate = DateTime(now.year, now.month, closestMeter.billingDay);

    if (nextBillingDate.isBefore(now))
    {
      nextBillingDate = DateTime(now.year, now.month + 1, closestMeter.billingDay);
    }
  }
  else
  {
    int month = closestMeter.billingDay ~/ 100;
    int day = closestMeter.billingDay % 100;

    nextBillingDate = DateTime(now.year, month, day);
    if (nextBillingDate.isBefore(now))
    {
      nextBillingDate = DateTime(now.year + 1, month, day);
    }
  }

  return DateFormat('yyyy. MM. dd.').format(nextBillingDate);
}

(int, int) _calculateBillingDate(int billingDay)
{
  if (billingDay < 100)
  {
    return (0,billingDay);
  }
  else
  {
    int month = billingDay ~/ 100;
    int day = billingDay % 100;

    return (month, day);
  }
}