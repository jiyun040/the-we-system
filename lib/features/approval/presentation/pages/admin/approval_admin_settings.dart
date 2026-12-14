import 'package:flutter/services.dart';

import 'approval_admin_dependencies.dart';
import 'approval_admin_annual_leave_policy.dart';
import 'approval_admin_apps_forms.dart';
import 'approval_admin_direct_leave.dart';
import 'approval_admin_leave_approval_lines.dart';
import 'approval_admin_people_organization.dart';

part 'approval_admin_security_settings.dart';
part 'approval_admin_organization_settings.dart';

class AdminSettingsPasswordGate extends ConsumerStatefulWidget {
  const AdminSettingsPasswordGate({super.key, required this.onUnlocked});
  final VoidCallback onUnlocked;
  @override
  ConsumerState<AdminSettingsPasswordGate> createState() =>
      _SettingsPasswordGateState();
}

class _SettingsPasswordGateState
    extends ConsumerState<AdminSettingsPasswordGate> {
  final controller = TextEditingController();
  String error = '';
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 460,
      padding: const EdgeInsets.all(30),
      decoration: adminSurface(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.lock_outline, size: 48),
          const SizedBox(height: 16),
          Text('통합설정 보안 확인', style: TheWeTextStyle.title),
          const SizedBox(height: 8),
          const Text('현재 계정 비밀번호를 다시 입력해 주세요.'),
          const SizedBox(height: 20),
          TextField(
            controller: controller,
            obscureText: true,
            onSubmitted: (_) => _verify(),
            decoration: InputDecoration(
              labelText: '비밀번호',
              errorText: error.isEmpty ? null : error,
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(onPressed: _verify, child: const Text('통합설정 열기')),
        ],
      ),
    ),
  );
  Future<void> _verify() async {
    if (await ref
        .read(approvalDashboardControllerProvider.notifier)
        .verifyCurrentPassword(controller.text)) {
      widget.onUnlocked();
    } else {
      setState(() => error = '비밀번호가 올바르지 않습니다.');
    }
  }
}

class AdminIntegratedSettings extends ConsumerWidget {
  const AdminIntegratedSettings({super.key, required this.state});
  final ApprovalDashboardState state;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('포털 및 로고', style: TheWeTextStyle.title),
        const SizedBox(height: 6),
        Text(
          '일반 계정과 관리자 계정에 공통으로 표시할 포털명과 로고를 관리합니다.',
          style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
        ),
        const SizedBox(height: 12),
        _BrandingSettingsCard(state: state),
        const SizedBox(height: 24),
        Text('조직도 설정', style: TheWeTextStyle.title),
        const SizedBox(height: 6),
        Text(
          '부서 구성과 소속 인원을 확인하고 부서명을 수정합니다.',
          style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
        ),
        const SizedBox(height: 12),
        _IntegratedOrganizationSettings(state: state),
        const SizedBox(height: 24),
        Text('APP 설정', style: TheWeTextStyle.title),
        const SizedBox(height: 6),
        Text(
          '일반 계정 홈과 메뉴에 표시할 업무 APP을 설정합니다.',
          style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
        ),
        const SizedBox(height: 12),
        _IntegratedAppSettings(state: state),
        const SizedBox(height: 24),
        _LoginSecurityHeader(account: state.currentUser),
        const SizedBox(height: 12),
        Container(
          decoration: adminSurface(),
          child: Column(
            children: [
              _SecurityPolicyTile(
                key: const ValueKey('security-settings-password'),
                icon: Icons.password_outlined,
                title: '통합설정 비밀번호 재확인',
                subtitle: '통합설정 진입 전에 현재 계정 비밀번호를 다시 확인합니다.',
                value: state.settingsPasswordEnabled,
                onChanged: (value) => ref
                    .read(approvalDashboardControllerProvider.notifier)
                    .updateSecurityPolicy(settingsPasswordEnabled: value),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('관리자 권한 설정', style: TheWeTextStyle.title),
        const SizedBox(height: 6),
        Text(
          '관리자 모드와 통합설정은 전용 관리자 계정 한 개만 사용합니다.',
          style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
        ),
        const SizedBox(height: 12),
        _AdminPermissionSettings(state: state),
        const SizedBox(height: 24),
        Text('근속연수별 연차 설정', style: TheWeTextStyle.title),
        const SizedBox(height: 12),
        AdminAnnualLeavePolicyEditor(
          policy: state.annualLeaveByYear,
          monthlyLeavePerMonth: state.monthlyLeavePerMonth,
        ),
      ],
    );
  }
}

class _IntegratedAppSettings extends ConsumerWidget {
  const _IntegratedAppSettings({required this.state});

