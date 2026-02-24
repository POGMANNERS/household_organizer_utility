import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:house_management_app/models/device_data.dart';
import 'package:house_management_app/pages/pairing_page.dart';
import 'package:house_management_app/pages/server_pairing_page.dart';
import 'package:house_management_app/services/encryption_services.dart';
import 'package:house_management_app/services/server_services.dart';
import 'package:house_management_app/services/show_error_service.dart';
import 'package:house_management_app/state/global_state.dart';
import 'package:path/path.dart';
import 'package:provider/provider.dart';
import '../forms/group_form.dart';
import '../interfaces/database_interface.dart';
import '../l10n/app_localizations.dart';
import '../models/attachment_data.dart';
import '../models/connection_data_types.dart';
import '../models/group_data.dart';
import '../models/user_data.dart';
import 'package:intl/intl.dart';

import '../services/tls_connection_service.dart';



class HomePage extends StatefulWidget
{
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
{
  UserData? _user;
  GroupData? _group;
  List<DeviceData> _devices = [];
  bool isLoading = true;
  bool hasServer = false;
  late DeviceData server;
  String syncStatus = "Starting to sync";
  OverlayEntry? _statusOverlayEntry;
  TlsConnectionService? _tlsConnectionService;

  @override
  initState()
  {
    super.initState();
    try
    {
      loadDataFromDatabase();
    }
    catch (e)
    {
      showError(context as BuildContext, AppLocalizations.of(context as BuildContext)!.home_failed_to_load_user_or_group(e.toString()));
    }
  }

  @override
  void dispose()
  {
    _tlsConnectionService?.disposeSockets();
    super.dispose();
  }

  @override
  Widget build(BuildContext context)
  {
    return isLoading ? Center(child: CircularProgressIndicator()) : _user == null ? Center(child: Text(AppLocalizations.of(context)!.home_create_a_user),) : Scaffold(
      bottomNavigationBar: BottomAppBar(child:
      Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Expanded(
            child: TextButton.icon(
              label: _group == null ? Text(AppLocalizations.of(context)!.home_join_group) : Text(AppLocalizations.of(context)!.home_leave_group),
              icon: _group == null ? const Icon(Icons.qr_code_2) : const Icon(Icons.group_remove),
              onPressed: () async
              {
                if (_group == null)
                {
                  final result = await Navigator.push(context, MaterialPageRoute(builder: (context) => PairingPage(isJoining: true, user: _user!)));
                  if (result != null)
                  {
                    if(context.mounted) syncData(context, result);
                  }
                }
                else
                {
                  final bool? confirmDelete = await showDialog<bool>
                    (
                      context: context,
                      builder: (context) => AlertDialog(
                        title: Text(AppLocalizations.of(context)!.home_confirm_leave_group_title),
                        actions: [
                          IconButton(onPressed: () => Navigator.pop(context, false), icon: Icon(Icons.close)),
                          IconButton(onPressed: () => Navigator.pop(context, true), icon: Icon(Icons.check))
                        ],
                      )
                  );
                  if (confirmDelete == true)
                  {
                    await DatabaseInterface.instance.deleteGroup(_group!.id);
                    await loadDataFromDatabase();
                  }
                }
              },
            ),
          ),
          const Text("|"),
          Expanded(
            child: TextButton.icon(
              label: _group == null ? Text(AppLocalizations.of(context)!.home_create_group) : Text(AppLocalizations.of(context)!.home_add_others),
              icon: _group == null ? const Icon(Icons.add) : const Icon(Icons.group_add),
              onPressed: () async {
                if (_group == null)
                {
                  final result = await showModalBottomSheet
                    (
                    context: context,
                    isScrollControlled: true,
                    builder: (context) => GroupForm(group: _group),
                  );
                  if (result=='success')
                  {
                    loadDataFromDatabase();
                  }
                }
                else
                {
                  final result = await Navigator.push(context, MaterialPageRoute(builder: (context) => PairingPage(isJoining: false, user: _user!, groupId: _group!.id)));
                  if (result != null)
                  {
                    if (context.mounted) syncData(context, result);
                  }
                }
              },
            ),
          ),
        ],
      )
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (!hasServer)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
            child: FilledButton.icon(
              onPressed: () async {
                final result = await Navigator.push(context, MaterialPageRoute(builder: (context) => ServerPairingPage()));
                print(result);
                if (result != null && result is DeviceData)
                {
                  print("STARTING SYNCSERVER");
                  if (context.mounted) syncServer(context, result);
                }
              },
              label: Text(AppLocalizations.of(context)!.home_add_server),
              icon: const Icon(Icons.sync),
            ),
          ),
          /*Center(child: Column(children:
                [
                  Text("Hello ${_user?.name ?? "nobody"}!"),
                  SizedBox(height: 20,),
                  Text("You're in the ${_group?.name ?? "not existing"} group!"),
                ],),),*/
          Expanded(
              child: Column(
                children: [
                  if (hasServer)
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child:
                      ListTile(
                        shape: RoundedRectangleBorder(side: BorderSide(), borderRadius: BorderRadius.circular(6)),
                        title: Text(AppLocalizations.of(context)!.home_server, style: TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(convertDate(server.lastSynced)),
                        onTap: () async {
                          if (context.mounted) syncServer(context,server);
                        },
                        onLongPress: () async {
                          final bool? confirmDelete = await showDialog<bool>
                            (
                              context: context,
                              builder: (context) => AlertDialog(
                                title: Text(AppLocalizations.of(context)!.home_confirm_remove_device_title),
                                actions: [
                                  IconButton(onPressed: () => Navigator.pop(context, false), icon: Icon(Icons.close)),
                                  IconButton(onPressed: () => Navigator.pop(context, true), icon: Icon(Icons.check))
                                ],
                              )
                          );
                          if (confirmDelete == true)
                          {
                            await DatabaseInterface.instance.deleteDevice(server.id);
                            loadDataFromDatabase();
                          }
                        },
                      )
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: ListView.builder(
                          itemCount: _devices.length,
                          itemBuilder: (context, index)
                          {
                            final device = _devices[index];
                            if (device.id.contains("server:")) return Container();
                            return Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: ListTile(
                                  shape: RoundedRectangleBorder(side: BorderSide(), borderRadius: BorderRadius.circular(6)),
                                  title: Text(device.name,
                                      style: TextStyle(fontWeight: FontWeight.w600)),
                                  subtitle: Text(AppLocalizations.of(context)!.home_last_synced_on(device.lastSynced == 0 ? AppLocalizations.of(context)!.home_never : convertDate(device.lastSynced))),
                                  onTap: () => syncData(context, device),
                                  onLongPress: () async {
                                    final bool? confirmDelete = await showDialog<bool>
                                      (
                                        context: context,
                                        builder: (context) => AlertDialog(
                                          title: Text(AppLocalizations.of(context)!.home_confirm_remove_device_title),
                                          actions: [
                                            IconButton(onPressed: () => Navigator.pop(context, false), icon: Icon(Icons.close)),
                                            IconButton(onPressed: () => Navigator.pop(context, true), icon: Icon(Icons.check))
                                          ],
                                        )
                                    );
                                    if (confirmDelete == true)
                                    {
                                      await DatabaseInterface.instance.deleteDevice(device.id);
                                      await loadDataFromDatabase();
                                    }
                                  },
                              ),
                            );
                          }
                      ),
                    ),
                  ),
                ],
              )
          ),
          /*ElevatedButton(
              onPressed: () async {
                await DatabaseInterface.instance.cleanDatabase();
                if(context.mounted) showError(context, AppLocalizations.of(context)!.home_database_cleaned);
              },
              child: Text(AppLocalizations.of(context)!.home_clean_database_button)
          ),*/
        ],
      ),
    );
  }

  void showStatusOverlay(BuildContext context)
  {
    if (_statusOverlayEntry != null) return;
    _statusOverlayEntry = OverlayEntry(builder: (_) {
      return Stack(
        children: [
          ModalBarrier(color: Colors.black.withAlpha(90), dismissible: false,),
          Center(
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(syncStatus, style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 16),),
                    SizedBox(height: 16,),
                    CircularProgressIndicator(),
                    SizedBox(height: 16,),
                    IconButton(onPressed: () {
                      _statusOverlayEntry?.remove();
                      _statusOverlayEntry = null;
                      _tlsConnectionService?.disposeSockets();
                    }, icon: const Icon(Icons.close))
                  ],
                ),
              ),
            ),
          )
        ],
      );
    });

    Overlay.of(context).insert(_statusOverlayEntry!);
  }

  Future<void> syncServer(BuildContext context, DeviceData serverDevice) async
  {
    await DatabaseInterface.instance.cleanDatabase();
    print("Sync with server");
    syncStatus = AppLocalizations.of(context)!.home_starting_to_sync;
    if(context.mounted) showStatusOverlay(context);

    try
    {
      final globalState = context.read<GlobalState>();
      final UserData user = globalState.currentUser!;
      final Map<String, dynamic> selfData = await DatabaseInterface.instance.getDataForSync(serverDevice.lastSynced);
      print("IP: ${serverDevice.id.substring(serverDevice.id.indexOf(":")+1)}");
      ServerServices serverServices = ServerServices();

      bool syncSuccess = false;
      Stopwatch stopwatch = Stopwatch()..start();

      while (stopwatch.elapsed.inSeconds < 30 && !syncSuccess)
      {
        try
        {

          setState(()
          {
            syncStatus = AppLocalizations.of(context)!.home_sync_with_server_in_progress;
          });

          String resultJson = await serverServices.sendPostRequest(
              serverDevice.id.substring(serverDevice.id.indexOf(":") + 1),
              "api/sync/data",
              selfData,
              true,
              {"groupId": serverDevice.groupId, "deviceId": user.id}
          );
          print("Server response: $resultJson");
          Map<String, dynamic> result = jsonDecode(resultJson);
          List<AttachmentData> attachmentsToUpload = [];
          List<AttachmentData> attachmentsToDownload = [];
          (attachmentsToUpload, attachmentsToDownload) = await serverServices.processData(selfData, result, serverDevice.lastSynced, user.id);


          setState(() {
            syncStatus = AppLocalizations.of(context)!.home_uploading_files_to_server(attachmentsToUpload.length);
          });

          print("ATTACHMENTS LENGTH: ${attachmentsToUpload.length}");
          if (attachmentsToUpload.isNotEmpty) {
            for (AttachmentData attachment in attachmentsToUpload)
            {
              try
              {
                setState(() {
                  syncStatus = AppLocalizations.of(context)!.home_uploading_a_file_to_server;
                });
                print("Uploading file: ${attachment.path}");
                String fileUploadResult = await serverServices.uploadFile(serverDevice.id.substring(serverDevice.id.indexOf(":")+1), "api/sync/files/upload", attachment, {"groupId":serverDevice.groupId,"deviceId":user.id});
                print("File upload result: $fileUploadResult");
              }
              catch (e)
              {
                print("Error uploading file: $e");
              }
            }
          }

          setState(() {
            syncStatus = AppLocalizations.of(context)!.home_downloading_files_from_server(attachmentsToDownload.length);
          });

          if (attachmentsToDownload.isNotEmpty) {
            for (AttachmentData attachment in attachmentsToDownload)
            {
              try
              {
                setState(() {
                  syncStatus = AppLocalizations.of(context)!.home_downloading_a_file_from_server;
                });
                print("Downloading file: ${attachment.path}");
                String fileDownloadResult = await serverServices.downloadFile(serverDevice.id.substring(serverDevice.id.indexOf(":")+1), "api/sync/files/download", attachment, serverDevice.groupId, user.id);
                print("File download result: $fileDownloadResult");
              }
              catch (e)
              {
                print("Error downloading file: $e");
              }
            }
          }
          int newSyncTimestamp = DateTime.now().millisecondsSinceEpoch;
          String signature = base64Encode(await EncryptionServices.signData(utf8.encode(newSyncTimestamp.toString())));
          String finishResult = await serverServices.sendPostRequest(serverDevice.id.substring(serverDevice.id.indexOf(":")+1), "api/sync/finish", null, false, {"groupId": serverDevice.groupId, "deviceId":user.id, "newSyncTimestamp": newSyncTimestamp.toString(), "signature": signature});
          //print("Server response: $result");
          if (finishResult == "SUCCESS")
          {
            await DatabaseInterface.instance.insertDevice(DeviceData(id: serverDevice.id, name: serverDevice.name, groupId: serverDevice.groupId, lastSynced: newSyncTimestamp, publicAuthKey: '', publicEncKey: '', isDeleted: 0,));
            await loadDataFromDatabase();
            SnackBar syncSuccessSnackBar = SnackBar(content: Text(AppLocalizations.of(context)!.home_sync_successful("server")));
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(syncSuccessSnackBar);
          }
          else
          {
            if (context.mounted) showError(context, AppLocalizations.of(context)!.home_server_response(finishResult));
          }
          syncSuccess = true;
          serverServices.close();
        }
        catch (e)
        {
          if (e.toString().contains("409")) {
            print("Sync with server failed with 409, retrying in 3 seconds...");
            await Future.delayed(const Duration(seconds: 3));
          }
          else
          {
            rethrow;
          }
        }
      }

      if (!syncSuccess) {
        throw TimeoutException("Sync with server failed after 30 seconds of retries.");
      }
    }
    on TimeoutException
    {
      if(context.mounted) showError(context, AppLocalizations.of(context)!.home_sync_with_server_timed_out);
    }
    catch (e)
    {
      print("Sync with server failed: $e");
      if(context.mounted) showError(context, AppLocalizations.of(context)!.home_sync_with_server_failed(e.toString()));
    }
    _statusOverlayEntry?.remove();
    _statusOverlayEntry = null;
  }

  Future<void> syncData(BuildContext context, DeviceData other) async
  {
    try
    {
      await DatabaseInterface.instance.cleanDatabase();

      syncStatus = AppLocalizations.of(context)!.home_starting_to_sync;
      if(context.mounted) showStatusOverlay(context);

      void displaySyncingStatus (String status)
      {
        if (_statusOverlayEntry != null){
          setState(() {
            syncStatus = status;
          });
          _statusOverlayEntry!.markNeedsBuild();
        }
      }

      print("Starting sync with ${other.name}, groupId: ${other.groupId}");

      //final OverlayState overlay = Overlay.of(context);
      //overlay.insert(_statusOverlayEntry!);


      EncryptionData encryptionData = EncryptionData(
        selfId: _user!.id,
        otherId: other.id,
        selfName: _user!.name,
        otherName: other.name,
        groupId: other.groupId,
        selfAuthPubKeyBase64: await EncryptionServices.getAuthPublicKeyBase64() ?? "",
        selfEncPubKeyBase64: await EncryptionServices.getEncPublicKeyBase64() ?? "",
        otherAuthPubKeyBase64: other.publicAuthKey,
        otherEncPubKeyBase64: other.publicEncKey,
        lastSyncTimestamp: other.lastSynced,
      );

      //TlsConnectionService connectionService = TlsConnectionService(encryptionData: encryptionData, displaySyncingStatus: displaySyncingStatus);
      //bool result = await connectionService.connectionSequence();
      bool result = true;
      print("Connection sequence result: $result");
      if (result)
      {
        //await loadDataFromDatabase();
        SnackBar syncSuccessSnackBar = SnackBar(content: Text(AppLocalizations.of(context)!.home_sync_successful(other.name)));
        //if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(syncSuccessSnackBar);
      }
      else
      {
        if (context.mounted) showError(context, AppLocalizations.of(context)!.home_sync_failed_with_device(other.name));
      }
      _statusOverlayEntry?.remove();
      _statusOverlayEntry = null;
    }
    catch (e)
    {
      _statusOverlayEntry?.remove();
      _statusOverlayEntry = null;
      if(context.mounted) showError(context, AppLocalizations.of(context)!.home_sync_failed(e.toString()));
    }
  }

  Future<void> loadDataFromDatabase() async
  {
    setState(() {
      isLoading = true;
    });
    bool hasServerTemp = false;
    String serverId = "";

    try
    {
      UserData? user = await DatabaseInterface.instance.getUser(false);
      GroupData? group = await DatabaseInterface.instance.getGroup(false);
      List<DeviceData> devices = await DatabaseInterface.instance.getAllDevices(false);

      devices = [
        DeviceData(id: "server:", name: "Szerver", groupId: "2cc597bd-7ed7-4964-a988-76718b2740cf", lastSynced: 1578954655698, publicAuthKey: '', publicEncKey: '', isDeleted: 0),
        DeviceData(id: "1", name: "Felhasználó 2", groupId: "2cc597bd-7ed7-4964-a988-76718b2740cf", lastSynced: 1576114655698, publicAuthKey: '', publicEncKey: '', isDeleted: 0),
        //DeviceData(id: "2", name: "Dad", groupId: "2cc597bd-7ed7-4964-a988-76718b2740cf", lastSynced: 3000, publicAuthKey: '', publicEncKey: '', isDeleted: 0),
        //DeviceData(id: "3", name: "Brother", groupId: "2cc597bd-7ed7-4964-a988-76718b2740cf", lastSynced: 4000, publicAuthKey: '', publicEncKey: '', isDeleted: 0),
        //DeviceData(id: "4", name: "God", groupId: "2cc597bd-7ed7-4964-a988-76718b2740cf", lastSynced: 1, publicAuthKey: '', publicEncKey: '', isDeleted: 0),
        //DeviceData(id: "5", name: "Dog", groupId: "2cc597bd-7ed7-4964-a988-76718b2740cf", lastSynced: 7000, publicAuthKey: '', publicEncKey: '', isDeleted:0),
      ];

       serverId = devices.firstWhere(
             (item) => item.id.contains("server:") == true,
         orElse: () => DeviceData(id: "", name: "", groupId: "", lastSynced: 0, publicAuthKey: '', publicEncKey: '', isDeleted: 0)
       ).id;


      setState(() {
        _user = user;
        _group = group;
        _devices = devices;
        if(serverId != "")
        {
          hasServer = true;
          server = devices.firstWhere(
                (item) => item.id == serverId
          );
        }
        isLoading = false;
      });
    }
    catch (e)
    {
      print('Error when loading from database: $e');
      rethrow;
    }
  }
}

String convertDate(int millisecondsSinceEpoch)
{
  DateTime date = DateTime.fromMillisecondsSinceEpoch(millisecondsSinceEpoch);
  return DateFormat('yyyy. MM. dd. HH:mm:ss').format(date);
}

