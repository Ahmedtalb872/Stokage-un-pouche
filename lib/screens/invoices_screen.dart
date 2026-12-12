import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../models/inventory.dart';
import '../models/invoice.dart';
import '../models/models.dart';
import '../models/supplier.dart';
import '../pdf/invoice_pdf.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../utils/pdf_image.dart';
import '../utils/share_pdf.dart';
import '../utils/format.dart' as fmt;
import '../widgets/common.dart';
import 'inventory_screen.dart';
import 'invoice_delivery.dart';
import 'open_orders.dart';
import '../widgets/product_thumb.dart';

class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key});

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  InvoiceType? _type;
  DateTimeRange? _range;
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
      initialDateRange: _range,
      helpText: 'اختر فترة الفواتير',
    );
    if (picked != null) setState(() => _range = picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final now = DateTime.now();
    final thisMonth = Period.month(now);
    final lastMonth = Period.month(DateTime(now.year, now.month - 1));

    double sum(InvoiceType t, Period p) => s.invoices
        .where((i) => i.type == t && p.contains(i.date))
        .fold(0, (a, i) => a + i.total);
    int count(Period p) => s.invoices.where((i) => p.contains(i.date)).length;

    final q = _search.text.trim().toLowerCase();
    final items = s.invoices.where((i) {
      if (_type != null && i.type != _type) return false;
      if (_range != null &&
          !Period(_range!.start, _range!.end).contains(i.date)) {
        return false;
      }
      if (q.isEmpty) return true;
      final products = i.lines.map((l) => s.productById(l.productId)?.name);
      return [
        i.number,
        i.partyName,
        i.partyPhone,
        ...products.whereType<String>(),
      ].any((x) => x.toLowerCase().contains(q));
    }).toList();

    return ListView(
      padding: pagePadding,
      children: [
        PageHeader(
          title: 'الفواتير',
          subtitle: 'فواتير البيع والشراء',
          icon: Icons.description_outlined,
          actionLabel: 'فاتورة بيع جديدة',
          actionIcon: Icons.shopping_cart_outlined,
          onAction: () => openInvoiceEditor(context, InvoiceType.sale),
          secondaryLabel: 'فاتورة شراء جديدة',
          secondaryIcon: Icons.add_shopping_cart,
          onSecondary: () => openInvoiceEditor(context, InvoiceType.purchase),
        ),
        StatGrid(
          children: [
            StatCard(
              label: 'إجمالي المخزون',
              value: fmt.number(s.totalStockQty()),
              unit: 'وحدة',
              icon: Icons.inventory_2_outlined,
              colors: AppColors.profit,
              current: s.totalStockQty(),
              previous: s.totalStockQty(at: lastMonth.end),
            ),
            StatCard(
              label: 'مبيعات الشهر (أوقية)',
              value: fmt.number(sum(InvoiceType.sale, thisMonth)),
              icon: Icons.point_of_sale,
              colors: AppColors.income,
              current: sum(InvoiceType.sale, thisMonth),
              previous: sum(InvoiceType.sale, lastMonth),
            ),
            StatCard(
              label: 'مشتريات الشهر (أوقية)',
              value: fmt.number(sum(InvoiceType.purchase, thisMonth)),
              icon: Icons.shopping_cart_outlined,
              colors: AppColors.expense,
              current: sum(InvoiceType.purchase, thisMonth),
              previous: sum(InvoiceType.purchase, lastMonth),
              // ارتفاع المشتريات ليس خبراً جيداً بالضرورة: نلوّنه بالأحمر.
              upIsGood: false,
            ),
            StatCard(
              label: 'عدد الفواتير',
              value: '${count(thisMonth)}',
              icon: Icons.description_outlined,
              colors: AppColors.people,
              current: count(thisMonth).toDouble(),
              previous: count(lastMonth).toDouble(),
            ),
          ],
        ),
        const SizedBox(height: 16),
        const OpenOrdersSection(),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
              width: 340,
              child: TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'ابحث في الفواتير...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  isDense: true,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            SegmentedButton<InvoiceType?>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: AppColors.brand,
                selectedForegroundColor: Colors.white,
                backgroundColor: Colors.white,
              ),
              segments: const [
                ButtonSegment(
                  value: null,
                  icon: Icon(Icons.check_circle_outline),
                  label: Text('الكل'),
                ),
                ButtonSegment(
                  value: InvoiceType.sale,
                  icon: Icon(Icons.shopping_cart_outlined),
                  label: Text('بيع'),
                ),
                ButtonSegment(
                  value: InvoiceType.purchase,
                  icon: Icon(Icons.add_shopping_cart),
                  label: Text('شراء'),
                ),
              ],
              selected: {_type},
              onSelectionChanged: (v) => setState(() => _type = v.first),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                backgroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _pickRange,
              icon: const Icon(Icons.calendar_month_outlined),
              label: Text(
                _range == null
                    ? 'اختر التاريخ'
                    : '${fmt.date(_range!.start)} - ${fmt.date(_range!.end)}',
              ),
            ),
            if (_range != null)
              IconButton(
                tooltip: 'كل التواريخ',
                onPressed: () => setState(() => _range = null),
                icon: const Icon(Icons.close),
              ),
          ],
        ),
        const SizedBox(height: 12),
        _InvoiceTable(
          invoices: items,
          warehouseName: (id) => s.warehouseById(id)?.name ?? '-',
          onPdf: (i) => openInvoicePdf(context, i),
          onEdit: (i) => openInvoiceEditor(context, i.type, existing: i),
          onDelete: (i) async {
            if (!await confirmDelete(context, '${i.type.label} ${i.number}')) {
              return;
            }
            try {
              await s.deleteInvoice(i.id);
            } on StateError catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text(e.message)));
              }
            }
          },
        ),
      ],
    );
  }
}

