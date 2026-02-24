import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:house_management_app/models/attachment_data.dart';
import 'package:house_management_app/models/shopping_favourite_data.dart';
import 'package:house_management_app/services/attachment_services.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../state/global_state.dart';
import '/interfaces/database_interface.dart';

class ShoppingFavouriteItemEditorPage extends StatefulWidget {
  final ShoppingFavouriteData? shoppingFavourite;
  final List<String> allTypes;
  const ShoppingFavouriteItemEditorPage({super.key, this.shoppingFavourite, required this.allTypes});


  @override
  ShoppingFavouriteItemEditorPageState createState() => ShoppingFavouriteItemEditorPageState();
}

class ShoppingFavouriteItemEditorPageState extends State<ShoppingFavouriteItemEditorPage>
{
  late AppLocalizations l10n;
  late bool isLoading = true;
  late bool _isNewItem;

  late TextEditingController _typeController;
  late TextEditingController _nameController;
  late TextEditingController _shopController;
  late List<String> _allTypes;
  String? _dropdownSelected;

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
    _dropdownSelected = widget.shoppingFavourite?.type;
    _typeController = TextEditingController(text: _dropdownSelected ?? "");
    _nameController = TextEditingController(text: widget.shoppingFavourite?.name ?? "");
    _shopController = TextEditingController(text: widget.shoppingFavourite?.shop ?? "");
    _allTypes = widget.allTypes;

    _attachmentService = AttachmentService(parentType: "shopping", parentId: widget.shoppingFavourite?.id ?? "");
    _attachments = [];

    _typeController.addListener(() {
      if (_typeController.text != _dropdownSelected) {
        setState(() {
          _dropdownSelected = null;
        });
      }
    });

    _isNewItem = widget.shoppingFavourite == null;
    _loadAttachments();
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
    if(!_isNewItem)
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
  void dispose() {
    _typeController.dispose();
    _nameController.dispose();
    _shopController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final globalState = context.read<GlobalState>();
    return isLoading ? Center(child: CircularProgressIndicator(),) :  Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(title: Text(_isNewItem ? l10n.shopping_favourite_item_editor_new_favourite : l10n.shopping_favourite_item_editor_edit_favourite)),
      bottomNavigationBar:
      BottomAppBar(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children:
          [
            TextButton.icon(onPressed: () async {
              _attachmentService.showAttachmentOptions(context).then((attachments) {
                if (attachments.isNotEmpty) {
                  setState(() {
                    _addAttachment(attachments);
                  });
                }
              });
            }, label: Text(l10n.common_add_attachment), icon: const Icon(Icons.attach_file)),
            TextButton.icon(onPressed: () async {await _saveData();}, label: Text(l10n.note_editor_save), icon: Icon(Icons.save_outlined)),
          ],
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 20,),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _typeController,
                      maxLines: null,
                      autofocus: false,
                      decoration: InputDecoration(
                        labelText: l10n.shopping_list_item_editor_type,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10,),
                  DropdownButton<String>(
                    hint: Text(l10n.shopping_list_item_editor_types),
                    icon: Icon(Icons.arrow_drop_down),
                    value: _dropdownSelected,
                    items: _allTypes.map((type)
                    {
                      return DropdownMenuItem<String>(value: type, child: Text(type));
                    }).toList(),
                    onChanged: (String? newValue)
                    {
                      if (newValue == null) return;

                      setState(() {
                        _dropdownSelected = newValue;
                        _typeController.text = newValue;
                      });

                    },
                  ),
                ],
              ),
              const SizedBox(height: 20,),
              TextField(
                controller: _nameController,
                maxLines: null,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.shopping_list_item_editor_name,
                ),
              ),
              const SizedBox(height: 20,),
              TextField(
                controller: _shopController,
                maxLines: 1,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.shopping_list_item_editor_shop,
                ),
              ),
              _isNewItem ? SizedBox.shrink() : const SizedBox(height: 20,),
              _isNewItem ? SizedBox.shrink() : Text(l10n.note_editor_last_modified_by(globalState.getNameById(widget.shoppingFavourite!.lastModifiedBy)), style: TextStyle(color: ColorScheme.of(context).onSurface.withValues(alpha: 0.6))),
              _isNewItem ? SizedBox.shrink() : Text(l10n.note_editor_created_by(globalState.getNameById(widget.shoppingFavourite!.createdBy)), style: TextStyle(color: ColorScheme.of(context).onSurface.withValues(alpha: 0.6))),
              const SizedBox(height: 20),
              SizedBox(
                  height: 120,
                  child: ListView.builder(
                      itemCount: _attachments.length,
                      scrollDirection: Axis.horizontal,
                      itemBuilder: (context, index)
                      {
                        final attachment = _attachments[index];
                        if (attachment.isDeleted == 1) return SizedBox.shrink();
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
                              child: Container(
                                decoration: BoxDecoration(border: Border.all(color: Theme.of(context).colorScheme.onPrimary, width: 2),borderRadius: BorderRadius.circular(8)),
                                child: _attachmentService.isImageFile(attachment.path)
                                    ? ClipRRect(borderRadius: BorderRadius.circular(6), child: Image.file(File(attachment.path), fit: BoxFit.fitHeight))
                                    : Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 8),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      const Icon(Icons.insert_drive_file_outlined),
                                      Flexible(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                          child: Text(
                                            p.basename(attachment.path),
                                            overflow: TextOverflow.ellipsis,
                                            softWrap: false,
                                          ),
                                        ),
                                      ),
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
    );
  }

  Future<void> _loadAttachments() async
  {
    List<AttachmentData> attachments = [];

    if (!_isNewItem)
    {
      print("LOAD ATTACHMENTS FOR: ${widget.shoppingFavourite!.id}");
      attachments = await DatabaseInterface.instance.getAllAttachmentsOf("shopping",widget.shoppingFavourite!.id,false);
    }

    setState(() {
      _attachments = attachments;
      isLoading = false;
    });
  }

  Future<void> _saveData() async
  {
    try
    {
      final String type = _typeController.text.trim();
      final String name = _nameController.text.trim();
      final String shop = _shopController.text.trim();

      final globalProvider = context.read<GlobalState>();
      final currentUser = globalProvider.currentUser;


      ShoppingFavouriteData newItem;

      if (!_isNewItem)
      {
        newItem = ShoppingFavouriteData(
            id: widget.shoppingFavourite!.id,
            type: type,
            name: name,
            shop: shop,
            createdOn: widget.shoppingFavourite!.createdOn,
            lastModifiedBy: currentUser?.id ?? "",
            createdBy: widget.shoppingFavourite!.createdBy,
            isDeleted: 0,
            lastModified: DateTime.now().millisecondsSinceEpoch);
      }
      else
      {
        newItem = ShoppingFavouriteData.createNew(
            type: type,
            name: name,
            shop: shop,
            createdOn: DateTime.now().millisecondsSinceEpoch,
            lastModifiedBy: currentUser?.id ?? "",
            createdBy: currentUser?.id ?? "",
            isDeleted: 0);
      }
      await DatabaseInterface.instance.insertShoppingFavouriteItem(newItem);

      await _attachmentService.saveAttachmentsToDatabase(context, _attachments, "shopping", newItem.id);

      if(mounted) Navigator.pop(context, _isNewItem ? "created" : "saved");
    }
    catch (e)
    {
      print('DB failed to save shoppingItem: $e');
    }
  }
}