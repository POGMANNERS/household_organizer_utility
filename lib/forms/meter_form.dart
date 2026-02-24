import 'package:flutter/material.dart';
import 'package:house_management_app/interfaces/database_interface.dart';
import 'package:house_management_app/models/utilities/meter_data.dart';
import 'package:house_management_app/services/show_error_service.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';

class MeterForm extends StatefulWidget
{
  final MeterData? meter;
  final String utilityId;

  const MeterForm({this.meter, required this.utilityId, super.key});

  @override
  State<StatefulWidget> createState() => _MeterFormState();
}

class _MeterFormState extends State<MeterForm>
{
  final _formKey = GlobalKey<FormState>();
  late AppLocalizations l10n;
  late TextEditingController _nameController;
  late TextEditingController _descriptionController;
  late bool _isNewMeter;
  late bool _isMonthly;
  late int _billingDay;
  late DateTime _nextBillingDate;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState()
  {
    super.initState();
    _nameController = TextEditingController(text: widget.meter?.name ?? "");
    _descriptionController = TextEditingController(text: widget.meter?.description ?? "");
    _isNewMeter = widget.meter == null;
    _isMonthly = !_isNewMeter ? widget.meter?.billingType == "monthly" : true;
    _billingDay = widget.meter?.billingDay ?? 1;
    _nextBillingDate = _getNextBillingDay(_billingDay);
  }

  @override
  Widget build(BuildContext context) {

    return Padding(
      padding: EdgeInsets.only(
        left: 16.0,
        right: 16.0,
        top: 16.0,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16.0,
      ),
      child: Wrap(
        children: [
          Text(_isNewMeter ? l10n.meter_form_add_title : l10n.meter_form_modify_title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),),
          Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _nameController,
                    decoration: InputDecoration(labelText: l10n.meter_form_name_label),
                    validator: (value) => value==null || value.isEmpty ? l10n.common_required : null,
                  ),
                  TextFormField(
                    controller: _descriptionController,
                    decoration: InputDecoration(labelText: l10n.meter_form_description_label),
                  ),
                  SwitchListTile(
                      title: Text(_isMonthly ? l10n.meter_form_monthly_billing : l10n.meter_form_yearly_billing),
                      secondary: Icon(_isMonthly ? Icons.calendar_month : Icons.event),
                      value: _isMonthly,
                      onChanged: (bool value) {
                        setState(() {
                          _isMonthly = value;
                        });
                      }),
                  FilledButton.icon(
                    onPressed: () async {
                      final result = await _pickDate(context, _nextBillingDate);
                      if (result != null)
                      {
                        setState(()
                        {
                          _nextBillingDate = result;
                        });
                      }
                    },
                    label: Text(DateFormat('yyyy. MM. dd.').format(_nextBillingDate)),
                    icon: Icon(Icons.date_range_outlined),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(onPressed: () => Navigator.pop(context), label: Text(l10n.common_cancel), icon: Icon(Icons.close_outlined),),
                      SizedBox(height: 8,),
                      if (!_isNewMeter) TextButton.icon(onPressed: () async
                      {
                        try
                        {
                          await DatabaseInterface.instance.deleteMeter(widget.meter!.id);
                          if(context.mounted) Navigator.pop(context, widget.meter!.id);
                        }
                        catch (e)
                        {
                          if(context.mounted) showError(context, l10n.meter_form_error_deleting(e.toString()));
                        }
                      }, label: Text(l10n.common_remove), icon: Icon(Icons.delete_outline)),
                      if (!_isNewMeter) SizedBox(),
                      TextButton.icon(onPressed: () async {
                        if (_formKey.currentState!.validate())
                        {
                          MeterData newMeter;
                          if (_isNewMeter)
                          {
                            newMeter = MeterData.createNew(
                                name: _nameController.text.trim(),
                                billingType: _isMonthly ? "monthly" : "yearly",
                                billingDay: _isMonthly ? _nextBillingDate.day : (_nextBillingDate.month * 100 + _nextBillingDate.day),
                                utilityId: widget.utilityId,
                                description: _descriptionController.text.trim(),
                                isDeleted: 0
                            );
                          }
                          else
                          {
                            newMeter = MeterData(
                                id: widget.meter?.id ?? "",
                                name: _nameController.text.trim(),
                                billingType: _isMonthly ? "monthly" : "yearly",
                                billingDay: _isMonthly ? _nextBillingDate.day : (_nextBillingDate.month * 100 + _nextBillingDate.day),
                                utilityId: widget.utilityId,
                                description: _descriptionController.text.trim(),
                                isDeleted: 0,
                                lastModified: DateTime.now().millisecondsSinceEpoch
                            );
                          }
                          try
                          {
                            await DatabaseInterface.instance.insertMeter(newMeter);
                            if(context.mounted) Navigator.pop(context, newMeter);
                          }
                          catch (e)
                          {
                            if(context.mounted) showError(context, l10n.meter_form_error_saving(e.toString()));
                          }
                        }
                      },
                        label: Text(_isNewMeter ? l10n.common_create : l10n.common_update),
                        icon: Icon(Icons.save_outlined),
                      ),
                    ],
                  )
                ],
              ))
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

DateTime _getNextBillingDay(int billingDay)
{
  DateTime now = DateTime.now();
  DateTime nextBillingDate;

  if (billingDay < 100)
  {
    nextBillingDate = DateTime(now.year, now.month, billingDay);

    if (nextBillingDate.isBefore(now))
    {
      nextBillingDate = DateTime(now.year, now.month + 1, billingDay);
    }
  }
  else
  {
    int month = billingDay ~/ 100;
    int day = billingDay % 100;

    nextBillingDate = DateTime(now.year, month, day);
    if (nextBillingDate.isBefore(now))
    {
      nextBillingDate = DateTime(now.year + 1, month, day);
    }
  }

  return nextBillingDate;
}