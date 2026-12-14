import 'package:flutter/material.dart';

abstract final class TheWeColor {
  /// blue
  static const Color blue100 = Color(0xFFC6DCFF);
  static const Color blue200 = Color(0xFF88BDFF);
  static const Color blue300 = Color(0xFF2BA2FF);
  static const Color blueSurface = Color(0xFFEAF4FF);

  /// black
  static const Color black300 = Color(0xFF9D9D9D);
  static const Color black500 = Color(0xFF6B6B6B);
  static const Color black900 = Color(0xFF1A1A1A);
  static const Color shadow = Color(0x20000000);

  /// etc
  static const Color green = Color(0xFF57A53F);
  static const Color pink = Color(0xFFF688B4);
  static const Color white = Color(0xFFF8F8F8);
  static const Color surface = Color(0xFFF4F6FA);
  static const Color surfaceAlt = Color(0xFFF8FAFC);
  static const Color background = surface;
  static const Color danger = Color(0xFFD62027);
  static const Color dangerSurface = Color(0xFFFCE5E8);

  /// 화면별 배경·구분선
  static const Color tableHeader = Color(0xFFF5F7FA);
  static const Color panelTint = Color(0xFFF9FBFD);
  static const Color summaryTint = Color(0xFFF8FCFE);
  static const Color dropSurface = Color(0xFFFBFCFE);
  static const Color navSurface = Color(0xFFFCFCFD);
  static const Color sideTint = Color(0xFFF5F8FC);
  static const Color grayLight = Color(0xFFF3F4F6);
  static const Color greenSurface = Color(0xFFF6FAF7);
  static const Color selectedDay = Color(0xFFE7ECFF);
  static const Color divider = Color(0xFFE1E4E8);
  static const Color snackBar = Color(0xFF4D5357);

  /// 그림자
  static const Color shadowFaint = Color(0x08000000);
  static const Color shadowSoft = Color(0x0A000000);

  /// 상태·범례
  static const Color chartWorked = Color(0xFF34D399);
  static const Color chartHoliday = Color(0xFF60A5FA);
  static const Color chartDayOff = Color(0xFF93C5FD);
  static const Color success = Color(0xFF22C55E);
  static const Color emerald = Color(0xFF10B981);
  static const Color greenIcon = Color(0xFF3FAE6A);
  static const Color purple = Color(0xFF8B5CF6);
  static const Color grayMuted = Color(0xFF9CA3AF);
  static const Color amber = Color(0xFFF59E0B);
  static const Color orange = Color(0xFFF97316);
  static const Color orangeDeep = Color(0xFFE06A00);
}
