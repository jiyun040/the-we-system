import 'approval_admin_dependencies.dart';
import 'approval_admin_direct_leave.dart';
import 'approval_admin_leave_approval_lines.dart';

part 'approval_admin_form_management.dart';
part 'approval_admin_form_editor.dart';

class AdminAppManagement extends ConsumerWidget {
  const AdminAppManagement({super.key, required this.state});
  final ApprovalDashboardState state;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mobile = MediaQuery.sizeOf(context).width < 600;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '일반 계정 업무 APP 관리',
          style: mobile
              ? TheWeTextStyle.title.copyWith(fontSize: 19)
              : TheWeTextStyle.title,
        ),
        const SizedBox(height: 8),
        Text(
          '일반 계정 홈에 노출할 업무와 전자결재 양식을 관리합니다.',
          style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
        ),
        const SizedBox(height: 18),
        ...[
          (
            PortalAppId.approval,
            '전자결재',
            Icons.approval_outlined,
            '${state.activeFormTemplates.length}개 양식 사용 중',
          ),
          (
            PortalAppId.attendance,
            '근태',
            Icons.schedule_outlined,
            '출퇴근 및 근태 현황',
          ),
          (
            PortalAppId.leave,
            '휴가',
            Icons.beach_access_outlined,
            '휴가 신청 및 연차 현황',
          ),
        ].map(
          (app) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: EdgeInsets.all(mobile ? 15 : 18),
            decoration: adminSurface(),
            child: mobile
                ? Column(
                    children: [
                      Row(
                        children: [
                          Icon(app.$3, color: TheWeColor.blue300),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _AppDescription(
                              title: app.$2,
                              description: app.$4,
                            ),
                          ),
                          Switch(
                            key: ValueKey('app-switch-${app.$1}'),
                            value: state.isAppEnabled(app.$1),
                            onChanged: (enabled) => ref
                                .read(
                                  approvalDashboardControllerProvider.notifier,
                                )
                                .toggleApp(app.$1, enabled),
                          ),
                        ],
                      ),
                      if (app.$1 == PortalAppId.approval) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                showAdminFormManagementDialog(context, ref),
                            icon: const Icon(Icons.description_outlined),
                            label: const Text('양식 관리'),
                          ),
                        ),
                      ],
                      if (app.$1 == PortalAppId.leave) ...[
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                showAdminLeaveApprovalLineManagementDialog(
                                  context,
                                  state,
                                ),
                            icon: const Icon(Icons.account_tree_outlined),
                            label: const Text('휴가 결재라인 관리'),
                          ),
                        ),
                      ],
                    ],
                  )
                : Row(
                    children: [
                      Icon(app.$3, color: TheWeColor.blue300),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _AppDescription(
                          title: app.$2,
                          description: app.$4,
                        ),
                      ),
                      Switch(
                        key: ValueKey('app-switch-${app.$1}'),
                        value: state.isAppEnabled(app.$1),
                        onChanged: (enabled) => ref
                            .read(approvalDashboardControllerProvider.notifier)
                            .toggleApp(app.$1, enabled),
                      ),
                      if (app.$1 == PortalAppId.approval) ...[
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: () =>
                              showAdminFormManagementDialog(context, ref),
                          child: const Text('양식 관리'),
                        ),
                      ],
                      if (app.$1 == PortalAppId.leave) ...[
                        const SizedBox(width: 10),
                        OutlinedButton(
                          onPressed: () =>
                              showAdminLeaveApprovalLineManagementDialog(
                                context,
                                state,
                              ),
                          child: const Text('휴가 결재라인 관리'),
                        ),
                      ],
                    ],
                  ),
          ),
        ),
        Container(
          padding: EdgeInsets.all(mobile ? 15 : 18),
          decoration: adminSurface(),
          child: Row(
            children: [
              const Icon(Icons.groups_outlined, color: TheWeColor.blue300),
              const SizedBox(width: 16),
              const Expanded(
                child: _AppDescription(
                  title: '인력현황',
                  description: '관리자 계정에서만 노출',
                ),
              ),
              const Chip(
                avatar: Icon(Icons.lock_outline, size: 16),
                label: Text('관리자 전용'),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AppDescription extends StatelessWidget {
  const _AppDescription({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: TheWeTextStyle.subtitle),
      Text(
        description,
        style: TheWeTextStyle.caption.copyWith(color: TheWeColor.black500),
      ),
    ],
  );
}
