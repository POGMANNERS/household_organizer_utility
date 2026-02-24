import 'dart:async';
import 'package:flutter/material.dart';
import 'package:house_management_app/models/shopping_list_data.dart';
import 'package:house_management_app/pages/shopping/shopping_favourite_item_editor_page.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../models/shopping_favourite_data.dart';
import '../../state/global_state.dart';
import '/interfaces/database_interface.dart';

class ShoppingFavouritePage extends StatefulWidget
{
  const ShoppingFavouritePage({super.key});

  @override
  State<ShoppingFavouritePage> createState() => _ShoppingFavouritePageState();

}

class _ShoppingFavouritePageState extends State<ShoppingFavouritePage>
{
  late AppLocalizations l10n;
  Map<String,List<ShoppingFavouriteData>> _allFavourites= {};
  bool _isLoading = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState()
  {
    super.initState();
    print('Calling load data');
    loadData();
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading ? Center(child: CircularProgressIndicator(),) : Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: AppBar(title: Text(l10n.shopping_favourite_page_favourites)),
      bottomNavigationBar: BottomAppBar(child:
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(
              onPressed: () async
              {
                final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => ShoppingFavouriteItemEditorPage(allTypes: _allFavourites.keys.toList())));
                if (result == "created" || result == "saved"){
                  await loadData();
                }
              },
              icon: Icon(Icons.add)),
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
          child:
            ListView.builder(
              itemCount: _allFavourites.keys.length,
              itemBuilder: (context, index)
              {
                String type = _allFavourites.keys.elementAt(index);
                List<ShoppingFavouriteData> favourites = _allFavourites[type] ?? [];

                if (favourites.isEmpty)
                {
                  print("SizeBoxShrink");
                  return SizedBox.shrink();
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Text(type.isEmpty ? l10n.shopping_list_page_uncategorized : type, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    ),
                    ...favourites.map((favourite) =>
                        Card(
                          shape: ContinuousRectangleBorder(
                              borderRadius: BorderRadius.circular(7),
                              side: BorderSide(color: Theme.of(context).colorScheme.outline)
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () => {
                                      Navigator.push(context, MaterialPageRoute(builder: (_) => ShoppingFavouriteItemEditorPage(shoppingFavourite: favourite, allTypes: _allFavourites.keys.toList(),))).then((result) {
                                        if (result == "created" || result == "saved"){
                                          loadData();
                                        }
                                      })
                                    },
                                    onLongPress: () async
                                    {
                                      final bool? confirmDelete = await showDialog<bool>
                                        (
                                          context: context,
                                          builder: (context) => AlertDialog(
                                            title: Text(l10n.shopping_favourite_page_delete_favourite_confirmation),
                                            actions: [
                                              IconButton(onPressed: () => Navigator.pop(context, false), icon: Icon(Icons.close)),
                                              IconButton(onPressed: () => Navigator.pop(context, true), icon: Icon(Icons.check))
                                            ],
                                          )
                                      );
                                      if (confirmDelete == true)
                                      {
                                        await DatabaseInterface.instance.deleteShoppingFavouriteItem(favourite.id);
                                        loadData();
                                      }
                                    },
                                    borderRadius: BorderRadius.circular(6),
                                    child: Padding(
                                      padding: const EdgeInsets.all(8.0),
                                      child: Row(
                                        crossAxisAlignment: CrossAxisAlignment.center,
                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(favourite.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                          SizedBox(width: 10),
                                          Text(favourite.shop, style: TextStyle(fontSize: 16, fontStyle: FontStyle.italic)),
                                          SizedBox(width: 10),
                                          Text(convertDate(favourite.createdOn)),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                Center(
                                    child:
                                    IconButton(onPressed: () {
                                      showQuantityInputDialog(context, favourite).then((quantity)
                                      {
                                        if (quantity != null && quantity == -1.0) {
                                          DatabaseInterface.instance.deleteShoppingFavouriteItem(favourite.id).then((_) {
                                            SnackBar snackBar = SnackBar(content: Text(l10n.shopping_list_page_item_deleted));
                                            if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(snackBar);
                                            loadData();
                                          });
                                          return;
                                        }
                                        else if (quantity != null) {
                                          addFavouriteToShoppingList(favourite, quantity).then((success)
                                          {
                                            if (success) {
                                              SnackBar snackBar = SnackBar(content: Text(l10n.shopping_list_item_editor_added_to_favourites));
                                              if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(snackBar);
                                              loadData();
                                            }
                                          });
                                        }
                                      });
                                    }, icon: Icon(Icons.add))
                                )
                              ],
                            ),
                          ),
                        )
                    ),
                  ],
                );
              },
            )
        ),
      ),
    );
  }

  Future<double?> showQuantityInputDialog(BuildContext context, ShoppingFavouriteData favourite) async
  {
    final TextEditingController quantityController = TextEditingController(text: "");

    return showDialog<double>(
      context: context,
      builder: (context)
        {
          return AlertDialog(
            title: Text(l10n.shopping_favourite_page_how_many_add),
            content: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                IconButton(onPressed: () {
                  double currentQuantity = double.tryParse(quantityController.text) ?? 0;
                  if (currentQuantity > 0)
                  {
                    currentQuantity -= 1;
                    quantityController.text = currentQuantity.toString();
                  }
                }, icon: Icon(Icons.remove)),
                SizedBox(
                  width: 120,
                  child: TextField(
                    controller: quantityController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      hintText: "0.0",
                      border: OutlineInputBorder()
                    ),
                  ),
                ),
                IconButton(onPressed: () {
                  double currentQuantity = double.tryParse(quantityController.text) ?? 0;
                  currentQuantity += 1;
                  quantityController.text = currentQuantity.toString();
                }, icon: Icon(Icons.add)),
              ],
            ),
            actions: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    label: Text(l10n.common_cancel),
                    icon: Icon(Icons.cancel_outlined),
                  ),
                  TextButton.icon(
                      onPressed: () {
                        double? fulfilledQuantity = double.tryParse(quantityController.text);
                        if (fulfilledQuantity != null && fulfilledQuantity < 0.0)
                        {
                          fulfilledQuantity = 0.0;
                        }
                        Navigator.of(context).pop(fulfilledQuantity);
                      },
                      label: Text(l10n.shopping_favourite_page_add),
                      icon: Icon(Icons.add)
                  ),
                ],
              ),
            ],
          );
        }
    );
  }

  Future<void> loadData() async
  {
    List<ShoppingFavouriteData> items = await DatabaseInterface.instance.getAllShoppingFavouriteItems(false);
    await processData(items);
  }

  Future<void> processData(List<ShoppingFavouriteData> items) async
  {
    Map<String,List<ShoppingFavouriteData>> allFavourites = {};

    for (ShoppingFavouriteData item in items)
    {
      if(item.type.isEmpty)
      {
        allFavourites["default"]?.add(item);
      }
      else if (!allFavourites.containsKey(item.type))
      {
        allFavourites.putIfAbsent(item.type, () => [item]);
      }
      else
      {
        allFavourites[item.type]?.add(item);
      }
    }

    setState(()
    {
      _allFavourites = allFavourites;
      _isLoading = false;
    });
  }

  Future<bool> addFavouriteToShoppingList(ShoppingFavouriteData favourite, double quantity) async
  {
    final globalProvider = context.read<GlobalState>();
    final currentUser = globalProvider.currentUser;

    ShoppingListData newItemFromFavourite = ShoppingListData(
      id: favourite.id,
      type: favourite.type,
      name: favourite.name,
      shop: favourite.shop,
      quantity: quantity,
      fulfilledQuantity: 0.0,
      unit: "",
      createdOn: DateTime.now().millisecondsSinceEpoch,
      lastModifiedBy: currentUser?.id ?? "",
      createdBy: currentUser?.id ?? "",
      isDeleted: 0,
      lastModified: DateTime.now().millisecondsSinceEpoch,
    );

    await DatabaseInterface.instance.insertShoppingListItem(newItemFromFavourite);
    return true;
  }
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




