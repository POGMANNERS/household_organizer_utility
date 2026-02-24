import "dart:async";
import "dart:convert";
import "dart:io";
import "package:house_management_app/services/sync_services.dart";
import "package:house_management_app/services/hello_service.dart";
import "package:house_management_app/services/tls_challenge_service.dart";
import "package:house_management_app/services/tls_message_dispatcher.dart";
import "../models/connection_data_types.dart";


class TlsConnectionService
{
  EncryptionData encryptionData;

  late PeerData _peerData;
  final void Function(int challengeNumber)? onChallengeSent;
  final void Function(String status)? displaySyncingStatus;
  final Future<bool> Function(int challengeNumber)? onChallengeReceived;
  bool _isDisposed = false;

  RawDatagramSocket? _socket;
  Socket? _tcpSocket;
  SecureSocket? _secureSocket;
  SecureServerSocket? _secureServerSocket;

  Completer<PeerData>? _helloCompleter;
  Completer<bool>? _challengeCompleter;
  Completer<bool>? _syncCompleter;

  TlsConnectionService(
      {
        this.onChallengeSent,
        this.onChallengeReceived,
        this.displaySyncingStatus,
        required this.encryptionData,
      });

  Future<void> disposeSockets() async
  {
    _isDisposed = true;
    _socket?.close();
    try
    {
      await _tcpSocket?.close();
    }
    catch (e)
    {
      print("Error closing TCP socket, now destroying: $e");
      _tcpSocket?.destroy();
    }

    try
    {
      await _secureSocket?.close();
    }
    catch (e)
    {
      print("Error closing Secure socket, now destroying: $e");
      _secureSocket?.destroy();
    }

    try
    {
      await _secureServerSocket?.close();
    }
    catch (e)
    {
      print("Error closing Secure server socket: $e");
    }

    if (_helloCompleter != null && !_helloCompleter!.isCompleted)
    {
      _helloCompleter!.completeError("Disposed before completion");
    }
    if (_challengeCompleter != null && !_challengeCompleter!.isCompleted)
    {
      _challengeCompleter!.completeError("Disposed before completion");
    }
    if (_syncCompleter != null && !_syncCompleter!.isCompleted)
    {
      _syncCompleter!.completeError("Disposed before completion");
    }
  }

  /// Retry sending HELLO every [interval] until [_helloCompleter] completes,
  /// the service is disposed, or [timeout] elapses.
  Future<void> _sendHelloWithRetries(HelloService helloService, RawDatagramSocket socket, {Duration interval = const Duration(seconds: 2), Duration timeout = const Duration(seconds: 30)}) async
  {
    final endTime = DateTime.now().add(timeout);
    print("Starting HELLO retries (interval: ${interval.inSeconds}s, timeout: ${timeout.inSeconds}s).");
    while (!_isDisposed && (_helloCompleter == null || !_helloCompleter!.isCompleted))
    {
      try
      {
        await helloService.sendHello(socket);
        print("HELLO sent");
      }
      catch (e)
      {
        print("Error sending HELLO: $e");
      }

      // If completer completed as a result of send, break immediately
      if (_helloCompleter != null && _helloCompleter!.isCompleted) break;
      if (_isDisposed) break;

      // Wait for either the completer to complete or the interval to elapse
      await Future.any([
        if (_helloCompleter != null)
          _helloCompleter!.future.then((_) => true).catchError((_) => true),
        Future.delayed(interval),
      ]);

      if (DateTime.now().isAfter(endTime))
      {
        print("HELLO retries timed out after ${timeout.inSeconds}s");
        break;
      }
    }
  }

