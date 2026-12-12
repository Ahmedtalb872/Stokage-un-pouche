import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'common.dart';

/// جدول بيانات داخل بطاقة برأس أخضر وصفوف متناوبة وأزرار ملونة لكل صف.
/// على الشاشات الضيقة (الهاتف) يتحول كل صف إلى بطاقة بعناوين واضحة،
/// وإن مُرِّر [onRowTap] فالنقر على البطاقة يفتح تفاصيلها.
class DataTableCard<T> extends StatelessWidget {
  final List<String> columns;
  final List<T> items;
  final List<Widget> Function(T item) cells;
  final void Function(T item)? onEdit;
  final void Function(T item)? onDelete;
  final List<Widget> Function(T item)? extraActions;
  final void Function(T item)? onRowTap;
  final String emptyMessage;

  const DataTableCard({
    super.key,
    required this.columns,
    required this.items,
    required this.cells,
    this.onEdit,
    this.onDelete,
    this.extraActions,
    this.onRowTap,
    this.emptyMessage = 'لا توجد بيانات بعد',
  });

  /// أقل عرض تُعرض فيه الجداول كجدول؛ ما دونه يُعرض كبطاقات.
  static const _tableMinWidth = 600.0;

  static const _head = TextStyle(
    color: Colors.white,
    fontWeight: FontWeight.bold,
  );

  bool get _hasActions =>
      onEdit != null || onDelete != null || extraActions != null;

  /// أزرار الإجراءات لصف واحد.
  List<Widget> _actions(T item) => [
    ...?extraActions?.call(item),
    if (onEdit != null)
      TableAction(
        tooltip: 'تعديل',
        icon: Icons.edit_outlined,
        color: const Color(0xFF274C86),
        onTap: () => onEdit!(item),
      ),
    if (onDelete != null)
      TableAction(
        tooltip: 'حذف',
        icon: Icons.delete_outline,
        color: AppColors.expense.last,
        onTap: () => onDelete!(item),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Card(child: EmptyState(message: emptyMessage));
    }
    return LayoutBuilder(
      builder: (context, c) {
        if (c.maxWidth < _tableMinWidth) {
          return Column(
            children: [for (final item in items) _itemCard(context, item)],
          );
        }
        return _table(context, c.maxWidth);
      },
    );
  }

  /// الصف كبطاقة: العنوان أولاً، ثم كل خانة بعنوانها، ثم الإجراءات.
  Widget _itemCard(BuildContext context, T item) {
    final muted = Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
    final rendered = cells(item);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onRowTap == null ? null : () => onRowTap!(item),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, cell) in rendered.indexed)
                if (i == 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: cell,
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 118,
                          child: Text(
                            i < columns.length ? columns[i] : '',
                            style: muted,
                          ),
                        ),
                        Expanded(child: cell),
                      ],
                    ),
                  ),
              if (_hasActions) ...[
                const Divider(height: 16),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: Wrap(children: _actions(item)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _table(BuildContext context, double width) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final cs = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: width),
          child: DataTable(
            headingRowColor: const WidgetStatePropertyAll(AppColors.brand),
            headingRowHeight: 54,
            dataRowMinHeight: 52,
            dataRowMaxHeight: 64,
            columnSpacing: 28,
            columns: [
              for (final col in columns)
                DataColumn(label: Text(col, style: _head)),
              if (_hasActions)
                const DataColumn(label: Text('إجراءات', style: _head)),
            ],
            rows: [
              for (final (n, item) in items.indexed)
                DataRow(
                  color: WidgetStatePropertyAll(
                    n.isOdd
                        ? (dark
                              ? cs.surfaceContainerHigh
                              : const Color(0xFFFAF7F1))
                        : null,
                  ),
                  cells: [
                    for (final cell in cells(item)) DataCell(cell),
                    if (_hasActions)
                      DataCell(
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: _actions(item),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// زر إجراء صغير بخلفية ملونة خفيفة داخل صفوف الجداول.
class TableAction extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;
  const TableAction({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.color,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsetsDirectional.only(end: 6),
    child: Material(
      color: color.withValues(alpha: onTap == null ? 0.04 : 0.1),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 40,
            height: 36,
            child: Icon(
              icon,
              color: onTap == null ? color.withValues(alpha: 0.35) : color,
              size: 20,
            ),
          ),
        ),
      ),
    ),
  );
}
