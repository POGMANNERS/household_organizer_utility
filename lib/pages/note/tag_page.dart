import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:house_management_app/pages/note/tag_editor_page.dart';

import '../../l10n/app_localizations.dart';
import '/interfaces/database_interface.dart';
import '/models/tag_data.dart';

class TagPage extends StatefulWidget
{
  const TagPage({super.key});

  @override
  State<TagPage> createState() => _TagPageState();

}

class _TagPageState extends State<TagPage>
{
  late AppLocalizations l10n;
  late List<TagData> _tags;
  bool isLoading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState()
  {
    super.initState();
    loadData();
  }

  @override
  Widget build(BuildContext context) {
    return isLoading ? Center(child: CircularProgressIndicator(),) : Scaffold(
      bottomNavigationBar: BottomAppBar(child:
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
              onPressed: () async
              {
                final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => TagEditorPage()));
                if (result == "created") {
                  await loadData();
                }
              },
              icon: Icon(Icons.add)),
        ],
      )
      ),
      body: Padding(
        padding: const EdgeInsets.all(8.0),
        child: MasonryGridView.count(
          crossAxisCount: 1,
          mainAxisSpacing: 4,
          crossAxisSpacing: 4,
          itemCount: _tags.length,
          itemBuilder: (context, index)
          {
            final TagData tag =  _tags[index];
            return GestureDetector(
              onTap: () async
              {
                final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => TagEditorPage(tag: tag)),);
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
                      title: Text(l10n.tag_page_confirm_delete_title),
                      actions: [
                        IconButton(onPressed: () => Navigator.pop(context, false), icon: Icon(Icons.close)),
                        IconButton(onPressed: () => Navigator.pop(context, true), icon: Icon(Icons.check))
                      ],
                    )
                );
                if (confirmDelete == true)
                {
                  await DatabaseInterface.instance.deleteTag(tag.id);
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
                        tag.title,
                        maxLines: 1,
                        overflow: TextOverflow.fade,
                        style: TextStyle(fontSize: 22),
                      ),
                      SizedBox(height: 15,),
                      Text(
                        tag.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> loadData() async
  {
    List<TagData> tags = [];
    try
    {
      tags = await DatabaseInterface.instance.getAllTags(false);
      print('Tags loaded');
    }
    catch (e)
    {
      print('Failed to load tags: $e');
    }
    if (tags.isNotEmpty)
    {
      tags.sort((a,b) {
        int cmp = a.title.compareTo(b.title);
        return cmp;
      });
    }
    setState(()
    {
      _tags = tags;
      isLoading = false;
    });
  }
}




