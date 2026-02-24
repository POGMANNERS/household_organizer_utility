import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../interfaces/database_interface.dart';
import '../l10n/app_localizations.dart';
import '../models/subscription_data.dart';
import '../services/show_error_service.dart';

class SubscriptionForm extends StatefulWidget
{
  final SubscriptionData? subscription;

  const SubscriptionForm({this.subscription, super.key});

  @override
  State<StatefulWidget> createState() => _SubscriptionFormState();
}

class _SubscriptionFormState extends State<SubscriptionForm>
{
  final _formKey = GlobalKey<FormState>();
  late AppLocalizations l10n;
  late TextEditingController _providerController;
  late TextEditingController _planController;
  late TextEditingController _beginDateController;
  late bool _isMonthly;
  late TextEditingController _billingDayController;
  late int _isActive;
  late TextEditingController _priceController;
  late DateTime _beginDate;
  late DateTime _billingDate;
  late bool _isNewSubscription;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState()
  {
    super.initState();
    _isNewSubscription = widget.subscription == null;
    _providerController = TextEditingController(text: widget.subscription?.provider ?? '');
    _planController = TextEditingController(text: widget.subscription?.plan ?? '');
    _beginDate = _isNewSubscription ? DateTime.now() : DateTime.fromMillisecondsSinceEpoch(widget.subscription!.beginDate);
    _beginDateController = TextEditingController(text: DateFormat('yyyy-MM-dd').format(_beginDate));
    _isMonthly = _isNewSubscription ? true : widget.subscription!.billingType == "monthly";
    _billingDate = _isNewSubscription ? DateTime.now() : _getNextBillingDay(widget.subscription!.billingDay);
    _billingDayController = TextEditingController(text: DateFormat('yyyy-MM-dd').format(_billingDate));
    _isActive = widget.subscription?.isActive ?? 1;
    _priceController = TextEditingController(text: widget.subscription?.price.toString() ?? '');

  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.subscription != null;

    return Padding(
      padding: EdgeInsets.only(
        left: 16.0,
        right: 16.0,
        top: 16.0,
        bottom: MediaQuery.of(context).viewInsets.bottom + 16.0,
      ),
      child: Wrap(
        children: [
          Text(isEditing ? l10n.subscription_form_edit_title : l10n.subscription_form_new_title, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),),
          Form(
              key: _formKey,
              child: Column(
                children: [
                  TextFormField(
                    controller: _providerController,
                    decoration: InputDecoration(labelText: l10n.subscription_form_provider_label),
                  ),
                  TextFormField(
                    controller: _planController,
                    decoration: InputDecoration(labelText: l10n.subscription_form_plan_label),
                  ),
                  TextFormField(
                    controller: _beginDateController,
                    decoration: InputDecoration(labelText: l10n.subscription_form_begin_date_label, suffixIcon: Icon(Icons.calendar_today)),
                    readOnly: true,
                    onTap: () async {
                      final DateTime? picked = await showDatePicker(context: context, initialDate: _beginDate, firstDate: DateTime(2000), lastDate: DateTime(2100));
                      if (picked != null)
                        {
                          setState(() {
                            _beginDate = picked;
                            _beginDateController.text = DateFormat('yyyy-MM-dd').format(picked);
                          });
                        }
                    },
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
                  TextFormField(
                    controller: _billingDayController,
                    decoration: InputDecoration(labelText: l10n.subscription_form_billing_day_label, suffixIcon: Icon(Icons.calendar_today)),
                    readOnly: true,
                    onTap: () async {
                      final DateTime? picked = await showDatePicker(context: context, initialDate: _beginDate, firstDate: DateTime(2000), lastDate: DateTime(2100));
                      if (picked != null)
                      {
                        setState(() {
                          _beginDate = picked;
                          _billingDayController.text = DateFormat('yyyy-MM-dd').format(picked);
                        });
                      }
                    },
                  ),
                  TextFormField(
                    controller: _priceController,
                    decoration: InputDecoration(labelText: l10n.subscription_form_price_label),
                    keyboardType: TextInputType.number,
                    validator: (value)
                    {
                      if (value == null || value.isEmpty) return l10n.common_required;
                      final number = double .tryParse(value);
                      if (number == null) return l10n.subscription_form_error_must_be_number;
                      return null;
                    },
                  ),
                  SwitchListTile(
                      title: Text(_isActive == 1 ? l10n.subscription_tab_active : l10n.subscription_tab_inactive),
                      secondary: _isActive == 1 ? Icon(Icons.monetization_on) : Icon(Icons.monetization_on_outlined),
                      value: _isActive == 1,
                      onChanged: (bool value) {
                        setState(() {
                          _isActive = value ? 1 : 0;
                        });
                      }),

                  SizedBox(height: 16,),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton.icon(onPressed: () => Navigator.pop(context), label: Text(l10n.common_cancel), icon: Icon(Icons.close),),
                      SizedBox(height: 8,),
                      TextButton.icon(onPressed: () async {
                        if (_formKey.currentState!.validate())
                        {
                          SubscriptionData newSubscription;
                          if (_isNewSubscription)
                          {
                             newSubscription = SubscriptionData.createNew(
                                 provider: _providerController.text.trim(),
                                 plan: _planController.text.trim(),
                                 beginDate: _beginDate.millisecondsSinceEpoch,
                                 billingType: _isMonthly ? "monthly" : "yearly",
                                 billingDay: _isMonthly ? _billingDate.day : (_billingDate.month*100 + _billingDate.day),
                                 isActive: _isActive,
                                 price: double.tryParse(_priceController.text.trim()) ?? 0.0,
                                 isDeleted: 0);
                          }
                          else
                          {
                            newSubscription = SubscriptionData(
                              id: widget.subscription!.id,
                              provider: _providerController.text.trim(),
                              plan: _planController.text.trim(),
                              beginDate: _beginDate.millisecondsSinceEpoch,
                              billingType: _isMonthly ? "monthly" : "yearly",
                              billingDay: _isMonthly ? _billingDate.day : (_billingDate.month*100 + _billingDate.day),
                              isActive: _isActive,
                              price: double.tryParse(_priceController.text.trim()) ?? 0.0,
                              isDeleted: 0,
                              lastModified: DateTime.now().millisecondsSinceEpoch
                            );
                          }
                          try
                          {
                            await DatabaseInterface.instance.insertSubscription(newSubscription);
                            if(context.mounted) Navigator.pop(context, newSubscription);
                          }
                          catch (e)
                          {
                            if(context.mounted) showError(context, l10n.utility_form_error_processing);
                          }
                        }
                      },
                        label: Text(isEditing ? l10n.common_update : l10n.common_create),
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
  else if (billingDay < 1000)
  {
    int month = billingDay ~/ 100;
    int day = billingDay % 100;

    nextBillingDate = DateTime(now.year, month, day);
    if (nextBillingDate.isBefore(now))
    {
      nextBillingDate = DateTime(now.year + 1, month, day);
    }
  }
  else
  {
    int month = billingDay ~/ 1000;
    int day = billingDay % 1000;

    nextBillingDate = DateTime(now.year, month, day);
    if (nextBillingDate.isBefore(now))
    {
      nextBillingDate = DateTime(now.year + 1, month, day);
    }
  }

  return nextBillingDate;
}


