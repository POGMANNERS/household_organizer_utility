import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path/path.dart' as p;
import '../forms/subscription_form.dart';
import '../interfaces/database_interface.dart';
import '../l10n/app_localizations.dart';
import '../models/attachment_data.dart';
import '../models/subscription_data.dart';
import '../services/attachment_services.dart';
import '../services/show_error_service.dart';


class SubscriptionTab extends StatefulWidget {
  final SubscriptionData subscription;
  const SubscriptionTab({super.key, required this.subscription});


  @override
  State<SubscriptionTab> createState() => SubscriptionTabState();
}

class SubscriptionTabState extends State<SubscriptionTab>
{
  late AppLocalizations l10n;
  late SubscriptionData _subscription;
  late List<AttachmentData> _attachments;
  late AttachmentService _attachmentService;

  bool _isLoading = true;
  String? errorMessage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState()
  {
    super.initState();
    _subscription = widget.subscription;

    _attachmentService = AttachmentService(parentType: "subscriptions", parentId: _subscription.id);
    _attachments = [];
    _loadAttachments();
  }

  Future<void> _addAttachment(List<AttachmentData> attachments) async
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
        try
        {
          await _attachmentService.saveAttachmentsToDatabase(context, [attachment], "subscriptions", _subscription.id);
          await _loadAttachments();
        }
        catch (e)
        {
          if(mounted) showError(context, l10n.utility_tab_failed_to_add_attachment(e.toString()));
        }
      }
    }
    await _loadAttachments();
  }

  Future<void> _removeAttachment(AttachmentData attachment) async
  {
    try
    {
      await DatabaseInterface.instance.deleteAttachment(attachment.id);
      await _loadAttachments();
    }
    catch (e)
    {
      if(mounted) showError(context, l10n.utility_tab_failed_to_delete_attachment(e.toString()));
    }
  }

  @override
  Widget build(BuildContext context)
  {
    if (errorMessage != null) {
      return Center(child: Text(errorMessage!, style: TextStyle(color: Colors.red)));
    }

    if (_isLoading) return Center(child: CircularProgressIndicator(),);

    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: ListView(
        children: [
          Card(
            shape: ContinuousRectangleBorder(
              borderRadius: BorderRadius.circular(7),
              side: BorderSide(color: Theme.of(context).colorScheme.outline),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(_subscription.isActive == 1 ? Icons.monetization_on : Icons.monetization_on_outlined),
                    SizedBox(width: 10,),
                    Text(_subscription.isActive == 1 ? l10n.subscription_tab_active : l10n.subscription_tab_inactive,
                      style: TextStyle(
                          fontSize: 22,
                          color: _subscription.isActive == 1 ? Colors.green : Colors.red),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Card(
            shape: ContinuousRectangleBorder(
              borderRadius: BorderRadius.circular(7),
              side: BorderSide(color: Theme.of(context).colorScheme.outline),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_subscription.provider, style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold ),),
                      Text(_subscription.plan, style: TextStyle(fontSize: 20 ),),
                      Text("${_subscription.price}", style: TextStyle(fontSize: 18 ),),
                      Text(l10n.subscription_tab_since(convertDate(_subscription.beginDate)), style: TextStyle(fontSize: 18 ),),
                      Text(l10n.subscription_tab_until(convertDate(_getNextBillingDay(_subscription.billingDay).millisecondsSinceEpoch)), style: TextStyle(fontSize: 18 ),),
                    ],
                  ),
                  IconButton(onPressed: () async {
                    final result = await showModalBottomSheet(
                      context: context,
                      isScrollControlled: true,
                      builder: (_) {
                        return SubscriptionForm(subscription: _subscription);
                      },
                    );
                    if (result is SubscriptionData) {
                      setState(() {
                        _subscription = result;
                      });
                      print('Updated Subscription: $result');
                    }
                  }, icon: Icon(Icons.edit_outlined)
                  ),
                ],
              ),
            ),
          ),
          Card (
              shape: ContinuousRectangleBorder(
                  borderRadius: BorderRadius.circular(7),
                  side: BorderSide(color: Theme.of(context).colorScheme.outline)
              ),
              child: ExpansionTile(
                  title: Text(l10n.common_attachments, style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(l10n.common_tap_to_view_files(_attachments.length)),
                  children:[ ..._attachments.map((attachment) {
                    if (attachment.isDeleted == 1) return SizedBox.shrink();
                    return Padding(
                        padding: const EdgeInsets.only(left: 16, right: 4 , bottom: 8),
                        child: Card(
                          elevation: 5,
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
                            child: Container
                              (
                                decoration: BoxDecoration(border: Border.all(color: Theme.of(context).colorScheme.onPrimary, width: 2),borderRadius: BorderRadius.circular(8)),
                                child: Padding
                                  (
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                  child: Row
                                    (
                                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                    children: [
                                      const Icon(Icons.insert_drive_file_outlined),
                                      Flexible(
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 8.0),
                                          child: Text(
                                            p.basename(attachment.path),
                                            overflow: TextOverflow.ellipsis, // or TextOverflow.fade
                                            softWrap: false,
                                          ),
                                        ),
                                      ),
                                      Text(p.basename(convertDate(attachment.lastModified)), style: TextStyle(color: Theme.of(context).colorScheme.outline.withAlpha(150)),),
                                    ],
                                  ),
                                )
                            ),
                          ),
                        )
                    );
                  }),
                    ListTile
                      (
                      title: TextButton.icon(onPressed: () async {
                        final List<AttachmentData> result = await _attachmentService.showAttachmentOptions(context);
                        if (result.isNotEmpty)
                        {
                          setState(() {
                            _addAttachment(result);
                          });
                        }
                      }, icon: Icon(Icons.add), label: Text(l10n.common_add_attachment)),
                    ),
                  ]
              )
          ),
        ],
      ),
    );
  }

  Future<void> _loadAttachments() async
  {
    List<AttachmentData> attachments = [];

    attachments = await DatabaseInterface.instance.getAllAttachmentsOf("subscriptions",_subscription.id,false);

    setState(() {
      _attachments = attachments;
      _isLoading = false;
    });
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

DateTime _getNextBillingDay(int billingDay)
{
  DateTime now = DateTime.now();
  DateTime nextBillingDate;

  if (billingDay < 100)
  {
    nextBillingDate = DateTime(now.year, now.month, billingDay);

    if (nextBillingDate.isBefore(now))
    {
      nextBillingDate = DateTime(now.year, now.month + 1, billingDay);
    }
  }
  else if (billingDay < 1000)
  {
    int month = billingDay ~/ 100;
    int day = billingDay % 100;

    nextBillingDate = DateTime(now.year, month, day);
    if (nextBillingDate.isBefore(now))
    {
      nextBillingDate = DateTime(now.year + 1, month, day);
    }
  }
  else
  {
    int month = billingDay ~/ 1000;
    int day = billingDay % 1000;

    nextBillingDate = DateTime(now.year, month, day);
    if (nextBillingDate.isBefore(now))
    {
      nextBillingDate = DateTime(now.year + 1, month, day);
    }
  }

  return nextBillingDate;
}