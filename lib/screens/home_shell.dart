import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/cloud.dart';
import '../data/synced_storage.dart';
import '../state/app_state.dart';
import '../theme/app_colors.dart';
import '../utils/format.dart' as fmt;
import '../widgets/brand.dart';
import '../widgets/shell_nav.dart';
import 'dashboard_screen.dart';
import 'debts_screen.dart';
import 'inventory_screen.dart';
import 'invoices_screen.dart';
import 'partners_screen.dart';
import 'profits_screen.dart';
import 'sales_log_screen.dart';
import 'settings_screen.dart';
import 'transactions_screen.dart';
import 'workers_screen.dart';

class _Dest {
  final String label;
  final IconData icon;
  final Widget page;
  const _Dest(this.label, this.icon, this.page);
}

/// تبويبات شريط التنقل السفلي على الهاتف، مع أيقوناتها بالترتيب.
const _phoneTabs = [
  ShellPage.home,
  ShellPage.inventory,
  ShellPage.invoices,
  ShellPage.debts,
];
const _phoneIcons = [
  Icons.home_outlined,
  Icons.inventory_2_outlined,
  Icons.description_outlined,
  Icons.account_balance_wallet_outlined,
];

/// بنفس ترتيب أرقام [ShellPage].
const _dests = [
  _Dest('الرئيسية', Icons.home_outlined, DashboardScreen()),
  _Dest('سجل المبيعات', Icons.point_of_sale_outlined, SalesLogScreen()),
  _Dest('الشركاء', Icons.handshake_outlined, PartnersScreen()),
  _Dest('العمال', Icons.badge_outlined, WorkersScreen()),
  _Dest('المخزون', Icons.inventory_2_outlined, InventoryScreen()),
  _Dest('الفواتير', Icons.description_outlined, InvoicesScreen()),
  _Dest('الديون', Icons.account_balance_wallet_outlined, DebtsScreen()),
  _Dest('المعاملات', Icons.receipt_long_outlined, TransactionsScreen()),
  _Dest('التقارير والأرباح', Icons.bar_chart, ProfitsScreen()),
  _Dest('الإعدادات', Icons.settings_outlined, SettingsScreen()),
];

/// اسم الصفحة في القائمة؛ المخزون يحمل الاسم الذي اختاره المدير.
String _label(BuildContext context, int i) => i == ShellPage.inventory
    ? context.select<AppState, String>((s) => s.company.inventoryLabel)
    : _dests[i].label;

/// خلفية بيضاء بحواف دائرية وظل خفيف لعناصر الشريط العلوي.
BoxDecoration _panel(BuildContext context) {
  final cs = Theme.of(context).colorScheme;
  final dark = Theme.of(context).brightness == Brightness.dark;
  return BoxDecoration(
    color: dark ? cs.surfaceContainer : Colors.white,
    borderRadius: BorderRadius.circular(16),
    boxShadow: const [
      BoxShadow(color: Color(0x0F000000), blurRadius: 12, offset: Offset(0, 4)),
    ],
  );
}

