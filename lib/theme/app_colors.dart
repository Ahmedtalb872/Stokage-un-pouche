import 'package:flutter/material.dart';

/// لوحة ألوان التطبيق، مستوحاة من علم موريتانيا: أخضر عميق وذهبي وأحمر
/// على خلفية بلون الرمل. كل مؤشر له لونان (فاتح، داكن).
abstract final class AppColors {
  static const muted = Color(0xFF5B6B82);
  static const good = Color(0xFF00704A);
  static const warn = Color(0xFF8A5A00);
  static const bad = Color(0xFFC53030);
  static const navyBlue = Color(0xFF274C86);
  static const seed = Color(0xFF0B1F3A);
  static const gold = Color(0xFFF2B33D);
  static const lightBackground = Color(0xFFF5EFE4);
  static const darkBackground = Color(0xFF081629);

  static const income = [Color(0xFF00704A), Color(0xFF00704A)];
  static const expense = [Color(0xFFC53030), Color(0xFFC53030)];
  static const profit = [Color(0xFFF2B33D), Color(0xFF8A5A00)];
  static const loss = [Color(0xFFC53030), Color(0xFFC53030)];
  static const cash = [Color(0xFF00704A), Color(0xFF00704A)];
  static const capital = [Color(0xFF274C86), Color(0xFF274C86)];
  static const people = [Color(0xFF274C86), Color(0xFF274C86)];
  static const workers = [Color(0xFFF2B33D), Color(0xFF8A5A00)];
  static const payroll = [Color(0xFF8A5A00), Color(0xFF8A5A00)];
  static const stock = [Color(0xFF00704A), Color(0xFF00704A)];
  static const ok = [Color(0xFF00704A), Color(0xFF00704A)];

  /// الأخضر الداكن للهوية: أزرار رئيسية ورؤوس الجداول.
  static const brand = Color(0xFF0B1F3A);
  static const brandLight = Color(0xFFE6EBF3);

  /// القائمة الجانبية: خضراء داكنة بنص أبيض، والخيار المحدد بلون ذهبي.
  static const navBackground = Color(0xFF0B1F3A);
  static const navBackgroundEnd = Color(0xFF13294D);
  static const navBorder = Color(0xFF0B1F3A);
  static const navText = Color(0xFFFFFFFF);
  static const navMuted = Color(0xFFC9D2E0);
  static const navSelected = Color(0x26FFFFFF);
  static const navAccent = Color(0xFFF2B33D);

  /// الشريط العلوي على الجوال وعناصر داكنة أخرى.
  static const sidebar = [Color(0xFF07162B), Color(0xFF0B1F3A)];

  /// ألوان متتالية لتمييز الأشخاص في أشرطة التوزيع.
  static const series = [
    Color(0xFF00704A),
    Color(0xFFF2B33D),
    Color(0xFFC53030),
    Color(0xFF00704A),
    Color(0xFF274C86),
    Color(0xFF8A5A00),
    Color(0xFF274C86),
  ];

  static Color seriesAt(int i) => series[i % series.length];

  static LinearGradient gradient(List<Color> c) => LinearGradient(
    colors: c,
    begin: AlignmentDirectional.topStart,
    end: AlignmentDirectional.bottomEnd,
  );
}
