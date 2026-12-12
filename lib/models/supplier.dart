/// المورد: من نشتري منه البضاعة (تمر، حليب، عصير...).
library;

/// دفعة مقدمة نعطيها للمورد قبل استلام البضاعة. تُسجَّل مصروفاً يوم دُفعت،
/// ثم تُخصم من فاتورة الشراء التي تُستلم بها البضاعة.
class SupplierAdvance {
  final String id;
  final DateTime date;
  final double amount;
  final String note;

  /// معاملة المصروف المرتبطة بالدفعة في المعاملات.
  final String? txId;

  const SupplierAdvance({
    required this.id,
    required this.date,
    required this.amount,
    this.note = '',
    this.txId,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'amount': amount,
    'note': note,
    if (txId != null) 'txId': txId,
  };

  factory SupplierAdvance.fromJson(Map<String, dynamic> j) => SupplierAdvance(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    amount: (j['amount'] as num).toDouble(),
    note: j['note'] as String? ?? '',
    txId: j['txId'] as String?,
  );
}

class Supplier {
  final String id;
  final String name;
  final String phone;

  /// المدينة أو العنوان.
  final String address;

  /// ما يورّده لنا، مثل «تمر» أو «حليب وعصير».
  final String goods;
  final String notes;

  /// السعر الأصلي لكل صنف عنده (معرّف الصنف ← السعر)، يُعبّأ به سعر الشراء.
  final Map<String, double> prices;

  /// الدفعات المقدمة له.
  final List<SupplierAdvance> advances;

  /// رقم المورد التسلسلي (S-000001)؛ 0 إذا لم يُعطَ بعد.
  final int number;

  const Supplier({
    required this.id,
    required this.name,
    this.phone = '',
    this.address = '',
    this.goods = '',
    this.notes = '',
    this.prices = const {},
    this.advances = const [],
    this.number = 0,
  });

  /// الرمز الظاهر للمورد، مثل S-000001.
  String get code =>
      number > 0 ? 'S-${number.toString().padLeft(6, '0')}' : '-';

  Supplier withNumber(int n) => Supplier(
    id: id,
    name: name,
    phone: phone,
    address: address,
    goods: goods,
    notes: notes,
    prices: prices,
    advances: advances,
    number: n,
  );

  /// السعر الأصلي لصنف عنده، أو null إن لم يُسجَّل.
  double? priceOf(String productId) => prices[productId];

  double get advancesTotal => advances.fold(0, (a, x) => a + x.amount);

  Supplier copyWith({
    Map<String, double>? prices,
    List<SupplierAdvance>? advances,
  }) => Supplier(
    id: id,
    name: name,
    phone: phone,
    address: address,
    goods: goods,
    notes: notes,
    prices: prices ?? this.prices,
    advances: advances ?? this.advances,
    number: number,
  );

  /// مطابقة الاسم كما يُكتب في الفواتير والديون (بدون مسافات زائدة أو حالة أحرف).
  static String key(String name) =>
      name.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();

  bool isNamed(String other) => key(name) == key(other);

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'address': address,
    'goods': goods,
    'notes': notes,
    'prices': prices,
    'advances': [for (final a in advances) a.toJson()],
    'number': number,
  };

  factory Supplier.fromJson(Map<String, dynamic> j) => Supplier(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    address: j['address'] as String? ?? '',
    goods: j['goods'] as String? ?? '',
    notes: j['notes'] as String? ?? '',
    prices: {
      for (final e in (j['prices'] as Map? ?? {}).entries)
        e.key as String: (e.value as num).toDouble(),
    },
    advances: [
      for (final a in (j['advances'] as List? ?? []))
        SupplierAdvance.fromJson(Map<String, dynamic>.from(a as Map)),
    ],
    number: (j['number'] as num?)?.toInt() ?? 0,
  );
}
