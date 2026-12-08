import 'package:flutter/widgets.dart';

/// يسمح للصفحات بالانتقال إلى صفحة أخرى في الهيكل الرئيسي (مثل «عرض الكل»).
class ShellNav extends InheritedWidget {
  final ValueChanged<int> go;
  const ShellNav({super.key, required this.go, required super.child});

  static ShellNav? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ShellNav>();

  @override
  bool updateShouldNotify(ShellNav old) => false;
}

/// أرقام صفحات الهيكل الرئيسي بنفس ترتيب القائمة الجانبية.
abstract final class ShellPage {
  static const home = 0;
  static const sales = 1;
  static const suppliers = 2;
  static const partners = 3;
  static const workers = 4;
  static const inventory = 5;
  static const invoices = 6;
  static const debts = 7;
  static const transactions = 8;
  static const profits = 9;
  static const settings = 10;
}