  Future<bool> pairingSequence() async
  {
    bool selfInitiated = encryptionData.otherId.isNotEmpty;

    _helloCompleter = Completer<PeerData>();
    _challengeCompleter = Completer<bool>();

    _peerData = PeerData(address: InternetAddress.anyIPv4, receivedAt: 0, port: 58008, appName: "house_management_app", appVersion: 1);
    print("Starting connection sequence to ${_peerData.address.address}:${_peerData.port}, selfInitiated: $selfInitiated, firstTimePair: true");
    try
    {
      _socket = await RawDatagramSocket.bind(_peerData.address, _peerData.port);
      HelloService helloService = HelloService(socket: _socket!, peerData: _peerData);

      unawaited(helloService.listenForMessages(selfInitiated, _isDisposed, _helloCompleter!));

      if (selfInitiated) {
        print("Sending HELLO as self-initiated...");
        await _sendHelloWithRetries(helloService, _socket!);
      }
      else
      {
        print("Listening passively for HELLO...");
      }

      final PeerData helloResult = await _helloCompleter!.future;
      _peerData = helloResult;

      print("HELLO sequence completed with peer at ${_peerData.address.address}:${_peerData.port}");

      if (selfInitiated)
      {
        _tcpSocket = await tryToConnect();
        print("TCP connection established with peer at ${_peerData.address.address}:${_peerData.port+1}");

        _secureSocket = await SecureSocket.secure(_tcpSocket!, onBadCertificate: (cert) => true);
        print("TLS handshake completed with peer at ${_peerData.address.address}:${_peerData.port+1}");
      }
      else
      {
        String certPem = _getCert();
        String privateKeyPem = _getPrivateKey();

        final context = SecurityContext()
          ..useCertificateChainBytes(utf8.encode(certPem))
          ..usePrivateKeyBytes(utf8.encode(privateKeyPem));
        final secureServer = await SecureServerSocket.bind(InternetAddress.anyIPv4, _peerData.port+1, context);
        print("Listening for secure connection on port ${_peerData.port+1}");

        _secureSocket = await secureServer.first;
        print("TLS handshake completed with peer at ${_peerData.address.address}:${_peerData.port+1}");
        secureServer.close();
      }

      TlsChallengeService tlsChallengeService = TlsChallengeService(socket: _secureSocket!, encryptionData: encryptionData, includePubKeys: true, onChallengeReceived: onChallengeReceived);

      TlsMessageDispatcher tlsMessageDispatcher = TlsMessageDispatcher(_secureSocket!, _isDisposed, onMessageReceived: (header, payload) {
        print("Received message of type ${header['type']} during connection sequence");
        final type = header['type'];
        if (type == 'challenge' || type == 'challenge_ack') {
          // pass to challenge handler
          tlsChallengeService.handleMessages(header, _challengeCompleter!);
        } else {
          print('Unknown type $type');
        }
      });
      unawaited(tlsMessageDispatcher.startListening());

      if (selfInitiated) await tlsChallengeService.sendChallenge(onChallengeSent);

      await Future.delayed(const Duration(milliseconds: 500));
      final result = await _challengeCompleter!.future;

      disposeSockets();
      return result;
    }
    catch (e)
    {
      print("Error in connectionSequence: $e");
      rethrow;
    }
    finally
    {
      disposeSockets();
    }
  }

  Future<bool> connectionSequence() async
  {
    bool selfInitiated = encryptionData.selfId.compareTo(encryptionData.otherId) < 0;

    _helloCompleter = Completer<PeerData>();
    _challengeCompleter = Completer<bool>();
    _syncCompleter = Completer<bool>();

    _peerData = PeerData(address: InternetAddress.anyIPv4, receivedAt: 0, port: 58008, appName: "house_management_app", appVersion: 1);
    print("Starting connection sequence to ${_peerData.address.address}:${_peerData.port}, selfInitiated: $selfInitiated, firstTimePair: false");
    try
    {
      _socket = await RawDatagramSocket.bind(_peerData.address, _peerData.port);
      HelloService helloService = HelloService(socket: _socket!, peerData: _peerData);

      unawaited(helloService.listenForMessages(selfInitiated, _isDisposed, _helloCompleter!));

      if (selfInitiated) {
        print("Sending HELLO as self-initiated...");
        await _sendHelloWithRetries(helloService, _socket!);
      }
      else
      {
        print("Listening passively for HELLO...");
      }

      final PeerData helloResult = await _helloCompleter!.future;
      _peerData = helloResult;

      print("HELLO sequence completed with peer at ${_peerData.address.address}:${_peerData.port}");

      if (selfInitiated)
      {
        _tcpSocket = await tryToConnect();
        print("TCP connection established with peer at ${_peerData.address.address}:${_peerData.port+1}");

        _secureSocket = await SecureSocket.secure(_tcpSocket!, onBadCertificate: (cert) => true);
        print("TLS handshake completed with peer at ${_peerData.address.address}:${_peerData.port+1}");
      }
      else
      {
        String certPem = _getCert();
        String privateKeyPem = _getPrivateKey();

        final context = SecurityContext()
          ..useCertificateChainBytes(utf8.encode(certPem))
          ..usePrivateKeyBytes(utf8.encode(privateKeyPem));
        _secureServerSocket = await SecureServerSocket.bind(InternetAddress.anyIPv4, _peerData.port+1, context);
        print("Listening for secure connection on port ${_peerData.port+1}");

        _secureSocket = await _secureServerSocket!.first;
        print("TLS handshake completed with peer at ${_peerData.address.address}:${_peerData.port+1}");
        _secureServerSocket?.close();
      }

      TlsChallengeService tlsChallengeService = TlsChallengeService(socket: _secureSocket!, encryptionData: encryptionData, includePubKeys: false);
      SyncService syncService = SyncService(socket: _secureSocket!, encryptionData: encryptionData, displaySyncingStatus: displaySyncingStatus, syncCompleter: _syncCompleter!);

      TlsMessageDispatcher tlsMessageDispatcher = TlsMessageDispatcher(_secureSocket!, _isDisposed, onMessageReceived: (header, payload) {
        print("Received message of type ${header['type']} during connection sequence");
        final type = header['type'];
        if (type == 'challenge' || type == 'challenge_ack')
        {
          tlsChallengeService.handleMessages(header, _challengeCompleter!);
        }
        else if (type == 'data' || type == 'file' || type == 'ack' || type == 'ready')
        {
          syncService.handleMessages(header, payload);
        }
        else
        {
          print('Unknown type $type');
        }
      });

      unawaited(tlsMessageDispatcher.startListening());

      if (selfInitiated) await tlsChallengeService.sendChallenge(onChallengeSent);
      await Future.delayed(const Duration(milliseconds: 500));
      final challengeResult = await _challengeCompleter!.future;
      print("Challenge result: $challengeResult");

      await Future.delayed(const Duration(seconds: 2));

      if (challengeResult && selfInitiated) await syncService.sendData();
      await Future.delayed(const Duration(milliseconds: 500));
      final syncResult = await _syncCompleter!.future;

      disposeSockets();
      return syncResult;
    }
    catch (e)
    {
      print("Error in connectionSequence: $e");
      rethrow;
    }
    finally
    {
      disposeSockets();
    }
  }

