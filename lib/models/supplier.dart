/// المورد: من نشتري منه البضاعة (تمر، حليب، عصير...).
library;

class Supplier {
  final String id;
  final String name;
  final String phone;

  /// المدينة أو العنوان.
  final String address;

  /// ما يورّده لنا، مثل «تمر» أو «حليب وعصير».
  final String goods;
  final String notes;

  const Supplier({
    required this.id,
    required this.name,
    this.phone = '',
    this.address = '',
    this.goods = '',
    this.notes = '',
  });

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
  };

  factory Supplier.fromJson(Map<String, dynamic> j) => Supplier(
    id: j['id'] as String,
    name: j['name'] as String? ?? '',
    phone: j['phone'] as String? ?? '',
    address: j['address'] as String? ?? '',
    goods: j['goods'] as String? ?? '',
    notes: j['notes'] as String? ?? '',
  );
}
