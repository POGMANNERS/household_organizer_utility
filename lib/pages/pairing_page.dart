import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:house_management_app/models/device_data.dart';

import '../l10n/app_localizations.dart';
import '../models/connection_data_types.dart';
import '../models/user_data.dart';
import '../services/encryption_services.dart';
import '../services/qr_services.dart';
import '../services/show_error_service.dart';
import '../services/tls_connection_service.dart';

class PairingPage extends StatefulWidget
{
  final bool isJoining;
  final  UserData user;
  final String? groupId;

  const PairingPage({super.key, required this.isJoining, required this.user, this.groupId});

  @override
  State<PairingPage> createState() => _PairingPageState();
}

class _PairingPageState extends State<PairingPage> {

  late AppLocalizations l10n;
  bool _isLoading = true;
  bool _isJoining = true;
  late final UserData _user;
  late final String? _groupId;
  late Widget toShow;
  late Timer _timer;
  int _timerLength = 60;
  String _challengeCode = "";
  TlsConnectionService? _tlsConnectionService;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    l10n = AppLocalizations.of(context)!;
  }

  @override
  void initState() {
    super.initState();
    setState(() {
      _isJoining = widget.isJoining;
      _user = widget.user;
      _groupId = widget.groupId;
      _timerLength = _isJoining ? 60 : 30;
    });

    if (_isJoining)
      {
        toShow = qrCodeWidget(context, _user);
        _joinToGroup();
      }
    else
      {
        toShow = QrCodeScannerSheet(
            onScanned: (code) {
          _addToGroup(code);
        });
      }
    setState(() {
      _isLoading = false;
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
    _tlsConnectionService?.disposeSockets();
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
        title: Text(l10n.pairing_page_pairing),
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


  void _joinToGroup() async
  {
    Future<bool> confirmChallengeNumber(int challengeNumber) async
    {
      final result = await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) {
            final TextEditingController numberInput = TextEditingController();
            return AlertDialog(
              title: Text(l10n.pairing_page_confirm_code),
              content: TextFormField(
                controller: numberInput,
                decoration: InputDecoration(labelText: l10n.pairing_page_code),
                keyboardType: TextInputType.number,
              ),
              actions: [
                TextButton.icon(onPressed: () => Navigator.pop(context, false), label: Text(l10n.common_cancel), icon: Icon(Icons.close),),
                TextButton.icon(onPressed: () {
                  if (numberInput.text == challengeNumber.toString())
                  {
                    Navigator.pop(context, true);
                  }
                  else
                  {
                    showError(context, l10n.pairing_page_wrong_code);
                    Navigator.pop(context, false);
                  }
                }, label: Text(l10n.pairing_page_confirm),
                icon: Icon(Icons.check),),
              ],
            );
          }
      );
      return result ?? false;
    }

    _startTimer();

    EncryptionData encryptionData = EncryptionData(
        selfId: _user.id,
        selfName: _user.name,
        selfAuthPubKeyBase64: await EncryptionServices.getAuthPublicKeyBase64() ?? "",
        selfEncPubKeyBase64: await EncryptionServices.getEncPublicKeyBase64() ?? "",
    );

    print('Created ConnectionService for joining group.');
    try
    {
      _tlsConnectionService = TlsConnectionService(encryptionData: encryptionData, onChallengeReceived: confirmChallengeNumber);
      bool result = await _tlsConnectionService!.pairingSequence();
      if (result)
      {
        DeviceData newDevice = DeviceData(
          id: encryptionData.otherId,
          name: encryptionData.otherName,
          publicAuthKey: encryptionData.otherAuthPubKeyBase64,
          publicEncKey: encryptionData.otherEncPubKeyBase64,
          lastSynced: 0,
          groupId: encryptionData.groupId,
          isDeleted: 0,
        );

        if (mounted)
        {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.pairing_page_pairing_successful)),
          );
          Navigator.pop(context, newDevice);
        }
      }
      else
      {
        if (mounted)
        {
          showError(context, l10n.pairing_page_failed_to_pair_no_response);
          Navigator.pop(context);
        }
      }
    }
    catch (e)
    {
      if (mounted)
      {
        showError(context, l10n.pairing_page_failed_to_communicate(e.toString()));
        Navigator.pop(context);
      }
      return;
    }
  }

  void _addToGroup(String qrCode) async
  {
    void showChallengeNumber(int challengeNumber) async
    {
      setState(() {
        _challengeCode = challengeNumber.toString();
      });
    }

    _startTimer();
    setState(() {
      toShow = Center(child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          children: [
            Text(l10n.pairing_page_pairing_in_progress),
            SizedBox(height: 20,),
            CircularProgressIndicator(),
          ],
        ),
      ));
    });

    final Map<String, dynamic> data = jsonDecode(qrCode);
    EncryptionData encryptionData = EncryptionData(
      selfId: _user.id,
      otherId: data['userId'] ?? "",
      selfName: _user.name,
      otherName: data['userName'] ?? "",
      groupId: _groupId ?? "",
      selfAuthPubKeyBase64: await EncryptionServices.getAuthPublicKeyBase64() ?? "",
      selfEncPubKeyBase64: await EncryptionServices.getEncPublicKeyBase64() ?? "",
      otherAuthPubKeyBase64: data['publicAuthKey'] ?? "",
      otherEncPubKeyBase64: data['publicEncKey'] ?? "",
    );

    try
    {
      _tlsConnectionService = TlsConnectionService(encryptionData: encryptionData, onChallengeSent: showChallengeNumber);
      bool result = await _tlsConnectionService!.pairingSequence();
      print("Connection sequence result: $result");
      if (result)
      {
        DeviceData newDevice = DeviceData(
          id: encryptionData.otherId,
          name: data['userName'],
          publicAuthKey: encryptionData.otherAuthPubKeyBase64,
          publicEncKey: encryptionData.otherEncPubKeyBase64,
          lastSynced: 0,
          groupId: encryptionData.groupId,
          isDeleted: 0,
        );

        if (mounted)
        {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(l10n.pairing_page_pairing_successful)),
          );
          Navigator.of(context, rootNavigator: true).pop(newDevice);
        }
      }
      else
      {
        if (mounted)
        {
          showError(context, l10n.pairing_page_failed_to_pair_no_response);
          Navigator.pop(context);
        }
      }
    }
    catch (e)
    {
      if (mounted)
      {
        showError(context, l10n.pairing_page_failed_to_communicate(e.toString()));
        Navigator.pop(context);
      }
      return;
    }
  }
}
