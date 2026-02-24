import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:house_management_app/models/shopping_list_data.dart';
import 'package:house_management_app/pages/shopping/shopping_list_item_editor_page.dart';
import 'package:house_management_app/pages/shopping/shopping_favourite_page.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '/interfaces/database_interface.dart';

class ShoppingListPage extends StatefulWidget
{
  const ShoppingListPage({super.key});

  @override
  State<ShoppingListPage> createState() => _ShoppingListPageState();

}

class _ShoppingListPageState extends State<ShoppingListPage>
{
  late AppLocalizations l10n;
  Map<String,List<ShoppingListData>> _allItems= {};
  bool _isLoading = true;
  bool _showFulfilledItems = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  set showFulfilledItems(bool value) {
    _showFulfilledItems = value;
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
      bottomNavigationBar: BottomAppBar(child:
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconButton(onPressed: () {setState(() {_showFulfilledItems =!_showFulfilledItems;});}, icon: Icon(_showFulfilledItems ? Icons.task_alt : Icons.highlight_off)),
          IconButton(
              onPressed: () async
              {
                final result = await Navigator.push(context, MaterialPageRoute(builder: (_) => ShoppingListItemEditorPage(allTypes: _allItems.keys.toList())));
                if (result == "created" || result == "saved"){
                  await loadData();
                }
              },
              icon: Icon(Icons.add)),
          IconButton(
              onPressed: () async
              {
                await Navigator.push(context, MaterialPageRoute(builder: (_) => ShoppingFavouritePage()));
              },
              icon: Icon(Icons.favorite_border_outlined)),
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
              itemCount: _allItems.keys.length,
              itemBuilder: (context, index)
              {
                String type = _allItems.keys.elementAt(index);
                List<ShoppingListData> items = _allItems[type] ?? [];

                if (!_showFulfilledItems)
                {
                  items = items.where((item) => item.fulfilledQuantity < item.quantity).toList();
                }

                if (items.isEmpty)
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
                    StaggeredGrid.count(
                      crossAxisCount: 2,
                      mainAxisSpacing: 4,
                      crossAxisSpacing: 4,
                      children: items.map((item) =>
                        Card(
                          shape: ContinuousRectangleBorder(
                              borderRadius: BorderRadius.circular(7),
                              side: BorderSide(color: Theme.of(context).colorScheme.outline)
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: InkWell(
                                    onTap: () {
                                      double newFulfilledQuantity = item.fulfilledQuantity < item.quantity ? item.quantity : 0.0;
                                      changeItemFulfillment(item, newFulfilledQuantity).then((success) {
                                        if (success) {
                                          SnackBar snackBar = SnackBar(content: Text(l10n.shopping_list_page_item_marked_fulfilled));
                                          if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(snackBar);
                                          loadData();
                                        }
                                      });
                                    },
                                    onLongPress: () {
                                      showQuantityInputDialog(context, item).then((fulfilledQuantity)
                                      {
                                        if (fulfilledQuantity == -1.0) {
                                          DatabaseInterface.instance.deleteShoppingListItem(item.id).then((_) {
                                            SnackBar snackBar = SnackBar(content: Text(l10n.shopping_list_page_item_deleted));
                                            if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(snackBar);
                                            loadData();
                                          });
                                          return;
                                        }
                                        if (fulfilledQuantity != null) {
                                          changeItemFulfillment(item, fulfilledQuantity).then((success)
                                          {
                                            if (success) {
                                              SnackBar snackBar = SnackBar(content: Text(l10n.shopping_list_page_item_fulfillment_updated));
                                              if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(snackBar);
                                              loadData();
                                            }
                                          });
                                        }
                                      });
                                    },
                                    borderRadius: BorderRadius.circular(6),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(item.name, style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                        SizedBox(height: 4),
                                        Text('${formatNumber(item.fulfilledQuantity)}\\${formatNumber(item.quantity)} ${item.unit}', style: item.fulfilledQuantity<item.quantity ? TextStyle(color: Colors.red) : null,),
                                        SizedBox(height: 4),
                                        Text(convertDate(item.createdOn)),
                                      ],
                                    ),
                                  ),
                                ),
                                Center(
                                  child:
                                    IconButton(onPressed: () => {
                                      Navigator.push(context, MaterialPageRoute(builder: (_) => ShoppingListItemEditorPage(shoppingItem: item, allTypes: _allItems.keys.toList(),))).then((result) {
                                        if (result == "created" || result == "saved"){
                                          loadData();
                                        }
                                      })
                                    }, icon: Icon(Icons.edit_outlined))
                                  )
                              ],
                            ),
                          ),
                        )
                      ).toList(),
                    ),
                  ],
                );
              },
            )
        ),
      ),
    );
  }

  Future<double?> showQuantityInputDialog(BuildContext context, ShoppingListData item) async
  {
    final TextEditingController quantityController = TextEditingController(text: "");

    return showDialog<double>(
      context: context,
      builder: (context)
        {
          return AlertDialog(
            title: Text(l10n.shopping_list_page_enter_fulfilled_quantity),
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
                    onPressed: () async {
                      showDialog<bool>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text(l10n.shopping_list_page_delete_item_confirmation),
                            actions: [
                              IconButton(onPressed: () => Navigator.pop(context, false), icon: Icon(Icons.close)),
                              IconButton(onPressed: () => Navigator.pop(context, true), icon: Icon(Icons.check))
                            ],
                          )
                      ).then((result) {
                        if (result == true) {
                          if(context.mounted) Navigator.of(context).pop(-1.0);
                        }
                      });
                    },
                    label: Text(""),//Text(l10n.common_remove),
                    icon: Icon(Icons.delete_outline),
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
                      label: Text(l10n.shopping_list_page_ok),
                      icon: Icon(Icons.save_outlined)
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
    List<ShoppingListData> items = await DatabaseInterface.instance.getAllShoppingListItems(false);
    await processData(items);
  }

  Future<void> processData(List<ShoppingListData> items) async
  {
    Map<String,List<ShoppingListData>> allItems = {};

    for (ShoppingListData item in items)
    {
      if(item.type.isEmpty)
      {
        allItems["default"]?.add(item);
      }
      else if (!allItems.containsKey(item.type))
      {
        allItems.putIfAbsent(item.type, () => [item]);
      }
      else
      {
        allItems[item.type]?.add(item);
      }
    }

    setState(()
    {
      _allItems = allItems;
      _isLoading = false;
    });
  }
}

Future<bool> changeItemFulfillment(ShoppingListData item, double fulfilledQuantity) async
{
  try
  {
    ShoppingListData updatedItem = ShoppingListData(
      id: item.id,
      type: item.type,
      name: item.name,
      quantity: item.quantity,
      fulfilledQuantity: fulfilledQuantity,
      unit: item.unit,
      shop: item.shop,
      createdOn: item.createdOn,
      lastModifiedBy: item.lastModifiedBy,
      createdBy: item.createdBy,
      isDeleted: item.isDeleted,
      lastModified: DateTime.now().millisecondsSinceEpoch,
    );

    await DatabaseInterface.instance.insertShoppingListItem(updatedItem);
    print('Item fulfilled successfully');
    return true;
  }
  catch (e)
  {
    print('Failed to fulfill item: $e');
    return false;
  }
}

String formatNumber(double value) {
  if (value == value.toInt()) {
    return value.toInt().toString();
  } else {
    return value.toString();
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




