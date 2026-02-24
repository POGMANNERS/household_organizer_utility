import 'package:flutter/material.dart';
import 'package:house_management_app/interfaces/database_interface.dart';
import 'package:house_management_app/models/group_data.dart';
import '../l10n/app_localizations.dart';
import '../services/show_error_service.dart';

class GroupForm extends StatefulWidget
{
  final GroupData? group;

  const GroupForm({this.group, super.key});

  @override
  State<StatefulWidget> createState() => _GroupFormState();
}

class _GroupFormState extends State<GroupForm>
{
  final _formKey = GlobalKey<FormState>();
  late AppLocalizations l10n;
  late TextEditingController _groupNameController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState()
  {
    super.initState();
    _groupNameController = TextEditingController(text: widget.group?.name ?? '');

  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.group != null;
    
    return Padding(
      padding: EdgeInsets.only(
          left: 16.0,
          right: 16.0,
          top: 16.0,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16.0,
      ),
      child: Wrap(
        children: [
          Text(isEditing ? l10n.group_form_edit_group : l10n.group_form_create_group, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),),
          Form(
              key: _formKey,
              child: Column(
            children: [
              TextFormField(
                controller: _groupNameController,
                decoration: InputDecoration(labelText: l10n.group_form_name_label),
                validator: (value) => value==null || value.isEmpty ? l10n.common_required : null,
              ),
              SizedBox(height: 16,),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(onPressed: () => Navigator.pop(context), label: Text(l10n.common_cancel), icon: Icon(Icons.close),),
                  SizedBox(height: 8,),
                  TextButton.icon(onPressed: () {
                    if (_formKey.currentState!.validate())
                      {
                        GroupData newGroup;
                        if (widget.group != null)
                        {
                          newGroup = GroupData(id: widget.group!.id, name: _groupNameController.text, isDeleted: widget.group!.isDeleted, createdAt: widget.group!.createdAt);
                        }
                        else
                        {
                          newGroup = GroupData.createNew(name: _groupNameController.text);
                        }
                        try
                        {
                          saveDataToDatabase(newGroup);
                          Navigator.pop(context,'success');
                        }
                        catch (e)
                        {
                          showError(context, l10n.group_form_failed_to_insert(e.toString()));
                        }
                      }
                  }, label: Text(isEditing ? l10n.common_update : l10n.common_create),
                  icon: Icon(Icons.save_outlined),),
                ],
              )
            ],
          ))
        ],
      ),
    );
  }
}

Future<void> saveDataToDatabase(GroupData group) async
{
  try
  {
    DatabaseInterface.instance.insertGroup(group);
  }
  catch (e)
  {
    print('FAILED TO SAVE GROUP: $e');
    rethrow;
  }
}



