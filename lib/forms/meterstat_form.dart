import 'package:flutter/material.dart';
import 'package:house_management_app/models/utilities/meter_stat_data.dart';
import 'package:house_management_app/services/show_error_service.dart';
import 'package:intl/intl.dart';
import '../interfaces/database_interface.dart';
import '../l10n/app_localizations.dart';

class MeterStatForm extends StatefulWidget
{
  final String meterId;
  final MeterStatData? meterStat;

  const MeterStatForm({this.meterStat, required this.meterId, super.key});

  @override
  State<StatefulWidget> createState() => _MeterStatFormState();
}

class _MeterStatFormState extends State<MeterStatForm>
{
  final _formKey = GlobalKey<FormState>();
  late AppLocalizations l10n;
  late TextEditingController _amountController;
  late TextEditingController _unitController;
  late DateTime _date;

  late bool _isNewMeterStat;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState()
  {
    super.initState();
    _amountController = TextEditingController(text: widget.meterStat?.amount.toString() ?? '');
    _unitController = TextEditingController(text: widget.meterStat?.unit ?? "");
    _date = widget.meterStat != null ? DateTime.fromMillisecondsSinceEpoch(widget.meterStat!.date) : DateTime.now();
    _isNewMeterStat = widget.meterStat == null;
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
          Text(_isNewMeterStat ? l10n.meter_stat_form_new_title : l10n.meter_stat_form_edit_title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),),
          Form(
              key: _formKey,
              child: Column(
            children: [
              SizedBox(height: 20,),
              FilledButton.icon(
                onPressed: () async {
                  final result = await _pickDate(context, _date);
                  if (result != null)
                  {
                    setState(()
                    {
                      _date = result;
                    });
                  }
                },
                label: Text(DateFormat('yyyy. MM. dd.').format(_date)),
                icon: Icon(Icons.date_range_outlined),
              ),
              TextFormField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(labelText: l10n.meter_stat_form_amount_label),
                validator: (value) => value==null || value.isEmpty ? l10n.common_required : null,
              ),
              TextFormField(
                controller: _unitController,
                decoration: InputDecoration(labelText: l10n.meter_stat_form_unit_label),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(onPressed: () => Navigator.pop(context), label: Text(l10n.common_cancel) , icon: Icon(Icons.close),),
                  SizedBox(height: 8,),
                  if (!_isNewMeterStat) TextButton.icon(onPressed: () async
                  {
                    try
                    {
                      await DatabaseInterface.instance.deleteMeterStat(widget.meterStat!.id);
                      if(context.mounted) Navigator.pop(context, widget.meterStat!.id);
                    }
                    catch (e)
                    {
                      if(context.mounted) showError(context, l10n.meter_stat_form_error_processing(e.toString()));
                    }
                  }, label: Text(l10n.common_remove), icon: Icon(Icons.delete_outline)),
                  if (!_isNewMeterStat) SizedBox(),
                  TextButton.icon(onPressed: () async {
                    if (_formKey.currentState!.validate())
                    {
                      final MeterStatData newStat;
                      if (!_isNewMeterStat)
                      {
                        newStat = MeterStatData(
                          id: widget.meterStat!.id,
                          meterId: widget.meterId,
                          date: _date.millisecondsSinceEpoch,
                          amount: double.tryParse(_amountController.text.trim()) ?? 0,
                          unit: _unitController.text.trim(),
                          isDeleted: 0,
                          lastModified: DateTime.now().millisecondsSinceEpoch,
                        );
                      }
                      else
                      {
                        newStat = MeterStatData.createNew(
                          meterId: widget.meterId,
                          date: _date.millisecondsSinceEpoch,
                          amount: double.tryParse(_amountController.text.trim()) ?? 0,
                          unit: _unitController.text.trim(),
                          isDeleted: 0,
                        );
                      }

                      try
                      {
                        await DatabaseInterface.instance.insertMeterStat(newStat);
                        if(context.mounted) Navigator.pop(context, newStat);
                      }
                      catch (e)
                      {
                        if(context.mounted) showError(context, l10n.meter_stat_form_error_processing(e.toString()));
                      }
                    }
                  },
                    label: Text(_isNewMeterStat ? l10n.common_create : l10n.common_update), icon: Icon(Icons.save_outlined)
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