/// سطر في سجل المبيعات اليومي (مثل جدول المبيعات في Excel):
/// التاريخ، كود الصنف، الزبون، الصنف، عدد الكراتين، الوزن، السعر ونوع العملية.
library;

import 'models.dart';

/// نوع العملية: نقدي يُدفع فوراً، أو مدين يبقى على الزبون.
enum SaleOperation {
  cash('نقدي'),
  credit('مدين');

  final String label;
  const SaleOperation(this.label);
}

class SaleEntry {
  /// وزن الكرتون الفارغ بالكيلو؛ يُطرح من الوزن الإجمالي لحساب الوزن الصافي.
  static const tarePerCrate = 0.3;

  final String id;
  final DateTime date;
  final String code;
  final String customer;
  final String item;
  final int crates;

  /// الوزن الإجمالي بالكيلو (0 للأصناف التي تُباع بالكرتون).
  final double grossWeight;

  /// الوزن الصافي بالكيلو (0 للأصناف التي تُباع بالكرتون).
  final double netWeight;

  /// سعر البيع: للكيلو إذا كان للصنف وزن، وإلا للكرتون.
  final double price;
  final SaleOperation operation;
  final String paymentType;

  const SaleEntry({
    required this.id,
    required this.date,
    this.code = '',
    required this.customer,
    required this.item,
    required this.crates,
    this.grossWeight = 0,
    this.netWeight = 0,
    required this.price,
    this.operation = SaleOperation.credit,
    this.paymentType = '',
  });

  /// يُباع بالوزن إذا سُجّل له وزن صافٍ.
  bool get byWeight => netWeight > 0;

  /// السعر الإجمالي: الوزن الصافي × سعر الكيلو، أو الكراتين × سعر الكرتون.
  double get total => byWeight ? netWeight * price : crates * price;

  /// الوزن الصافي المقترح من الوزن الإجمالي وعدد الكراتين.
  static double netFrom(double gross, int crates) {
    final net = gross - crates * tarePerCrate;
    return net < 0 ? 0 : double.parse(net.toStringAsFixed(2));
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'code': code,
    'customer': customer,
    'item': item,
    'crates': crates,
    'grossWeight': grossWeight,
    'netWeight': netWeight,
    'price': price,
    'operation': operation.name,
    'paymentType': paymentType,
  };

  factory SaleEntry.fromJson(Map<String, dynamic> j) => SaleEntry(
    id: j['id'] as String,
    date: parseDate(j['date']),
    code: j['code'] as String? ?? '',
    customer: j['customer'] as String? ?? '',
    item: j['item'] as String? ?? '',
    crates: (j['crates'] as num?)?.toInt() ?? 0,
    grossWeight: (j['grossWeight'] as num?)?.toDouble() ?? 0,
    netWeight: (j['netWeight'] as num?)?.toDouble() ?? 0,
    price: (j['price'] as num?)?.toDouble() ?? 0,
    operation: SaleOperation.values.firstWhere(
      (o) => o.name == j['operation'],
      orElse: () => SaleOperation.credit,
    ),
    paymentType: j['paymentType'] as String? ?? '',
  );
}