/// جدول الفواتير برأس أخضر وأزرار ملونة للإجراءات.
class _InvoiceTable extends StatelessWidget {
  final List<Invoice> invoices;
  final String Function(String) warehouseName;
  final void Function(Invoice) onPdf;
  final void Function(Invoice) onEdit;
  final void Function(Invoice) onDelete;

  const _InvoiceTable({
    required this.invoices,
    required this.warehouseName,
    required this.onPdf,
    required this.onEdit,
    required this.onDelete,
  });

  static const _head = TextStyle(
    color: Colors.white,
    fontWeight: FontWeight.bold,
  );

  Widget _action(
    String tooltip,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 8),
    child: Material(
      color: color.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 44,
            height: 36,
            child: Icon(icon, color: color, size: 20),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (invoices.isEmpty) {
      return const Card(child: EmptyState(message: 'لا توجد فواتير هنا'));
    }
    DataColumn col(String label, IconData icon) => DataColumn(
      label: Row(
        children: [
          Icon(icon, color: Colors.white, size: 18),
          const SizedBox(width: 6),
          Text(label, style: _head),
        ],
      ),
    );
    return Card(
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, c) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: c.maxWidth),
            child: DataTable(
              headingRowColor: const WidgetStatePropertyAll(AppColors.brand),
              headingRowHeight: 58,
              dataRowMinHeight: 56,
              dataRowMaxHeight: 60,
              columnSpacing: 28,
              columns: [
                const DataColumn(label: Text('#', style: _head)),
                col('التاريخ', Icons.calendar_today_outlined),
                col('العميل / المورد', Icons.person_outline),
                col('المخزن', Icons.warehouse_outlined),
                col('الأصناف', Icons.layers_outlined),
                col('الإجمالي', Icons.payments_outlined),
                col('إجراءات', Icons.settings_outlined),
              ],
              rows: [
                for (final (n, i) in invoices.indexed)
                  DataRow(
                    color: WidgetStatePropertyAll(
                      n.isOdd ? const Color(0xFFFAF7F1) : Colors.white,
                    ),
                    cells: [
                      DataCell(
                        Text(
                          i.number,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: i.type == InvoiceType.sale
                                ? AppColors.income.last
                                : AppColors.expense.last,
                          ),
                        ),
                      ),
                      DataCell(Text(fmt.date(i.date))),
                      DataCell(Text(i.partyName.isEmpty ? '-' : i.partyName)),
                      DataCell(
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE6EBF3),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            warehouseName(i.warehouseId),
                            style: const TextStyle(color: Color(0xFF274C86)),
                          ),
                        ),
                      ),
                      DataCell(
                        i.hasLeft
                            ? Tooltip(
                                message: 'الزبون لم يأخذ كل البضاعة بعد',
                                child: Text(
                                  '${i.lines.length} • بقي له',
                                  style: const TextStyle(
                                    color: AppColors.gold,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              )
                            : Text('${i.lines.length}'),
                      ),
                      DataCell(
                        Text(
                          fmt.money(i.total),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _action(
                              'عرض وطباعة PDF',
                              Icons.picture_as_pdf_outlined,
                              AppColors.expense.last,
                              () => onPdf(i),
                            ),
                            _action(
                              'تعديل',
                              Icons.edit_outlined,
                              const Color(0xFF274C86),
                              () => onEdit(i),
                            ),
                            _action(
                              'حذف',
                              Icons.delete_outline,
                              AppColors.expense.last,
                              () => onDelete(i),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

Future<void> openInvoiceEditor(
  BuildContext context,
  InvoiceType type, {
  Invoice? existing,
  String? warehouseId,
  Supplier? supplier,
}) async {
  final s = context.read<AppState>();
  // البيع يفتح الفاتورة مباشرة: إن لم يوجد مخزن نُنشئ واحداً افتراضياً
  // يمكن تعديله أو حذفه لاحقاً من صفحة المخازن.
  if (s.warehouses.isEmpty && type == InvoiceType.sale) {
    await s.saveWarehouse(Warehouse(id: newId(), name: 'المخزن الرئيسي'));
    if (!context.mounted) return;
  }
  // لا مخزن أو لا صنف بعد: نفتح نموذج الإضافة مباشرة ثم نكمل إلى الفاتورة.
  if (s.warehouses.isEmpty) {
    _hint(context, 'أضف أولاً المخزن الذي تُحفظ فيه البضاعة');
    await showWarehouseForm(context);
    if (!context.mounted || s.warehouses.isEmpty) return;
  }
  // البيع يفتح الفاتورة مباشرة؛ نموذج الصنف (فيه سعر الشراء) يُفتح للشراء فقط.
  if (s.products.isEmpty && type == InvoiceType.purchase) {
    _hint(context, 'أضف الصنف (مثل: تمر) وسعره، ثم تُفتح الفاتورة');
    await showProductForm(context);
    if (!context.mounted || s.products.isEmpty) return;
  }
  final saved = await Navigator.of(context).push<Invoice>(
    MaterialPageRoute(
      builder: (_) => ChangeNotifierProvider.value(
        value: s,
        child: InvoiceEditorPage(
          type: type,
          existing: existing,
          warehouseId: warehouseId,
          supplier: supplier,
        ),
      ),
    ),
  );
  if (saved != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('تم حفظ ${saved.type.label} ${saved.number}'),
        action: SnackBarAction(
          label: 'عرض PDF',
          onPressed: () => openInvoicePdf(context, saved),
        ),
      ),
    );
  }
}

Future<void> openInvoicePdf(BuildContext context, Invoice invoice) {
  final s = context.read<AppState>();
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => InvoicePdfPage(
        invoice: invoice,
        company: s.company,
        productOf: s.productById,
        warehouseName: s.warehouseById(invoice.warehouseId)?.name ?? '-',
        remainingDebt: s.debtForInvoice(invoice.id)?.remaining ?? 0,
      ),
    ),
  );
}

/// معاينة الفاتورة كملف PDF مع أزرار الطباعة والتنزيل/المشاركة.
class InvoicePdfPage extends StatefulWidget {
  final Invoice invoice;
  final CompanyInfo company;
  final Product? Function(String) productOf;
  final String warehouseName;
  final double remainingDebt;

  const InvoicePdfPage({
    super.key,
    required this.invoice,
    required this.company,
    required this.productOf,
    required this.warehouseName,
    this.remainingDebt = 0,
  });

  @override
  State<InvoicePdfPage> createState() => _InvoicePdfPageState();
}

class _InvoicePdfPageState extends State<InvoicePdfPage> {
  /// آخر لغة اختارها المستخدم، تبقى للفاتورة التالية خلال الجلسة.
  static InvoiceLanguage _lastLanguage = InvoiceLanguage.ar;
  InvoiceLanguage _language = _lastLanguage;

  Invoice get invoice => widget.invoice;

  /// اسم الملف يحمل رمز اللغة لغير العربية، مثل S-0001-fr.pdf.
  String get fileName => _language == InvoiceLanguage.ar
      ? '${invoice.number}.pdf'
      : '${invoice.number}-${_language.name}.pdf';

  /// ملف كل لغة يُبنى مرة واحدة، فيكون جاهزاً عند الضغط على «تنزيل»
  /// وتفتح المشاركة مباشرة على الهاتف بدل تنزيل يُرفق معه رابط blob.
  final _pdf = <InvoiceLanguage, Future<Uint8List>>{};

  /// صورة الفاتورة لكل لغة، تُجهَّز مسبقاً حتى تفتح المشاركة فوراً عند الضغط
  /// (المتصفح يرفض المشاركة إذا تأخرت بعد الضغطة).
  final _image = <InvoiceLanguage, Future<Uint8List>>{};

  /// الصور الجاهزة: تُرسل فوراً عند الضغط، لأن المتصفح لا يفتح قائمة
  /// المشاركة إذا تأخر الإرسال بعد الضغطة.
  final _readyImage = <InvoiceLanguage, Uint8List>{};

  Future<Uint8List> _buildImage() {
    final lang = _language;
    return _image[lang] ??= _build().then((pdf) => pdfToImage(pdf)).then((b) {
      _readyImage[lang] = b;
      return b;
    });
  }

  String get imageName => fileName.replaceAll('.pdf', '.png');

  @override
  void initState() {
    super.initState();
    // تجهيز الصورة في الخلفية بعد أن تظهر المعاينة، حتى لا تبطئ فتح الفاتورة.
    _build().then((_) => Future<void>.delayed(const Duration(seconds: 2))).then(
      (_) {
        if (mounted) _buildImage().ignore();
      },
    ).ignore();
  }

  Future<void> _sendImage() async {
    final ready = _readyImage[_language];
    // الصورة جاهزة: تُفتح قائمة التطبيقات مباشرة مع هذه الضغطة.
    if (ready != null && await shareImageFile(ready, imageName)) return;
    if (!mounted) return;
    // لم تجهز بعد، أو رفض المتصفح: نافذة صغيرة بزر «مشاركة» يفتح القائمة.
    await showDialog<void>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('إرسال الفاتورة كصورة'),
        content: FutureBuilder<Uint8List>(
          future: _buildImage(),
          builder: (context, snap) => snap.hasError
              ? const Text('تعذّر تحويل الفاتورة إلى صورة؛ أرسلها PDF')
              : snap.hasData
              ? const Text('الصورة جاهزة. اضغط «مشاركة» واختر التطبيق.')
              : const Row(
                  children: [
                    SizedBox.square(
                      dimension: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.5),
                    ),
                    SizedBox(width: 14),
                    Text('جاري تجهيز الصورة...'),
                  ],
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('إغلاق'),
          ),
          FutureBuilder<Uint8List>(
            future: _buildImage(),
            builder: (context, snap) => FilledButton.icon(
              icon: const Icon(Icons.share_outlined),
              label: const Text('مشاركة'),
              onPressed: snap.hasData
                  ? () async {
                      if (await shareImageFile(snap.data!, imageName) &&
                          dialog.mounted) {
                        Navigator.pop(dialog);
                      }
                    }
                  : null,
            ),
          ),
        ],
      ),
    );
  }

  Future<Uint8List> _build() => _pdf[_language] ??= buildInvoicePdf(
    invoice: invoice,
    company: widget.company,
    productOf: widget.productOf,
    warehouseName: widget.warehouseName,
    remainingDebt: widget.remainingDebt,
    language: _language,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${invoice.type.label} ${invoice.number}'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Row(
              children: [
                const Icon(Icons.translate, size: 20),
                const SizedBox(width: 8),
                const Text('لغة الفاتورة'),
                const SizedBox(width: 12),
                Expanded(
                  child: SegmentedButton<InvoiceLanguage>(
                    showSelectedIcon: false,
                    segments: [
                      for (final l in InvoiceLanguage.values)
                        ButtonSegment(value: l, label: Text(l.label)),
                    ],
                    selected: {_language},
                    onSelectionChanged: (v) =>
                        setState(() => _language = _lastLanguage = v.first),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'طباعة',
            icon: const Icon(Icons.print_outlined),
            onPressed: () =>
                Printing.layoutPdf(name: fileName, onLayout: (_) => _build()),
          ),
          IconButton(
            tooltip: 'إرسال / تنزيل PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () async => sharePdfFile(await _build(), fileName),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: FilledButton.icon(
              icon: const Icon(Icons.image_outlined),
              label: const Text('إرسال كصورة'),
              onPressed: _sendImage,
            ),
          ),
        ],
      ),
      body: PdfPreview(
        // مفتاح باللغة حتى تُعاد المعاينة عند تغييرها.
        key: ValueKey(_language),
        build: (_) => _build(),
        pdfFileName: fileName,
        canChangeOrientation: false,
        canChangePageFormat: false,
        canDebug: false,
        allowPrinting: false,
        allowSharing: false,
        onError: (context, error) => const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'تعذّر عرض المعاينة في هذا المتصفح.\n'
              'استخدم زر «إرسال كصورة» أو «طباعة» في الأعلى.',
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

void _hint(BuildContext context, String text) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
}

