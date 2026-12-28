part of 'sales_ledger_page.dart';

extension _LedgerActions on _SalesLedgerPageState {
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
            _update(() {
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
      _update(() {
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
      _update(() {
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
      _update(() {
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
      // 오늘 이후도 고를 수 있지만 기본 선택은 오늘을 넘기지 않는다.
      final today = DateUtils.dateOnly(DateTime.now());
      final defaultEnd = initialEnd.isAfter(today) ? today : initialEnd;
      final end = await showTheWeDatePicker(
        context,
        initialDate: defaultEnd.isBefore(start) ? start : defaultEnd,
        firstDate: start,
        lastDate: DateTime(DateTime.now().year + 5, 12, 31),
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
        builder: (_) => _StatementDialog(
          statement: selected,
          month: _month,
          onSavePartnerName: (currentName, legalName) async {
            await _api.savePartnerName(currentName, legalName);
            if (mounted) unawaited(_load());
          },
        ),
      );
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: '내역서를 생성하지 못했습니다.',
          type: TheWeSnackBarType.error,
        );
      }
    }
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