/// الهيكل الرئيسي: قائمة جانبية وشريط علوي على الشاشات العريضة،
/// ودرج (Drawer) على الجوال.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  void _go(int i) => setState(() => _index = i);

  @override
  Widget build(BuildContext context) {
    if (isStockWorker) return const _StockWorkerShell();
    final width = MediaQuery.sizeOf(context).width;
    final page = ShellNav(go: _go, child: _dests[_index].page);

    if (width >= 900) {
      return Scaffold(
        body: Row(
          children: [
            // أول عنصر في الصف يكون يميناً بالعربية: القائمة تبدأ من اليمين.
            _Sidebar(index: _index, onSelect: _go),
            Expanded(
              child: Column(
                children: [
                  _TopBar(onNavigate: _go),
                  Expanded(child: page),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_label(context, _index)),
        foregroundColor: Colors.white,
        flexibleSpace: Container(
          decoration: const BoxDecoration(color: AppColors.navBackground),
        ),
        actions: [
          IconButton(
            tooltip: 'بحث',
            icon: const Icon(Icons.search),
            onPressed: () => _openSearch(context, '', _go),
          ),
          const SyncIndicator(light: true),
          _Bell(onNavigate: _go, light: true),
          if (cloudSignOut != null)
            IconButton(
              tooltip: 'تسجيل الخروج',
              icon: const Icon(Icons.logout),
              onPressed: () => cloudSignOut?.call(),
            ),
          const SizedBox(width: 8),
        ],
      ),
      drawer: Drawer(
        width: 280,
        backgroundColor: AppColors.navBackground,
        child: Builder(
          builder: (context) => _Sidebar(
            index: _index,
            onSelect: (i) {
              _go(i);
              Navigator.pop(context);
            },
          ),
        ),
      ),
      body: page,
      // شريط أسفل للتنقل السريع، والمزيد يفتح القائمة الكاملة.
      bottomNavigationBar: Builder(
        builder: (bar) {
          final i = _phoneTabs.indexOf(_index);
          return NavigationBarTheme(
            data: NavigationBarThemeData(
              backgroundColor: AppColors.navBackground,
              indicatorColor: const Color(0x33F2B33D),
              iconTheme: WidgetStateProperty.resolveWith(
                (st) => IconThemeData(
                  color: st.contains(WidgetState.selected)
                      ? AppColors.gold
                      : AppColors.navMuted,
                ),
              ),
              labelTextStyle: WidgetStateProperty.resolveWith(
                (st) => TextStyle(
                  fontSize: 12,
                  fontWeight: st.contains(WidgetState.selected)
                      ? FontWeight.bold
                      : FontWeight.normal,
                  color: st.contains(WidgetState.selected)
                      ? AppColors.gold
                      : AppColors.navMuted,
                ),
              ),
            ),
            child: NavigationBar(
              selectedIndex: i < 0 ? _phoneTabs.length : i,
              onDestinationSelected: (n) {
                if (n == _phoneTabs.length) {
                  Scaffold.of(bar).openDrawer();
                } else {
                  _go(_phoneTabs[n]);
                }
              },
              destinations: [
                for (final (n, tab) in _phoneTabs.indexed)
                  NavigationDestination(
                    icon: Icon(_phoneIcons[n]),
                    label: _label(bar, tab),
                  ),
                const NavigationDestination(
                  icon: Icon(Icons.more_horiz),
                  label: 'المزيد',
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// حساب عامل المخزون: صفحة المخزون وحدها بدون القائمة والصفحات الأخرى.
class _StockWorkerShell extends StatelessWidget {
  const _StockWorkerShell();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_label(context, ShellPage.inventory)),
      foregroundColor: Colors.white,
      flexibleSpace: Container(
        decoration: const BoxDecoration(color: AppColors.navBackground),
      ),
      actions: [
        Center(
          child: Text(
            cloudLogin?.username ?? '',
            style: const TextStyle(color: Colors.white70),
          ),
        ),
        const SizedBox(width: 8),
        const SyncIndicator(light: true),
        IconButton(
          tooltip: 'تسجيل الخروج',
          icon: const Icon(Icons.logout),
          onPressed: () => cloudSignOut?.call(),
        ),
        const SizedBox(width: 8),
      ],
    ),
    body: ShellNav(go: (_) {}, child: const InventoryScreen()),
  );
}

/// القائمة الجانبية الخضراء: الشعار والصفحات.
class _Sidebar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;
  const _Sidebar({required this.index, required this.onSelect});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 270,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF0B1F3A), Color(0xFF13294D), Color(0xFF0B1F3A)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, c) {
            // على الشاشات القصيرة (مثل MacBook Air) نصغّر الشعار والأزرار
            // حتى تظهر كل الصفحات دون تمرير.
            final compact = c.maxHeight < 960;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    compact ? 12 : 26,
                    16,
                    compact ? 10 : 26,
                  ),
                  child: Center(
                    child: FittedBox(
                      child: BrandLogo(
                        onDark: true,
                        size: compact ? 38 : 52,
                        showRest: false,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final (i, d) in _dests.indexed)
                        _NavItem(
                          dest: d,
                          label: _label(context, i),
                          selected: i == index,
                          compact: compact,
                          onTap: () => onSelect(i),
                        ),
                    ],
                  ),
                ),
                SizedBox(height: compact ? 8 : 16),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final _Dest dest;
  final String label;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;
  const _NavItem({
    required this.dest,
    required this.label,
    required this.selected,
    this.compact = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 2 : 4),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Ink(
            padding: EdgeInsets.symmetric(
              horizontal: 20,
              vertical: compact ? 10 : 15,
            ),
            decoration: selected
                ? BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: const LinearGradient(
                      colors: [Color(0xFFB07A12), Color(0xFFF2B33D)],
                      begin: AlignmentDirectional.centerStart,
                      end: AlignmentDirectional.centerEnd,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x40000000),
                        blurRadius: 10,
                        offset: Offset(0, 4),
                      ),
                    ],
                  )
                : null,
            child: Row(
              children: [
                Icon(dest.icon, color: Colors.white, size: compact ? 23 : 26),
                const SizedBox(width: 18),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 16 : 17,
                      fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// قيمة عنصر «تسجيل الخروج» في قائمة المستخدم.
const _logout = -1;

/// أيقونة حالة الحفظ في قاعدة البيانات؛ لا تظهر عند الحفظ على الجهاز فقط.
class SyncIndicator extends StatelessWidget {
  final bool light;
  const SyncIndicator({super.key, this.light = false});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<SyncStatus?>(
    valueListenable: cloudSync,
    builder: (context, status, _) {
      if (status == null) return const SizedBox.shrink();
      final (icon, color) = switch (status) {
        SyncStatus.synced => (Icons.cloud_done_outlined, AppColors.income.last),
        SyncStatus.syncing => (Icons.cloud_upload_outlined, AppColors.gold),
        SyncStatus.offline => (
          Icons.cloud_off_outlined,
          AppColors.expense.last,
        ),
      };
      return Tooltip(
        message: status.label,
        child: Icon(
          icon,
          color: light && status == SyncStatus.synced ? Colors.white : color,
          size: 28,
        ),
      );
    },
  );
}

/// الشريط العلوي: المستخدم، التنبيهات، والبحث العام.
class _TopBar extends StatefulWidget {
  final ValueChanged<int> onNavigate;
  const _TopBar({required this.onNavigate});

  @override
  State<_TopBar> createState() => _TopBarState();
}

class _TopBarState extends State<_TopBar> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final user = context.select<AppState, (String, String)>(
      (s) => (s.company.ownerName, s.company.ownerRole),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
      child: Row(
        children: [
          PopupMenuButton<int>(
            tooltip: 'الحساب',
            position: PopupMenuPosition.under,
            onSelected: (v) =>
                v == _logout ? cloudSignOut?.call() : widget.onNavigate(v),
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: ShellPage.settings,
                child: Row(
                  children: [
                    Icon(Icons.settings_outlined),
                    SizedBox(width: 10),
                    Text('الإعدادات وبيانات المستخدم'),
                  ],
                ),
              ),
              if (cloudSignOut != null)
                const PopupMenuItem(
                  value: _logout,
                  child: Row(
                    children: [
                      Icon(Icons.logout),
                      SizedBox(width: 10),
                      Text('تسجيل الخروج'),
                    ],
                  ),
                ),
            ],
            child: Container(
              height: 64,
              padding: const EdgeInsetsDirectional.fromSTEB(10, 8, 16, 8),
              decoration: _panel(context),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: const Color(0xFFF5EFE4),
                    child: Icon(Icons.person, color: cs.onSurface, size: 28),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user.$1,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        user.$2,
                        style: TextStyle(
                          color: cs.onSurfaceVariant,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 18),
                  const Icon(Icons.keyboard_arrow_down),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          _Bell(onNavigate: widget.onNavigate),
          const SizedBox(width: 14),
          const SyncIndicator(),
          const Spacer(),
          Flexible(
            flex: 3,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 540),
              child: DecoratedBox(
                decoration: _panel(context),
                child: TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onSubmitted: (q) =>
                      _openSearch(context, q, widget.onNavigate),
                  decoration: const InputDecoration(
                    hintText: 'بحث عن منتج، عميل، فاتورة ...',
                    suffixIcon: Icon(Icons.search, size: 26),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 20,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// تنبيه في قائمة الجرس: نص والصفحة التي يفتحها.
typedef _Alert = ({IconData icon, Color color, String text, int page});

List<_Alert> _alerts(AppState s) {
  final now = DateTime.now();
  return [
    for (final p in s.lowStockProducts)
      (
        icon: Icons.warning_amber_rounded,
        color: AppColors.expense.last,
        text: 'قارب على النفاد: ${p.name} (${fmt.number(s.stockOf(p.id))})',
        page: ShellPage.inventory,
      ),
    for (final d in s.debts)
      if (d.isOverdue(now))
        (
          icon: Icons.schedule,
          color: AppColors.loss.last,
          text: 'دين متأخر: ${d.personName} (${fmt.money(d.remaining)})',
          page: ShellPage.debts,
        ),
  ];
}

/// جرس التنبيهات مع عددها؛ كل تنبيه يفتح صفحته.
class _Bell extends StatelessWidget {
  final ValueChanged<int> onNavigate;

  /// على شريط التطبيق الأخضر في الجوال.
  final bool light;
  const _Bell({required this.onNavigate, this.light = false});

  @override
  Widget build(BuildContext context) {
    final alerts = _alerts(context.watch<AppState>());
    final icon = Badge(
      isLabelVisible: alerts.isNotEmpty,
      smallSize: 10,
      backgroundColor: AppColors.expense.first,
      child: Icon(
        Icons.notifications_none,
        size: 28,
        color: light ? Colors.white : null,
      ),
    );
    return PopupMenuButton<int>(
      tooltip: alerts.isEmpty ? 'التنبيهات' : 'التنبيهات (${alerts.length})',
      position: PopupMenuPosition.under,
      onSelected: onNavigate,
      constraints: const BoxConstraints(maxWidth: 380),
      itemBuilder: (_) => alerts.isEmpty
          ? [
              const PopupMenuItem(
                enabled: false,
                child: Text('لا توجد تنبيهات'),
              ),
            ]
          : [
              for (final a in alerts)
                PopupMenuItem(
                  value: a.page,
                  child: Row(
                    children: [
                      Icon(a.icon, color: a.color, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text(a.text)),
                    ],
                  ),
                ),
            ],
      child: light
          ? Padding(padding: const EdgeInsets.all(8), child: icon)
          : Container(
              width: 58,
              height: 58,
              decoration: _panel(context),
              child: Center(child: icon),
            ),
    );
  }
}

/// نتيجة بحث عام.
typedef _Hit = ({
  IconData icon,
  String title,
  String subtitle,
  VoidCallback open,
});

/// يبحث في الفواتير والأصناف والشركاء والعمال والديون.
Future<void> _openSearch(
  BuildContext context,
  String initial,
  ValueChanged<int> onNavigate,
) {
  final s = context.read<AppState>();
  final controller = TextEditingController(text: initial);

  List<_Hit> find(String raw, BuildContext dialog) {
    final q = raw.trim().toLowerCase();
    if (q.isEmpty) return const [];
    bool has(Iterable<String> xs) => xs.any((x) => x.toLowerCase().contains(q));
    void go(int page) {
      Navigator.pop(dialog);
      onNavigate(page);
    }

    return [
      for (final i in s.invoices)
        if (has([
          i.number,
          i.partyName,
          i.partyPhone,
          for (final l in i.lines) s.productById(l.productId)?.name ?? '',
        ]))
          (
            icon: Icons.description_outlined,
            title: '${i.type.label} ${i.number}',
            subtitle:
                '${i.partyName.isEmpty ? '-' : i.partyName} • '
                '${fmt.date(i.date)} • ${fmt.money(i.total)}',
            open: () {
              Navigator.pop(dialog);
              openInvoicePdf(context, i);
            },
          ),
      for (final p in s.products)
        if (has([p.name, p.code]))
          (
            icon: Icons.category_outlined,
            title: p.name,
            subtitle: 'صنف • المتوفر: ${fmt.number(s.stockOf(p.id))}',
            open: () => go(ShellPage.inventory),
          ),
      for (final p in s.partners)
        if (has([p.name]))
          (
            icon: Icons.handshake_outlined,
            title: p.name,
            subtitle: 'شريك',
            open: () => go(ShellPage.partners),
          ),
      for (final w in s.workers)
        if (has([w.name]))
          (
            icon: Icons.engineering_outlined,
            title: w.name,
            subtitle: 'عامل',
            open: () => go(ShellPage.workers),
          ),
      for (final d in s.debts)
        if (has([d.personName]))
          (
            icon: Icons.account_balance_wallet_outlined,
            title: d.personName,
            subtitle: 'دين • المتبقي: ${fmt.money(d.remaining)}',
            open: () => go(ShellPage.debts),
          ),
    ];
  }

  return showDialog<void>(
    context: context,
    builder: (dialog) => StatefulBuilder(
      builder: (dialog, setState) {
        final hits = find(controller.text, dialog);
        return AlertDialog(
          title: TextField(
            controller: controller,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'ابحث عن فاتورة أو منتج أو عميل ...',
              prefixIcon: Icon(Icons.search),
            ),
          ),
          content: SizedBox(
            width: 520,
            height: 380,
            child: controller.text.trim().isEmpty
                ? const Center(child: Text('اكتب كلمة للبحث'))
                : hits.isEmpty
                ? const Center(child: Text('لا توجد نتائج'))
                : ListView(
                    children: [
                      for (final h in hits)
                        ListTile(
                          leading: Icon(h.icon, color: AppColors.brand),
                          title: Text(h.title),
                          subtitle: Text(h.subtitle),
                          onTap: h.open,
                        ),
                    ],
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('إغلاق'),
            ),
          ],
        );
      },
    ),
  );
}
