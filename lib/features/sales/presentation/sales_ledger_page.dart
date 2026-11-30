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
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/sales/data/sales_api_service.dart';
import 'package:the_we_system/features/sales/domain/sales_ledger_entry.dart';
import 'package:the_we_system/features/sales/domain/sales_ledger_order.dart';
import 'package:the_we_system/features/sales/domain/sales_ledger_card_metrics.dart';
import 'package:the_we_system/features/sales/domain/sales_statement_notes.dart';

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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              userFacingErrorMessage(
                error,
                fallback: '저장하지 못했습니다. 다시 시도해 주세요.',
              ),
            ),
          ),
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
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              userFacingErrorMessage(error, fallback: '추가하지 못했습니다.'),
            ),
          ),
        );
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
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              userFacingErrorMessage(
                error,
                fallback: '날짜를 저장하지 못했습니다. 다시 시도해 주세요.',
              ),
            ),
          ),
        );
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
      if (shortSite && noteOptions == null) return;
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
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('내역서를 생성하지 못했습니다.')));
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

class _SalesLedgerArchivesPage extends StatefulWidget {
  const _SalesLedgerArchivesPage({required this.api});

  final SalesApiService api;

  @override
  State<_SalesLedgerArchivesPage> createState() =>
      _SalesLedgerArchivesPageState();
}

