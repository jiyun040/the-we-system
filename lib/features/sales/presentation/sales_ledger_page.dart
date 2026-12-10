import 'package:the_we_system/core/network/api_exception.dart';
import 'package:the_we_system/features/sales/export/sales_template_workbook.dart';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'sales_statement_preview.dart';
import 'package:the_we_system/common/components/mobile_navigation.dart';
import 'package:the_we_system/common/components/side_bar.dart';
import 'package:the_we_system/common/components/the_we_data_table.dart';
import 'package:the_we_system/common/components/the_we_date_picker.dart';
import 'package:the_we_system/common/components/the_we_dropdown.dart';
import 'package:the_we_system/common/components/the_we_modal.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';
import 'package:the_we_system/common/components/the_we_snack_bar.dart';
import 'package:the_we_system/common/components/the_we_sub_page_scaffold.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/sales/data/sales_api_service.dart';
import 'package:the_we_system/features/sales/domain/sales_ledger_entry.dart';
import 'package:the_we_system/features/sales/domain/sales_ledger_order.dart';
import 'package:the_we_system/features/sales/domain/sales_ledger_card_metrics.dart';
import 'package:the_we_system/features/sales/domain/sales_statement_notes.dart';

part 'sales_ledger_archives.dart';
part 'sales_ledger_table.dart';
part 'sales_ledger_dialogs.dart';

class SalesLedgerPage extends ConsumerStatefulWidget {
  const SalesLedgerPage({super.key});

  @override
  ConsumerState<SalesLedgerPage> createState() => _SalesLedgerPageState();
}

class _SalesLedgerPageState extends ConsumerState<SalesLedgerPage> {
  final _search = TextEditingController();
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  String _status = '';
  String _accountingFilter = '';
  bool _overdueOnly = false;
  bool _loading = true;
  int _loadVersion = 0;
  String? _error;
  List<SalesLedgerEntry> _allItems = const [];
  List<SalesLedgerEntry> _items = const [];
  SalesLedgerSummary _summary = const SalesLedgerSummary(
    supplyAmount: 0,
    billCount: 0,
    unbilledCount: 0,
    unissuedInvoiceCount: 0,
    unpaidAmount: 0,
  );
  List<SalesLedgerArchive> _archives = const [];

  SalesApiService get _api => SalesApiService(ref.read(dioProvider));

  bool get _hasActiveLedgerFilter =>
      _search.text.trim().isNotEmpty ||
      _status.isNotEmpty ||
      _accountingFilter.isNotEmpty ||
      _overdueOnly;

  @override
  void initState() {
    super.initState();
    _load();
    _loadArchives();
  }

  Future<void> _loadArchives() async {
    try {
      final archives = await _api.fetchArchives();
      if (mounted) setState(() => _archives = archives);
    } catch (_) {}
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _applyFilters() {
    final query = _normalizeSearchText(_search.text);
    final matching = query.isEmpty
        ? _allItems
        : _allItems
              .where(
                (item) => [
                  item.projectName,
                  item.contractor,
                  item.partner,
                  item.note,
                ].any((value) => _normalizeSearchText(value).contains(query)),
              )
              .toList();
    final statusItems = _status.isEmpty
        ? matching
        : matching.where((item) => item.status == _status).toList();
    _items = _overdueOnly
        ? statusItems.where(_isOverdueUnpaid).toList()
        : _accountingFilter == 'unbilled'
        ? statusItems.where((item) => item.billingDate == null).toList()
        : _accountingFilter == 'unissued'
        ? statusItems
              .where(
                (item) => item.billingDate != null && item.invoiceDate == null,
              )
              .toList()
        : statusItems;
    _summary = SalesLedgerSummary.fromEntries(_items);
  }

  String _normalizeSearchText(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'\s+'), '');

