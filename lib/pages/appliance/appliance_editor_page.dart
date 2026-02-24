import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:house_management_app/services/attachment_services.dart';
import 'package:intl/intl.dart';
import 'package:numberpicker/numberpicker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/appliance_data.dart';
import '../../models/attachment_data.dart';
import '/interfaces/database_interface.dart';

class ApplianceEditorPage extends StatefulWidget {
  final ApplianceData? appliance;
  const ApplianceEditorPage({super.key, this.appliance});


  @override
  ApplianceEditorPageState createState() => ApplianceEditorPageState();
}

class ApplianceEditorPageState extends State<ApplianceEditorPage>
{
  late AppLocalizations l10n;
  late bool _isLoading = true;
  late bool _isNewAppliance;

  late TextEditingController _nameController;
  late TextEditingController _makeController;
  late TextEditingController _typeController;
  late TextEditingController _descriptionController;
  late TextEditingController _storeController;
  late int _warrantyLength;
  late DateTime _dateOfPurchase;
  late TextEditingController _dateOfPurchaseController;
  late AttachmentService _attachmentService;
  late List<AttachmentData> _attachments;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.appliance?.name ?? "");
    _makeController = TextEditingController(text: widget.appliance?.make ?? "");
    _typeController = TextEditingController(text: widget.appliance?.type ?? "");
    _descriptionController = TextEditingController(text: widget.appliance?.description ?? "");
    _storeController = TextEditingController(text: widget.appliance?.store ?? "");
    _warrantyLength = widget.appliance?.warrantyLength ?? 0 ;
    _dateOfPurchase = widget.appliance != null ? DateTime.fromMillisecondsSinceEpoch(widget.appliance!.dateOfPurchase) : DateTime.now();
    _dateOfPurchaseController = TextEditingController(text: DateFormat('yyyy-MM-dd').format(_dateOfPurchase));

    _attachmentService = AttachmentService(parentType: "appliances", parentId: widget.appliance?.id ?? "");
    _attachments = [];

    _isNewAppliance = widget.appliance==null;
    _loadAttachments();
  }


  @override
  void dispose() {
    _nameController.dispose();
    _makeController.dispose();
    _typeController.dispose();
    _descriptionController.dispose();
    _storeController.dispose();
    super.dispose();
  }

  void _addAttachment(List<AttachmentData> attachments)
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
        _attachments.add(attachment);
      }
    }
  }

  void _removeAttachment(AttachmentData attachment) async
  {
    if(widget.appliance != null)
    {
      final dir = await getApplicationDocumentsDirectory();
      if (attachment.path.contains(dir.path))
      {
        _attachments.add(AttachmentData(id: attachment.id, filename: p.basename(attachment.path), path: attachment.path, md5hash: attachment.md5hash, parentType: attachment.parentType, parentId: attachment.parentId, isDeleted: 1, lastModified: DateTime.now().millisecondsSinceEpoch));
      }
    }
    _attachments.remove(attachment);
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading ? Center(child: CircularProgressIndicator(),) :  Scaffold(
      appBar: AppBar(title: Text(_isNewAppliance ? l10n.appliance_editor_new_title : l10n.appliance_editor_edit_title)),
      bottomNavigationBar:
      BottomAppBar(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children:
          [
            TextButton.icon(onPressed: () async
            {
              _attachmentService.showAttachmentOptions(context).then((attachments)
              {
                if (attachments.isNotEmpty) {
                  setState(() {
                    _addAttachment(attachments);
                  });
                }
              });
              FocusScope.of(context).unfocus();
            },
                label: Text(l10n.common_add_attachment), icon: const Icon(Icons.attach_file)),
            TextButton.icon(onPressed: () async {await saveData();}, label: Text(l10n.tag_editor_save), icon: const Icon(Icons.save_rounded),),
          ],
        ),
      ),
      body: GestureDetector(
        onTap: () {FocusScope.of(context).unfocus();},
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.all(20.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                TextFormField(
                  controller: _nameController,
                  maxLines: null,
                  autofocus: false,
                  decoration: InputDecoration(
                    labelText: l10n.appliance_editor_name_label,
                  ),
                ),
                SizedBox(height: 20,),
                TextFormField(
                  controller: _makeController,
                  maxLines: null,
                  autofocus: false,
                  decoration: InputDecoration(
                    labelText: l10n.appliance_editor_make_label,
                  ),
                ),
                SizedBox(height: 20,),
                TextFormField(
                  controller: _typeController,
                  maxLines: null,
                  autofocus: false,
                  decoration: InputDecoration(
                    labelText: l10n.appliance_editor_type_label,
                  ),
                ),
                SizedBox(height: 20,),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: null,
                  autofocus: false,
                  decoration: InputDecoration(
                    labelText: l10n.appliance_editor_description_label,
                  ),
                ),
                SizedBox(height: 20,),
                TextFormField(
                  controller: _storeController,
                  maxLines: null,
                  autofocus: false,
                  decoration: InputDecoration(
                    labelText: l10n.appliance_editor_store_label,
                  ),
                ),
                SizedBox(height: 20,),
                TextFormField(
                  controller: _dateOfPurchaseController,
                  decoration: InputDecoration(labelText: l10n.appliance_editor_purchase_date_label, suffixIcon: Icon(Icons.calendar_today)),
                  readOnly: true,
                  onTap: () async {
                    final DateTime? picked = await showDatePicker(context: context, initialDate: _dateOfPurchase, firstDate: DateTime(2000), lastDate: DateTime(2100));
                    if (picked != null)
                    {
                      setState(() {
                        _dateOfPurchase = picked;
                        _dateOfPurchaseController.text = DateFormat('yyyy-MM-dd').format(picked);
                      });
                    }
                  },
                ),
                SizedBox(height: 20, ),
                NumberPicker(
                  value: _warrantyLength,
                  minValue: 0,
                  maxValue: 999999,
                  axis: Axis.horizontal,
                  itemHeight: 50,
                  itemWidth: 50,
                  onChanged: (value) => setState(() => _warrantyLength = value),
                  selectedTextStyle: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 18, fontWeight: FontWeight.bold),
                  textStyle: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 14),
                  decoration: BoxDecoration(border: Border.all(), borderRadius: BorderRadius.circular(6)),
                  itemCount: 3,
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 120,
                  child:
                  ListView.builder(
                    itemCount: _attachments.length,
                    scrollDirection: Axis.horizontal,
                    itemBuilder: (context, index)
                    {
                      final attachment = _attachments[index];
                      return Padding(padding: const EdgeInsets.symmetric(horizontal: 4),
                        child:
                        Material(
                          child: InkWell(
                            onTap: () async {
                              _attachmentService.isImageFile(attachment.path) ? ImageViewer.show(context, attachment.path) : await OpenFilex.open(attachment.path);
                              if(context.mounted) FocusScope.of(context).unfocus();
                            },
                            onLongPress: () async
                            {
                              final bool? confirmDelete = await showDialog<bool>
                                (
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: Text(l10n.common_confirm_delete_attachment),
                                    actions: [
                                      IconButton(onPressed: () => Navigator.pop(context, false), icon: Icon(Icons.close)),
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
                            child: Container(
                              decoration: BoxDecoration(border: Border.all(color: Theme.of(context).colorScheme.onPrimary, width: 2),borderRadius: BorderRadius.circular(8)),
                              child: _attachmentService.isImageFile(attachment.path)
                                  ? ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.file(File(attachment.path), fit: BoxFit.fitHeight))
                                  : Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.insert_drive_file),
                                    Text(p.basename(attachment.path)),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    })
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _loadAttachments() async
  {
    List<AttachmentData> attachments = [];

    if (widget.appliance != null)
    {
      attachments = await DatabaseInterface.instance.getAllAttachmentsOf("appliances",widget.appliance!.id,false);
    }
    setState(() {
      _attachments = attachments;
      _isLoading = false;
    });
  }

  Future<String> _createAppFilesDir(String noteId) async {
    final dir = await getApplicationDocumentsDirectory();
    final filesDir = Directory(p.join(dir.path, "appliance_attachments", noteId));
    if (!await filesDir.exists()) {
      await filesDir.create(recursive: true);
    }
    return filesDir.path;
  }

  Future<void> saveData() async
  {
    try
    {
      final String name = _nameController.text.trim();
      final String make = _makeController.text.trim();
      final String type = _typeController.text.trim();
      final String description = _descriptionController.text.trim();
      final String store = _storeController.text.trim();
      final int warrantyLength = _warrantyLength;
      final int dateOfPurchase = _dateOfPurchase.millisecondsSinceEpoch;

      ApplianceData newAppliance;

      if (!_isNewAppliance)
      {
        newAppliance = ApplianceData(
            id:  widget.appliance!.id,
            name: name,
            make: make,
            type: type,
            description: description,
            store: store,
            dateOfPurchase: dateOfPurchase,
            warrantyLength: warrantyLength,
            isDeleted: widget.appliance!.isDeleted,
            lastModified: DateTime.now().millisecondsSinceEpoch
        );
      }
      else
      {
        newAppliance = ApplianceData.createNew(name: name, make: make, type: type, description: description, store: store, dateOfPurchase: dateOfPurchase, warrantyLength: warrantyLength, isDeleted: 0);
      }
      await DatabaseInterface.instance.insertAppliance(newAppliance);

      final appDir = await _createAppFilesDir(newAppliance.id);
      for (AttachmentData attachment in _attachments)
      {
        try
        {
          final String fileName = p.basename(attachment.path);
          if (attachment.path != p.join(appDir, fileName))
          {
            final File savedFile = await File(attachment.path).copy(p.join(appDir, fileName));

            if (await savedFile.exists())
            {
              String md5hash = await AttachmentData.calculateHash(savedFile.path);
              await DatabaseInterface.instance.insertAttachment(AttachmentData(id: attachment.id, filename: fileName, path: savedFile.path, md5hash: md5hash, parentType: "appliances", parentId: newAppliance.id, isDeleted: 0, lastModified: attachment.lastModified));
            }
            else
            {
              print("Failed to copy file ${savedFile.path}");
            }
          }
          else
          {
            await DatabaseInterface.instance.insertAttachment(AttachmentData(id: attachment.id, filename: fileName, path: attachment.path, md5hash: attachment.md5hash, parentType: "appliances", parentId: newAppliance.id, isDeleted: attachment.isDeleted, lastModified: attachment.lastModified));
          }
        }
        catch (e)
        {
          print('DB failed to process attachment ${attachment.path} : $e');
          continue;
        }
      }
      if(mounted) Navigator.pop(context, _isNewAppliance ? "created" : "saved");
    }
    catch (e)
    {
      print('DB failed to save appliance: $e');
    }
  }
}