class _SalesLedgerArchivesPageState extends State<_SalesLedgerArchivesPage> {
  List<SalesLedgerArchive> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await widget.api.fetchArchives();
    if (mounted) setState(() => _items = items);
  }

  Future<void> _rename(SalesLedgerArchive item) async {
    final controller = TextEditingController(
      text: item.name.replaceAll(RegExp(r'\.xlsx$'), ''),
    );
    final name = await showDialog<String>(
      context: context,
      builder: (context) => TheWeModalSurface(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TheWeModalHeader(
              title: '파일 이름 수정',
              onClose: () => Navigator.pop(context),
            ),
            const SizedBox(height: 18),
            TextField(controller: controller, autofocus: true),
            const SizedBox(height: 18),
            TheWeModalActions(
              primaryLabel: '저장',
              secondaryLabel: '취소',
              onPrimaryPressed: () => Navigator.pop(context, controller.text),
              onSecondaryPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    await widget.api.renameArchive(item.year, name.trim());
    await _load();
  }

  Future<void> _download(SalesLedgerArchive item) async {
    final bytes = await widget.api.downloadArchive(item.year);
    await FileSaver.instance.saveFile(
      name: item.name.replaceAll(RegExp(r'\.xlsx$'), ''),
      bytes: bytes,
      fileExtension: 'xlsx',
      mimeType: MimeType.microsoftExcel,
    );
  }

  Future<void> _delete(SalesLedgerArchive item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => TheWeConfirmDialog(
        title: '보관 파일을 삭제할까요?',
        message: '${item.year}년 매출관리대장이 삭제됩니다.',
        primaryLabel: '삭제',
        primaryColor: TheWeColor.danger,
        onPrimaryPressed: () => Navigator.pop(context, true),
        onSecondaryPressed: () => Navigator.pop(context, false),
      ),
    );
    if (confirmed != true) return;
    await widget.api.deleteArchive(item.year);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final isPhone = MediaQuery.sizeOf(context).width < 520;
    return Scaffold(
      backgroundColor: TheWeColor.white,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(isPhone ? 18 : 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: '뒤로가기',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      size: 18,
                      color: TheWeColor.black900,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '보관된 연간 매출관리대장',
                      style:
                          (isPhone
                                  ? TheWeTextStyle.title
                                  : TheWeTextStyle.pageTitle)
                              .copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.only(left: 56),
                child: Text(
                  '해당 리스트 클릭 시 파일이 다운로드되며, 파일명 수정이 가능합니다.',
                  style: TheWeTextStyle.caption.copyWith(
                    color: TheWeColor.black500,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Expanded(
                child: _items.isEmpty
                    ? Center(
                        child: Text(
                          '보관된 연간 매출관리대장이 없습니다.',
                          style: TheWeTextStyle.body.copyWith(
                            color: TheWeColor.black500,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _items.length,
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Card(
                              color: TheWeColor.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                                side: BorderSide(
                                  color: TheWeColor.black300.withValues(
                                    alpha: 0.35,
                                  ),
                                ),
                              ),
                              child: ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 6,
                                ),
                                leading: const Icon(
                                  Icons.description_outlined,
                                  color: TheWeColor.green,
                                ),
                                title: Text(
                                  '${item.year}년 매출관리대장',
                                  style: TheWeTextStyle.body.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      item.name,
                                      style: TheWeTextStyle.caption,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '보관일 ${_formatArchiveDate(item.updatedAt)}',
                                      style: TheWeTextStyle.caption.copyWith(
                                        fontSize: 11,
                                        color: TheWeColor.black500,
                                      ),
                                    ),
                                  ],
                                ),
                                onTap: () => _download(item),
                                trailing: Wrap(
                                  children: [
                                    IconButton(
                                      tooltip: '파일 이름 수정',
                                      icon: const Icon(Icons.edit_outlined),
                                      onPressed: () => _rename(item),
                                    ),
                                    IconButton(
                                      tooltip: '삭제',
                                      color: TheWeColor.danger,
                                      icon: const Icon(Icons.delete_outline),
                                      onPressed: () => _delete(item),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _formatArchiveDate(DateTime value) {
  final local = value.toLocal();
  String twoDigits(int number) => number.toString().padLeft(2, '0');
  return '${local.year}.${twoDigits(local.month)}.${twoDigits(local.day)} '
      '${twoDigits(local.hour)}:${twoDigits(local.minute)}';
}

class _LedgerContent extends StatelessWidget {
  const _LedgerContent({
    required this.month,
    required this.loading,
    required this.error,
    required this.items,
    required this.summary,
    required this.search,
    required this.selectedStatus,
    required this.accountingFilter,
    required this.overdueOnly,
    required this.onSearch,
    required this.onStatus,
    required this.onOverdueChanged,
    required this.onAccountingFilter,
    required this.onPrevious,
    required this.onNext,
    required this.onPickMonth,
    required this.onExport,
    required this.onExportYear,
    required this.archives,
    required this.onDownloadArchive,
    required this.onOpenArchives,
    required this.onEdit,
    required this.onDateEdit,
    required this.onStatement,
    required this.onCreate,
  });

  final DateTime month;
  final bool loading;
  final String? error;
  final List<SalesLedgerEntry> items;
  final SalesLedgerSummary summary;
  final TextEditingController search;
  final String selectedStatus;
  final String accountingFilter;
  final bool overdueOnly;
  final VoidCallback onSearch;
  final ValueChanged<String> onStatus;
  final ValueChanged<bool> onOverdueChanged;
  final ValueChanged<String> onAccountingFilter;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final VoidCallback onPickMonth;
  final VoidCallback onExport;
  final VoidCallback onExportYear;
  final List<SalesLedgerArchive> archives;
  final Future<void> Function(SalesLedgerArchive) onDownloadArchive;
  final VoidCallback onOpenArchives;
  final ValueChanged<SalesLedgerEntry> onEdit;
  final Future<void> Function(SalesLedgerEntry) onDateEdit;
  final ValueChanged<SalesLedgerEntry> onStatement;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 760;
    final content = <Widget>[
      Text(
        '매출관리대장',
        style: (compact ? TheWeTextStyle.title : TheWeTextStyle.pageTitle)
            .copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 6),
      Text(
        'PDAM DB에서 현장·호기 정보를 자동 반영합니다. 행을 눌러 청구, 계산서, 입금과 금액을 수정할 수 있으며, 공사명을 눌러 내역서를 확인할 수 있습니다.',
        style: TheWeTextStyle.caption.copyWith(color: TheWeColor.black500),
      ),
      const SizedBox(height: 22),
      ...[
        OutlinedButton.icon(
          onPressed: onOpenArchives,
          icon: const Icon(Icons.folder_open),
          label: const Text('보관된 연간 매출관리대장 열기'),
        ),
        const SizedBox(height: 16),
      ],
      _SummaryCards(summary: summary, items: items, month: month),
      const SizedBox(height: 20),
      if (compact) ...[
        _searchField(fullWidth: true),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: _statusChips()),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: _accountingChips()),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: _navigationControls(),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(
            onPressed: onCreate,
            icon: const Icon(Icons.add, size: 18),
            label: const Text('매출관리대장 추가'),
          ),
        ),
      ] else ...[
        Row(
          children: [
            _searchField(fullWidth: false),
            const Spacer(),
            ..._navigationControls(),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [..._statusChips(), ..._accountingChips()],
              ),
            ),
            const SizedBox(width: 16),
            OutlinedButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('매출관리대장 추가'),
            ),
          ],
        ),
      ],
      const SizedBox(height: 16),
    ];
    Widget table() => loading
        ? const Center(child: CircularProgressIndicator())
        : error != null
        ? Center(child: Text(error!))
        : _LedgerTable(
            month: month,
            items: items,
            onEdit: onEdit,
            onDateEdit: onDateEdit,
            onStatement: onStatement,
          );
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.all(compact ? 18 : 28),
        child: compact
            ? LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ...content,
                      SizedBox(height: constraints.maxHeight, child: table()),
                    ],
                  ),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ...content,
                  Expanded(child: table()),
                ],
              ),
      ),
    );
  }

  Widget _searchField({required bool fullWidth}) => SizedBox(
    width: fullWidth ? double.infinity : 300,
    child: TextField(
      controller: search,
      onSubmitted: (_) => onSearch(),
      decoration: const InputDecoration(
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        hintText: '공사명, 시공사, 협력사, 비고 검색',
        prefixIcon: Icon(Icons.search),
      ),
    ),
  );

  List<Widget> _statusChips() => [
    for (final status in const ['', '신규', '진행', '종료'])
      ChoiceChip(
        label: Text(status.isEmpty ? '전체' : status),
        selected:
            !overdueOnly &&
            accountingFilter.isEmpty &&
            selectedStatus == status,
        onSelected: (_) => onStatus(status),
      ),
    ChoiceChip(
      label: const Text('60일 초과 미입금 현장'),
      selected: overdueOnly,
      onSelected: onOverdueChanged,
    ),
  ];

  List<Widget> _accountingChips() => [
    ChoiceChip(
      label: const Text('청구 미완료'),
      selected: accountingFilter == 'unbilled',
      onSelected: (_) =>
          onAccountingFilter(accountingFilter == 'unbilled' ? '' : 'unbilled'),
    ),
    ChoiceChip(
      label: const Text('계산서 미발급'),
      selected: accountingFilter == 'unissued',
      onSelected: (_) =>
          onAccountingFilter(accountingFilter == 'unissued' ? '' : 'unissued'),
    ),
  ];

  List<Widget> _navigationControls() => [
    OutlinedButton.icon(
      onPressed: onExport,
      icon: const Icon(Icons.download_outlined, size: 18),
      label: const Text('엑셀 내보내기'),
    ),
    OutlinedButton.icon(
      onPressed: onExportYear,
      icon: const Icon(Icons.archive_outlined, size: 18),
      label: const Text('올해 연간 보관'),
    ),
    IconButton(
      onPressed: onPrevious,
      icon: const Icon(Icons.chevron_left),
      tooltip: '이전 달',
    ),
    TextButton(
      onPressed: onPickMonth,
      child: Text(
        '${month.year}년 ${month.month}월',
        style: TheWeTextStyle.section,
      ),
    ),
    IconButton(
      onPressed: onNext,
      icon: const Icon(Icons.chevron_right),
      tooltip: '다음 달',
    ),
  ];

  List<Widget> _toolbarChildren() => [
    _searchField(fullWidth: false),
    const SizedBox(width: 8),
    Flexible(
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [..._statusChips(), ..._accountingChips()],
      ),
    ),
    const Spacer(),
    for (final control in _navigationControls()) ...[
      control,
      const SizedBox(width: 8),
    ],
  ];
}

