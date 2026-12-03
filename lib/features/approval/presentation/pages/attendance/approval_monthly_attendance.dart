import 'dart:typed_data';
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

  int get days => DateTime(year, month + 1, 0).day;

  List<EmployeeAccount> get employees => widget.accounts
      .where((e) => group == '전체' || e.department == group)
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
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a3.landscape,
        build: (_) => pw.Column(
          children: [
            pw.Text('$month월 근태관리 기록부'),
            pw.SizedBox(height: 10),
            pw.TableHelper.fromTextArray(
              headers: [
                '직급',
                '이름',
                '분류',
                ...List.generate(days, (i) => '${i + 1}'),
              ],
              data: rows,
            ),
          ],
        ),
      ),
    );
    await FileSaver.instance.saveFile(
      name: '근태관리_${year}_$month',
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
          Row(
            children: [
              DropdownButton<int>(
                value: year,
                items: [
                  for (var i = year - 1; i <= year + 1; i++)
                    DropdownMenuItem(value: i, child: Text('$i년')),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => year = v);
                },
              ),
              const SizedBox(width: 12),
              DropdownButton<int>(
                value: month,
                items: [
                  for (var i = 1; i <= 12; i++)
                    DropdownMenuItem(value: i, child: Text('$i월')),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() => month = v);
                    load();
                  }
                },
              ),
              const SizedBox(width: 12),
              DropdownButton<String>(
                value: group,
                items: groups
                    .map((g) => DropdownMenuItem(value: g, child: Text(g)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => group = v);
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
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: DataTable(
              columns: [
                const DataColumn(label: Text('직급')),
                const DataColumn(label: Text('이름')),
                const DataColumn(label: Text('분류')),
                ...List.generate(
                  days,
                  (i) => DataColumn(label: Text('${i + 1}')),
                ),
              ],
              rows: employees
                  .map(
                    (e) => DataRow(
                      cells: [
                        DataCell(Text(e.position)),
                        DataCell(Text(e.name)),
                        DataCell(Text(e.department)),
                        ...List.generate(
                          days,
                          (i) => DataCell(
                            InkWell(
                              onTap: () => edit(e, i + 1),
                              child: Text(codes[key(e.id, i + 1)] ?? '사'),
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
      ),
    );
  }
}
