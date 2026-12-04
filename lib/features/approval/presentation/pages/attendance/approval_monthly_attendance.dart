import 'package:flutter/services.dart';
import 'package:file_saver/file_saver.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'approval_absence_dependencies.dart';
import 'approval_absence_cards.dart';
import '../../../../../core/network/dio_provider.dart';

class ApprovalMonthlyAttendanceSection extends ConsumerStatefulWidget {
  const ApprovalMonthlyAttendanceSection({super.key, required this.accounts});

  final List<EmployeeAccount> accounts;

  @override
  ConsumerState<ApprovalMonthlyAttendanceSection> createState() =>
      _MonthlyState();
}

class _MonthlyState extends ConsumerState<ApprovalMonthlyAttendanceSection> {
  int year = DateTime.now().year;
  int month = DateTime.now().month;
  String group = '전체';
  final codes = <String, String>{};
  final groups = const ['전체', '우리기술 본사', '현장직', '더우리기술'];

  int get days => DateTime(year, month + 1, 0).day.clamp(
    1,
    DateTime.now().month == month && DateTime.now().year == year
        ? DateTime.now().day
        : 31,
  );

  List<EmployeeAccount> get employees => widget.accounts
      .where((e) => group == '전체' || e.affiliation == group)
      .toList();

  String key(String id, int day) => '$id-$day';

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final response = await ref
          .read(dioProvider)
          .get(
        '/attendance/monthly',
        queryParameters: {'year': year, 'month': month, 'group': group},
      );
      final body = response.data;
      final records = body is Map ? body['records'] : body;
      if (records is List) {
        for (final item in records) {
          if (item is Map) {
            final id = item['employeeId']?.toString();
            final day = int.tryParse('${item['day']}');
            final code = item['code']?.toString();
            if (id != null && day != null && code != null) {
              codes[key(id, day)] = code;
            }
          }
        }
        if (mounted) setState(() {});
      }
    } catch (_) {}
  }

  Future<void> _changeFilters({
    int? nextYear,
    int? nextMonth,
    String? nextGroup,
  }) async {
    setState(() {
      if (nextYear != null) year = nextYear;
      if (nextMonth != null) month = nextMonth;
      if (nextGroup != null) group = nextGroup;
      codes.clear();
    });
    await load();
  }

  Future<void> edit(EmployeeAccount employee, int day) async {
    final controller = TextEditingController(
      text: codes[key(employee.id, day)] ?? '사',
    );
    final value = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('${employee.name} · $month월 $day일'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: '근태 코드'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, controller.text.trim()),
            child: const Text('저장'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (!mounted || value == null || value.isEmpty) return;
    setState(() => codes[key(employee.id, day)] = value);
    try {
      await ref
          .read(dioProvider)
          .put(
        '/attendance/monthly',
        data: {
          'year': year,
          'month': month,
          'employeeId': employee.id,
          'day': day,
          'code': value,
        },
      );
    } catch (_) {}
  }

  Future<void> exportPdf() async {
    final doc = pw.Document();
    final font = pw.Font.ttf(
      await rootBundle.load('assets/fonts/SUIT-Medium.ttf'),
    );
    final bold = pw.Font.ttf(
      await rootBundle.load('assets/fonts/SUIT-Bold.ttf'),
    );
    final rows = employees
        .map(
          (e) => [
        e.position,
        e.name,
        e.department,
        ...List.generate(days, (i) => codes[key(e.id, i + 1)] ?? '사'),
      ],
    )
        .toList();
    final headers = [
      '직급',
      '이름',
      '분류',
      ...List.generate(days, (i) => '${i + 1}'),
    ];
    final split = (rows.length / 2).ceil();
    pw.Widget pdfSet(List<List<String>> data, String label) => pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: pw.TextStyle(font: bold, fontSize: 10)),
        pw.SizedBox(height: 4),
        pw.TableHelper.fromTextArray(
          headers: headers,
          data: data,
          headerStyle: pw.TextStyle(font: bold, fontSize: 7),
          cellStyle: pw.TextStyle(font: font, fontSize: 7),
          cellAlignment: pw.Alignment.center,
        ),
      ],
    );
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a3.landscape,
        build: (_) => pw.Column(
          children: [
            pw.Text('$year년 $month월 근태관리 기록부'),
            pw.SizedBox(height: 10),
            pdfSet(rows.sublist(0, split), '위 표'),
            pw.SizedBox(height: 16),
            pdfSet(rows.sublist(split), '아래 표'),
          ],
        ),
      ),
    );
    await FileSaver.instance.saveFile(
      name: '${year}_${month}_${group == '전체' ? '' : '${group}_'}근태관리',
      bytes: Uint8List.fromList(await doc.save()),
      fileExtension: 'pdf',
      mimeType: MimeType.pdf,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ApprovalAttendanceSectionCard(
      title: '월간 근태관리 기록부',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () {
                final menu = GoRouterState.of(
                  context,
                ).uri.queryParameters['menu'];
                context.goNamed(
                  AppRouteName.absence,
                  queryParameters: {
                    'section': menu == 'management'
                        ? 'company-status'
                        : 'my-status',
                    if (menu == 'management') 'menu': 'management',
                  },
                );
              },
              icon: const Icon(Icons.arrow_back),
              label: Text(
                GoRouterState.of(context).uri.queryParameters['menu'] ==
                    'management'
                    ? '근태관리로 돌아가기'
                    : '근태현황으로 돌아가기',
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              TheWeDropdown<int>(
                value: year,
                items: [for (var i = year - 1; i <= year + 1; i++) i],
                labelBuilder: (v) => '$v년',
                onChanged: (v) {
                  if (v != null) _changeFilters(nextYear: v);
                },
              ),
              TheWeDropdown<int>(
                value: month,
                items: [for (var i = 1; i <= 12; i++) i],
                labelBuilder: (v) => '$v월',
                onChanged: (v) {
                  if (v != null) _changeFilters(nextMonth: v);
                },
              ),
              TheWeDropdown<String>(
                value: group,
                items: groups.map((g) => g).toList(),
                labelBuilder: (v) => v,
                onChanged: (v) {
                  if (v != null) _changeFilters(nextGroup: v);
                },
              ),
              const Spacer(),
              OutlinedButton.icon(
                onPressed: exportPdf,
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: const Text('PDF로 출력'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Builder(
            builder: (context) {
              final split = (employees.length / 2).ceil();
              Widget table(
                  List<EmployeeAccount> subset,
                  String label,
                  ) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: TheWeTextStyle.subtitle),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columns: [
                        const DataColumn(label: Text('직급')),
                        const DataColumn(label: Text('이름')),
                        const DataColumn(label: Text('분류')),
                        ...List.generate(
                          days,
                              (i) => DataColumn(
                            label: Text(
                              '${i + 1}\n${['월', '화', '수', '목', '금', '토', '일'][DateTime(year, month, i + 1).weekday - 1]}',
                            ),
                          ),
                        ),
                      ],
                      rows: subset
                          .map(
                            (e) => DataRow(
                          cells: [
                            DataCell(Text(e.position)),
                            DataCell(Text(e.name)),
                            DataCell(
                              Text(
                                e.affiliation.isEmpty
                                    ? e.department
                                    : e.affiliation,
                              ),
                            ),
                            ...List.generate(
                              days,
                                  (i) => DataCell(
                                InkWell(
                                  onTap: () => edit(e, i + 1),
                                  child: Text(
                                    codes[key(e.id, i + 1)] ?? '사',
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                          .toList(),
                    ),
                  ),
                ],
              );
              return Column(
                children: [
                  table(employees.sublist(0, split), '위 표'),
                  const SizedBox(height: 18),
                  if (split < employees.length)
                    table(employees.sublist(split), '아래 표'),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}