  Future<void> _load() async {
    final version = ++_loadVersion;
    final month = _month;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _api.fetchLedger(month: month);
      final sorted = classifyAndSortLedger(
        result.items,
        const [],
        month: month,
      );
      if (!mounted || version != _loadVersion) return;
      setState(() {
        _allItems = sorted;
        _applyFilters();
        _loading = false;
      });
    } catch (_) {
      if (mounted && version == _loadVersion) {
        setState(() {
          _loading = false;
          _error = '매출관리대장을 불러오지 못했습니다.';
        });
      }
    }
  }

  Future<void> _changeMonth(int delta) async {
    final next = DateTime(_month.year, _month.month + delta);
    final thisYear = DateTime.now().year;
    if (next.year != thisYear) return;
    setState(() => _month = next);
    await _load();
  }

  Future<void> _edit(SalesLedgerEntry item) async {
    final changed = await showDialog<SalesLedgerEntry>(
      context: context,
      builder: (_) => LedgerEditDialog(
        item: item,
        onDelete: () async {
          final confirmed = await showDialog<bool>(
            context: context,
            builder: (context) => TheWeConfirmDialog(
              title: '매출관리대장을 삭제할까요?',
              message: '${item.projectName} 내역을 삭제합니다.',
              primaryLabel: '삭제',
              primaryColor: TheWeColor.danger,
              onPrimaryPressed: () => Navigator.pop(context, true),
              onSecondaryPressed: () => Navigator.pop(context, false),
            ),
          );
          if (confirmed != true) return;
          await _api.deleteEntry(item.id);
          if (mounted) Navigator.pop(context);
          if (mounted) {
            setState(() {
              _allItems = _allItems
                  .where((entry) => entry.id != item.id)
                  .toList();
              _applyFilters();
            });
          }
        },
      ),
    );
    if (changed == null) return;
    try {
      final usageDatesChanged =
          item.startDate != changed.startDate ||
          item.endDate != changed.endDate;
      final saved = await _api.updateEntry(
        changed,
        includeUsageDates: usageDatesChanged,
      );
      await _syncSiteDates(item, changed);
      if (!mounted) return;
      setState(() {
        _allItems = _allItems.map((entry) {
          if (entry.id == saved.id) return saved;
          if (entry.projectName == item.projectName) {
            return entry.copyWith(
              billingDate: changed.billingDate,
              clearBillingDate: changed.billingDate == null,
              invoiceDate: changed.invoiceDate,
              clearInvoiceDate: changed.invoiceDate == null,
            );
          }
          return entry;
        }).toList();
        _applyFilters();
      });
    } catch (error) {
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: userFacingErrorMessage(
            error,
            fallback: '저장하지 못했습니다. 다시 시도해 주세요.',
          ),
          type: TheWeSnackBarType.error,
        );
      }
    }
  }

  Future<void> _create() async {
    final data = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _LedgerCreateDialog(
        contractors: _allItems
            .map((e) => e.contractor)
            .where((e) => e.trim().isNotEmpty)
            .toSet()
            .toList(),
        partners: _allItems
            .map((e) => e.partner)
            .where((e) => e.trim().isNotEmpty)
            .toSet()
            .toList(),
      ),
    );
    if (data == null) return;
    try {
      final created = await _api.createEntry({
        ...data,
        'month': '${_month.year}-${_month.month.toString().padLeft(2, '0')}',
      });
      if (!mounted) return;
      setState(() {
        _allItems = [..._allItems, created];
        _applyFilters();
      });
    } catch (error) {
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: userFacingErrorMessage(error, fallback: '추가하지 못했습니다.'),
          type: TheWeSnackBarType.error,
        );
      }
    }
  }

  Future<void> _saveInlineDate(SalesLedgerEntry item) async {
    try {
      final original = _allItems
          .where((entry) => entry.id == item.id)
          .firstOrNull;
      final saved = await _api.updateEntry(item, includeUsageDates: false);
      if (original != null) await _syncSiteDates(original, item);
      if (!mounted) return;
      setState(() {
        _allItems = _allItems.map((entry) {
          if (entry.id == saved.id) return saved;
          if (original != null && entry.projectName == original.projectName) {
            return entry.copyWith(
              billingDate: item.billingDate,
              clearBillingDate: item.billingDate == null,
              invoiceDate: item.invoiceDate,
              clearInvoiceDate: item.invoiceDate == null,
            );
          }
          return entry;
        }).toList();
        _applyFilters();
      });
    } catch (error) {
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: userFacingErrorMessage(
            error,
            fallback: '날짜를 저장하지 못했습니다. 다시 시도해 주세요.',
          ),
          type: TheWeSnackBarType.error,
        );
      }
    }
  }

  Future<void> _syncSiteDates(
    SalesLedgerEntry original,
    SalesLedgerEntry changed,
  ) async {
    for (final entry in siteDateUpdates(_allItems, original, changed)) {
      await _api.updateEntry(entry, includeUsageDates: false);
    }
  }

  Future<void> _showStatement(SalesLedgerEntry entry) async {
    try {
      final initialStart =
          entry.effectiveStartDate ?? DateTime(_month.year, _month.month, 1);
      final initialEnd =
          entry.endDate ?? DateTime(_month.year, _month.month + 1, 0);
      final start = await showTheWeDatePicker(
        context,
        initialDate: initialStart,
        firstDate: DateTime(DateTime.now().year - 5),
        lastDate: DateTime.now(),
        title: '청구기간 시작일',
      );
      if (start == null || !mounted) return;
      final end = await showTheWeDatePicker(
        context,
        initialDate: initialEnd.isBefore(start) ? start : initialEnd,
        firstDate: start,
        lastDate: DateTime.now(),
        title: '청구기간 종료일',
      );
      if (end == null || !mounted) return;
      final statement = await _api.fetchStatement(
        entry.projectName,
        _month,
        startDate: start,
        endDate: end,
      );
      if (!mounted) return;
      final shortSite = statement.items.any((item) {
        final days = statementUsageDays(item);
        return days != null && days < 30;
      });
      final noteOptions = shortSite
          ? await showDialog<Set<String>>(
              context: context,
              barrierDismissible: false,
              builder: (_) => const _StatementNoteOptionsDialog(),
            )
          : const <String>{'negotiation'};
      if (!mounted || (shortSite && noteOptions == null)) return;
      final selected = SalesStatement(
        projectName: statement.projectName,
        items: statement.items,
        noteOptions: noteOptions ?? const {},
        billingType: '일대',
      );
      await showDialog<void>(
        context: context,
        builder: (_) => _StatementDialog(statement: selected, month: _month),
      );
    } catch (_) {
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: '내역서를 생성하지 못했습니다.',
          type: TheWeSnackBarType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = ref
        .watch(approvalDashboardControllerProvider)
        .asData
        ?.value;
    final sideBar = dashboard == null
        ? null
        : SideBar(
            frequentForms: dashboard.dashboard.frequentForms,
            pendingDocument: dashboard.dashboard.pendingCount,
            receiveDocument: dashboard.dashboard.receivedCount,
            openPendingDocument: dashboard.dashboard.referenceCount,
            scheduledDocument: dashboard.dashboard.scheduledCount,
          );
    final page = _LedgerContent(
      month: _month,
      loading: _loading,
      error: _error,
      items: _items,
      summary: _summary,
      search: _search,
      selectedStatus: _status,
      accountingFilter: _accountingFilter,
      overdueOnly: _overdueOnly,
      onSearch: () => setState(_applyFilters),
      onStatus: (value) {
        setState(() {
          _status = value;
          _overdueOnly = false;
          _accountingFilter = '';
          _applyFilters();
        });
      },
      onOverdueChanged: (value) {
        setState(() {
          _overdueOnly = value;
          if (value) _status = '';
          if (value) _accountingFilter = '';
          _applyFilters();
        });
      },
      onAccountingFilter: (value) {
        setState(() {
          _accountingFilter = value;
          _overdueOnly = false;
          _applyFilters();
        });
      },
      onPrevious: () => _changeMonth(-1),
      onNext: () => _changeMonth(1),
      onPickMonth: _pickMonth,
      onExport: _exportExcel,
      onExportYear: _exportYearlyArchive,
      archives: _archives,
      onDownloadArchive: (archive) async {
        final bytes = await _api.downloadArchive(archive.year);
        await FileSaver.instance.saveFile(
          name: '매출관리대장_${archive.year}년_연간보관',
          bytes: bytes,
          fileExtension: 'xlsx',
          mimeType: MimeType.microsoftExcel,
        );
      },
      onOpenArchives: () => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => _SalesLedgerArchivesPage(api: _api)),
      ),
      onEdit: _edit,
      onDateEdit: _saveInlineDate,
      onStatement: _showStatement,
      onCreate: _create,
    );
    return PopScope<void>(
      canPop: !_hasActiveLedgerFilter,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || !_hasActiveLedgerFilter) return;
        setState(() {
          _search.clear();
          _status = '';
          _accountingFilter = '';
          _overdueOnly = false;
          _applyFilters();
        });
      },
      child: Scaffold(
        backgroundColor: TheWeColor.white,
        appBar: MediaQuery.sizeOf(context).width < 520
            ? const MobileNavigationAppBar()
            : null,
        drawer: MediaQuery.sizeOf(context).width < 520
            ? const MobileNavigationDrawer()
            : null,
        body: MediaQuery.sizeOf(context).width < 520 || sideBar == null
            ? page
            : Row(
                children: [
                  sideBar,
                  const SideBarDivider(),
                  Expanded(child: page),
                ],
              ),
      ),
    );
  }

  Future<void> _pickMonth() async {
    final currentSelectedMonth = _month.month;
    final month = await showDialog<int>(
      context: context,
      builder: (dialogContext) => TheWeModalSurface(
        width: 360,
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TheWeModalHeader(
              title: '조회할 월 선택',
              onClose: () => Navigator.pop(dialogContext),
            ),
            const SizedBox(height: 20),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.4,
              ),
              itemCount: 12,
              itemBuilder: (context, index) {
                final m = index + 1;
                final isSelected = m == currentSelectedMonth;
                return InkWell(
                  onTap: () => Navigator.pop(dialogContext, m),
                  borderRadius: BorderRadius.circular(10),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? TheWeColor.blue300
                          : TheWeColor.blue100.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? TheWeColor.blue300
                            : Colors.transparent,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '$m월',
                      style: TheWeTextStyle.subtitle.copyWith(
                        color: isSelected
                            ? TheWeColor.white
                            : TheWeColor.black900,
                        fontWeight: isSelected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
    if (month == null) return;
    setState(() => _month = DateTime(DateTime.now().year, month));
    await _load();
  }

  Future<void> _exportYearlyArchive() async {
    try {
      final year = DateTime.now().year;
      final monthly = <int, List<SalesLedgerEntry>>{};
      for (var month = 1; month <= 12; month++) {
        final response = await _api.fetchLedger(month: DateTime(year, month));
        monthly[month] = classifyAndSortLedger(
          response.items,
          month == 1
              ? const []
              : (monthly[month - 1] ?? const <SalesLedgerEntry>[]),
          month: DateTime(year, month),
        );
      }
      final bytes = await annualLedgerTemplateXlsx(monthly, year);
      await _api.uploadArchive(
        year: year,
        bytes: bytes,
        filename: '매출관리대장_$year년_연간보관.xlsx',
      );
      await _loadArchives();
      if (mounted) {
        showTheWeSnackBar(context, message: '$year년 매출관리대장을 보관했습니다.');
      }
    } catch (error) {
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: userFacingErrorMessage(
            error,
            fallback: '연간 매출관리대장을 보관하지 못했습니다.',
          ),
          type: TheWeSnackBarType.error,
        );
      }
    }
  }

  Future<void> _exportExcel() async {
    await FileSaver.instance.saveFile(
      name: '매출관리대장_${_month.year}${_month.month.toString().padLeft(2, '0')}',
      bytes: await ledgerTemplateXlsx(_items, _month),
      fileExtension: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }
}

class _StatementNoteOptionsDialog extends StatefulWidget {
  const _StatementNoteOptionsDialog({this.initial = const {}});

  final Set<String> initial;

  @override
  State<_StatementNoteOptionsDialog> createState() =>
      _StatementNoteOptionsDialogState();
}

class _StatementNoteOptionsDialogState
    extends State<_StatementNoteOptionsDialog> {
  late final Set<String> selected = {...widget.initial};

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: TheWeModalSurface(
      width: 520,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TheWeModalHeader(
            title: '내역서 비고 선택',
            onClose: () => Navigator.pop(context),
          ),
          const SizedBox(height: 12),
          for (final option in const [
            ('shortRental', statementShortRentalNote),
            ('shortMonth', statementShortMonthNote),
            ('negotiation', '※ 현장 여건으로 네고된 사항입니다.'),
          ])
            CheckboxListTile(
              value: selected.contains(option.$1),
              title: Text(option.$2),
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (value) => setState(
                () => value == true
                    ? selected.add(option.$1)
                    : selected.remove(option.$1),
              ),
            ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, selected),
              child: const Text('확인'),
            ),
          ),
        ],
      ),
    ),
  );
}

