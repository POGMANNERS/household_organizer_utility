import 'dart:async';

import 'package:flutter/material.dart';
import 'package:house_management_app/services/show_error_service.dart';

import '../../interfaces/database_interface.dart';
import '../../l10n/app_localizations.dart';
import '../../models/tag_data.dart';

class TagEditorPage extends StatefulWidget {
  final TagData? tag;
  const TagEditorPage({super.key, this.tag});


  @override
  TagEditorPageState createState() => TagEditorPageState();
}

class TagEditorPageState extends State<TagEditorPage>
{
  late AppLocalizations l10n;
  late bool _isNewTag;
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  Timer? _debounce;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.tag?.title ?? "");
    _titleController.addListener(_onTextChanged);
    _descriptionController = TextEditingController(text: widget.tag?.description ?? "");
    _descriptionController.addListener(_onTextChanged);
    _isNewTag = widget.tag==null;
  }

  void _onTextChanged() {
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isNewTag ? l10n.tag_editor_new_tag : l10n.tag_editor_edit_tag)),
      bottomNavigationBar:
      BottomAppBar(
        child: Row(
          mainAxisAlignment: _isNewTag ? MainAxisAlignment.end : MainAxisAlignment.spaceBetween,
          children:
          [
            if (!_isNewTag) TextButton.icon(onPressed: () async {Navigator.pop(context, "cancel");} , label: Text(l10n.common_cancel), icon: Icon(Icons.close),),
            TextButton.icon(onPressed: () async {await saveData();}, label: Text(l10n.tag_editor_save), icon: Icon(Icons.save_outlined),),
          ],
        ),
      ),
      body: GestureDetector(
        onTap: () {FocusScope.of(context).unfocus();},
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            children: [
              TextField(
                controller: _titleController,

                maxLines: null,
                autofocus: false,
                decoration: InputDecoration(
                  labelText: l10n.tag_editor_title_label,
                ),
              ),
              SizedBox(height: 20,),
              TextField(
                controller: _descriptionController,
                maxLines: null,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: l10n.tag_editor_description_label,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
  Future<void> saveData() async
  {
    try
    {
      final String title = _titleController.text.trim();
      final String description = _descriptionController.text.trim();

      TagData newTag;

      if (!_isNewTag)
      {
        newTag = TagData(
            id: widget.tag!.id,
            title: title,
            description: description,
            isDeleted: widget.tag!.isDeleted,
            lastModified: DateTime.now().millisecondsSinceEpoch
        );
      }
      else
      {
        newTag = TagData.createNew(
            title: title,
            description: description,
            isDeleted: 0,
            lastModified: DateTime.now().millisecondsSinceEpoch
        );
      }
      await DatabaseInterface.instance.insertTag(newTag);
      if(mounted) Navigator.pop(context, _isNewTag ? "created" : "saved");
    }
    catch (e)
    {
      if(mounted) showError(context, l10n.tag_editor_db_error(e.toString()));
    }
  }
}