class _SummaryCards extends StatelessWidget {
  const _SummaryCards({
    required this.summary,
    required this.items,
    required this.month,
  });

  final SalesLedgerSummary summary;
  final List<SalesLedgerEntry> items;
  final DateTime month;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final metrics = SalesLedgerCardMetrics.fromEntries(items, month);
      final cards = [
        ('공급가 합계', _money(summary.supplyAmount), 'VAT 별도', TheWeColor.black900),
        (
          '청구 건수',
          '${summary.billCount}건',
          '현장 ${metrics.billedSiteCount}곳',
          TheWeColor.black900,
        ),
        (
          '미청구',
          '${summary.unbilledCount}건',
          '예상 ${_money(metrics.estimatedUnbilledAmount)}',
          const Color(0xFFE06A00),
        ),
        (
          '계산서 미발행',
          '${summary.unissuedInvoiceCount}건',
          '청구 완료 건 중',
          const Color(0xFFE06A00),
        ),
        (
          '미입금 (VAT 포함)',
          _money((summary.unpaidAmount * 1.1).round()),
          '현장 ${metrics.unpaidSiteCount}곳',
          TheWeColor.danger,
        ),
      ];
      return Container(
        decoration: BoxDecoration(
          border: Border.all(color: TheWeColor.blue100),
          borderRadius: BorderRadius.circular(14),
        ),
        child: constraints.maxWidth < 600
            ? Column(
                children: [
                  for (var index = 0; index < cards.length; index += 2)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _summaryCard(cards[index])),
                        Expanded(
                          child: index + 1 < cards.length
                              ? _summaryCard(cards[index + 1])
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                ],
              )
            : Row(
                children: cards
                    .map(
                      (card) => Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 4,
                          ),
                          alignment: Alignment.center,
                          child: Column(
                            children: [
                              Text(
                                card.$1,
                                style: TheWeTextStyle.hintText.copyWith(
                                  color: TheWeColor.black500,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                card.$2,
                                style: TheWeTextStyle.subtitle.copyWith(
                                  color: card.$4,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                card.$3,
                                style: TheWeTextStyle.hintText.copyWith(
                                  color: TheWeColor.black500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
      );
    },
  );

  Widget _summaryCard((String, String, String, Color) card) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
    child: Column(
      children: [
        Text(
          card.$1,
          textAlign: TextAlign.center,
          style: TheWeTextStyle.hintText.copyWith(color: TheWeColor.black500),
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            card.$2,
            style: TheWeTextStyle.subtitle.copyWith(color: card.$4),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          card.$3,
          textAlign: TextAlign.center,
          style: TheWeTextStyle.hintText.copyWith(color: TheWeColor.black500),
        ),
      ],
    ),
  );
}

class _LedgerTable extends StatefulWidget {
  const _LedgerTable({
    required this.month,
    required this.items,
    required this.onEdit,
    required this.onDateEdit,
    required this.onStatement,
  });

  final List<SalesLedgerEntry> items;
  final DateTime month;
  final ValueChanged<SalesLedgerEntry> onEdit;
  final Future<void> Function(SalesLedgerEntry) onDateEdit;
  final ValueChanged<SalesLedgerEntry> onStatement;

  @override
  State<_LedgerTable> createState() => _LedgerTableState();
}

class _LedgerTableState extends State<_LedgerTable> {
  String? _editing;

  List<SalesLedgerEntry> get items => widget.items;
  DateTime get month => widget.month;
  ValueChanged<SalesLedgerEntry> get onEdit => widget.onEdit;
  ValueChanged<SalesLedgerEntry> get onStatement => widget.onStatement;

  @override
  Widget build(BuildContext context) => TheWeDataTable(
    headers: const [
      '번호',
      '공사명',
      '시공사',
      '협력사',
      '호기',
      '사용일',
      '일수',
      '청구',
      '계산서',
      '입금',
      '공급가',
      '회차',
      '상태',
      '비고',
      '분류',
    ],
    minWidth: 1580,
    columnFlexes: const [
      .65,
      2.25,
      1.15,
      1.2,
      .85,
      1.25,
      .95,
      1.2,
      1.2,
      1.2,
      1.15,
      .85,
      .8,
      1.7,
      .7,
    ],
    rows: [
      for (var index = 0; index < items.length; index++)
        _row(context, index, items[index]),
    ],
    rowColors: List.filled(items.length, Colors.white),
    cellColors: [
      for (final item in items)
        [
          for (var col = 0; col < 15; col++)
            ((col == 7 && item.billingDate == null) ||
                    (col == 8 && item.invoiceDate == null) ||
                    (col == 9 && item.depositDate == null))
                ? TheWeColor.danger.withValues(alpha: .12)
                : (((col == 2 && _issuerType(item) == '시공사') ||
                          (col == 3 && _issuerType(item) == '협력사'))
                      ? Colors.green.withValues(alpha: .10)
                      : null),
        ],
    ],
    onRowTaps: [for (final item in items) () => onEdit(item)],
  );

  List<Widget> _row(BuildContext context, int index, SalesLedgerEntry item) => [
    _cell('${index + 1}', maxLines: 1, fitToWidth: true),
    Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: () => onStatement(item),
        child: Text(
          item.projectName,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TheWeTextStyle.caption.copyWith(
            color: TheWeColor.blue300,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    ),
    _cell(item.contractor),
    _cell(item.partner),
    _cell(item.elevator, maxLines: 1),
    _cell(
      '${_date(item.effectiveStartDate)}\n~ ${item.endDate == null ? '진행 중' : _date(item.endDate!)}',
    ),
    _cell(
      _duration(item.effectiveStartDate, item.endDate),
      maxLines: 1,
      fitToWidth: true,
    ),
    _dateCell(item, 'billing', item.billingDate),
    _dateCell(item, 'invoice', item.invoiceDate),
    _dateCell(item, 'deposit', item.depositDate),
    _cell(_money(item.supplyAmount), maxLines: 1, fitToWidth: true),
    _cell('${item.installment}회차', maxLines: 1),
    _StatusPill(status: item.status),
    _cell(item.note, left: true),
    _cell(item.category.isEmpty ? '-' : item.category),
  ];

  Widget _dateCell(SalesLedgerEntry item, String kind, DateTime? value) {
    final key = '${item.id}:$kind';
    if (_editing != key) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _editing = key),
        child: _cell(_shortDate(value)),
      );
    }
    final controller = TextEditingController(
      text: value == null ? '' : _shortDate(value),
    );
    SalesLedgerEntry? pending;
    var saved = false;
    Future<void> save() async {
      if (saved) return;
      saved = true;
      if (pending != null) await widget.onDateEdit(pending!);
      if (mounted) setState(() => _editing = null);
    }

    return TextField(
      controller: controller,
      autofocus: true,
      textAlign: TextAlign.center,
      keyboardType: TextInputType.number,
      decoration: const InputDecoration(
        isDense: true,
        hintText: 'MMDD',
        border: InputBorder.none,
      ),
      onChanged: (raw) {
        final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.length != 4) return;
        final parsed = DateTime.tryParse(
          '${month.year}-${digits.substring(0, 2)}-${digits.substring(2)}',
        );
        if (parsed == null ||
            parsed.month != int.parse(digits.substring(0, 2)) ||
            parsed.day != int.parse(digits.substring(2))) {
          pending = null;
          return;
        }
        controller.value = TextEditingValue(
          text: _shortDate(parsed),
          selection: const TextSelection.collapsed(offset: 5),
        );
        final changed = item.copyWith(
          billingDate: kind == 'billing' ? parsed : item.billingDate,
          invoiceDate: kind == 'invoice' ? parsed : item.invoiceDate,
          depositDate: kind == 'deposit' ? parsed : item.depositDate,
        );
        pending = changed == item ? null : changed;
      },
      onSubmitted: (_) => save(),
      onTapOutside: (_) => save(),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      '종료' => TheWeColor.danger,
      '진행' => TheWeColor.green,
      _ => TheWeColor.blue300,
    };
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .14),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          status,
          style: TheWeTextStyle.hintText.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }
}