bool _isOverdueUnpaid(SalesLedgerEntry item) {
  final billing = item.billingDate;
  return billing != null &&
      item.depositDate == null &&
      DateTime.now().difference(billing).inDays > 60;
}

String _issuerType(SalesLedgerEntry item) => item.invoiceIssuerType;

Widget _editAmountRow(String label, String value, {bool bold = false}) =>
    Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: bold ? TheWeTextStyle.subtitle : TheWeTextStyle.body,
            ),
          ),
          Text(
            value,
            style: bold ? TheWeTextStyle.subtitle : TheWeTextStyle.body,
          ),
        ],
      ),
    );

String _mergeNote(String note, String adjustmentReason) {
  final base = note.trim();
  final reason = adjustmentReason.trim();
  if (reason.isEmpty) return base;
  if (base.isEmpty) return reason;
  if (base.contains(reason)) return base;
  return '$base ($reason)';
}

String _date(DateTime? value) =>
    value == null ? '-' : DateFormat('yyyy.MM.dd').format(value);

String _shortDate(DateTime? value) =>
    value == null ? '-' : DateFormat('MM.dd').format(value);

String _money(num value) => NumberFormat('#,###').format(value);

final _currencyInputFormatter = TextInputFormatter.withFunction((
  oldValue,
  newValue,
) {
  final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return const TextEditingValue();
  final formatted = _money(int.tryParse(digits) ?? 0);
  return TextEditingValue(
    text: formatted,
    selection: TextSelection.collapsed(offset: formatted.length),
  );
});

String _duration(DateTime? start, DateTime? end) {
  if (start == null) return "-";
  final days = (end ?? DateTime.now()).difference(start).inDays + 1;
  if (days <= 31) return '$days일';
  return '${days ~/ 31}개월 ${days % 31}일';
}