/// صفحة إنشاء وتعديل فاتورة بعدة أصناف.
class InvoiceEditorPage extends StatefulWidget {
  final InvoiceType type;
  final Invoice? existing;

  /// المخزن المختار مسبقاً لفاتورة جديدة (مثل الشراء لمخزن معيّن).
  final String? warehouseId;

  /// المورد المختار مسبقاً لفاتورة شراء جديدة.
  final Supplier? supplier;
  const InvoiceEditorPage({
    super.key,
    required this.type,
    this.existing,
    this.warehouseId,
    this.supplier,
  });

  @override
  State<InvoiceEditorPage> createState() => _InvoiceEditorPageState();
}

class _LineDraft {
  String productId;
  final TextEditingController qty;
  final TextEditingController price;

  /// خصم الكراتين: العدد، ووزن الكرطون بالوحدة المعروضة (كغ للطن).
  final TextEditingController cartons;
  final TextEditingController cartonWeight;
  bool showTare;

  /// خصم الأكياس الزائدة (اختياري): عدد الأكياس، وحجم الكيس الزائد الواحد.
  final TextEditingController bags;
  final TextEditingController bagWeight;
  bool showBags;
  _LineDraft(
    this.productId, {
    String qty = '',
    String price = '',
    String cartons = '',
    String cartonWeight = '',
    String bags = '',
    String bagWeight = '',
  }) : qty = TextEditingController(text: qty),
       price = TextEditingController(text: price),
       cartons = TextEditingController(text: cartons),
       cartonWeight = TextEditingController(text: cartonWeight),
       showTare = cartons.isNotEmpty,
       bags = TextEditingController(text: bags),
       bagWeight = TextEditingController(text: bagWeight),
       showBags = bags.isNotEmpty;

