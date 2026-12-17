import 'dart:async';
import 'package:the_we_system/core/logging/log_swallowed_error.dart';
import 'package:the_we_system/core/network/api_exception.dart';
import 'package:the_we_system/features/sales/export/sales_template_workbook.dart';

import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'sales_statement_preview.dart';
import 'package:the_we_system/common/components/the_we_autocomplete_options.dart';
import 'package:the_we_system/common/components/mobile_navigation.dart';
import 'package:the_we_system/common/components/side_bar.dart';
import 'package:the_we_system/common/components/text_form_field.dart';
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
part 'sales_statement_dialog.dart';
part 'sales_ledger_data_table.dart';
part 'sales_ledger_formatters.dart';
part 'sales_statement_note_options.dart';
part 'sales_ledger_create_dialog.dart';
part 'sales_ledger_actions.dart';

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

  /// 분리한 확장에서 화면 상태를 바꿀 때 사용함
  void _update(VoidCallback change) => setState(change);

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
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
    }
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
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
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
}