  Future<Socket> tryToConnect({Duration timeout = const Duration(seconds: 15)}) async
  {
    final endTime = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(endTime))
    {
      try
      {
        Socket socket = await Socket.connect(_peerData.address, _peerData.port+1, timeout: Duration(seconds: 5));
        return socket;
      }
      catch (e)
      {
        if (e is SocketException)
        {
          await Future.delayed(const Duration(milliseconds: 500));
        }
        else
        {
          rethrow;
        }
      }
    }
    throw SocketException("Could not connect to peer within timeout.");
  }

  String _getPrivateKey()
  {
    return "-----BEGIN RSA PRIVATE KEY-----\nMIIEvQIBADANBgkqhkiG9w0BAQEFAASCBKcwggSjAgEAAoIBAQCfJs5HdOe7udfceTHFY6z67mGS3Zm4JUZ/ZkI3PUj1MbGTDPoZBaugQSYS1FDhemGOG7WLxRgumex20fLdbHtQQN80aFWjNs7gnYSU3O9h+NhA6bBv3ArNGLjpk2FzIwEB/1cJ4JNzt9rdnvEE5JfBunxT4I2f56Mo659aSfFi3gQRw4f82eMiMGSMNJREc9+ocQGD/i271szJZxjwMBhaPgdHNhkWBliNARvzRAjwJ/vd5Lx9/pS5NiurdItMjiDyevsMWpRqKP8rynddaoj7x7z0cY6FQXH49nY6NX3jJw0eM0DwkvMXiQSHjHomXcDYb1ISSAYdORZBXGdEQekjAgMBAAECggEABGXbH2hgmvRovaPvtyeo+QorUhajj84f45dczw/3eycTZB/grV5VvsjuF2kcjw6FsZqcaq9YmrkQKrxkfK/pvG7+fAFCFI+IKfbQWhi82LU6rJiIkp6/AankOjgjYj4eYgK/UfuNt43mE2e3+02hz+2qT9sNrtSE0rWoIqOWcwfqYhX9cmtZhcp3Vxv+d6z8OOq/XpGWXSarMjTuvU0g2sKe8KUzsQ9JjhpVR4n/m8ywU+aXMTjxRBJIDJWzeEUz8F9OAlbLM/544wgGRfXQ1ocbJ/+ZRG/ZZUFjYS990xAi5lZC5NVA9zvRC2HZHVj1HKk1G8tZy2rFtk+EW2e3qQKBgQC+UEYR+loi1o3g2CPfLnvVEZTBxzknyKCQli/FN1ULZmXLAWZm/KxtXHjNFSAavCayXQEyT6wnzCJRvh8C9Pm5AEgrNIpqAiFKkHoeL25+ljB2yJJ1IlhtI4iLFcm23UXrqVnZWX+qxvZpn2G3xTp7Xc3HNP4fG45LztBIgt9UFQKBgQDWFR8ZgObzcoKMhxDolkIgp6+uPCO+LU43jYai/bdD0Lh44LhS7Yh65Vh5k3a+4GuSFA3vIyK3/ERR9ZF1+DWGZe/BDP3jnaab8GyTtEMsIgeOrGaf0CntEhpJNLIH+CxWroAsxY+0zx6CtN5/NOHmHbajLYPq2yM1ugrS/5J+VwKBgQCBqlfTb+txyRUpmJn4OceNSEk+Leq3PG6JlIo/qI99EOtSAUYv7P/eEx8LO9V/4anL5KooCTiWdPL9FrgyX461iYeiSE32JDVihEVvw4lZHiMvC0EeJaRx17/0Y4fn26MECYJ6IAxn4t+I31rIxswtuZ+2llh+AVxWMjae8OwQcQKBgEZW6EH77WYdwLEli7Ov8whBsGJiFihdQG7WTF9vV3CruoDU7RsqOoaOpnRDtGdg21dCyZVCCR1EgLohImsNY6DGC3F1sFHCMcTYyQP63Xs5rxv8nzdxMOVY5lQZQUmHDCJq8WhEfUQeLVsqzFQlbvep2aFhyg83cykq+HV9TYe/AoGAT/i51zZSsVgbfX8V6wk8LDWUY7iC5BlBTjtoykbcIwd0B74loqJJ3tvhP5X/v8ymBpckv5UAgDv7Jdv4b8Mal1lG9yPpBfObn5SisGOiQJZ4ka3h8MCuLenhZJ6KDRpl7ZY6xC0/q6iSRb25XfWp5iMN3++aoygrgjwgnCLoQDM=\n-----END RSA PRIVATE KEY-----";
  }

  String _getCert()
  {
    return "-----BEGIN CERTIFICATE-----\nMIIDBDCCAeygAwIBAgIGAZohnlToMA0GCSqGSIb3DQEBCwUAMEMxEjAQBgNVBAMMCWxvY2FsaG9zdDELMAkGA1UEBhMCSFUxIDAeBgkqhkiG9w0BCQEWEWFrb3NqYW5AZW1haWwuY29tMB4XDTI1MTAyNjE3NDMzNVoXDTI2MTAyNjE3NDMzNVowQzESMBAGA1UEAwwJbG9jYWxob3N0MQswCQYDVQQGEwJIVTEgMB4GCSqGSIb3DQEJARYRYWtvc2phbkBlbWFpbC5jb20wggEiMA0GCSqGSIb3DQEBAQUAA4IBDwAwggEKAoIBAQCfJs5HdOe7udfceTHFY6z67mGS3Zm4JUZ/ZkI3PUj1MbGTDPoZBaugQSYS1FDhemGOG7WLxRgumex20fLdbHtQQN80aFWjNs7gnYSU3O9h+NhA6bBv3ArNGLjpk2FzIwEB/1cJ4JNzt9rdnvEE5JfBunxT4I2f56Mo659aSfFi3gQRw4f82eMiMGSMNJREc9+ocQGD/i271szJZxjwMBhaPgdHNhkWBliNARvzRAjwJ/vd5Lx9/pS5NiurdItMjiDyevsMWpRqKP8rynddaoj7x7z0cY6FQXH49nY6NX3jJw0eM0DwkvMXiQSHjHomXcDYb1ISSAYdORZBXGdEQekjAgMBAAEwDQYJKoZIhvcNAQELBQADggEBAFbnrvFvzFPKtbScsEwsl9E6Wujw+YBV+y7YlTHauSyY/V9PlBFmio9lTG6gcS63uRgXxW8ay9FRBkju6bjpv4ZQS41bh1KAjwClKVA8l3PplB0vvInmvkT219UIRxRoR1dOIG5lSevgcbEhWk3WVEseFRAx3FTfqjaVZ7MgP+P4Bh4rjsq/hqh00a+GQ4ZL+t7ez6M+foa+c99MWAcOnHBvpgHpuh/kMnjULS6X2CNK6yBoyu2ylIlblDynR+tQl8oP4V6yuJvUHzoLR2NtGps8N6UeY7AU//L8dstRqo+xDmdDAfcG2sSDYSaNVa5y1KhjGXWyoWdfhohy4/uz4zY=\n-----END CERTIFICATE-----";
  }
}
