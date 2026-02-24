import 'package:flutter/material.dart';
import 'package:house_management_app/forms/subscription_form.dart';
import 'package:house_management_app/interfaces/database_interface.dart';
import 'package:house_management_app/models/subscription_data.dart';
import 'package:house_management_app/tabs/subscription_tab.dart';

import '../l10n/app_localizations.dart';

class SubscriptionsPage extends StatefulWidget
{
  const SubscriptionsPage({super.key});

  @override
  State<SubscriptionsPage> createState() => _SubscriptionsPageState();
}

class _SubscriptionsPageState extends State<SubscriptionsPage> with TickerProviderStateMixin
{
  late AppLocalizations l10n;
  TabController? _tabController;
  bool _isLoading = true;

  List<SubscriptionData> _allSubscriptions = [];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState()
  {
    super.initState();
    _loadData();
  }


  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context)
  {
    if (_isLoading)
    {
      return Center(child: CircularProgressIndicator(),);
    }
    if (_tabController == null)
    {
      return Center(child: Text(l10n.subscriptions_page_no_subscriptions_found),);
    }
    return Scaffold(
      appBar: AppBar(
        actions: [
          TextButton.icon(
            icon: Icon(Icons.add),
            label: Text(l10n.subscriptions_page_new_subscription),
            onPressed: () async {
              final result = await showModalBottomSheet
              (
                context: context,
                isScrollControlled: true,
                builder: (context) => SubscriptionForm()
              );

              if (result is SubscriptionData || result is String)
              {
                await _loadData();
                print('New subscription: $result');
              }
            },
          ),
          if(_allSubscriptions.isNotEmpty) TextButton.icon(
            icon: Icon(Icons.delete_outline),
            label: Text(l10n.subscriptions_page_remove_subscriptions),
            onPressed: () async {
              final result = await _showRemoveSubscriptionDialog(context);
              print("RESULT OF REMOVE: $result");
              if (result is String)
              {
                print("TIME TO REMOVE: $result");
                await DatabaseInterface.instance.deleteSubscription(result);
                await _loadData();
              }
            }
          )
        ],
        bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: _allSubscriptions.map((u) => Tab(text: u.provider)).toList(),
        )
      ),
      body: TabBarView(
        controller: _tabController,
        children: _allSubscriptions.map((subscription)
        {
          return SubscriptionTab(subscription: subscription);
        }).toList(),
      ),
    );
  }

  Future<String?> _showRemoveSubscriptionDialog(BuildContext context) async
  {
    return showDialog(
        context: context,
        builder: (context)
        {
          return AlertDialog(
            title: Text(l10n.subscriptions_page_remove_a_subscription),
            content: SizedBox(
              width: double.maxFinite,
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _allSubscriptions.length,
                itemBuilder: (context, index)
                {
                  final SubscriptionData subscription = _allSubscriptions[index];
                  return ListTile(
                    title: Text(subscription.provider),
                    subtitle: Text(subscription.plan),
                    trailing: const Icon(Icons.delete_outline),
                    onTap: () async {
                      final confirm = await showDialog<bool>(
                        context: context,
                        builder: (BuildContext ctx) => AlertDialog(
                          title: Text(subscription.plan),
                          content: Text(l10n.subscriptions_page_are_you_sure_remove),
                          actions: [
                            TextButton.icon(onPressed: () => Navigator.pop(ctx, false), label: Text(l10n.common_cancel), icon: Icon(Icons.close),),
                            TextButton.icon(onPressed: () => Navigator.pop(ctx, true), label: Text(l10n.common_remove), icon: Icon(Icons.delete_outline),),
                          ],
                        ),
                      );
                      if (confirm == true)
                      {
                        if(context.mounted) Navigator.pop(context, subscription.id);
                      }
                    }
                  );
                }
              ),
            ),
            actions: [
              TextButton.icon(onPressed: () => Navigator.pop(context), label: Text(l10n.common_cancel), icon: Icon(Icons.close),)
            ],
          );
        }
    );
  }

  Future<void> _loadData() async
  {
    setState(() {
      _isLoading = true;
    });

    List<SubscriptionData> dbSubscriptions = [];

    List<SubscriptionData> allSubscriptions = [];

    try {
      dbSubscriptions = await DatabaseInterface.instance.getAllSubscriptions(false);
      print('Subscriptions loaded');
    } catch (e) {
      print('Failed to load subscriptions: $e');
    }


    if(dbSubscriptions.isNotEmpty)
    {
      allSubscriptions = dbSubscriptions;
    }

    _tabController?.dispose();
    _tabController = TabController(length: allSubscriptions.length, vsync: this);

    setState(() {
      _allSubscriptions = allSubscriptions;
      _isLoading = false;
    });
  }
}
