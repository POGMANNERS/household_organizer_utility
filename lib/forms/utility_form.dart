import 'package:flutter/material.dart';
import 'package:house_management_app/interfaces/database_interface.dart';
import 'package:house_management_app/services/show_error_service.dart';
import 'package:intl/intl.dart';
import '../l10n/app_localizations.dart';
import '../models/utilities/utility_data.dart';

class UtilityForm extends StatefulWidget
{
  final UtilityData? utility;

  const UtilityForm({this.utility, super.key});

  @override
  State<StatefulWidget> createState() => _UtilityFormState();
}

class _UtilityFormState extends State<UtilityForm>
{
  final _formKey = GlobalKey<FormState>();
  late AppLocalizations l10n;
  late TextEditingController _nameController;
  late TextEditingController _providerController;
  late bool _isNewUtility;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState()
  {
    super.initState();
    _nameController = TextEditingController(text: widget.utility?.name ?? '');
    _providerController = TextEditingController(text: widget.utility?.provider ?? '');
    _isNewUtility = widget.utility == null;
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
          Text(_isNewUtility ? l10n.utility_form_new_utility : l10n.utility_form_edit_utility, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),),
          Form(
              key: _formKey,
              child: Column(
            children: [
              TextFormField(
                controller: _nameController,
                decoration: InputDecoration(labelText: l10n.utility_form_utility_name),
              ),
              TextFormField(
                controller: _providerController,
                decoration: InputDecoration(labelText: l10n.utility_form_provider_name),
              ),
              SizedBox(height: 16,),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(onPressed: () => Navigator.pop(context), label: Text(l10n.common_cancel), icon: Icon(Icons.close_outlined),),
                  SizedBox(height: 8,),
                  TextButton.icon(onPressed: () async {
                    if (_formKey.currentState!.validate())
                      {
                        UtilityData newUtility;

                        if(_isNewUtility)
                        {
                          newUtility = UtilityData.createNew(
                            name: _nameController.text.trim(),
                            provider: _providerController.text.trim(),
                            type: 'default',
                            isDeleted: 0,
                          );
                        }
                        else
                        {
                          newUtility = UtilityData(
                            id: widget.utility!.id,
                            name: _nameController.text.trim(),
                            provider: _providerController.text.trim(),
                            type: widget.utility!.type,
                            isDeleted: widget.utility!.isDeleted,
                            lastModified: DateTime.now().millisecondsSinceEpoch,
                          );
                        }

                        try
                        {
                          await DatabaseInterface.instance.insertUtility(newUtility);
                          if(context.mounted) Navigator.pop(context, newUtility);
                        }
                        catch (e)
                        {
                          if(context.mounted) showError(context, l10n.utility_form_error_processing);
                        }
                      }
                  },
                  label: Text(_isNewUtility ? l10n.common_create : l10n.common_update),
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