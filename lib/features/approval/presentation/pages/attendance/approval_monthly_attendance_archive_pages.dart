part of 'approval_monthly_attendance.dart';

class _AttendanceArchiveListPage extends ConsumerStatefulWidget {
  const _AttendanceArchiveListPage();

  @override
  ConsumerState<_AttendanceArchiveListPage> createState() =>
      _AttendanceArchiveListPageState();
}

class _AttendanceArchiveListPageState
    extends ConsumerState<_AttendanceArchiveListPage> {
  List<_AttendanceArchiveSummary> _items = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await ref
          .read(dioProvider)
          .get<Map<String, dynamic>>('/attendance/archives');
      final rows = response.data?['items'] as List<dynamic>? ?? const [];
      if (!mounted) return;
      setState(() {
        _items = [
          for (final row in rows)
            if (row is Map)
              _AttendanceArchiveSummary.fromJson(
                Map<String, dynamic>.from(row),
              ),
        ];
        _loading = false;
      });
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = userFacingErrorMessage(
          ApiException.fromDio(error),
          fallback: '보관된 근태관리 기록부를 불러오지 못했습니다.',
        );
      });
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '보관된 근태관리 기록부를 불러오지 못했습니다.';
      });
    }
  }

  Future<_AttendanceArchiveSnapshot?> _fetchSnapshot(
    _AttendanceArchiveSummary item,
  ) async {
    try {
      final response = await ref
          .read(dioProvider)
          .get<Map<String, dynamic>>('/attendance/archives/${item.id}');
      final snapshot = response.data?['snapshot'];
      return _AttendanceArchiveSnapshot.fromJson(
        item.year,
        snapshot is Map
            ? Map<String, dynamic>.from(snapshot)
            : const <String, dynamic>{},
      );
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: '보관된 근태관리 기록부를 불러오지 못했습니다.',
          type: TheWeSnackBarType.error,
        );
      }
      return null;
    }
  }

  Future<void> _open(_AttendanceArchiveSummary item) async {
    final snapshot = await _fetchSnapshot(item);
    if (snapshot == null || !mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            _AttendanceArchiveViewerPage(summary: item, snapshot: snapshot),
      ),
    );
  }

  Future<void> _download(_AttendanceArchiveSummary item) async {
    final snapshot = await _fetchSnapshot(item);
    if (snapshot == null || !mounted) return;
    await _saveAttendanceArchivePdf(context, item, snapshot);
  }

  Future<void> _delete(_AttendanceArchiveSummary item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => TheWeConfirmDialog(
        title: '보관된 기록부를 삭제할까요?',
        message: '${item.title}(${item.group})이 삭제되며 되돌릴 수 없습니다.',
        primaryLabel: '삭제',
        primaryColor: TheWeColor.danger,
        onPrimaryPressed: () => Navigator.pop(dialogContext, true),
        onSecondaryPressed: () => Navigator.pop(dialogContext, false),
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await ref
          .read(dioProvider)
          .delete<void>('/attendance/archives/${item.id}');
      if (!mounted) return;
      showTheWeSnackBar(context, message: '보관된 기록부를 삭제했습니다.');
      await _load();
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) {
        showTheWeSnackBar(
          context,
          message: '보관된 기록부를 삭제하지 못했습니다.',
          type: TheWeSnackBarType.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (_loading) {
      content = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      content = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, style: TheWeTextStyle.body),
            const SizedBox(height: 12),
            OutlinedButton(onPressed: _load, child: const Text('다시 시도')),
          ],
        ),
      );
    } else if (_items.isEmpty) {
      content = Center(
        child: Text(
          '보관된 근태관리 기록부가 없습니다.',
          style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
        ),
      );
    } else {
      content = ListView.builder(
        itemCount: _items.length,
        itemBuilder: (context, index) {
          final item = _items[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              key: ValueKey('attendance-archive-${item.id}'),
              color: TheWeColor.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: TheWeColor.black300.withValues(alpha: 0.35),
                ),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 6,
                ),
                leading: const Icon(
                  Icons.event_note_outlined,
                  color: TheWeColor.blue300,
                ),
                title: Text(
                  item.title,
                  style: TheWeTextStyle.body.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '소속 ${item.group} · 보관일 '
                  '${_formatAttendanceArchiveDate(item.updatedAt)}'
                  '${item.createdBy.isEmpty ? '' : ' · ${item.createdBy}'}',
                  style: TheWeTextStyle.caption.copyWith(
                    color: TheWeColor.black500,
                  ),
                ),
                onTap: () => _open(item),
                trailing: Wrap(
                  children: [
                    IconButton(
                      tooltip: '확인',
                      icon: const Icon(Icons.visibility_outlined),
                      onPressed: () => _open(item),
                    ),
                    IconButton(
                      tooltip: '다운로드',
                      icon: const Icon(Icons.download_outlined),
                      onPressed: () => _download(item),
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
      );
    }
    return TheWeSubPageScaffold(
      title: '보관된 근태관리 기록부',
      subtitle: '목록을 눌러 확인하고, PDF로 다운로드하거나 삭제할 수 있습니다.',
      child: content,
    );
  }
}

class _AttendanceArchiveViewerPage extends StatefulWidget {
  const _AttendanceArchiveViewerPage({
    required this.summary,
    required this.snapshot,
  });

  final _AttendanceArchiveSummary summary;
  final _AttendanceArchiveSnapshot snapshot;

  @override
  State<_AttendanceArchiveViewerPage> createState() =>
      _AttendanceArchiveViewerPageState();
}

class _AttendanceArchiveViewerPageState
    extends State<_AttendanceArchiveViewerPage> {
  late int _month = widget.snapshot.months.isEmpty
      ? 1
      : widget.snapshot.months.first;

  @override
  Widget build(BuildContext context) {
    final snapshot = widget.snapshot;
    final report = snapshot.reportFor(_month);
    return TheWeSubPageScaffold(
      title: '${widget.summary.title} (${widget.summary.group})',
      subtitle: '보관일 ${_formatAttendanceArchiveDate(widget.summary.updatedAt)}',
      actions: [
        TheWeDropdown<int>(
          key: const ValueKey('attendance-archive-month'),
          width: 110,
          value: _month,
          items: snapshot.months.isEmpty ? [_month] : snapshot.months,
          labelBuilder: (value) => '$value월',
          onChanged: (value) {
            if (value != null) setState(() => _month = value);
          },
        ),
        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            key: const ValueKey('attendance-archive-download'),
            onPressed: () =>
                _saveAttendanceArchivePdf(context, widget.summary, snapshot),
            icon: const Icon(Icons.download_outlined),
            label: const Text('PDF 다운로드'),
          ),
        ),
      ],
      child: snapshot.employees.isEmpty
          ? Center(
              child: Text(
                '보관된 직원 기록이 없습니다.',
                style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
              ),
            )
          : SingleChildScrollView(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final table in report.tables) ...[
                      if (table.isCodeTable) const SizedBox(height: 20),
                      _MonthlyAttendanceGrid(
                        table: table,
                        canEdit: (_, _) => false,
                        onEdit: (_, _) {},
                      ),
                    ],
                  ],
                ),
              ),
            ),
    );
  }
}
