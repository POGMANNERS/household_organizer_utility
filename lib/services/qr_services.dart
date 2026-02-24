import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'encryption_services.dart';

class QrCodeScannerSheet extends StatefulWidget {
  final Function(String code) onScanned;

  const QrCodeScannerSheet({super.key, required this.onScanned});

  @override
  State<QrCodeScannerSheet> createState() => _QrCodeScannerSheetState();
}

class _QrCodeScannerSheetState extends State<QrCodeScannerSheet>
{
  final MobileScannerController _scannerController = MobileScannerController();
  bool _scanned = false;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      height: 600,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          /*const Text(
            "Scan QR Code",
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),*/
          const SizedBox(height: 16),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: MobileScanner(
                fit: BoxFit.cover,
                onDetect: (barcodeCapture) {
                  if (_scanned) return; // Prevent multiple scans
                  final barcode = barcodeCapture.barcodes.first;
                  if (barcode.rawValue != null) {
                    _scanned = true;
                    _scannerController.stop();
                    //Navigator.pop(context); // Close the modal
                    widget.onScanned(barcode.rawValue!);
                  }
                },
              ),
            ),
          ),
          /*const SizedBox(height: 12),
          ElevatedButton(
            onPressed: () {
              _scannerController.stop();
              Navigator.pop(context);
            },
            child: const Icon(Icons.keyboard_arrow_down_rounded),
          ),*/
        ],
      ),
    );
  }
}


Widget buildJoinGroupQRCode({
  required String userId,
  required String userName,
  required String publicAuthKeyBase64,
  required String publicEncKeyBase64,
  required String version,
}) {
  final payload = jsonEncode({
    'userId': userId,
    'userName': userName,
    'publicAuthKey': publicAuthKeyBase64,
    'publicEncKey': publicEncKeyBase64,
    'version' : version
  });

  return QrImageView(
    data: payload,
    version: QrVersions.auto,
    size: 200.0,
    backgroundColor: Colors.white,
  );
}

Widget qrCodeWidget(BuildContext context, final user) {
  return FutureBuilder<(String?, String?, String)>(
    future: () async {
      String? publicAuthKey = await EncryptionServices.getAuthPublicKeyBase64();
      String? publicEncKey = await EncryptionServices.getEncPublicKeyBase64();

      PackageInfo packageInfo = await PackageInfo.fromPlatform();
      String version = packageInfo.version;
      return (publicAuthKey, publicEncKey, version);
    }(),

    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Center(child: CircularProgressIndicator()),
        );
      }

      if (snapshot.hasError) {
        return Center(child: Text('Error: ${snapshot.error}'));
      }

      if (!snapshot.hasData || snapshot.data == null) {
        return const Center(child: Text('No data available'));
      }

      final (publicAuthKey, publicEncKey, version) = snapshot.data!;
      if (publicAuthKey == null || publicEncKey == null) {
        return const Padding(
          padding: EdgeInsets.all(16),
          child: Text("Create a User first!"),
        );
      }

      return buildJoinGroupQRCode(
          userId: user.id,
          userName: user.name,
          publicAuthKeyBase64: publicAuthKey,
          publicEncKeyBase64: publicEncKey,
          version: version
      );
    },
  );
}