class LedgerEditDialog extends StatefulWidget {
  const LedgerEditDialog({required this.item, this.onDelete});

  final SalesLedgerEntry item;
  final Future<void> Function()? onDelete;

  @override
  State<LedgerEditDialog> createState() => LedgerEditDialogState();
}

class _LedgerCreateDialog extends StatefulWidget {
  const _LedgerCreateDialog({
    required this.contractors,
    required this.partners,
  });
  final List<String> contractors;
  final List<String> partners;
  @override
  State<_LedgerCreateDialog> createState() => _LedgerCreateDialogState();
}

class _LedgerCreateDialogState extends State<_LedgerCreateDialog> {
  final project = TextEditingController(),
      contractor = TextEditingController(),
      partner = TextEditingController(),
      elevator = TextEditingController();
  @override
  void dispose() {
    project.dispose();
    contractor.dispose();
    partner.dispose();
    elevator.dispose();
    super.dispose();
  }

  Widget companyField(
    String label,
    TextEditingController controller,
    List<String> options,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      Autocomplete<String>(
        optionsBuilder: (value) {
          final query = value.text.trim().toLowerCase();
          if (query.isEmpty) return const Iterable<String>.empty();
          return options.where((item) => item.toLowerCase().contains(query));
        },
        onSelected: (value) => controller.text = value,
        optionsViewBuilder: (context, onSelected, foundOptions) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            color: TheWeColor.white,
            elevation: 12,
            shadowColor: TheWeColor.black900.withValues(alpha: .18),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(color: TheWeColor.blue200.withValues(alpha: .7)),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 340),
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(vertical: 6),
                shrinkWrap: true,
                itemCount: foundOptions.length,
                itemBuilder: (context, index) {
                  final option = foundOptions.elementAt(index);
                  return InkWell(
                    borderRadius: BorderRadius.circular(9),
                    onTap: () => onSelected(option),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Text(
                        option,
                        style: TheWeTextStyle.body.copyWith(
                          fontWeight: FontWeight.w600,
                          color: TheWeColor.black900,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        fieldViewBuilder: (context, textController, focusNode, onSubmitted) =>
            TextField(
              controller: textController,
              focusNode: focusNode,
              onChanged: (value) => controller.text = value,
              decoration: InputDecoration(
                filled: true,
                fillColor: TheWeColor.white,
                contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                constraints: const BoxConstraints(minHeight: 48, maxHeight: 48),
                enabledBorder: OutlineInputBorder(
                  borderSide: BorderSide(
                    color: TheWeColor.blue200.withValues(alpha: .8),
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                focusedBorder: OutlineInputBorder(
                  borderSide: const BorderSide(
                    color: TheWeColor.blue300,
                    width: 1.4,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => TheWeModalSurface(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TheWeModalHeader(title: '매출관리대장 추가'),
        const SizedBox(height: 16),
        const Text('공사명'),
        TextField(controller: project),
        const SizedBox(height: 10),
        companyField('시공사', contractor, widget.contractors),
        const SizedBox(height: 10),
        companyField('협력사', partner, widget.partners),
        const SizedBox(height: 10),
        const Text('호기'),
        TextField(controller: elevator),
        const SizedBox(height: 10),
        TheWeModalActions(
          primaryLabel: '추가',
          secondaryLabel: '취소',
          onSecondaryPressed: () => Navigator.pop(context),
          onPrimaryPressed: () {
            if (project.text.trim().isEmpty) return;
            Navigator.pop(context, {
              'projectName': project.text.trim(),
              'contractor': contractor.text.trim(),
              'partner': partner.text.trim(),
              'machineNumber': elevator.text.trim(),
              'startDate': DateTime.now().toIso8601String().substring(0, 10),
              'status': '신규',
              'category': '본사',
              'installment': 1,
              'supplyAmount': 0,
              'invoiceIssuer': '협력사',
            });
          },
        ),
      ],
    ),
  );
}

class LedgerEditDialogState extends State<LedgerEditDialog> {
  late String category;
  late String status;
  late TextEditingController amount;
  late TextEditingController installment;
  late TextEditingController note;
  late TextEditingController adjustment;
  late TextEditingController adjustmentReason;
  late TextEditingController invoiceIssuer;
  late String issuerSelection;
  DateTime? usageStart;
  DateTime? usageEnd;
  DateTime? billing;
  DateTime? invoice;
  DateTime? deposit;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    category = item.category;
    status = item.status;
    final baseAmount = item.supplyAmount + item.adjustmentAmount;
    amount = TextEditingController(
      text: _money(baseAmount == 0 ? 3000000 : baseAmount),
    );
    installment = TextEditingController(text: item.installment.toString());
    note = TextEditingController(text: item.note);
    adjustment = TextEditingController(text: item.adjustmentAmount.toString());
    adjustmentReason = TextEditingController(text: item.adjustmentReason);
    invoiceIssuer = TextEditingController();
    invoiceIssuer.text = item.invoiceIssuerType.isNotEmpty
        ? item.invoiceIssuerType
        : item.invoiceIssuer;
    issuerSelection = item.invoiceIssuerType.isNotEmpty
        ? item.invoiceIssuerType
        : '직접입력';
    usageStart = item.startDate;
    usageEnd = item.endDate;
    billing = item.billingDate;
    invoice = item.invoiceDate;
    deposit = item.depositDate;
  }

  @override
  void dispose() {
    amount.dispose();
    installment.dispose();
    note.dispose();
    adjustment.dispose();
    adjustmentReason.dispose();
    invoiceIssuer.dispose();
    super.dispose();
  }

  Future<void> choose(String kind) async {
    final current = switch (kind) {
      'start' => usageStart,
      'end' => usageEnd,
      'billing' => billing,
      'invoice' => invoice,
      _ => deposit,
    };
    final selected = await showTheWeDatePicker(
      context,
      initialDate: current ?? DateTime.now(),
      clearOnReselect: true,
      hasSelection: current != null,
      firstDate: DateTime(DateTime.now().year - 5),
      lastDate: DateTime.now(),
      title:
          '${switch (kind) {
            'start' => '시작일',
            'end' => '종료일',
            'billing' => '청구',
            'invoice' => '계산서 발행',
            _ => '입금',
          }} 날짜 선택',
    );
    if (selected == null) return;
    if (selected.year == 1) {
      setState(() {
        if (kind == 'start') usageStart = null;
        if (kind == 'end') usageEnd = null;
        if (kind == 'billing') billing = null;
        if (kind == 'invoice') invoice = null;
        if (kind == 'deposit') deposit = null;
      });
      return;
    }
    setState(() {
      if (kind == 'billing') billing = selected;
      if (kind == 'invoice') invoice = selected;
      if (kind == 'deposit') deposit = selected;
      if (kind == 'start') usageStart = selected;
      if (kind == 'end') usageEnd = selected;
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final compact = MediaQuery.sizeOf(context).width < 600;
    final enteredSupply = int.tryParse(amount.text.replaceAll(',', '')) ?? 0;
    final adjustmentValue =
        int.tryParse(adjustment.text.replaceAll(',', '')) ?? 0;
    final supply = enteredSupply - adjustmentValue;
    final tax = (supply * .1).round();
    final modalContentWidth = compact
        ? MediaQuery.sizeOf(context).width - 72
        : 640.0 - 56;
    final fieldWidth = compact ? double.infinity : (modalContentWidth - 16) / 2;
    Widget field(String label, Widget child, {double? width}) => SizedBox(
      width: width ?? fieldWidth,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TheWeTextStyle.hintText.copyWith(color: TheWeColor.black500),
          ),
          const SizedBox(height: 5),
          child,
        ],
      ),
    );
    Widget dateField(String label, DateTime? value, String kind) => field(
      label,
      OutlinedButton.icon(
        onPressed: () => choose(kind),
        icon: const Icon(Icons.calendar_month_outlined, size: 18),
        label: Text(value == null ? 'YYYY.MM.DD' : _date(value)),
        style: OutlinedButton.styleFrom(
          alignment: Alignment.centerLeft,
          minimumSize: const Size.fromHeight(42),
          foregroundColor: TheWeColor.black900,
          side: const BorderSide(color: TheWeColor.blue100),
        ),
      ),
    );
    return TheWeModalSurface(
      width: 640,
      maxWidth: 640,
      maxHeightFactor: .94,
      padding: EdgeInsets.all(compact ? 18 : 28),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TheWeModalHeader(
              title: '${item.projectName} · ${item.elevator}',
              onClose: () => Navigator.pop(context),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${item.contractor} / ${item.partner} · ${item.startDate?.year ?? "-"}년 ${item.startDate?.month ?? "-"}월 ·',
                  style: TheWeTextStyle.caption.copyWith(
                    color: TheWeColor.black500,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${item.installment}회차',
                      style: TheWeTextStyle.caption.copyWith(
                        color: TheWeColor.black500,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _StatusPill(status: status),
                  ],
                ),
              ],
            ),
            const Divider(height: 30),
            Text('계약 조건', style: TheWeTextStyle.section),
            const SizedBox(height: 10),
            Text(
              '단가     월정산 · 월 ${_money(item.supplyAmount)}원',
              style: TheWeTextStyle.caption,
            ),
            const SizedBox(height: 5),
            Text('정산일  말일', style: TheWeTextStyle.caption),
            const SizedBox(height: 5),
            Text(
              '계약기간  ${_date(item.contractStartDate ?? item.startDate)} ~ ${(item.contractEndDate ?? item.endDate) == null ? '사용중' : _date(item.contractEndDate ?? item.endDate)}',
              style: TheWeTextStyle.caption,
            ),
            const SizedBox(height: 25),
            Text('사용기간 · 금액', style: TheWeTextStyle.section),
            const SizedBox(height: 12),
            Wrap(
              spacing: 16,
              runSpacing: 14,
              children: [
                field(
                  '분류',
                  TheWeDropdown<String>(
                    value: category.isEmpty ? null : category,
                    items: const ['본사', '가맹'],
                    labelBuilder: (value) => value,
                    hintText: '선택',
                    width: double.infinity,
                    onChanged: (value) =>
                        setState(() => category = value ?? ''),
                  ),
                ),
                field(
                  '상태',
                  TheWeDropdown<String>(
                    value: status,
                    items: const ['신규', '진행', '종료'],
                    labelBuilder: (value) => value,
                    width: double.infinity,
                    onChanged: (value) =>
                        setState(() => status = value ?? '신규'),
                  ),
                ),
                dateField('시작일', usageStart, 'start'),
                dateField('종료일', usageEnd, 'end'),
                field(
                  '조정액 (네고)',
                  TextField(
                    controller: adjustment,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(isDense: true),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                field(
                  '조정사유',
                  TextField(
                    controller: adjustmentReason,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: '예) 계약 특가, 장기사용',
                    ),
                  ),
                ),
                field(
                  '회차',
                  TextField(
                    controller: installment,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(isDense: true),
                  ),
                ),
                field(
                  '공급가',
                  TextField(
                    controller: amount,
                    keyboardType: TextInputType.number,
                    inputFormatters: [_currencyInputFormatter],
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(isDense: true),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: TheWeColor.blue100),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _editAmountRow('공급가', _money(supply)),
                  _editAmountRow('부가세 10%', _money(tax)),
                  _editAmountRow('합계', _money(supply + tax), bold: true),
                ],
              ),
            ),
            const SizedBox(height: 25),
            SizedBox(
              width: double.infinity,
              child: field(
                '입금액 (자동계산)',
                InputDecorator(
                  decoration: const InputDecoration(isDense: true),
                  child: Text('합계 ${_money(supply + tax)}'),
                ),
                width: double.infinity,
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: field(
                '계산서 발행처',
                TheWeDropdown<String>(
                  value: issuerSelection,
                  width: double.infinity,
                  items: const ['시공사', '협력사', '직접입력'],
                  labelBuilder: (value) => switch (value) {
                    '시공사' => '시공사 · ${item.contractor}',
                    '협력사' => '협력사 · ${item.partner}',
                    _ => '직접입력',
                  },
                  onChanged: (value) => setState(() {
                    issuerSelection = value ?? '협력사';
                    if (issuerSelection != '직접입력')
                      invoiceIssuer.text = issuerSelection;
                    if (issuerSelection == '직접입력' &&
                        ['시공사', '협력사'].contains(invoiceIssuer.text))
                      invoiceIssuer.clear();
                  }),
                ),
                width: double.infinity,
              ),
            ),
            if (issuerSelection == '직접입력') ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: field(
                  '업체명',
                  TextField(
                    controller: invoiceIssuer,
                    decoration: const InputDecoration(
                      isDense: true,
                      hintText: '계산서 발행 업체명 입력',
                    ),
                  ),
                  width: double.infinity,
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: field(
                '비고',
                TextField(
                  controller: note,
                  decoration: const InputDecoration(isDense: true),
                ),
                width: double.infinity,
              ),
            ),
            const SizedBox(height: 24),
            TheWeModalActions(
              primaryLabel: '저장',
              secondaryLabel: '취소',
              onSecondaryPressed: () => Navigator.pop(context),
              tertiaryLabel: widget.onDelete == null ? null : '삭제',
              onTertiaryPressed: widget.onDelete,
              onPrimaryPressed: () {
                if (issuerSelection == '직접입력' &&
                    invoiceIssuer.text.trim().isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('계산서 발행 업체명을 입력해 주세요.')),
                  );
                  return;
                }
                final cycle = int.tryParse(installment.text) ?? 1;
                Navigator.pop(
                  context,
                  item.copyWith(
                    startDate: usageStart,
                    clearStartDate: usageStart == null,
                    endDate: usageEnd,
                    clearEndDate: usageEnd == null,
                    category: category,
                    status: status,
                    installment: cycle < 1 ? 1 : cycle,
                    supplyAmount: supply < 0 ? 0 : supply,
                    adjustmentAmount: adjustmentValue,
                    adjustmentReason: adjustmentReason.text.trim(),
                    note: _mergeNote(note.text, adjustmentReason.text),
                    invoiceIssuer: invoiceIssuer.text.trim(),
                    billingDate: billing,
                    clearBillingDate: billing == null,
                    invoiceDate: invoice,
                    clearInvoiceDate: invoice == null,
                    depositDate: deposit,
                    clearDepositDate: deposit == null,
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _StatementDialog extends StatefulWidget {
  const _StatementDialog({required this.statement, required this.month});

  final SalesStatement statement;
  final DateTime month;

  @override
  State<_StatementDialog> createState() => _StatementDialogState();
}

class _StatementDialogState extends State<_StatementDialog> {
  late SalesStatement statement;

  @override
  void initState() {
    super.initState();
    statement = widget.statement;
  }

  Future<void> _editNotes() async {
    final selected = await showDialog<Set<String>>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _StatementNoteOptionsDialog(initial: statement.noteOptions),
    );
    if (selected == null) return;
    setState(
      () => statement = SalesStatement(
        projectName: statement.projectName,
        items: statement.items,
        noteOptions: selected,
        billingType: statement.billingType,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => TheWeModalSurface(
    maxWidth: 1000,
    maxHeightFactor: .94,
    padding: const EdgeInsets.all(18),
    child: Column(
      children: [
        Row(
          children: [
            Expanded(
              child: TheWeModalHeader(
                title: '내역서',
                onClose: () => Navigator.pop(context),
              ),
            ),
            OutlinedButton.icon(
              onPressed: _editNotes,
              icon: const Icon(Icons.edit_note_outlined),
              label: const Text('비고 수정'),
            ),
            const SizedBox(width: 14),
            SizedBox(
              width: 132,
              child: TheWeDropdown<String>(
                value: statement.billingType,
                items: const ['월대', '일대'],
                labelBuilder: (value) => value,
                labelText: '청구 방식',
                onChanged: (value) => setState(
                  () => statement = SalesStatement(
                    projectName: statement.projectName,
                    items: statement.items,
                    noteOptions: statement.noteOptions,
                    billingType: value ?? statement.billingType,
                  ),
                ),
              ),
            ),
          ],
        ),
        Expanded(
          child: SalesStatementPreview(
            statement: statement,
            issued: DateTime.now(),
          ),
        ),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () => _downloadStatementExcel(context, statement),
              icon: const Icon(Icons.table_view_outlined),
              label: const Text('엑셀 다운로드'),
            ),
            FilledButton.icon(
              onPressed: () =>
                  _downloadStatementPdf(context, statement, widget.month),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('PDF 다운로드'),
            ),
          ],
        ),
      ],
    ),
  );
}

Future<void> _downloadStatementExcel(
  BuildContext context,
  SalesStatement statement,
) async {
  await FileSaver.instance.saveFile(
    name: '내역서_${statement.projectName}',
    bytes: await statementTemplateXlsx(statement),
    fileExtension: 'xlsx',
    mimeType: MimeType.microsoftExcel,
  );
  if (context.mounted) showTheWeSnackBar(context, message: '엑셀 파일로 저장했습니다.');
}

Future<void> _downloadStatementPdf(
  BuildContext context,
  SalesStatement statement,
  DateTime month,
) async {
  try {
    await FileSaver.instance.saveFile(
      name: '내역서_${statement.projectName}',
      bytes: await statementTemplatePdf(statement),
      fileExtension: 'pdf',
      mimeType: MimeType.pdf,
    );
    if (context.mounted) {
      showTheWeSnackBar(context, message: '내역서를 PDF로 저장했습니다.');
    }
  } catch (error) {
    if (context.mounted) {
      showTheWeSnackBar(
        context,
        message: 'PDF 생성에 실패했습니다.',
        type: TheWeSnackBarType.error,
      );
    }
  }
}

Widget _cell(
  String value, {
  bool left = false,
  int maxLines = 2,
  bool fitToWidth = false,
}) => Align(
  alignment: left ? Alignment.centerLeft : Alignment.center,
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
    child: fitToWidth
        ? FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              softWrap: false,
              style: TheWeTextStyle.caption,
            ),
          )
        : Text(
            value,
            textAlign: left ? TextAlign.left : TextAlign.center,
            maxLines: maxLines,
            overflow: TextOverflow.ellipsis,
            style: TheWeTextStyle.caption,
          ),
  ),
);

bool _isOverdueUnpaid(SalesLedgerEntry item) {
  final billing = item.billingDate;
  return billing != null &&
      item.depositDate == null &&
      DateTime.now().difference(billing).inDays > 60;
}

String _issuerType(SalesLedgerEntry item) => item.invoiceIssuerType;

Color _issuerColor(SalesLedgerEntry item) =>
    item.invoiceIssuerType == '시공사' ? TheWeColor.blue300 : TheWeColor.green;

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