  /// السطر كما سيُحفظ؛ [unit] وحدة الصنف لتحويل وزن الكرطون.
  InvoiceLine line(String unit) {
    final (f, _) = cartonWeightUnit(unit);
    return InvoiceLine(
      productId: productId,
      qty: fmt.parseNumber(qty.text) ?? 0,
      unitPrice: fmt.parseNumber(price.text) ?? 0,
      cartons: showTare ? fmt.parseNumber(cartons.text) ?? 0 : 0,
      cartonWeight: showTare
          ? (fmt.parseNumber(cartonWeight.text) ?? 0) / f
          : 0,
      bags: showBags ? fmt.parseNumber(bags.text) ?? 0 : 0,
      bagWeight: showBags ? (fmt.parseNumber(bagWeight.text) ?? 0) / f : 0,
    );
  }

  void dispose() {
    qty.dispose();
    price.dispose();
    cartons.dispose();
    cartonWeight.dispose();
    bags.dispose();
    bagWeight.dispose();
  }
}

class _InvoiceEditorPageState extends State<InvoiceEditorPage> {
  final _form = GlobalKey<FormState>();
  late final AppState s = context.read<AppState>();
  late final String _number;
  late String _warehouseId;
  late DateTime _date;
  late final TextEditingController _party;

  /// المبلغ المخصوم من دفعة مقدمة للمورد (فواتير الشراء فقط).
  late final TextEditingController _advanceUsed;
  final _partyFocus = FocusNode();
  late final TextEditingController _phone;
  late final TextEditingController _discount;
  late final TextEditingController _notes;

  /// الدفع بالدين: ما يُدفع الآن، والباقي يُسجَّل ديناً.
  late bool _onDebt;
  late final TextEditingController _paidNow;
  final List<_LineDraft> _lines = [];
  bool _saving = false;

  /// التسليم على دفعات: الزبون دفع الكل وترك جزءاً من البضاعة.
  late bool _partial;
  late List<Delivery> _deliveries;
  late bool _showDelivery;

