import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import '../models/connection_data_types.dart';

class HelloService
{
  late final RawDatagramSocket socket;
  StreamSubscription<RawSocketEvent>? subscription;
  PeerData peerData;

  HelloService({required this.socket, required this.peerData});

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

  void closeSocket()
  {
    socket.close();
    subscription?.cancel();
  }

  Future<void> listenForMessages(bool selfInitiated, bool isDisposed, Completer<PeerData> helloCompleter) async
  {
    Duration timeout = const Duration(seconds: 60);
    print(">> listenForMessages() ENTRY");
    Timer? timer;

    void resetTimer() {
      try {
        timer?.cancel();
        timer = Timer(timeout, () {
          if (!helloCompleter.isCompleted) helloCompleter.completeError(Exception("Timeout"));
          socket.close();
        });
      }
      catch (e)
      {
        rethrow;
      }
    }

    try
    {
      resetTimer();
      InternetAddress? deviceLocalIp = await _getLocalIPv4();
      if (deviceLocalIp == null) throw Exception("Could not determine local IPv4 address.");

      subscription = socket.listen((RawSocketEvent event) async {
        if (isDisposed) closeSocket();
        print("Listening for messages on ${peerData.port}");
        if (event != RawSocketEvent.read) return;
        final datagram = socket.receive();
        if (datagram == null) return;

        //print("Received datagram from ${datagram.address.address}:${datagram.port} - ${datagram.data}");

        if (datagram.address.address == deviceLocalIp.address)
        {
          print("Ignoring packet from own device IP ${datagram.address.address}");
          return;
        }

        if (peerData.address.address != InternetAddress.anyIPv4.address && datagram.address.address != peerData.address.address)
        {
          print("datagram address: ${datagram.address.address}, internetAddress: ${InternetAddress.anyIPv4} peer address: ${peerData.address.address}");
          print("Ignoring packet from ${datagram.address.address} (not our current peer ${peerData.address.address})");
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

        if(selfInitiated && (type == "hello"))
        {
          print("Ignoring $type message as we are self-initiated");
          return;
        }
        else if(!selfInitiated && (type == "hello_ack"))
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
            PeerData? tempPeerData = await handleHello(parsed, datagram);
            if (tempPeerData == null)
            {
              print("HELLO handling failed for ${datagram.address.address}");
              return;
            }
            peerData = tempPeerData;
            if (!helloCompleter.isCompleted) helloCompleter.complete(peerData);
            await subscription?.cancel();
            timer?.cancel();
            socket.close();
            print("HELLO completed — socket closed.");
            break;

          case "hello_ack":
            print("HELLOACK from ${datagram.address.address}");
            PeerData? tempPeerData = await handleHelloAck(parsed, datagram);
            if (tempPeerData == null)
            {
              print("HELLOACK handling failed for ${datagram.address.address}");
              return;
            }
            peerData = tempPeerData;
            if (!helloCompleter.isCompleted) helloCompleter.complete(peerData);
            await subscription?.cancel();
            timer?.cancel();
            socket.close();
            print("HELLO completed — socket closed.");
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
      await subscription?.cancel();
      timer?.cancel();
      socket.close();
      rethrow;
    }
  }

  Future<void> sendHello(RawDatagramSocket socket) async
  {
    try {
      socket.broadcastEnabled = true;
    }
    catch (_) {
      print("Broadcast enabled failed");
    }

    final map = {
      "type": "hello",
      "appName": peerData.appName,
      "appVersion": peerData.appVersion,
    };
    final Uint8List mapToSend = Uint8List.fromList(utf8.encode(jsonEncode(map)));

    socket.send(mapToSend, InternetAddress("255.255.255.255"), peerData.port);
    print("Sent hello message");
  }

  Future<PeerData?> handleHelloAck(Map<String, dynamic> parsed,  Datagram datagram) async
  {
    try
    {
      if ((parsed["appName"] == peerData.appName) && (parsed["appVersion"] == peerData.appVersion))
      {

        final peer = PeerData(
            address: datagram.address,
            port: datagram.port,
            appName: parsed["appName"],
            appVersion: parsed["appVersion"] as int,
            receivedAt: DateTime.now().millisecondsSinceEpoch
        );
        return peer;
      }
    }
    catch (e)
    {
      print("Error handling hello ACK: $e");
      rethrow;
    }
    return null;
  }

  Future<PeerData?> handleHello(Map<String, dynamic> parsed,  Datagram datagram) async
  {
    try
    {
      if ((parsed["appName"] == peerData.appName) && (parsed["appVersion"] == peerData.appVersion))
      {

        final peer = PeerData(
            address: datagram.address,
            port: datagram.port,
            appName: parsed["appName"],
            appVersion: parsed["appVersion"] as int,
            receivedAt: DateTime.now().millisecondsSinceEpoch
        );

        try
        {
          final map = {
            "type": "hello_ack",
            "appName": peerData.appName,
            "appVersion": peerData.appVersion,
          };

          final Uint8List mapToSend = Uint8List.fromList(utf8.encode(jsonEncode(map)));

          socket.send(mapToSend, datagram.address, datagram.port);
          print("Sent hello ACK to ${datagram.address.address}:${datagram.port}");
        }
        catch (_) {
          print("Failed to send hello ACK to ${datagram.address.address}:${datagram.port}");
        }
        return peer;
      }
      return null;
    }
    catch (e)
    {
      print("Error handling hello: $e");
      rethrow;
    }
  }

  /*
  Future<PeerData?> findDeviceOnce({Duration timeout = const Duration(seconds: 30)}) async
  {
    StreamSubscription<RawSocketEvent>? subscription;
    InternetAddress? deviceLocalIp = await _getLocalIPv4();

    try {
      //socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      try {
        socket.broadcastEnabled = true;
      }
      catch (_) {
        print("Broadcast enabled failed");
      }

      socket.send(_buildHelloMessage(), InternetAddress("255.255.255.255"), port);

      final completer = Completer<PeerData?>();
      final timer = Timer(timeout, () {
        if (!completer.isCompleted) completer.complete(null);
      });

      subscription = socket.listen((RawSocketEvent event) {
        if (event != RawSocketEvent.read) return;
        final datagram = socket.receive();
        if (datagram == null) return;

        if (deviceLocalIp != null && datagram.address.address == deviceLocalIp.address) {
          return;
        }

        print("Received datagram from ${datagram.address.address}:${datagram.port} - ${datagram.data}");

        String text;
        try {
          text = utf8.decode(datagram.data);
        }
        catch (_) {
          return; // Ignore decoding errors
        }

        Map<String, dynamic> parsed;
        try {
          parsed = jsonDecode(text) as Map<String, dynamic>;
        }
        catch (_) {
          return; // Ignore decoding errors
        }

        if ((parsed["type"] == "helloAck") && (parsed["appName"] == appName))
        {

          final peer = PeerData(
              address: datagram.address,
              port: datagram.port,
              appName: parsed["appName"],
              appVersion: parsed["appVersion"] as int,
              receivedAt: DateTime.now().millisecondsSinceEpoch);
          if (!completer.isCompleted) completer.complete(peer);
        }
      }, onError: (_) {
        if (!completer.isCompleted) completer.complete(null);
      });

      completer.future.then((_) => timer.cancel());
      final result = await completer.future;
      timer.cancel();
      print("Discovered device: $result");
      return result;
    }
    catch (e) {
      print("Error in findDeviceOnce: $e");
      rethrow;
    }
    finally {
      await subscription?.cancel();
      socket.close();
    }
  }

  Future<PeerData?> listenForHelloOnce({Duration timeout = const Duration(seconds: 60)}) async
  {
    StreamSubscription<RawSocketEvent>? subscription;

    try
    {
      //socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, port);
      final completer = Completer<PeerData?>();
      final timer = Timer(timeout, () {
        if (!completer.isCompleted) completer.complete(null);
      });

      subscription = socket.listen((RawSocketEvent event) {
        if (event != RawSocketEvent.read) return;
        final datagram = socket.receive();
        if (datagram == null) return;

        print("Received datagram from ${datagram.address.address}:${datagram.port} - ${datagram.data}");

        String text;
        try
        {
          text = utf8.decode(datagram.data);
        }
        catch (_) {
          return; // Ignore decoding errors
        }

        Map<String, dynamic> parsed;
        try
        {
          parsed = jsonDecode(text) as Map<String, dynamic>;
        }
        catch (_) {
          return; // Ignore decoding errors
        }

        if ((parsed["appName"] == appName))
        {
          final peer = PeerData(
              address: datagram.address,
              port: datagram.port,
              appName: parsed["appName"],
              appVersion: parsed["appVersion"] as int,
              receivedAt: DateTime.now().millisecondsSinceEpoch
          );

          try
          {
            socket.send(_buildHelloAckMessage(), datagram.address, datagram.port);
          }
          catch (_) {
            // Ignore send errors
          }

          if (!completer.isCompleted) completer.complete(peer);
        }
      },onError: (_) {
        if (!completer.isCompleted) completer.complete(null);
      });

      completer.future.then((_) => timer.cancel());
      final result = await completer.future;
      timer.cancel();
      print("Received hello from device: $result");
      return result;
    }
    catch (e)
    {
      print("Error in listenForHelloOnce: $e");
      rethrow;
    }
    finally
    {
      await subscription?.cancel();
      socket.close();
    }
  }
*/
}