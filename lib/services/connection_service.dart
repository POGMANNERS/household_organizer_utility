/*import "dart:async";
import "dart:convert";
import "dart:io";
import "package:cryptography/cryptography.dart";
import "package:house_management_app/services/challenge_service.dart";
import "package:house_management_app/services/sync_services.dart";
import "package:house_management_app/services/hello_service.dart";

import "../models/connection_data_types.dart";


Future<InternetAddress?> _getLocalIPv4() async
{
  try {
    final interfaces = await NetworkInterface.list(
        includeLoopback: false, type: InternetAddressType.IPv4);
    for (final interface in interfaces) {
      for (final address in interface.addresses) {
        if (!address.isLoopback && address.address.isNotEmpty) {
          return address;
        }
      }
    }
  }
  catch (_) {
    // Ignore errors and return null
  }
  return null;
}

class ConnectionService
{
  EncryptionData encryptionData;

  late PeerData _peerData;
  final void Function(int challengeNumber)? onChallengeSent;
  final void Function(String status)? displaySyncingStatus;
  final Future<bool> Function(int challengeNumber)? onChallengeReceived;

  ConnectionService(
  {
    this.onChallengeSent,
    this.onChallengeReceived,
    this.displaySyncingStatus,
    required this.encryptionData,
  });


  Future<bool> connectionSequence({bool firstTimePair = false}) async
  {
    bool selfInitiated = firstTimePair ? encryptionData.otherId.isNotEmpty : encryptionData.selfId.compareTo(encryptionData.otherId) < 0;

    RawDatagramSocket? socket;
    final Completer<bool> helloCompleter = Completer<bool>();
    final Completer<bool> challengeCompleter = Completer<bool>();
    _peerData = PeerData(address: InternetAddress.anyIPv4, receivedAt: 0, port: 58008, appName: "house_management_app", appVersion: 1);
    print("Starting connection sequence to ${_peerData.address.address}:${_peerData.port}, selfInitiated: $selfInitiated, firstTimePair: $firstTimePair");
    try
    {
      socket = await RawDatagramSocket.bind(_peerData.address, _peerData.port);
      HelloService helloService = HelloService(socket: socket, peerData: _peerData);
      ChallengeService challengeService = ChallengeService(socket: socket, includePubKeys: firstTimePair);

      unawaited(listenForMessages(selfInitiated, socket, helloService, challengeService, helloCompleter, challengeCompleter));

      if (selfInitiated)
      {
        await helloService.sendHello(socket);
        print("Sent HELLO, waiting for response...");
        final helloResult = await helloCompleter.future;
        if (!helloResult)
        {
          throw Exception("HELLO sequence failed.");
        }

        await challengeService.sendChallenge(_peerData, encryptionData, onChallengeSent);
      }
      else
      {
        print("Listening passively for HELLO...");
      }
      await Future.delayed(const Duration(milliseconds: 500));
      final result = await challengeCompleter.future;
      if (!firstTimePair && result)
      {
        bool syncResult = await syncSequence(selfInitiated: selfInitiated, sharedSecret: challengeService.getSharedSecret()!);
        return syncResult;
      }
      return result;
    }
    catch (e)
    {
      print("Error in connectionSequence: $e");
      rethrow;
    }
    finally
    {
      if (socket!=null) socket.close();
    }
  }

  Future<bool> syncSequence({required bool selfInitiated, required SecretKey sharedSecret}) async
  {
    Socket? tcpSocket;
    Completer<bool> dataCompleter = Completer<bool>();

    print("Starting data sequence to ${_peerData.address.address}:${_peerData.port+1}, selfInitiated: $selfInitiated");
    try
    {
      if (selfInitiated)
      {
        print("Connecting to peer for SYNCING...");
        tcpSocket = await Socket.connect(_peerData.address, _peerData.port+1);
        if (tcpSocket == null)
        {
          throw Exception("Failed to connect to peer for SYNCING.");
        }
        print("Connected to peer for SYNCING.");
        SyncService syncService = SyncService(socket: tcpSocket, sharedSecret: sharedSecret, encryptionData: encryptionData);
        unawaited(syncService.listenForMessages(dataCompleter, displaySyncingStatus));
        syncService.sendData(displaySyncingStatus).catchError((e) => print("Error sending data for SYNCING: $e"));
      }
      else
      {
        print("Waiting for peer to connect for SYNCING...");
        tcpSocket = await ServerSocket.bind(InternetAddress.anyIPv4, _peerData.port+1).then((serverSocket) => serverSocket.first);
        if (tcpSocket == null)
        {
          throw Exception("Failed to accept incoming SYNCING connection.");
        }
        print("Peer connected for SYNCING.");
        SyncService syncService = SyncService(socket: tcpSocket, sharedSecret: sharedSecret, encryptionData: encryptionData);
        unawaited(syncService.listenForMessages(dataCompleter, displaySyncingStatus));
      }

      await Future.delayed(const Duration(milliseconds: 500));
      final result = await dataCompleter.future;
      return result;
    }
    catch (e)
    {
      print("Error in connectionSequence: $e");
      rethrow;
    }
    finally
    {
      if (tcpSocket != null) tcpSocket.close();
    }
  }

  Future<void> listenForMessages(bool selfInitiated, RawDatagramSocket socket, HelloService helloService, ChallengeService challengeService, Completer<bool> helloCompleter, Completer<bool> challengeCompleter) async
  {
    Duration timeout = const Duration(seconds: 60);
    print(">> listenForMessages() ENTRY");
    try
    {
      Timer? timer;
      void resetTimer() {
        try {
          timer?.cancel();
          timer = Timer(timeout, () {
            if (!helloCompleter.isCompleted) helloCompleter.completeError(Exception("Timeout"));
            if (!challengeCompleter.isCompleted) challengeCompleter.completeError(Exception("Timeout"));
            socket.close();
          });
        }
        catch (e)
        {
          rethrow;
        }
      }
      resetTimer();

      InternetAddress? deviceLocalIp = await _getLocalIPv4();
      if (deviceLocalIp == null)
      {
        print("Could not determine local IPv4 address.");
        throw Exception("Could not determine local IPv4 address.");
      }

      socket.listen((RawSocketEvent event) async {
        print("Listening for messages on ${_peerData.port}");
        if (event != RawSocketEvent.read) return;

        final datagram = socket.receive();
        if (datagram == null) return;

        print("Received datagram from ${datagram.address.address}:${datagram.port} - ${datagram.data}");

        if (datagram.address.address == deviceLocalIp.address)
        {
          print("Ignoring packet from own device IP ${datagram.address.address}");
          return;
        }

        if (_peerData.address.address != InternetAddress.anyIPv4.address && datagram.address.address != _peerData.address.address)
        {
          print("datagram address: ${datagram.address.address}, internetAddress: ${InternetAddress.anyIPv4} peer address: ${_peerData.address.address}");
          print("Ignoring packet from ${datagram.address.address} (not our current peer ${_peerData.address.address})");
          return;
        }

        resetTimer();

        String text;
        try{
          text = utf8.decode(datagram.data);
        }
        catch (_) {
          return;
        }

        Map<String, dynamic> parsed;
        try {
          parsed = jsonDecode(text) as Map<String, dynamic>;
        }
        catch (_) {
          return;
        }

        print("Parsed message: $parsed");

        final type = parsed["type"];
        if (type == null) return;

        if(selfInitiated && (type == "hello" || type == "challenge"))
        {
          print("Ignoring $type message as we are self-initiated");
          return;
        }
        else if(!selfInitiated && (type == "hello_ack" || type == "challenge_ack"))
        {
          print("Ignoring $type message as we are not self-initiated");
          return;
        }

        if (type != "hello" && datagram.address.address == InternetAddress.anyIPv4.address)
        {
          print("Ignoring non-hello packets from ANY address");
          return;
        }

        switch (type)
        {
          case "hello":
            print("HELLO from ${datagram.address.address}");
            PeerData? peerData = await helloService.handleHello(parsed, datagram);
            if (peerData == null)
            {
              print("HELLO handling failed for ${datagram.address.address}");
              return;
            }
            _peerData = peerData;
            if (!helloCompleter.isCompleted) helloCompleter.complete(true);
            break;

          case "hello_ack":
            print("HELLOACK from ${datagram.address.address}");
            PeerData? peerData = await helloService.handleHelloAck(parsed, datagram);
            if (peerData == null)
            {
              print("HELLOACK handling failed for ${datagram.address.address}");
              return;
            }
            _peerData = peerData;
            if (!helloCompleter.isCompleted) helloCompleter.complete(true);
            break;

          case "challenge":
            print("CHALLENGE from ${datagram.address.address}");
            await challengeService.handleChallenge(parsed, _peerData, encryptionData, onChallengeReceived);
            if (!challengeCompleter.isCompleted) challengeCompleter.complete(true);
            timer?.cancel();
            break;

          case "challenge_ack":
            print("CHALLENGEACK from ${datagram.address.address}");
            await challengeService.handleChallengeAck(parsed, encryptionData);
            if (!challengeCompleter.isCompleted) challengeCompleter.complete(true);
            timer?.cancel();
            break;

          default:
            print("Unknown message type: $type from ${datagram.address.address}");
            break;
        }
      });
    }
    catch (e)
    {
      print("Error in listenForMessages: $e");
      if (!helloCompleter.isCompleted) helloCompleter.completeError(e);
      if (!challengeCompleter.isCompleted) challengeCompleter.completeError(e);
      rethrow;
    }
  }
}*/