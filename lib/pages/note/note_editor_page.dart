import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:house_management_app/models/attachment_data.dart';
import 'package:house_management_app/models/tag_data.dart';
import 'package:house_management_app/services/attachment_services.dart';
import 'package:numberpicker/numberpicker.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../state/global_state.dart';
import '/interfaces/database_interface.dart';
import '/models/note_data.dart';

class NoteEditorPage extends StatefulWidget {
  final NoteData? note;
  const NoteEditorPage({super.key, this.note});


  @override
  NoteEditorPageState createState() => NoteEditorPageState();
}

class NoteEditorPageState extends State<NoteEditorPage>
{
  late AppLocalizations l10n;
  late bool isLoading = true;
  late bool _isNewNote;

  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  late int _priority;
  late bool _isValid;
  late List<TagData> _selectedTags;
  late List<TagData> _unselectedTags;
  late AttachmentService _attachmentService;
  late List<AttachmentData> _attachments;

  Timer? _debounce;

  TagData? _dropdownSelected;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.note?.title ?? "");
    _titleController.addListener(_onTextChanged);
    _descriptionController = TextEditingController(text: widget.note?.description ?? "");
    _descriptionController.addListener(_onTextChanged);
    _isNewNote = widget.note==null;
    _priority = widget.note?.priority ?? 1;
    _isValid = widget.note?.isValid == 1 ? true : false;
    _attachmentService = AttachmentService(parentType: "notes", parentId: widget.note?.id ?? "");
    _attachments = [];
    _selectedTags = [];
    _unselectedTags = [];
    _loadTagsAndAttachments();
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
    if(widget.note != null)
    {
      final dir = await getApplicationDocumentsDirectory();
      if (attachment.path.contains(dir.path))
      {
        _attachments.add(AttachmentData(id: attachment.id, filename: p.basename(attachment.path), path: attachment.path, md5hash: attachment.md5hash, parentType: attachment.parentType, parentId: attachment.parentId, isDeleted: 1, lastModified: DateTime.now().millisecondsSinceEpoch));
      }
    }
    setState(() {
      _attachments.remove(attachment);
    });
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
    final globalState = context.read<GlobalState>();
    return isLoading ? Center(child: CircularProgressIndicator(),) :  Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(title: Text(_isNewNote ? l10n.note_editor_new_note : l10n.note_editor_edit_note)),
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
            }, label: Text(l10n.note_editor_attach), icon: const Icon(Icons.attach_file)),
            TextButton.icon(onPressed: () async {await _saveData();}, label: Text(l10n.note_editor_save), icon: Icon(Icons.check)),
          ],
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(onPressed: () {setState(() {_isValid = !_isValid;});}, icon: Icon(_isValid ? Icons.task_alt : Icons.highlight_off)),
                  NumberPicker(
                    value: _priority,
                    minValue: 1,
                    maxValue: 10,
                    axis: Axis.horizontal,
                    itemWidth: 40,
                    itemHeight: 40,
                    onChanged: (value) => setState(() => _priority = value),
                    selectedTextStyle: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 18, fontWeight: FontWeight.bold),
                    textStyle: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 14),
                    decoration: BoxDecoration(border: Border.all(), borderRadius: BorderRadius.circular(6)),
                    itemCount: 3,
                  ),
                ],
              ),
              const SizedBox(height: 20,),
              TextField(
                controller: _titleController,
                maxLines: null,
                autofocus: false,
                decoration: InputDecoration(
                  labelText: l10n.note_editor_title_label,
                ),
              ),
              const SizedBox(height: 20,),
              TextField(
                controller: _descriptionController,
                maxLines: null,
                autofocus: false,
                decoration: InputDecoration(
                  labelText: l10n.note_editor_description_label,
                ),
              ),
              _isNewNote ? SizedBox.shrink() : const SizedBox(height: 20,),
              _isNewNote ? SizedBox.shrink() : Text(l10n.note_editor_last_modified_by(globalState.getNameById(widget.note!.lastModifiedBy)), style: TextStyle(color: ColorScheme.of(context).onSurface.withValues(alpha: 0.6))),
              _isNewNote ? SizedBox.shrink() : Text(l10n.note_editor_created_by(globalState.getNameById(widget.note!.createdBy)), style: TextStyle(color: ColorScheme.of(context).onSurface.withValues(alpha: 0.6))),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                        child: Wrap(spacing: 8,children: _selectedTags.map((tag) {return Chip(deleteIcon: Icon(Icons.delete), label: Text(tag.title), onDeleted: () {_onRemoveTag(tag);},);}).toList())),
                  ),
                  SizedBox(width: 10,),
                  DropdownButton<TagData>(
                    hint: Text(l10n.note_editor_add_tags),
                    icon: Icon(Icons.add),
                    value: _dropdownSelected,
                    items: _unselectedTags.map((tag)
                    {
                      return DropdownMenuItem<TagData>(value: tag, child: Text(tag.title));
                    }).toList(),
                    onChanged: _onSelectTag,
                  ),
                ],
              ),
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
    );
  }

  Future<void> _loadTagsAndAttachments() async
  {
    List<AttachmentData> attachments = [];
    List<TagData> selectedTags = [];
    List<TagData> unselectedTags = [];

    if (widget.note != null)
      {
        attachments = await loadAttachments(widget.note!.id);
        var (selected, unselected) = await _loadTags(widget.note?.id);
        selectedTags = selected;
        unselectedTags = unselected;
      }
    else
      {
        unselectedTags = await DatabaseInterface.instance.getAllTags(false);
      }
    setState(() {
      _attachments = attachments;
      _selectedTags = selectedTags;
      _unselectedTags = unselectedTags;
      isLoading = false;
    });
  }

  void _onSelectTag(TagData? tag)
  {
    if(tag == null) {return;}
    setState(() {
      _selectedTags.add(tag);
      _unselectedTags.remove(tag);
      _dropdownSelected == null;
    });
  }

  void _onRemoveTag(TagData? tag)
  {
    if(tag == null) {return;}
    setState(() {
      _selectedTags.remove(tag);
      _unselectedTags.add(tag);
    });
  }

  Future<String> _createAppFilesDir(String noteId) async {
    final dir = await getApplicationDocumentsDirectory();
    final filesDir = Directory(p.join(dir.path, "notes_attachments", noteId));
    if (!await filesDir.exists()) {
      await filesDir.create(recursive: true);
    }
    return filesDir.path;
  }

  Future<void> _saveData() async
  {
    try
    {
      final globalProvider = context.read<GlobalState>();
      final currentUser = globalProvider.currentUser;

      final String title = _titleController.text.trim();
      final String description = _descriptionController.text.trim();
      final int priority = _priority;
      final int isValid = _isValid ? 1 : 0;

      NoteData newNote;

      if (widget.note!=null)
      {
        newNote = NoteData(
            id:  widget.note!.id,
            title: title,
            description: description,
            createdOn: widget.note!.createdOn,
            priority: priority,
            isValid: isValid,
            lastModifiedBy: currentUser!.id,
            createdBy: widget.note!.createdBy,
            isDeleted: widget.note!.isDeleted,
            lastModified: DateTime.now().millisecondsSinceEpoch
        );
      }
      else
      {
        newNote = NoteData.createNew(title: title, description: description, priority: priority, isValid: isValid, lastModifiedBy: currentUser!.id, createdBy: currentUser.id, isDeleted: 0);
      }
      await DatabaseInterface.instance.insertNote(newNote);

      if (_selectedTags.isNotEmpty)
      {
        for (TagData tag in _selectedTags)
        {
          await DatabaseInterface.instance.insertTagsForNote(tag.id,newNote.id);
        }
      }

      final appDir = await _createAppFilesDir(newNote.id);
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
                  await DatabaseInterface.instance.insertAttachment(AttachmentData(id: attachment.id, filename: fileName, path: savedFile.path, md5hash: md5hash, parentType: "notes", parentId: newNote.id, isDeleted: 0, lastModified: attachment.lastModified));
                }
                else
                {
                  print("Failed to copy file ${savedFile.path}");
                }
              }
            else
              {
                await DatabaseInterface.instance.insertAttachment(AttachmentData(id: attachment.id, filename: fileName, path: attachment.path, md5hash: attachment.md5hash, parentType: "notes", parentId: newNote.id, isDeleted: attachment.isDeleted, lastModified: attachment.lastModified));
              }
          }
          catch (e)
          {
            print('DB failed to process attachment ${attachment.path} : $e');
            continue;
          }
        }

      if(mounted) Navigator.pop(context, _isNewNote ? "created" : "saved");
    }
    catch (e)
    {
      print('DB failed to save note: $e');
    }
  }
}

Future<(List<TagData>, List<TagData>)> _loadTags(String? noteId) async
{
  List<TagData> allTags = (await DatabaseInterface.instance.getAllTags(false)).cast<TagData>();
  List<TagData> selectedTags = noteId!=null ? await DatabaseInterface.instance.getTagsOfNote(noteId) : [];
  List<TagData> unselectedTags = allTags;
  if (selectedTags.isNotEmpty)
  {
    for (TagData tag in selectedTags)
    {
      unselectedTags.remove(tag);
    }
  }
  return (selectedTags, unselectedTags);
}

Future<List<AttachmentData>> loadAttachments(String? noteId) async
{
  return noteId!=null ? await DatabaseInterface.instance.getAllAttachmentsOf("notes",noteId,false) : [];
}