  bool get _isSale => widget.type == InvoiceType.sale;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _number = e?.number ?? s.nextInvoiceNumber(widget.type);
    _warehouseId =
        e?.warehouseId ??
        (s.warehouseById(widget.warehouseId) != null
            ? widget.warehouseId!
            : s.warehouses.first.id);
    _date = e?.date ?? DateTime.now();
    _party = TextEditingController(text: e?.partyName ?? widget.supplier?.name);
    _phone = TextEditingController(
      text: e?.partyPhone ?? widget.supplier?.phone,
    );
    _discount = TextEditingController(
      text: e == null || e.discount == 0 ? '' : fmt.number(e.discount),
    );
    _notes = TextEditingController(text: e?.notes);
    _onDebt = (e?.debt ?? 0) > 0;
    _partial = e?.partialDelivery ?? false;
    _deliveries = [...?e?.deliveries];
    _showDelivery = _partial;
    final paid = e == null ? 0.0 : e.total - e.debt - e.prepaid;
    _advanceUsed = TextEditingController(
      text: e == null || e.prepaid == 0 ? '' : fmt.number(e.prepaid),
    );
    _party.addListener(() => setState(() {}));
    _paidNow = TextEditingController(
      text: _onDebt && paid > 0 ? fmt.number(paid) : '',
    );
    if (e != null) {
      for (final l in e.lines) {
        final (f, _) = cartonWeightUnit(_unitOf(l.productId));
        _lines.add(
          _LineDraft(
            l.productId,
            qty: fmt.number(l.qty),
            price: fmt.number(l.unitPrice),
            cartons: l.hasTare ? fmt.number(l.cartons) : '',
            cartonWeight: l.hasTare ? fmt.number(l.cartonWeight * f) : '',
            bags: l.hasBagTare ? fmt.number(l.bags) : '',
            bagWeight: l.hasBagTare ? fmt.number(l.bagWeight * f) : '',
          ),
        );
      }
    } else {
      _addLine();
    }
  }

  @override
  void dispose() {
    for (final c in [_party, _phone, _discount, _notes, _paidNow]) {
      c.dispose();
    }
    _partyFocus.dispose();
    _advanceUsed.dispose();
    for (final l in _lines) {
      l.dispose();
    }
    super.dispose();
  }

  String _unitOf(String productId) => s.productById(productId)?.unit ?? '';

  /// المورد المكتوب اسمه في الفاتورة، إن كان مسجلاً.
  Supplier? get _supplier => _isSale ? null : s.supplierNamed(_party.text);

  String _defaultPrice(String productId) {
    final p = s.productById(productId);
    if (p == null) return '';
    // في الشراء يُعبّأ السعر الأصلي عند المورد إن كان مسجلاً.
    final own = _supplier?.priceOf(productId);
    if (own != null) return fmt.number(own);
    return fmt.number(_isSale ? p.salePrice : p.costPrice);
  }

  void _addLine() {
    // بلا أصناف لا يوجد بند يُضاف؛ تبقى الفاتورة فارغة حتى يُضاف الصنف.
    if (s.products.isEmpty) return;
    // البائع يختار الصنف ويكتب السعر والعدد بنفسه؛ لا تُعبّأ قيم تلقائية.
    setState(() => _lines.add(_LineDraft('')));
  }

  Invoice _draft() {
    final inv = _draftWithoutDebt();
    if (!_onDebt) return inv;
    final paid = fmt.parseNumber(_paidNow.text) ?? 0;
    // المدفوع مقدماً (من دفعة المورد) يُخصم أولاً من الإجمالي.
    final debt = (inv.total - inv.prepaid - paid).clamp(0.0, inv.total);
    return Invoice.fromJson({...inv.toJson(), 'debt': debt});
  }

  Invoice _draftWithoutDebt() => Invoice(
    id: widget.existing?.id ?? newId(),
    type: widget.type,
    number: _number,
    date: _date,
    partyName: _party.text.trim(),
    partyPhone: _phone.text.trim(),
    warehouseId: _warehouseId,
    lines: [for (final l in _lines) l.line(_unitOf(l.productId))],
    discount: fmt.parseNumber(_discount.text) ?? 0,
    notes: _notes.text.trim(),
    txId: widget.existing?.txId,
    openOrderId: widget.existing?.openOrderId,
    prepaid: _isSale
        ? (widget.existing?.prepaid ?? 0)
        : (fmt.parseNumber(_advanceUsed.text) ?? 0),
    partialDelivery: _isSale && _partial,
    deliveries: _isSale ? _deliveries : const [],
  );

  Future<void> _save() async {
    if (_lines.isEmpty) {
      _snack('أضف صنفاً واحداً على الأقل');
      return;
    }
    if (_lines.any((l) => l.productId.isEmpty)) {
      _snack('اختر الصنف في كل سطر');
      return;
    }
    if (!_form.currentState!.validate()) return;
    final inv = _draft();
    if (inv.total < 0) {
      _snack('الخصم أكبر من مجموع الفاتورة');
      return;
    }
    setState(() => _saving = true);
    try {
      await s.saveInvoice(inv);
      if (mounted) Navigator.pop(context, s.invoiceById(inv.id));
    } on StateError catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _snack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  @override
  Widget build(BuildContext context) {
    // إعادة الرسم عند تغيّر البيانات (مثل رفع صورة صنف من هذه الصفحة).
    context.watch<AppState>();
    final inv = _draft();
    final wide = MediaQuery.sizeOf(context).width >= 900;
    const decimal = TextInputType.numberWithOptions(decimal: true);

    final header = SectionCard(
      title: 'بيانات الفاتورة',
      trailing: Chip(label: Text(_number)),
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        children: [
          _field(_partyField()),
          if (!_isSale && _supplier != null) _field(_advanceField()),
          _field(
            TextFormField(
              controller: _phone,
              decoration: const InputDecoration(labelText: 'الهاتف'),
              keyboardType: TextInputType.phone,
            ),
          ),
          _field(
            DropdownButtonFormField<String>(
              initialValue: _warehouseId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: _isSale ? 'البيع من مخزن' : 'الاستلام في مخزن',
              ),
              items: [
                for (final w in s.warehouses)
                  DropdownMenuItem(value: w.id, child: Text(w.name)),
              ],
              onChanged: (v) => setState(() => _warehouseId = v!),
            ),
          ),
          _field(
            DateField(
              label: 'التاريخ',
              value: _date,
              onChanged: (d) => setState(() => _date = d),
            ),
          ),
        ],
      ),
    );

    final lines = SectionCard(
      title: 'الأصناف',
      trailing: TextButton.icon(
        onPressed: _addLine,
        icon: const Icon(Icons.add),
        label: const Text('إضافة صنف'),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              'اضغط على صورة الصنف لرفعها أو تغييرها قبل حفظ الفاتورة',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          for (final (i, l) in _lines.indexed) _lineRow(i, l, decimal),
          if (_lines.isEmpty) const EmptyState(message: 'أضف أصناف الفاتورة'),
        ],
      ),
    );

    final totals = SectionCard(
      title: 'الإجمالي',
      child: Column(
        children: [
          TextFormField(
            controller: _discount,
            decoration: const InputDecoration(labelText: 'الخصم (مبلغ)'),
            keyboardType: decimal,
            validator: numberValidator(required: false),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notes,
            decoration: const InputDecoration(labelText: 'ملاحظات'),
            maxLines: 2,
          ),
          const SizedBox(height: 16),
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              'طريقة الدفع',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 8),
          SegmentedButton<bool>(
            expandedInsets: EdgeInsets.zero,
            segments: const [
              ButtonSegment(
                value: false,
                icon: Icon(Icons.payments_outlined),
                label: Text('مدفوعة كاملة'),
              ),
              ButtonSegment(
                value: true,
                icon: Icon(Icons.account_balance_wallet_outlined),
                label: Text('دين'),
              ),
            ],
            selected: {_onDebt},
            onSelectionChanged: (v) => setState(() => _onDebt = v.first),
          ),
          if (_onDebt) ...[
            const SizedBox(height: 12),
            TextFormField(
              controller: _paidNow,
              decoration: const InputDecoration(
                labelText: 'المدفوع الآن (اتركه فارغاً إن لم يُدفع شيء)',
              ),
              keyboardType: decimal,
              validator: numberValidator(required: false, max: inv.total),
              onChanged: (_) => setState(() {}),
            ),
          ],
          const SizedBox(height: 12),
          _totalRow('المجموع', inv.subtotal),
          if (inv.discount > 0) _totalRow('الخصم', -inv.discount),
          const Divider(),
          _totalRow('الإجمالي المستحق', inv.total, strong: true),
          _totalRow('المدفوع', inv.total - inv.debt),
          _totalRow(
            'الدين',
            inv.debt,
            strong: true,
            color: inv.debt > 0 ? AppColors.expense.last : null,
          ),
        ],
      ),
    );

    final delivery = !_isSale
        ? null
        : !_showDelivery
        ? OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 16),
            ),
            onPressed: () => setState(() => _showDelivery = true),
            icon: const Icon(Icons.inventory_outlined),
            label: Text(
              _partial && inv.hasLeft
                  ? 'الأصلية / المأخوذ / المتبقي • بقي للزبون بضاعة'
                  : 'الكمية الأصلية / المأخوذ / المتبقي',
            ),
          )
        : SectionCard(
            title: 'الأصلية / المأخوذ / المتبقي',
            trailing: IconButton(
              tooltip: 'إخفاء',
              icon: const Icon(Icons.expand_less),
              onPressed: () => setState(() => _showDelivery = false),
            ),
            child: DeliveryPanel(
              invoice: inv,
              productName: (id) => s.productById(id)?.name ?? '-',
              unitOf: (id) => s.productById(id)?.unit ?? '',
              onChanged: (partial, list) => setState(() {
                _partial = partial;
                _deliveries = list;
              }),
            ),
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null
              ? '${widget.type.label} جديدة'
              : 'تعديل ${widget.type.label} $_number',
        ),
        foregroundColor: Colors.white,
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: AppColors.gradient(
              _isSale ? AppColors.sidebar : AppColors.expense,
            ),
          ),
        ),
      ),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            header,
            const SizedBox(height: 12),
            if (wide)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 3, child: lines),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: totals),
                ],
              )
            else ...[
              lines,
              const SizedBox(height: 12),
              totals,
            ],
            if (delivery != null) ...[const SizedBox(height: 12), delivery],
            // مساحة تحت المحتوى حتى لا يغطي زر الحفظ العائم آخر سطر.
            const SizedBox(height: 120),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _saving ? null : _save,
        icon: const Icon(Icons.save_outlined),
        label: const Text('حفظ الفاتورة'),
      ),
    );
  }

  Widget _field(Widget child) => SizedBox(width: 260, child: child);

  /// خانة خصم دفعة المقدمة من فاتورة الشراء، ويظهر رصيدها المتاح.
  Widget _advanceField() {
    final sup = _supplier!;
    final available = s.supplierAdvanceBalance(
      sup,
      excludeInvoiceId: widget.existing?.id,
    );
    return TextFormField(
      controller: _advanceUsed,
      decoration: InputDecoration(
        labelText: 'خصم من دفعة مقدمة للمورد',
        helperText: available > 0
            ? 'المتاح عنده: ${fmt.money(available)}'
            : 'لا توجد دفعات مقدمة متاحة لهذا المورد',
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      validator: numberValidator(
        required: false,
        max: available > 0 ? available : 0,
      ),
      onChanged: (_) => setState(() {}),
    );
  }

  /// اسم العميل أو المورد. في الشراء تُقترح أسماء الموردين المسجلين،
  /// واختيار مورد يملأ هاتفه.
  Widget _partyField() {
    final names = _isSale
        ? const <String>[]
        : [for (final x in s.suppliers) x.name];
    return RawAutocomplete<String>(
      textEditingController: _party,
      focusNode: _partyFocus,
      optionsBuilder: (v) {
        final q = v.text.trim();
        return names.where((n) => n != q && (q.isEmpty || n.contains(q)));
      },
      onSelected: (name) {
        final sup = s.supplierNamed(name);
        if (sup != null && sup.phone.isNotEmpty) _phone.text = sup.phone;
      },
      fieldViewBuilder: (context, controller, focus, submit) => TextFormField(
        controller: controller,
        focusNode: focus,
        decoration: InputDecoration(
          labelText: widget.type.partyLabel,
          suffixIcon: names.isEmpty
              ? null
              : const Icon(Icons.local_shipping_outlined),
        ),
        // الدين يُسجَّل باسم العميل أو المورد.
        validator: (v) => _onDebt && (v ?? '').trim().isEmpty
            ? 'اكتب الاسم لتسجيل الدين'
            : null,
      ),
      optionsViewBuilder: (context, onSelected, options) => Align(
        alignment: AlignmentDirectional.topStart,
        child: Material(
          elevation: 4,
          borderRadius: BorderRadius.circular(12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 240, maxWidth: 260),
            child: ListView(
              padding: EdgeInsets.zero,
              shrinkWrap: true,
              children: [
                for (final o in options)
                  ListTile(
                    leading: const Icon(Icons.local_shipping_outlined),
                    title: Text(o),
                    onTap: () => onSelected(o),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _lineRow(int i, _LineDraft l, TextInputType decimal) {
    final product = s.productById(l.productId);
    final available = s.stockOf(
      l.productId,
      warehouseId: _warehouseId,
      excludeInvoiceId: widget.existing?.id,
    );
    return Padding(
      key: ObjectKey(l),
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // السطر الأول: الصنف وحده في خانته.
          Row(
            children: [
              ProductThumb(
                product: product,
                onTap: product == null
                    ? null
                    : () => uploadProductImage(context, product),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: l.productId.isEmpty ? null : l.productId,
                  hint: const Text('اختر الصنف'),
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'الصنف ${i + 1}',
                    helperText: _isSale
                        ? 'المتاح: ${fmt.number(available)} ${product?.unit ?? ''}'
                        : null,
                  ),
                  items: [
                    for (final p in s.products)
                      DropdownMenuItem(
                        value: p.id,
                        child: Text(p.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() {
                    l.productId = v!;
                    // في البيع يكتب البائع السعر بنفسه.
                    if (!_isSale) l.price.text = _defaultPrice(v);
                  }),
                ),
              ),
              IconButton(
                tooltip: 'حذف السطر',
                icon: Icon(
                  Icons.remove_circle_outline,
                  color: Theme.of(context).colorScheme.error,
                ),
                onPressed: () {
                  setState(() => _lines.removeAt(i));
                  // التخلص من وحدات التحكم بعد إزالة حقولها من الشجرة.
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => l.dispose(),
                  );
                },
              ),
            ],
          ),
          const SizedBox(height: 8),
          // السطر الثاني: سعر الفرد والعدد والإجمالي وأزرار الخصم.
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _priceField(l, product),
              SizedBox(
                width: 130,
                child: TextFormField(
                  controller: l.qty,
                  decoration: InputDecoration(
                    labelText: 'العدد',
                    suffixText: product?.unit,
                  ),
                  keyboardType: decimal,
                  validator: numberValidator(min: 0.001),
                  onChanged: (_) => setState(() {}),
                ),
              ),
              SizedBox(
                width: 120,
                child: Text(
                  fmt.money(l.line(product?.unit ?? '').total),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              if (!l.showTare)
                TextButton.icon(
                  onPressed: () => setState(() => l.showTare = true),
                  icon: const Icon(Icons.inventory_2_outlined),
                  label: const Text('خصم وزن الكراتين'),
                ),
              if (!l.showBags)
                TextButton.icon(
                  onPressed: () => setState(() => l.showBags = true),
                  icon: const Icon(Icons.shopping_bag_outlined),
                  label: const Text('خصم الأكياس الزائدة'),
                ),
            ],
          ),
          if (l.showTare)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _tareBox(l, product?.unit ?? '', decimal),
            ),
          if (l.showBags)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _bagBox(l, product?.unit ?? '', decimal),
            ),
        ],
      ),
    );
  }

  /// خصم الأكياس الزائدة (اختياري): حجم الكيس الزائد × عدد الأكياس، ويُخصم من الكمية.
  Widget _bagBox(_LineDraft l, String unit, TextInputType decimal) {
    final (_, wUnit) = cartonWeightUnit(unit);
    final line = l.line(unit);
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF5EFE4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 150,
            child: TextFormField(
              controller: l.bagWeight,
              decoration: InputDecoration(
                labelText: 'حجم الكيس الزائد',
                suffixText: wUnit,
                filled: true,
                fillColor: Colors.white,
              ),
              keyboardType: decimal,
              validator: numberValidator(required: false),
              onChanged: (_) => setState(() {}),
            ),
          ),
          SizedBox(
            width: 120,
            child: TextFormField(
              controller: l.bags,
              decoration: const InputDecoration(
                labelText: 'عدد الأكياس',
                filled: true,
                fillColor: Colors.white,
              ),
              keyboardType: decimal,
              validator: numberValidator(required: false),
              onChanged: (_) => setState(() {}),
            ),
          ),
          IconButton(
            tooltip: 'إلغاء خصم الأكياس',
            icon: Icon(Icons.close, color: cs.error),
            onPressed: () => setState(() {
              l.showBags = false;
              l.bags.clear();
              l.bagWeight.clear();
            }),
          ),
          SizedBox(
            width: double.infinity,
            child: Text(
              line.hasBagTare
                  ? 'يُخصم ${fmt.number(line.bagTare)} $unit من الأكياس • الصافي '
                        '${fmt.number(line.netQty)} $unit'
                  : 'اكتب حجم الكيس الزائد وعدد الأكياس ليُخصم من الكمية',
              style: TextStyle(
                color: line.hasBagTare ? AppColors.brand : cs.onSurfaceVariant,
                fontWeight: line.hasBagTare ? FontWeight.bold : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// خصم وزن الكراتين من الكمية: عدد الكراتين × وزن الكرطون، والسعر على الصافي.
  Widget _tareBox(_LineDraft l, String unit, TextInputType decimal) {
    final (_, wUnit) = cartonWeightUnit(unit);
    final line = l.line(unit);
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF5EFE4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.gold.withValues(alpha: 0.6)),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 120,
            child: TextFormField(
              controller: l.cartons,
              decoration: const InputDecoration(
                labelText: 'عدد الكراتين',
                filled: true,
                fillColor: Colors.white,
              ),
              keyboardType: decimal,
              validator: numberValidator(required: false),
              onChanged: (_) => setState(() {}),
            ),
          ),
          SizedBox(
            width: 140,
            child: TextFormField(
              controller: l.cartonWeight,
              decoration: InputDecoration(
                labelText: 'وزن الكرطون',
                suffixText: wUnit,
                filled: true,
                fillColor: Colors.white,
              ),
              keyboardType: decimal,
              validator: numberValidator(required: false),
              onChanged: (_) => setState(() {}),
            ),
          ),
          IconButton(
            tooltip: 'إلغاء خصم الكراتين',
            icon: Icon(Icons.close, color: cs.error),
            onPressed: () => setState(() {
              l.showTare = false;
              l.cartons.clear();
              l.cartonWeight.clear();
            }),
          ),
          SizedBox(
            width: double.infinity,
            child: Text(
              line.hasTare
                  ? 'يُخصم ${fmt.number(line.tare)} $unit • الصافي '
                        '${fmt.number(line.netQty)} $unit'
                  : 'اكتب عدد الكراتين ووزن الكرطون ليُخصم من الكمية',
              style: TextStyle(
                color: line.hasTare ? AppColors.brand : cs.onSurfaceVariant,
                fontWeight: line.hasTare ? FontWeight.bold : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// سعر الفرد قابل للتعديل لكل عميل؛ تحته الفرق عن السعر المسجل للصنف،
  /// وتحذير إذا صار سعر البيع أقل من سعر الشراء.
  Widget _priceField(_LineDraft l, Product? product) {
    // في الشراء يُقارن السعر بالسعر الأصلي عند المورد إن كان مسجلاً.
    final ownPrice = product == null ? null : _supplier?.priceOf(product.id);
    final base = product == null
        ? null
        : (ownPrice ?? (_isSale ? product.salePrice : product.costPrice));
    final current = fmt.parseNumber(l.price.text);
    final diff = base == null || current == null ? 0.0 : current - base;
    final belowCost =
        _isSale &&
        product != null &&
        current != null &&
        current < product.costPrice;
    final (helper, color) = belowCost
        ? (
            'أقل من سعر الشراء (${fmt.number(product.costPrice)})',
            AppColors.expense.last,
          )
        : diff > 0
        ? (
            'زيادة ${fmt.number(diff)} عن ${fmt.number(base!)}',
            AppColors.income.last,
          )
        : diff < 0
        ? ('تخفيض ${fmt.number(-diff)} عن ${fmt.number(base!)}', AppColors.gold)
        : (
            base == null
                ? null
                : ownPrice != null
                ? 'السعر الأصلي عند المورد: ${fmt.number(ownPrice)}'
                : 'السعر المسجل',
            AppColors.brand,
          );
    return TextFormField(
      controller: l.price,
      decoration: InputDecoration(
        labelText: 'سعر الفرد',
        helperText: helper,
        helperMaxLines: 2,
        helperStyle: TextStyle(color: color, fontWeight: FontWeight.bold),
        suffixIcon: diff == 0
            ? null
            : IconButton(
                tooltip: 'إرجاع السعر المسجل',
                icon: const Icon(Icons.restart_alt, size: 20),
                onPressed: () =>
                    setState(() => l.price.text = fmt.number(base!)),
              ),
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      validator: numberValidator(),
      onChanged: (_) => setState(() {}),
    );
  }

  Widget _totalRow(
    String label,
    double value, {
    bool strong = false,
    Color? color,
  }) {
    final style = TextStyle(
      fontWeight: strong ? FontWeight.bold : null,
      fontSize: strong ? 18 : null,
      color: color,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: style)),
          Text(fmt.money(value), style: style),
        ],
      ),
    );
  }
}
