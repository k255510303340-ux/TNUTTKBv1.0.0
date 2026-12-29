// ignore: deprecated_member_use
import 'package:flutter/material.dart';

class PortalWebShortcut {
  final String code;
  final String title;
  final String category;
  final String targetRoute;
  final IconData icon;
  final Color color;

  const PortalWebShortcut({
    required this.code,
    required this.title,
    required this.category,
    required this.targetRoute,
    required this.icon,
    required this.color,
  });
}

/// Toàn bộ chức năng cổng sinh viên đã chuyển sang màn hình Native.
const List<PortalWebShortcut> kExtraPortalShortcuts = [];