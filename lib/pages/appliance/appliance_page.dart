import 'dart:async';

import 'package:diacritic/diacritic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:house_management_app/models/appliance_data.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import 'appliance_editor_page.dart';
import '/interfaces/database_interface.dart';

class AppliancePage extends StatefulWidget
{
  const AppliancePage({super.key});

  @override
  State<AppliancePage> createState() => _AppliancePageState();

}

class _AppliancePageState extends State<AppliancePage>
{
  late AppLocalizations l10n;
  List<ApplianceData> _allAppliances= [];
  List<ApplianceData> _filteredAppliances = [];

  bool _isLoading = true;

  final TextEditingController _searchController = TextEditingController();
  bool _isSearching = false;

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

    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose()
  {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading ? Center(child: CircularProgressIndicator(),) : Scaffold(
      bottomNavigationBar: BottomAppBar(child:
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
              onPressed: () async
              {
                final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => ApplianceEditorPage()));
                if (result == "created") {
                  await loadData();
                }
              },
              icon: Icon(Icons.add)),
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () {
              setState(() => _isSearching = !_isSearching);
              },
            ),
        ],
      )
      ),
      body: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          children: [
            Row(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: _isSearching ? MediaQuery.of(context).size.width - 16 : 0,
                  height: _isSearching ? 60 : 0,
                  curve: Curves.easeInOut,
                  child: Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: TextField(
                      controller: _searchController,
                      decoration: InputDecoration(
                        hintText: l10n.appliance_page_search_hint,
                        suffixIcon: _isSearching
                            ? IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            setState(() {
                              _searchController.text.isEmpty ? _isSearching = false : _searchController.clear();
                            });
                          },
                        ) : null,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Expanded(
              child: MasonryGridView.count(
                crossAxisCount: 2,
                mainAxisSpacing: 4,
                crossAxisSpacing: 4,
                itemCount: _filteredAppliances.length,
                itemBuilder: (context, index)
                {
                  final ApplianceData appliance =  _filteredAppliances[index];
                  return InkWell(
                    onTap: () async
                    {
                     final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => ApplianceEditorPage(appliance: appliance,)),);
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
                              title: Text(l10n.appliance_page_confirm_delete_title),
                              actions: [
                                IconButton(onPressed: () => Navigator.pop(context, false), icon: Icon(Icons.close)),
                                IconButton(onPressed: () => Navigator.pop(context, true), icon: Icon(Icons.check))
                              ],
                            )
                          );
                        if (confirmDelete == true)
                        {
                          await DatabaseInterface.instance.deleteAppliance(appliance.id);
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
                              appliance.name,
                              maxLines: 2,
                              overflow: TextOverflow.fade,
                              style: TextStyle(fontSize: 22),
                            ),
                            SizedBox(height: 15,),
                            Text(
                              "${appliance.make} ${appliance.type}",
                              maxLines: 10,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 14),
                            ),
                            SizedBox(height: 15,),
                            Text(
                                l10n.appliance_page_bought_on(convertDate(appliance.dateOfPurchase)),
                                style: TextStyle(fontSize: 11),
                            ),
                            SizedBox(height: 15,),
                            Text(
                              l10n.appliance_page_warranty_until(convertDate(calculateWarrantyEndDate(appliance))),
                              style: (calculateWarrantyEndDate(appliance)) <= DateTime.now().millisecondsSinceEpoch ? TextStyle(color: Colors.red, fontSize: 11) : TextStyle(fontSize: 11),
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
    );
  }

  void _onSearchChanged()
  {
    final String query = removeDiacritics(_searchController.text.toLowerCase());
    final List<String> terms = query.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

    setState(() {
      if (terms.isEmpty)
        {
          _filteredAppliances = _allAppliances;
        }
      else
        {
          _filteredAppliances = _allAppliances.where((appliance)
          {
            final String searchableText = removeDiacritics([
              appliance.name,
              appliance.make,
              appliance.type,
              appliance.description,
              appliance.store,
              convertDate(appliance.dateOfPurchase),
              convertDate(appliance.dateOfPurchase+convertWarranty(appliance.warrantyLength))
            ].join(' ').toLowerCase());
            
            return terms.every((term) => searchableText.contains(term));
          }).toList();
        }
    });
  }

  Future<void> loadData() async
  {
    List<ApplianceData> appliances = await loadAppliancesFromDatabase();
    if (appliances.isNotEmpty)
    {
      appliances = await sortAppliances(appliances);
    }
    setState(() {
      _allAppliances = appliances;
      _filteredAppliances = _allAppliances;
      _isLoading = false;
    });
  }
}

Future<List<ApplianceData>> sortAppliances(List<ApplianceData> appliances) async
{
  appliances.sort((a,b)
  {
    int cmp = a.name.compareTo(b.name);
    if (cmp!=0) return cmp;

    cmp =  (a.make.toLowerCase()+a.type.toLowerCase()).compareTo((b.make.toLowerCase()+b.type.toLowerCase()));
    if (cmp!=0) return cmp;

    return a.dateOfPurchase.compareTo(b.dateOfPurchase);
  });

  return appliances;
}

Future<List<ApplianceData>> loadAppliancesFromDatabase() async
{
  List<ApplianceData> appliances = [];
  try
  {
    appliances = await DatabaseInterface.instance.getAllAppliances(false);
    print('Applieances loaded');
  }
  catch (e)
  {
    print('Failed to load appliances: $e');
  }
  return appliances;
}

String convertDate(int millisecondsSinceEpoch)
{
  DateTime date = DateTime.fromMillisecondsSinceEpoch(millisecondsSinceEpoch);
  return DateFormat('yyyy. MM. dd.').format(date);
}

int calculateWarrantyEndDate(ApplianceData appliance)
{
  return appliance.dateOfPurchase + (appliance.warrantyLength * 31556926000);
}

int convertWarranty(int warrantyLength)
{
  return warrantyLength * 31556926000;
}




