import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:house_management_app/models/attachment_data.dart';
import 'package:house_management_app/models/shopping_favourite_data.dart';
import 'package:house_management_app/services/attachment_services.dart';
import 'package:house_management_app/services/show_error_service.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../models/shopping_list_data.dart';
import '../../state/global_state.dart';
import '/interfaces/database_interface.dart';

class ShoppingListItemEditorPage extends StatefulWidget {
  final ShoppingListData? shoppingItem;
  final List<String> allTypes;
  const ShoppingListItemEditorPage({super.key, this.shoppingItem, required this.allTypes});


  @override
  ShoppingListItemEditorPageState createState() => ShoppingListItemEditorPageState();
}

class ShoppingListItemEditorPageState extends State<ShoppingListItemEditorPage>
{
  late AppLocalizations l10n;
  late bool isLoading = true;
  late bool _isNewItem;

  late TextEditingController _typeController;
  late TextEditingController _nameController;
  late TextEditingController _quantityController;
  late TextEditingController _unitController;
  late TextEditingController _shopController;
  late String? _dropdownSelected;
  late List<String> _allTypes;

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
    _dropdownSelected = widget.shoppingItem?.type;

    _typeController = TextEditingController(text: _dropdownSelected ?? "");
    _nameController = TextEditingController(text: widget.shoppingItem?.name ?? "");
    _quantityController = TextEditingController(text: widget.shoppingItem?.quantity.toString() ?? "");
    _unitController = TextEditingController(text: widget.shoppingItem?.unit ?? "");
    _shopController = TextEditingController(text: widget.shoppingItem?.shop ?? "");
    _allTypes = widget.allTypes;

    _attachmentService = AttachmentService(parentType: "shopping", parentId: widget.shoppingItem?.id ?? "");
    _attachments = [];

    _typeController.addListener(() {
      if (_typeController.text != _dropdownSelected) {
        setState(() {
          _dropdownSelected = null;
        });
      }
    });

    _isNewItem = widget.shoppingItem == null;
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
        _attachments.add(AttachmentData(id: attachment.id, filename: attachment.filename, path: attachment.path, md5hash: attachment.md5hash, parentType: attachment.parentType, parentId: attachment.parentId, isDeleted: 1, lastModified: DateTime.now().millisecondsSinceEpoch));
      }
    }
    _attachments.remove(attachment);
  }

  @override
  void dispose() {
    _typeController.dispose();
    _nameController.dispose();
    _quantityController.dispose();
    _unitController.dispose();
    _shopController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final globalState = context.read<GlobalState>();
    return isLoading ? Center(child: CircularProgressIndicator(),) :  Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(title: Text(_isNewItem ? l10n.shopping_list_item_editor_new_item : l10n.shopping_list_item_editor_edit_item), actions: [
        !_isNewItem ? IconButton(onPressed: () async {
          try
          {
            final bool added = await addToFavourites();
            if(context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(added ? l10n.shopping_list_item_editor_added_to_favourites : l10n.shopping_list_item_editor_already_in_favourites),
                duration: Duration(seconds: 2),
              ),
            );
            }
          }
          catch (e)
          {
            if(context.mounted) showError(context, l10n.shopping_list_item_editor_failed_to_add_to_favourites(e.toString()));
          }
        }, icon: Icon(Icons.favorite_border_outlined)) : SizedBox.shrink()
        ],),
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
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: SingleChildScrollView(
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
                  controller: _quantityController,
                  keyboardType: TextInputType.number,
                  maxLines: 1,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.shopping_list_item_editor_quantity,
                  ),
                ),
                const SizedBox(height: 20,),
                TextField(
                  controller: _unitController,
                  maxLines: 1,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: l10n.shopping_list_item_editor_unit,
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
                _isNewItem ? SizedBox.shrink() : Text(l10n.note_editor_last_modified_by(globalState.getNameById(widget.shoppingItem!.lastModifiedBy)), style: TextStyle(color: ColorScheme.of(context).onSurface.withValues(alpha: 0.6))),
                _isNewItem ? SizedBox.shrink() : Text(l10n.note_editor_created_by(globalState.getNameById(widget.shoppingItem!.createdBy)), style: TextStyle(color: ColorScheme.of(context).onSurface.withValues(alpha: 0.6))),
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
      ),
    );
  }

  Future<bool> addToFavourites() async
  {
    try
    {
      if (_isNewItem) return false;
      if(await DatabaseInterface.instance.getShoppingFavouriteItem(widget.shoppingItem!.id) != null) return false;
      if(!mounted) return false;
      final globalProvider = context.read<GlobalState>();
      final currentUser = globalProvider.currentUser;

      ShoppingFavouriteData newFavourite = ShoppingFavouriteData(
        id: widget.shoppingItem!.id,
        type: widget.shoppingItem!.type,
        name: widget.shoppingItem!.name,
        shop: widget.shoppingItem!.shop,
        createdOn: DateTime.now().millisecondsSinceEpoch,
        lastModifiedBy: currentUser?.id ?? "",
        createdBy: currentUser?.id ?? "",
        isDeleted: 0,
        lastModified: DateTime.now().millisecondsSinceEpoch
      );

      await DatabaseInterface.instance.insertShoppingFavouriteItem(newFavourite);
      return true;
    }
    catch (e)
    {
      print('Failed to add to favourites: $e');
      rethrow;
    }
  }

  Future<void> _loadAttachments() async
  {
    List<AttachmentData> attachments = [];

    if (!_isNewItem)
    {
      attachments = await DatabaseInterface.instance.getAllAttachmentsOf("shopping",widget.shoppingItem!.id,false);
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
      final double quantity = double.tryParse(_quantityController.text.trim()) ?? 0.0;
      final String unit = _unitController.text.trim();
      final String shop = _shopController.text.trim();

      final globalProvider = context.read<GlobalState>();
      final currentUser = globalProvider.currentUser;


      ShoppingListData newItem;

      if (widget.shoppingItem!=null)
      {
        newItem = ShoppingListData(
            id: widget.shoppingItem!.id,
            type: type,
            name: name,
            quantity: quantity,
            fulfilledQuantity: widget.shoppingItem!.fulfilledQuantity,
            unit: unit,
            shop: shop,
            createdOn: widget.shoppingItem!.createdOn,
            lastModifiedBy: currentUser?.id ?? "",
            createdBy: widget.shoppingItem!.createdBy,
            isDeleted: 0,
            lastModified: DateTime.now().millisecondsSinceEpoch);
      }
      else
      {
        newItem = ShoppingListData.createNew(
            type: type,
            name: name,
            quantity: quantity,
            fulfilledQuantity: 0.0,
            unit: unit,
            shop: shop,
            createdOn: DateTime.now().millisecondsSinceEpoch,
            lastModifiedBy: currentUser?.id ?? "",
            createdBy: currentUser?.id ?? "",
            isDeleted: 0);
      }
      await DatabaseInterface.instance.insertShoppingListItem(newItem);

      await _attachmentService.saveAttachmentsToDatabase(context, _attachments, "shopping", newItem.id);

      if(mounted) Navigator.pop(context, _isNewItem ? "created" : "saved");
    }
    catch (e)
    {
      print('DB failed to save shoppingItem: $e');
    }
  }
}