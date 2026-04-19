// ============================================================
// color_utils.dart
// Utility functions for color conversions.
// ============================================================

import 'package:flutter/material.dart';

Color hexToColor(String hexString) {
  hexString = hexString.replaceAll('#', '');
  if (hexString.length == 6) {
    hexString = 'FF$hexString';
  }
  return Color(int.parse(hexString, radix: 16));
}