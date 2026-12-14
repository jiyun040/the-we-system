part of 'approval_absence_shell.dart';

class _AttendanceControlPanel extends StatelessWidget {
  const _AttendanceControlPanel({
    required this.user,
    required this.snapshot,
    required this.currentSection,
    required this.currentView,
    required this.onNavigate,
    required this.onClockIn,
    required this.onClockOut,
    required this.onOpenRequest,
    required this.showManagementLinks,
  });

  final EmployeeAccount user;
  final AttendanceSnapshot snapshot;
  final AttendanceSection currentSection;
  final AttendanceView currentView;
  final ValueChanged<AttendanceSection> onNavigate;
  final VoidCallback onClockIn;
  final VoidCallback onClockOut;
  final ValueChanged<AttendanceRequestKind> onOpenRequest;
  final bool showManagementLinks;

  @override
  Widget build(BuildContext context) {
    final remainingHours = math.max(
      0,
      snapshot.weeklyRequiredHours - snapshot.weeklyWorkedHours,
    );

    return ApprovalAttendanceSurfaceCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('근태', style: TheWeTextStyle.pageTitle),
          const SizedBox(height: 16),
          PopupMenuButton<AttendanceRequestKind>(
            onSelected: onOpenRequest,
            position: PopupMenuPosition.under,
            color: TheWeColor.white,
            surfaceTintColor: TheWeColor.white,
            elevation: 10,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: AttendanceRequestKind.overtime,
                child: Text('초과근로 신청서'),
              ),
              PopupMenuItem(
                value: AttendanceRequestKind.workTimeCorrection,
                child: Text('근무시간 수정 신청서'),
              ),
            ],
            child: Container(
              width: double.infinity,
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: TheWeColor.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: TheWeColor.blue200.withValues(alpha: .8),
                ),
                boxShadow: [
                  BoxShadow(
                    color: TheWeColor.blue300.withValues(alpha: .08),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Text('신청서 작성', style: TheWeTextStyle.subtitle),
                  const Spacer(),
                  const Icon(Icons.keyboard_arrow_down_rounded),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            formatApprovalKoreanDateTime(DateTime.now()),
            style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color:
                  (snapshot.isClockedIn
                          ? TheWeColor.green
                          : TheWeColor.black500)
                      .withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              snapshot.isClockedIn ? '근무중' : '출근전',
              style: TheWeTextStyle.caption.copyWith(
                color: snapshot.isClockedIn
                    ? TheWeColor.green
                    : TheWeColor.black500,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: ApprovalPrimaryStatusBox(
                  label: '출근 시간',
                  value: snapshot.clockInTime ?? '-',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ApprovalPrimaryStatusBox(
                  label: '퇴근 시간',
                  value: snapshot.clockOutTime ?? '-',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: snapshot.isClockedIn ? null : onClockIn,
                  child: const Text('출근하기'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton(
                  onPressed: snapshot.isClockedIn ? onClockOut : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: TheWeColor.black900,
                  ),
                  child: const Text('퇴근하기'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Divider(color: TheWeColor.black300.withValues(alpha: 0.24)),
          const SizedBox(height: 14),
          Text('빠른 현황', style: TheWeTextStyle.section),
          const SizedBox(height: 10),
          ApprovalQuickMetric(
            label: '기본그룹',
            value: snapshot.workPolicy,
            accent: TheWeColor.blue300,
          ),
          ApprovalQuickMetric(
            label: '주간 누적',
            value:
                '${(currentView == AttendanceView.weekly ? snapshot.weeklyWorkedHours : snapshot.weeklyWorkedHours * 4).toStringAsFixed(1)}h',
            accent: TheWeColor.green,
          ),
          ApprovalQuickMetric(
            label: '잔여 근로시간',
            value: '${remainingHours.toStringAsFixed(1)}h',
            accent: TheWeColor.black900,
          ),
          ApprovalQuickMetric(
            label: '잔여 근무일',
            value: '${snapshot.remainingWorkDays}일',
            accent: TheWeColor.blue300,
          ),
          const SizedBox(height: 18),
          Text('바로가기', style: TheWeTextStyle.section),
          const SizedBox(height: 8),
          ...[
            AttendanceSection.myStatus,
            if (showManagementLinks) ...[
              AttendanceSection.companyStatus,
              AttendanceSection.workGroup,
              AttendanceSection.leavePolicy,
            ],
          ].map(
            (section) => ApprovalQuickLinkTile(
              label: section.title,
              selected: currentSection == section,
              onTap: () => onNavigate(section),
            ),
          ),
        ],
      ),
    );
  }
}