  final ApprovalDashboardState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    const apps = [
      (PortalAppId.approval, '전자결재', Icons.approval_outlined),
      (PortalAppId.attendance, '근태', Icons.schedule_outlined),
      (PortalAppId.leave, '휴가', Icons.beach_access_outlined),
    ];
    return Container(
      decoration: adminSurface(),
      child: Column(
        children: [
          for (var index = 0; index < apps.length; index++) ...[
            ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 5,
              ),
              leading: Icon(apps[index].$3, color: TheWeColor.blue300),
              title: Text(apps[index].$2, style: TheWeTextStyle.subtitle),
              subtitle: Text(
                apps[index].$1 == PortalAppId.approval
                    ? '${state.activeFormTemplates.length}개 양식 사용 중'
                    : '일반 계정 홈과 메뉴 노출',
              ),
              trailing: Switch(
                key: ValueKey('integrated-app-switch-${apps[index].$1}'),
                value: state.isAppEnabled(apps[index].$1),
                onChanged: (value) => ref
                    .read(approvalDashboardControllerProvider.notifier)
                    .toggleApp(apps[index].$1, value),
              ),
            ),
            if (apps[index].$1 == PortalAppId.approval)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        showAdminFormManagementDialog(context, ref),
                    icon: const Icon(Icons.description_outlined, size: 18),
                    label: const Text('전자결재 양식 관리'),
                  ),
                ),
              ),
            if (apps[index].$1 == PortalAppId.leave)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    key: const ValueKey(
                      'integrated-leave-approval-line-management',
                    ),
                    onPressed: () => showAdminLeaveApprovalLineManagementDialog(
                      context,
                      state,
                    ),
                    icon: const Icon(Icons.account_tree_outlined, size: 18),
                    label: const Text('휴가 결재라인 관리'),
                  ),
                ),
              ),
            if (index != apps.length - 1) adminDivider(),
          ],
        ],
      ),
    );
  }
}

class _SecurityPolicyTile extends StatelessWidget {
  const _SecurityPolicyTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
    leading: Container(
      width: 42,
      height: 42,
      decoration: const BoxDecoration(
        color: TheWeColor.blueSurface,
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: TheWeColor.blue300),
    ),
    title: Text(title, style: TheWeTextStyle.subtitle),
    subtitle: Text(subtitle),
    trailing: Switch(value: value, onChanged: onChanged),
  );
}

class _AdminPermissionSettings extends StatelessWidget {
  const _AdminPermissionSettings({required this.state});

  final ApprovalDashboardState state;

  @override
  Widget build(BuildContext context) {
    final account = state.accounts.where((item) => item.isAdmin).firstOrNull;
    return Container(
      decoration: adminSurface(),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
        leading: const CircleAvatar(
          backgroundColor: TheWeColor.blueSurface,
          child: Icon(Icons.admin_panel_settings_outlined),
        ),
        title: Text(account?.name ?? '관리자 없음', style: TheWeTextStyle.subtitle),
        subtitle: Text(
          account == null
              ? '전용 관리자 계정을 찾을 수 없습니다.'
              : '${account.department} · ${account.position} · ${account.id}',
        ),
        trailing: const Chip(label: Text('전용 관리자')),
      ),
    );
  }
}
