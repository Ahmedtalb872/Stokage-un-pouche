import 'package:flutter_test/flutter_test.dart';
import 'package:alfakhama/data/storage.dart';
import 'package:alfakhama/models/inventory.dart';
import 'package:alfakhama/models/debt.dart';
import 'package:alfakhama/models/invoice.dart';
import 'package:alfakhama/models/supplier.dart';
import 'package:alfakhama/pdf/invoice_pdf.dart';
import 'package:alfakhama/state/app_state.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppState s;
  final d = DateTime(2026, 3, 10);

  setUp(() async {
    s = AppState(MemoryStorage());
    await s.load();
    await s.saveWarehouse(const Warehouse(id: 'w', name: 'Main'));
    await s.saveProduct(
      const Product(id: 'a', name: 'A', costPrice: 10, salePrice: 20),
    );
    await s.saveProduct(
      const Product(id: 'b', name: 'B', costPrice: 5, salePrice: 8),
    );
    await s.saveMove(
      StockMove(
        id: 'open',
        type: MoveType.stockIn,
        productId: 'a',
        warehouseId: 'w',
        qty: 50,
        date: d,
      ),
    );
  });

  Invoice sale(
    String id,
    List<InvoiceLine> lines, {
    double discount = 0,
    String? txId,
  }) => Invoice(
    id: id,
    type: InvoiceType.sale,
    number: s.invoiceById(id)?.number ?? s.nextInvoiceNumber(InvoiceType.sale),
    date: d,
    partyName: 'Client',
    warehouseId: 'w',
    lines: lines,
    discount: discount,
    txId: txId ?? s.invoiceById(id)?.txId,
  );

  test('total is the subtotal minus discount, with no tax', () {
    final inv = sale('x', const [
      InvoiceLine(productId: 'a', qty: 10, unitPrice: 20),
    ], discount: 100);
    expect(inv.subtotal, 200);
    expect(inv.total, 100);
    // فواتير قديمة محفوظة بضريبة تُقرأ بدونها.
    final old = Invoice.fromJson({...inv.toJson(), 'taxPercent': 16});
    expect(old.total, 100);
  });

  test('sale invoice moves stock and records income', () async {
    await s.saveInvoice(
      sale('i1', const [InvoiceLine(productId: 'a', qty: 10, unitPrice: 20)]),
    );
    final inv = s.invoiceById('i1')!;
    expect(inv.number, 'S-0001');
    expect(s.stockOf('a'), 40);
    expect(s.totalIncome(), 200);
    expect(s.isLinkedTransaction(inv.txId!), isTrue);
    expect(s.nextInvoiceNumber(InvoiceType.sale), 'S-0002');
    expect(s.nextInvoiceNumber(InvoiceType.purchase), 'P-0001');
  });

  test('a purchase registers its supplier and tracks what we owe', () async {
    final buy = Invoice(
      id: 'p1',
      type: InvoiceType.purchase,
      number: s.nextInvoiceNumber(InvoiceType.purchase),
      date: d,
      partyName: ' Ali  Dates ',
      partyPhone: '222',
      warehouseId: 'w',
      lines: const [InvoiceLine(productId: 'a', qty: 10, unitPrice: 10)],
      debt: 40,
    );
    await s.saveInvoice(buy);
    expect(s.suppliers.single.name, 'Ali  Dates');
    expect(s.suppliers.single.phone, '222');
    final sup = s.suppliers.single;
    expect(s.purchasesFrom(sup).length, 1);
    expect(s.purchasedFrom(sup), 100);
    expect(s.owedTo(sup), 40);
    // الاسم نفسه بمسافات مختلفة لا يُضاف مرة أخرى.
    await s.saveInvoice(
      Invoice.fromJson({
        ...buy.toJson(),
        'id': 'p2',
        'number': s.nextInvoiceNumber(InvoiceType.purchase),
        'partyName': 'ali dates',
        'debt': 0,
      }),
    );
    expect(s.suppliers.length, 1);
    expect(s.purchasedFrom(sup), 200);
    await expectLater(
      s.saveSupplier(const Supplier(id: 'x', name: 'ALI DATES')),
      throwsStateError,
    );
    await s.deleteSupplier(sup.id);
    expect(s.suppliers, isEmpty);
  });

  test('a supplier advance is spent on his purchase invoice', () async {
    await s.saveSupplier(
      const Supplier(id: 'sup', name: 'Ali', prices: {'a': 7}),
    );
    final before = s.transactions.fold<double>(0, (t, x) => t + x.amount);
    await s.addSupplierAdvance(
      'sup',
      SupplierAdvance(id: 'adv', date: d, amount: 50),
    );
    expect(s.supplierAdvanceBalance(s.supplierById('sup')!), 50);

    // المورد له سعر أصلي 7، فتكون الفاتورة 10 × 7 = 70، منها 50 مدفوعة مقدماً.
    final buy = Invoice(
      id: 'pb',
      type: InvoiceType.purchase,
      number: s.nextInvoiceNumber(InvoiceType.purchase),
      date: d,
      partyName: 'Ali',
      warehouseId: 'w',
      lines: const [InvoiceLine(productId: 'a', qty: 10, unitPrice: 7)],
      prepaid: 60,
    );
    await expectLater(s.saveInvoice(buy), throwsStateError);

    await s.saveInvoice(Invoice.fromJson({...buy.toJson(), 'prepaid': 50.0}));
    expect(s.supplierAdvanceBalance(s.supplierById('sup')!), 0);
    final after = s.transactions.fold<double>(0, (t, x) => t + x.amount);
    // الدفعة المقدمة 50 + ما بقي من الفاتورة 20 = 70 بالضبط، لا مرتين.
    expect(after - before, 70);
  });

  test('carton weight is deducted from the billed quantity', () async {
    // 20 كيلو قائم، 4 كراتين × نصف كيلو = 2 كيلو تُخصم، فالصافي 18.
    await s.saveInvoice(
      sale('t1', const [
        InvoiceLine(
          productId: 'a',
          qty: 20,
          unitPrice: 20,
          cartons: 4,
          cartonWeight: 0.5,
        ),
      ]),
    );
    final l = s.invoiceById('t1')!.lines.single;
    expect(l.tare, 2);
    expect(l.netQty, 18);
    expect(l.cartons, 4);
    expect(s.invoiceById('t1')!.total, 360);
    // المخزون يخرج منه الوزن القائم.
    expect(s.stockOf('a'), 30);
    expect(s.totalIncome(), 360);
    expect(cartonWeightUnit('طن'), (1000.0, 'كغ'));
  });

  test('editing an invoice replaces its moves and transaction', () async {
    await s.saveInvoice(
      sale('i1', const [InvoiceLine(productId: 'a', qty: 40, unitPrice: 20)]),
    );
    // 50 متاح أصلاً؛ تعديل الفاتورة إلى 50 مسموح لأن كميتها القديمة تُستثنى.
    await s.saveInvoice(
      sale('i1', const [InvoiceLine(productId: 'a', qty: 50, unitPrice: 20)]),
    );
    expect(s.stockOf('a'), 0);
    expect(s.invoices.length, 1);
    expect(s.transactions.length, 1);
    expect(s.totalIncome(), 1000);
  });

  test('allows selling beyond stock but rejects empty invoices', () async {
    expect(() => s.saveInvoice(sale('i2', const [])), throwsStateError);
    expect(s.invoices, isEmpty);
    // البيع مسموح حتى لو تجاوز المخزون، فيصبح الرصيد سالباً.
    await s.saveInvoice(
      sale('i1', const [
        InvoiceLine(productId: 'a', qty: 30, unitPrice: 20),
        InvoiceLine(productId: 'a', qty: 30, unitPrice: 20),
      ]),
    );
    expect(s.stockOf('a'), -10);
  });

  test('purchase invoice adds stock; delete reverses it', () async {
    await s.saveInvoice(
      Invoice(
        id: 'p1',
        type: InvoiceType.purchase,
        number: s.nextInvoiceNumber(InvoiceType.purchase),
        date: d,
        warehouseId: 'w',
        lines: const [InvoiceLine(productId: 'b', qty: 100, unitPrice: 5)],
      ),
    );
    expect(s.stockOf('b'), 100);
    expect(s.totalExpenses(), 500);

    await s.deleteInvoice('p1');
    expect(s.stockOf('b'), 0);
    expect(s.totalExpenses(), 0);
    expect(s.moves.where((m) => m.invoiceId != null), isEmpty);
  });

  test('cannot delete a purchase whose stock was already sold', () async {
    await s.saveInvoice(
      Invoice(
        id: 'p1',
        type: InvoiceType.purchase,
        number: 'P-0001',
        date: d,
        warehouseId: 'w',
        lines: const [InvoiceLine(productId: 'b', qty: 10, unitPrice: 5)],
      ),
    );
    await s.saveInvoice(
      sale('s1', const [InvoiceLine(productId: 'b', qty: 6, unitPrice: 8)]),
    );
    expect(() => s.deleteInvoice('p1'), throwsStateError);
    expect(s.stockOf('b'), 4);
  });

  test('invoice debt creates, updates and removes a linked debt', () async {
    const lines = [InvoiceLine(productId: 'a', qty: 5, unitPrice: 20)];
    Invoice withDebt(double debt) =>
        Invoice.fromJson({...sale('i1', lines).toJson(), 'debt': debt});

    await s.saveInvoice(withDebt(60));
    final d = s.debtForInvoice('i1')!;
    expect(d.amount, 60);
    expect(d.direction, DebtDirection.theyOwe);
    expect(d.personName, 'Client');
    expect(d.note, contains(s.invoiceById('i1')!.number));

    // تعديل الفاتورة يحدّث الدين نفسه ويُبقي تسديداته.
    await s.addDebtPayment(d.id, DebtPayment(amount: 10, date: d.date));
    await s.saveInvoice(withDebt(40));
    final updated = s.debtForInvoice('i1')!;
    expect((updated.id, updated.amount, updated.paid), (d.id, 40, 10));

    // لا يقل الدين عمّا سُدِّد، ولا يزيد عن الإجمالي.
    expect(() => s.saveInvoice(withDebt(5)), throwsStateError);
    expect(() => s.saveInvoice(withDebt(101)), throwsStateError);
    // مبلغه لا يُعدَّل ولا يُحذف من شاشة الديون.
    expect(
      () => s.saveDebt(
        Debt(
          id: d.id,
          direction: d.direction,
          personName: 'X',
          amount: 99,
          date: d.date,
          payments: updated.payments,
          invoiceId: 'i1',
        ),
      ),
      throwsStateError,
    );
    expect(() => s.deleteDebt(d.id), throwsStateError);

    // حذف الفاتورة يحذف دينها.
    await s.deleteInvoice('i1');
    expect(s.debtForInvoice('i1'), isNull);
    expect(s.debts, isEmpty);
  });

  test('paying an invoice in full removes its debt', () async {
    const lines = [InvoiceLine(productId: 'a', qty: 1, unitPrice: 20)];
    await s.saveInvoice(
      Invoice.fromJson({...sale('i2', lines).toJson(), 'debt': 20}),
    );
    expect(s.debtForInvoice('i2'), isNotNull);
    await s.saveInvoice(sale('i2', lines));
    expect(s.debtForInvoice('i2'), isNull);
  });

  test('old demo company data is replaced', () {
    final c = CompanyInfo.fromJson({
      'name': 'مؤسسة الفخامة لمواد البناء',
      'phone': '0500000000',
      'address': 'الرياض - المنطقة الصناعية',
    });
    expect(c.name, 'الفخامة للتجارة العامة');
    expect(c.address, 'انواكشوط - تفرغ زينة');
    expect(c.phone, '');
  });

  test('the company phone replaces an old one once, then stays editable', () {
    final old = CompanyInfo.fromJson({'name': 'X', 'phone': '45 25 00 00'});
    expect(old.phone, CompanyInfo.defaultPhone);
    final edited = CompanyInfo.fromJson({
      ...old.toJson(),
      'phone': '22 11 00 99',
    });
    expect(edited.phone, '22 11 00 99');
    final cleared = CompanyInfo.fromJson({...old.toJson(), 'phone': ''});
    expect(cleared.phone, '');
  });

  test('saved invoices with tax are brought in line on load', () async {
    final storage = MemoryStorage();
    final a = AppState(storage);
    await a.load();
    await a.saveWarehouse(const Warehouse(id: 'w', name: 'Main'));
    await a.saveProduct(const Product(id: 'a', name: 'A'));
    await a.saveMove(
      StockMove(
        id: 'open',
        type: MoveType.stockIn,
        productId: 'a',
        warehouseId: 'w',
        qty: 10,
        date: d,
      ),
    );
    const lines = [InvoiceLine(productId: 'a', qty: 1, unitPrice: 100)];
    await a.saveInvoice(
      Invoice(
        id: 'i',
        type: InvoiceType.sale,
        number: 'S-0001',
        date: d,
        partyName: 'C',
        warehouseId: 'w',
        lines: lines,
        debt: 100,
      ),
    );
    // كما حفظتها نسخة سابقة: ضريبة 16% ومعاملة ودين بالإجمالي القديم 116.
    storage.data['invoices'] = [
      {...storage.data['invoices']!.single, 'taxPercent': 16, 'debt': 116},
    ];
    storage.data['transactions'] = [
      {...storage.data['transactions']!.single, 'amount': 116},
    ];
    storage.data['debts'] = [
      {...storage.data['debts']!.single, 'amount': 116},
    ];

    final b = AppState(storage);
    await b.load();
    expect(b.invoiceById('i')!.total, 100);
    expect(b.invoiceById('i')!.debt, 100);
    expect(b.totalIncome(), 100);
    expect(b.debtForInvoice('i')!.amount, 100);
  });

  test('builds an Arabic invoice PDF', () async {
    await s.saveCompany(const CompanyInfo(name: 'شركة'));
    await s.saveInvoice(
      sale('i1', const [InvoiceLine(productId: 'a', qty: 3, unitPrice: 20)]),
    );
    final bytes = await buildInvoicePdf(
      invoice: s.invoiceById('i1')!,
      company: s.company,
      productOf: s.productById,
      warehouseName: 'Main',
    );
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(5000));
  });

  test('invoice PDF builds in Arabic, French and English', () async {
    await s.saveInvoice(
      sale('i1', const [InvoiceLine(productId: 'a', qty: 3, unitPrice: 20)]),
    );
    for (final lang in InvoiceLanguage.values) {
      final bytes = await buildInvoicePdf(
        invoice: s.invoiceById('i1')!,
        company: s.company,
        productOf: s.productById,
        warehouseName: 'المخزن',
        language: lang,
      );
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-', reason: lang.name);
    }
    expect(InvoiceLanguage.fr.strings.money(1500), '1,500 MRU');
    expect(InvoiceLanguage.ar.strings.title(InvoiceType.sale), 'فاتورة مبيعات');
    expect(InvoiceLanguage.en.strings.party(InvoiceType.purchase), 'Supplier');
  });

  test('company info persists', () async {
    await s.saveCompany(const CompanyInfo(name: 'X'));
    final storage = MemoryStorage();
    final a = AppState(storage);
    await a.saveCompany(const CompanyInfo(name: 'Y', phone: '1'));
    final b = AppState(storage);
    await b.load();
    expect(b.company.name, 'Y');
    expect(b.company.phone, '1');
  });

  test('company name and address default to the client', () {
    const fresh = CompanyInfo();
    expect(fresh.name, 'الفخامة للتجارة العامة');
    expect(fresh.address, 'انواكشوط - تفرغ زينة');
    // البيانات التجريبية القديمة تأخذ اسم المؤسسة وعنوانها.
    final old = CompanyInfo.fromJson({
      'name': 'مؤسسة الفخامة لمواد البناء',
      'address': 'نواكشوط - تفرغ زينة',
    });
    expect(old.name, CompanyInfo.defaultName);
    expect(old.address, CompanyInfo.defaultAddress);
    // ما يكتبه المستخدم بنفسه يبقى كما هو.
    final own = CompanyInfo.fromJson({'name': 'X', 'address': ''});
    expect((own.name, own.address), ('X', ''));
  });

  test('payment accounts default, persist and can be changed', () async {
    // البيانات المحفوظة قبل إضافة الحسابات تأخذ الحسابات الافتراضية.
    final old = CompanyInfo.fromJson({'name': 'Z'});
    expect(old.paymentAccounts.map((a) => a.number), ['32171517', '42171517']);

    final storage = MemoryStorage();
    final a = AppState(storage);
    await a.saveCompany(
      const CompanyInfo(
        name: 'Y',
        paymentAccounts: [PaymentAccount('Bankily', '22000000')],
      ),
    );
    final b = AppState(storage);
    await b.load();
    expect(b.company.paymentAccounts.single.name, 'Bankily');
    expect(b.company.paymentAccounts.single.number, '22000000');

    // قائمة فارغة تبقى فارغة (لا تعود الافتراضية).
    await b.saveCompany(const CompanyInfo(name: 'Y', paymentAccounts: []));
    final c = AppState(storage);
    await c.load();
    expect(c.company.paymentAccounts, isEmpty);
  });
}
