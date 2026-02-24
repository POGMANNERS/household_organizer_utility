import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:house_management_app/pages/note/tag_page.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '/interfaces/database_interface.dart';
import '/models/note_data.dart';
import '/models/tag_data.dart';
import 'note_editor_page.dart';

class NotesPage extends StatefulWidget
{
  const NotesPage({super.key});

  @override
  State<NotesPage> createState() => _NotesPageState();

}

class _NotesPageState extends State<NotesPage>
{
  late AppLocalizations l10n;
  Map<bool,List<NoteData>> _allNotes= {};
  List<TagData> _allTags = [];
  Map<String,List<TagData>> _noteTags = {};
  bool isLoading = true;
  bool _showValidNotes = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  set showValidNotes(bool value) {
    _showValidNotes = value;
    filterNotes();
  }

  final List<TagData> _filteredTags = [];
  List<NoteData> _filteredNotes = [];

  @override
  void initState()
  {
    super.initState();
    print('Calling load data');
    loadData();
  }

  @override
  Widget build(BuildContext context) {
    return isLoading ? Center(child: CircularProgressIndicator(),) : Scaffold(
      bottomNavigationBar: BottomAppBar(child:
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(onPressed: () {setState(() {showValidNotes =!_showValidNotes;});}, icon: Icon(_showValidNotes ? Icons.task_alt : Icons.highlight_off)),
          IconButton(
              onPressed: () async
              {
                final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => NoteEditorPage()));
                if (result == "created" || result == "saved"){
                  await loadData();
                }
              },
              icon: Icon(Icons.add)),
          IconButton(
              onPressed: () async
              {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => TagPage()));
              },
              icon: Icon(Icons.tag)),
        ],
      )
      ),
      body: RefreshIndicator(
        onRefresh: () async
        {
          await loadData();
        },
        child: Padding(
          padding: const EdgeInsets.all(8.0),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.only(left: 4.0, right: 4.0),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children:
                    _allTags.map((TagData tag) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 5.0),
                        child: FilterChip(
                          label: Text(tag.title),
                          selected: _filteredTags.contains(tag),
                          onSelected: (bool selected) {
                            setState(() {
                              if (selected) {
                                _filteredTags.add(tag);
                              } else {
                                _filteredTags.remove(tag);
                              }
                              filterNotes();
                            });
                          },
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              Expanded(
                child: MasonryGridView.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: 4,
                  crossAxisSpacing: 4,
                  itemCount: _filteredNotes.length,
                  itemBuilder: (context, index)
                  {
                    final NoteData note =  _filteredNotes.elementAt(index);
                    return InkWell(
                      onTap: () async
                      {
                        final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => NoteEditorPage(note: note,)),);
                        if (result == 'deleted' || result == 'saved')
                          {
                            loadData();
                          }
                      },
                      onLongPress: () async
                        {
                          final bool? confirmDelete = await showDialog<bool>
                            (
                              context: context,
                              builder: (context) => AlertDialog(
                                title: Text(l10n.note_page_confirm_delete_title),
                                actions: [
                                  IconButton(onPressed: () => Navigator.pop(context, false), icon: Icon(Icons.close)),
                                  IconButton(onPressed: () => Navigator.pop(context, true), icon: Icon(Icons.check))
                                ],
                              )
                            );
                          if (confirmDelete == true)
                          {
                            await DatabaseInterface.instance.deleteNote(note.id);
                            loadData();
                          }
                        },
                      child: Card(
                        shape: ContinuousRectangleBorder(
                            borderRadius: BorderRadius.circular(7),
                            side: BorderSide(color: Theme.of(context).colorScheme.outline)
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(15.0),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                note.title,
                                maxLines: 2,
                                overflow: TextOverflow.fade,
                                style: TextStyle(fontSize: 22),
                              ),
                              SizedBox(height: 15,),
                              Text(
                                note.description,
                                maxLines: 10,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 14),
                              ),
                              SizedBox(height: 15,),
                              Text(
                                  convertDate(note.createdOn),
                                  style: TextStyle(fontSize: 11),
                              )
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> filterNotes() async
  {
    List<NoteData> filteredNotes = [];
    final List<NoteData> notes = _allNotes[_showValidNotes] ?? [];

    if (_filteredTags.isEmpty)
    {
      filteredNotes = notes;
    }
    else
    {
      print("hello");
      filteredNotes = notes.where((note)
      {
        print('NOTE: ${note.title}');
        final List<TagData> tags = _noteTags[note.id] ?? [];
        if (tags.isNotEmpty) print('\t1st Tag: ${tags[0].title}');
        if (tags.isEmpty) return false;
        return tags.any((tag) => _filteredTags.contains(tag));
      }).toList();

    }
    setState(()
    {
      _filteredNotes = filteredNotes;
    });
  }

  Future<void> loadData() async
  {
    List<NoteData> notes = await loadNotesFromDatabase();
    await processData(notes);
    await filterNotes();
  }

  Future<void> processData(List<NoteData> notes) async
  {
    Map<bool,List<NoteData>> allNotes = {true: [], false: []};

    List<TagData> allTags = [];

    Map<String,List<TagData>> noteTags = {};

    if (notes.isNotEmpty)
    {
      notes.sort((a,b)
      {
        int cmp = a.priority.compareTo(b.priority);
        if (cmp!=0) return cmp;

        cmp = a.createdOn.compareTo(b.createdOn);
        if (cmp!=0) return cmp;

        return a.title.toLowerCase().compareTo(b.title.toLowerCase());
      });

      for (NoteData note in notes)
      {
        if (note.isValid == 1)
        {
          allNotes[true]?.add(note);
        }
        else if (note.isValid == 0)
        {
          allNotes[false]?.add(note);
        }
      }

      noteTags = await loadNoteTagsFromDatabase(notes);
    }

    allTags = await loadTagsFromDatabase();

    setState(()
    {
      _allNotes = allNotes;
      _allTags = allTags;
      _noteTags = noteTags;
      isLoading = false;
    });
  }
}

Future<Map<String,List<TagData>>> loadNoteTagsFromDatabase(List<NoteData> notes) async
{
  final results = (await Future.wait(notes.map((note) async
  {
    try
    {
      final List<TagData> tags = await DatabaseInterface.instance.getTagsOfNote(note.id);
      print('${tags.length} tags for ${note.title} loaded');
      return MapEntry(note.id, tags.cast<TagData>());
    }
    catch (e)
    {
      print('Failed to load tags for ${note.title}: $e');
      return MapEntry(note.id, <TagData>[]);
    }
  })));

  return Map.fromEntries(results);
}

Future<List<TagData>> loadTagsFromDatabase() async
{
  List<TagData> tags = [];
  try
  {
    tags = (await DatabaseInterface.instance.getAllTags(false)).cast<TagData>();
    print('Tags loaded');
  }
  catch (e)
  {
    print('Failed to load tags: $e');
  }
  return tags;
}

Future<List<NoteData>> loadNotesFromDatabase() async
{
  List<NoteData> notes = [];
  try
  {
    notes = await DatabaseInterface.instance.getAllNotes(false);
    print('Notes loaded');
  }
  catch (e)
  {
    print('Failed to load notes: $e');
  }
  return notes;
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




