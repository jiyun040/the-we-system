import 'approval_admin_dependencies.dart';
import 'package:the_we_system/features/approval/presentation/widgets/leave_info_row.dart';
import 'approval_admin_direct_leave.dart';
import 'approval_admin_leave_overview.dart';

part 'approval_admin_leave_directory.dart';

enum _EmployeeLeaveDirectoryMode { all, department }

Future<void> showAdminEmployeeLeaveDirectory(
  BuildContext context,
  ApprovalDashboardState state,
) async {
  await showDialog<void>(
    context: context,
    builder: (context) => _EmployeeLeaveBrowserDialog(initialState: state),
  );
}

Future<void> showReadOnlyEmployeeLeaveDirectory(
  BuildContext context,
  ApprovalDashboardState state,
) async {
  if (state.currentUser?.canViewEmployeeLeaveDirectory != true) return;
  await showDialog<void>(
    context: context,
    builder: (_) => _EmployeeLeaveDirectoryDialog(state: state),
  );
}

Future<void> showAdminLeaveRequestDirectory(
  BuildContext context,
  ApprovalDashboardState state, {
  required List<LeaveRequest> requests,
  required String title,
  required String emptyMessage,
}) async {
  final mobile = MediaQuery.sizeOf(context).width < 700;
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      key: const ValueKey('leave-request-directory-dialog'),
      backgroundColor: TheWeColor.background,
      insetPadding: EdgeInsets.all(mobile ? 12 : 32),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 980, maxHeight: 720),
        child: Padding(
          padding: EdgeInsets.all(mobile ? 16 : 24),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: TheWeTextStyle.title)),
                  IconButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: requests.isEmpty
                    ? Center(child: Text(emptyMessage))
                    : mobile
                    ? ListView.separated(
                        key: const ValueKey('mobile-admin-leave-request-list'),
                        itemCount: requests.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final request = requests[index];
                          final employee = state.leaveManagementAccounts
                              .where((account) => account.id == request.userId)
                              .firstOrNull;
                          return _LeaveRequestDirectoryCard(
                            employee: employee,
                            request: request,
                          );
                        },
                      )
                    : SingleChildScrollView(
                        child: TheWeDataTable(
                          headers: const [
                            '이름',
                            '부서',
                            '휴가 종류',
                            '기간',
                            '일수',
                            '신청 사유',
                          ],
                          columnFlexes: const [1.2, 1.5, 1.1, 2.4, .7, 2.2],
                          minWidth: mobile ? 820 : 860,
                          rows: requests.map((request) {
                            final employee = state.leaveManagementAccounts
                                .where(
                                  (account) => account.id == request.userId,
                                )
                                .firstOrNull;
                            return <Widget>[
                              Text(employee?.name ?? request.userId),
                              Text(employee?.department ?? '-'),
                              Text(request.type),
                              Text('${request.startDate} ~ ${request.endDate}'),
                              Text(adminLeaveDays(request.days)),
                              Text(request.reason),
                            ];
                          }).toList(),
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

class _LeaveRequestDirectoryCard extends StatelessWidget {
  const _LeaveRequestDirectoryCard({
    required this.employee,
    required this.request,
  });

  final EmployeeAccount? employee;
  final LeaveRequest request;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: adminSurface(),
    child: Column(
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                employee?.name ?? request.userId,
                style: TheWeTextStyle.subtitle.copyWith(fontSize: 16),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: TheWeColor.blueSurface,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                employee?.department ?? '-',
                style: TheWeTextStyle.caption.copyWith(
                  color: TheWeColor.blue300,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        const Divider(height: 18, color: TheWeColor.divider),
        LeaveInfoRow(label: '휴가 종류', value: request.type),
        const SizedBox(height: 9),
        LeaveInfoRow(
          label: '기간',
          value: '${request.startDate} ~ ${request.endDate}',
        ),
        const SizedBox(height: 9),
        LeaveInfoRow(label: '일수', value: adminLeaveDays(request.days)),
        const SizedBox(height: 9),
        LeaveInfoRow(label: '신청 사유', value: request.reason, maxLines: 2),
      ],
    ),
  );
}

Future<void> showAdminApprovedLeaveDirectory(
  BuildContext context,
  WidgetRef ref,
  ApprovalDashboardState state,
  List<LeaveRequest> requests,
) async {
  await showAdminLeaveRequestDirectory(
    context,
    state,
    requests: requests,
    title: '휴가 승인 내역',
    emptyMessage: '새로 승인된 휴가가 없습니다.',
  );
}

Future<void> showAdminDepartmentDirectory(
  BuildContext context,
  ApprovalDashboardState state,
) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => _DepartmentDirectoryDialog(state: state),
  );
}
