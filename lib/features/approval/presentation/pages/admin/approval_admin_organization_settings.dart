part of 'approval_admin_settings.dart';

class _IntegratedOrganizationSettings extends ConsumerStatefulWidget {
  const _IntegratedOrganizationSettings({required this.state});

  final ApprovalDashboardState state;

  @override
  ConsumerState<_IntegratedOrganizationSettings> createState() =>
      _IntegratedOrganizationSettingsState();
}

class _IntegratedOrganizationSettingsState
    extends ConsumerState<_IntegratedOrganizationSettings> {
  final Map<String, ExpansibleController> _controllers = {};

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _handleExpansionChanged(String department, bool expanded) {
    if (!expanded) return;
    for (final entry in _controllers.entries) {
      if (entry.key != department && entry.value.isExpanded) {
        entry.value.collapse();
      }
    }
  }

  @override
  Widget build(BuildContext context) => Container(
    decoration: adminSurface(),
    clipBehavior: Clip.antiAlias,
    child: Material(
      color: Colors.transparent,
      child: Column(
        children: [
          for (
            var index = 0;
            index < widget.state.departments.length;
            index++
          ) ...[
            Builder(
              builder: (context) {
                final department = widget.state.departments[index];
                final members =
                    widget.state.accounts
                        .where(
                          (account) =>
                              account.department == department &&
                              !account.isRetired,
                        )
                        .toList()
                      ..sort((a, b) => a.name.compareTo(b.name));
                final controller = _controllers.putIfAbsent(
                  department,
                  ExpansibleController.new,
                );
                return ExpansionTile(
                  key: PageStorageKey('organization-$department'),
                  controller: controller,
                  onExpansionChanged: (expanded) =>
                      _handleExpansionChanged(department, expanded),
                  shape: const Border(),
                  collapsedShape: const Border(),
                  tilePadding: const EdgeInsets.only(left: 12, right: 10),
                  childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                  leading: const Icon(
                    Icons.folder_shared_outlined,
                    color: TheWeColor.blue300,
                  ),
                  title: Text(department, style: TheWeTextStyle.subtitle),
                  subtitle: Text('${members.length}명 소속 · 눌러서 구성원 확인'),
                  trailing: IconButton(
                    onPressed: () =>
                        renameAdminDepartment(context, ref, department),
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: '부서명 수정',
                  ),
                  children: [
                    if (members.isEmpty)
                      const ListTile(
                        dense: true,
                        leading: Icon(Icons.person_off_outlined),
                        title: Text('소속 직원이 없습니다.'),
                      )
                    else
                      ...members.map(
                        (member) => Padding(
                          padding: const EdgeInsets.only(top: 7),
                          child: Material(
                            color: TheWeColor.surfaceAlt,
                            clipBehavior: Clip.antiAlias,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                              side: BorderSide(
                                color: TheWeColor.black300.withValues(
                                  alpha: .3,
                                ),
                              ),
                            ),
                            child: ListTile(
                              dense: true,
                              leading: CircleAvatar(
                                radius: 18,
                                backgroundColor: TheWeColor.blueSurface,
                                child: Text(member.name.substring(0, 1)),
                              ),
                              title: Text(
                                member.name,
                                style: TheWeTextStyle.body.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                '${member.position} · ${member.id}',
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            if (index != widget.state.departments.length - 1) adminDivider(),
          ],
        ],
      ),
    ),
  );
}

class _BrandingSettingsCard extends ConsumerStatefulWidget {
  const _BrandingSettingsCard({required this.state});

  final ApprovalDashboardState state;

  @override
  ConsumerState<_BrandingSettingsCard> createState() =>
      _BrandingSettingsCardState();
}

class _BrandingSettingsCardState extends ConsumerState<_BrandingSettingsCard> {
  late final TextEditingController portalNameController;

  @override
  void initState() {
    super.initState();
    portalNameController = TextEditingController(text: widget.state.portalName);
  }

  @override
  void didUpdateWidget(covariant _BrandingSettingsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state.portalName != widget.state.portalName &&
        portalNameController.text != widget.state.portalName) {
      portalNameController.text = widget.state.portalName;
    }
  }

  @override
  void dispose() {
    portalNameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < 600;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(mobile ? 15 : 22),
      decoration: adminSurface(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (mobile)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TheWeLogo(height: 66, bytes: widget.state.customLogoBytes),
                const SizedBox(height: 12),
                _logoActions(context),
              ],
            )
          else
            Row(
              children: [
                TheWeLogo(height: 76, bytes: widget.state.customLogoBytes),
                const SizedBox(width: 22),
                Expanded(
                  child: Text(
                    widget.state.customLogoFileName ?? '기본 프로젝트 로고 사용 중',
                    style: TheWeTextStyle.body.copyWith(
                      color: TheWeColor.black500,
                    ),
                  ),
                ),
                _logoActions(context),
              ],
            ),
          const SizedBox(height: 18),
          TextField(
            key: const ValueKey('portal-name-field'),
            controller: portalNameController,
            onSubmitted: (_) => _savePortalName(),
            decoration: const InputDecoration(labelText: '임직원 포털 명'),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              onPressed: _savePortalName,
              icon: const Icon(Icons.save_outlined, size: 18),
              label: const Text('포털 명 저장'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _logoActions(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      OutlinedButton.icon(
        key: const ValueKey('portal-logo-upload'),
        onPressed: _pickLogo,
        icon: const Icon(Icons.upload_file_outlined, size: 18),
        label: const Text('로고 변경'),
      ),
      TextButton(
        onPressed: widget.state.customLogoBytes == null
            ? null
            : () => ref
                  .read(approvalDashboardControllerProvider.notifier)
                  .resetPortalLogo(),
        child: const Text('기본 로고'),
      ),
    ],
  );

  Future<void> _pickLogo() async {
    const imageTypes = XTypeGroup(
      label: '로고 이미지',
      extensions: ['png', 'jpg', 'jpeg', 'webp'],
    );
    final file = await openFile(acceptedTypeGroups: [imageTypes]);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    final message = ref
        .read(approvalDashboardControllerProvider.notifier)
        .updatePortalLogo(bytes, file.name);
    if (!mounted) return;
    showTheWeSnackBar(
      context,
      message: message ?? '로고가 변경되었습니다.',
      type: message == null
          ? TheWeSnackBarType.success
          : TheWeSnackBarType.error,
    );
  }

  void _savePortalName() {
    if (portalNameController.text.trim().isEmpty) {
      showTheWeSnackBar(
        context,
        message: '포털 명을 입력해 주세요.',
        type: TheWeSnackBarType.error,
      );
      return;
    }
    ref
        .read(approvalDashboardControllerProvider.notifier)
        .updatePortalName(portalNameController.text);
    showTheWeSnackBar(context, message: '포털 명이 저장되었습니다.');
  }
}
