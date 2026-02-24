import 'package:flutter/material.dart';
import 'package:house_management_app/interfaces/database_interface.dart';
import '../l10n/app_localizations.dart';
import '../models/user_data.dart';
import '../services/encryption_services.dart';
import '../services/show_error_service.dart';

class UserForm extends StatefulWidget
{
  final UserData? user;

  const UserForm({this.user, super.key});

  @override
  State<StatefulWidget> createState() => _UserFormState();
}

class _UserFormState extends State<UserForm>
{
  final _formKey = GlobalKey<FormState>();
  late AppLocalizations l10n;
  late TextEditingController _userNameController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState()
  {
    super.initState();
    _userNameController = TextEditingController(text: widget.user?.name ?? '');

  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.user != null;
    
    return Padding(
      padding: EdgeInsets.only(
          left: 16.0,
          right: 16.0,
          top: 16.0,
          bottom: MediaQuery.of(context).viewInsets.bottom + 16.0,
      ),
      child: Wrap(
        children: [
          Text(isEditing ? l10n.user_form_edit_user : l10n.user_form_create_user, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),),
          Form(
              key: _formKey,
              child: Column(
            children: [
              TextFormField(
                controller: _userNameController,
                decoration: InputDecoration(labelText: l10n.user_form_name_label),
                validator: (value) => value==null || value.isEmpty ? l10n.common_required : null,
              ),
              SizedBox(height: 16,),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(onPressed: () => Navigator.pop(context), icon: Icon(Icons.close), label: Text(l10n.common_cancel)),
                  SizedBox(height: 8,),
                  TextButton.icon(onPressed: () {
                    if (_formKey.currentState!.validate())
                      {
                        UserData newUser;
                        if (widget.user !=null)
                        {
                          newUser = UserData(id: widget.user!.id, name: _userNameController.text, isDeleted: widget.user!.isDeleted, createdAt: widget.user!.createdAt);
                        }
                        else
                        {
                          newUser = UserData.createNew(name: _userNameController.text);
                        }
                        try
                        {
                          saveDataToDatabase(newUser);
                          Navigator.pop(context,'success');
                        }
                        catch (e)
                        {
                          showError(context, l10n.user_form_failed_to_insert(e.toString()));
                        }
                      }
                  }, label: Text(isEditing ? l10n.common_update : l10n.common_create),
                      icon: Icon(Icons.save_outlined)),
                ],
              )
            ],
          ))
        ],
      ),
    );
  }
}

Future<void> saveDataToDatabase(UserData user) async
{
  try
  {
    DatabaseInterface.instance.insertUser(user);
    await EncryptionServices.generateAndStoreAuthKeyPair();
    await EncryptionServices.generateAndStoreEncKeyPair();
  }
  catch (e)
  {
    print('FAILED TO SAVE USER: $e');
    rethrow;
  }
}



