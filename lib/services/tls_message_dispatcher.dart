import 'dart:convert';
import 'dart:io';

class TlsMessageDispatcher
{
  final Stream<List<int>> _messageStream;
  final void Function(Map<String, dynamic> header, List<int> payload) onMessageReceived;
  final bool isDisposed;

  TlsMessageDispatcher(this._messageStream, this.isDisposed, {required this.onMessageReceived});

  Future<void> startListening() async
  {
    try {
      final List<int> buffer = [];
      await for (final part in _messageStream)
      {
        if (isDisposed) break;
        buffer.addAll(part);
        while (true)
        {
          final int newlineIndex = buffer.indexOf(10); // ASCII \n
          if (newlineIndex == -1) break;

          final List<int> headerBytes = buffer.sublist(0, newlineIndex);
          final Map<String, dynamic> header = jsonDecode(utf8.decode(headerBytes));

          //print("Received header: $header");
          final int payloadLength = header['length'] ?? 0;
          List<int> payloadBytes = [];
          if (payloadLength > 0)
          {
            if (buffer.length < newlineIndex + 1 + payloadLength) break; // wait for more data
            buffer.removeRange(0, newlineIndex + 1);
            payloadBytes = buffer.sublist(0, payloadLength);
            buffer.removeRange(0, payloadLength);
          }
          else
          {
            buffer.removeRange(0, newlineIndex + 1);
          }

          onMessageReceived(header, payloadBytes);
        }
      }
    } on SocketException catch (e) {
      print("Socket closed: $e");
      rethrow;
    }
    catch (e) {
      print("Error in TlsMessageDispatcher: $e");
      rethrow;
    }
  }
}