import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:house_management_app/forms/group_form.dart';
import 'package:house_management_app/interfaces/database_interface.dart';
import 'package:house_management_app/models/device_data.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/connection_data_types.dart';
import '../models/group_data.dart';
import '../models/user_data.dart';
import '../services/encryption_services.dart';
import '../services/qr_services.dart';
import '../services/server_services.dart';
import '../services/show_error_service.dart';
import '../services/tls_connection_service.dart';
import '../state/global_state.dart';

class ServerPairingPage extends StatefulWidget
{

  const ServerPairingPage({super.key});

  @override
  State<ServerPairingPage> createState() => _ServerPairingPageState();
}

class _ServerPairingPageState extends State<ServerPairingPage> {

  late AppLocalizations l10n;
  bool _isLoading = true;
  late Widget toShow;
  late Timer _timer;
  int _timerLength = 60;
  String _challengeCode = "";

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState() {
    super.initState();

    _timerLength = 60;
    toShow = QrCodeScannerSheet(
      onScanned: (code)
      {
        print(code);
        _addServer(code);
      }
    );

    setState(() {
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  void _startTimer() {
    setState(() => _isLoading = false);

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;

      setState(() {
        _timerLength--;
      });

      if (_timerLength == 0) {
        _onTimeout();
      }
    });
  }

  void _onTimeout() {
    _timer.cancel();
    debugPrint("Pairing timeout reached!");
    if (mounted) {
      showError(context,l10n.pairing_page_pairing_failed_timeout);
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return _isLoading ? Center(child: CircularProgressIndicator()) : Scaffold(
      appBar: AppBar(
        title: Text(l10n.server_pairing_page_title),
      ),
      body: Center(
        child: Column(
          children: [
            Text("$_timerLength"),
            const SizedBox(height: 20,),
            toShow,
            const SizedBox(height: 20,),
            TextButton.icon(
              onPressed: () => Navigator.pop(context),
              label: Text(l10n.common_cancel),
              icon: Icon(Icons.close),
            ),
            const SizedBox(height: 20,),
            _challengeCode.isNotEmpty ? Text(_challengeCode) : Container(),
          ],
        ),
      ),
    );
  }


  Future<void> _addServer(String qrCode) async
  {
    final globalState = context.read<GlobalState>();
    final UserData user = globalState.currentUser!;
    GroupData? group = globalState.currentGroup;
    final String publicAuthKey = await EncryptionServices.getAuthPublicKeyBase64() ?? "";

    _startTimer();
    try
    {
      final Map<String, dynamic> data = jsonDecode(qrCode);
      String serverIp = data["serverUrl"];
      int port = data["port"];
      String token = data["token"];
      String groupId = data["groupId"];

      print("serverUrl: $serverIp");
      print("port: $port");
      print("token: $token");
      print("groupId: $groupId");

      if (group != null && group.id != groupId)
      {
        throw Exception(l10n.server_pairing_page_error_different_groups);
      }

      ServerServices serverServices = ServerServices();

      DeviceData selfDevice =  DeviceData(id: user.id, name:  user.name, groupId: group?.id ?? groupId, publicAuthKey: publicAuthKey, publicEncKey: '', isDeleted: 0, lastSynced: 0);
      DeviceData? serverDevice;
      print("SELF DEVICE: ${selfDevice.toMap()}");
      var connectResult = serverServices.sendPostRequest("$serverIp:$port", "api/pairing/handshake", selfDevice.toMap(), false, {"token":token}).onError((error, stacktrace) {throw Exception(l10n.server_pairing_page_error_handshake_failed(error.toString()));});
      serverServices.close();
      if (connectResult.toString() == "NO GROUPS")
      {
        final result = await showModalBottomSheet
          (
          context: context,
          isScrollControlled: true,
          builder: (context) => GroupForm(),
        );
        if (result=='success')
        {
          await globalState.loadData();
          group = globalState.currentGroup;
          serverDevice = DeviceData(id: "server:$serverIp:$port", name: "server", groupId: group?.id ?? "", publicAuthKey: token, publicEncKey: "", isDeleted: 0, lastSynced: 0);
        }
        else
        {
          throw Exception(l10n.server_pairing_page_error_no_group);
        }
      }
      else if (connectResult.toString() == "OK")
      {
        serverDevice = DeviceData(id: "server:$serverIp:$port", name: "server", groupId: groupId, publicAuthKey: token, publicEncKey: "", isDeleted: 0, lastSynced: 0);
      }
      else
      {
        serverDevice = DeviceData(id: "server:$serverIp:$port", name: "server", groupId: groupId, publicAuthKey: token, publicEncKey: "", isDeleted: 0, lastSynced: 0);
      }

      print("DEVICE AFTER CONNECTRESULT: ${serverDevice.toMap().toString()}");
      print("CONNECTRESULT: ${connectResult.toString()}");


      if (mounted)
      {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.server_pairing_page_found_server)),
        );
        Navigator.pop(context,serverDevice);
      }
    }
    catch (e)
    {
      if (mounted)
      {
        print("Pair with server failed: $e");
        showError(context, l10n.pairing_page_failed_to_communicate(e.toString()));
        Navigator.pop(context);
      }
    }
  }
}
