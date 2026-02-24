import 'package:flutter/material.dart';

void showError(BuildContext context, String message, {bool useDialog = false}) {
  if (!context.mounted) return;

  if (useDialog) {
    // Modal dialog version (blocking)
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Error'),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  } else {
    // Non-blocking SnackBar version (default)
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
