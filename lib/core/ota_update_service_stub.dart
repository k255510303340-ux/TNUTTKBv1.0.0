// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class OtaUpdateService {
  static Future<void> checkForUpdate(
    BuildContext context, {
    bool showUpToDateDialog = false,
  }) async {
    if (showUpToDateDialog && context.mounted) {
      showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Cập nhật tự động'),
          content: const Text(
            'Bản Web luôn chạy phiên bản mới nhất. Hãy tải lại trang để nhận cập nhật.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
    }
  }
}
