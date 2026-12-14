part of 'approval_admin_shared_rooms.dart';

class AdminSharedRoomPermissions extends ConsumerStatefulWidget {
  const AdminSharedRoomPermissions({
    super.key,
    required this.state,
    required this.onBack,
    this.initialRooms = const [],
  });
  final ApprovalDashboardState state;
  final VoidCallback onBack;
  final List<Map<String, dynamic>> initialRooms;
  @override
  ConsumerState<AdminSharedRoomPermissions> createState() =>
      _AdminSharedRoomPermissionsState();
}

class _AdminSharedRoomPermissionsState
    extends ConsumerState<AdminSharedRoomPermissions> {
  List<Map<String, dynamic>> rooms = [];
  bool loading = true;
  String? loadError;
  String? expandedGroup;
  final Map<String, Set<String>> pendingMembers = {};
  @override
  void initState() {
    super.initState();
    rooms = List<Map<String, dynamic>>.from(widget.initialRooms);
    if (rooms.isEmpty) {
      _load();
    } else {
      loading = false;
    }
  }

  Future<void> _load() async {
    try {
      final response = await ref
          .read<Dio>(dioProvider)
          .get<Map<String, dynamic>>(
            '/board/rooms',
            queryParameters: {'includeDepartments': true},
          );
      if (mounted) {
        setState(() {
          rooms = (response.data?['rooms'] as List<dynamic>? ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
          loading = false;
        });
      }
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) {
        setState(() {
          loading = false;
          loadError = '자료공유 방 목록을 불러오지 못했습니다.';
        });
      }
    }
  }

  bool _alwaysAllowed(EmployeeAccount account) =>
      account.isSystemAdministrator || account.isDesignatedAdministrator;

  bool _defaultDepartmentAccess(
    Map<String, dynamic> room,
    EmployeeAccount account,
  ) => account.department.trim() == (room['name']?.toString() ?? '').trim();
  Set<String> _membersFor(Map<String, dynamic> room) =>
      pendingMembers[room['id']
          .toString()] ??= (room['members'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((e) => e['id'].toString())
          .toSet();

  void _toggle(Map<String, dynamic> room, String userId, bool enabled) {
    final members = _membersFor(room);
    enabled ? members.add(userId) : members.remove(userId);
    setState(() {});
  }

  Future<void> _savePermissions() async {
    try {
      for (final entry in pendingMembers.entries) {
        await ref
            .read<Dio>(dioProvider)
            .patch(
              '/board/rooms/${entry.key}',
              data: {'userIds': entry.value.toList()},
            );
      }
      pendingMembers.clear();
      await _load();
      if (mounted) {
        showTheWeSnackBar(context, message: '권한이 저장되었습니다.');
      }
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
      if (mounted) setState(() => loadError = '권한을 저장하지 못했습니다.');
    }
  }

  List<Widget> _permissionGroups(List<EmployeeAccount> accounts) {
    final departmentGroups = widget.state.departments.map((name) {
      return rooms.firstWhere(
        (room) => room['name']?.toString() == name,
        orElse: () => <String, dynamic>{
          'id': 'department:$name',
          'name': name,
          'members': const [],
        },
      );
    }).toList();
    final customRooms = rooms
        .where(
          (room) =>
              !widget.state.departments.contains(room['name']?.toString()),
        )
        .toList();
    final groups = <Map<String, dynamic>>[...departmentGroups, ...customRooms];
    return [
      for (var index = 0; index < groups.length; index++) ...[
        if (index == departmentGroups.length && customRooms.isNotEmpty)
          const Divider(height: 28),
        Card(
          elevation: 0,
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide.none,
          ),
          child: Column(
            children: [
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 18),
                title: Text(
                  groups[index]['name']?.toString() ?? '',
                  style: TheWeTextStyle.subtitle,
                ),
                trailing: Icon(
                  expandedGroup == groups[index]['id'].toString()
                      ? Icons.keyboard_arrow_up
                      : Icons.keyboard_arrow_down,
                ),
                onTap: () => setState(
                  () => expandedGroup =
                      expandedGroup == groups[index]['id'].toString()
                      ? null
                      : groups[index]['id'].toString(),
                ),
              ),
              if (expandedGroup == groups[index]['id'].toString())
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      for (final account in accounts)
                        Builder(
                          builder: (context) {
                            final id = account.id;
                            final members = _membersFor(groups[index]);
                            final isDepartmentGroup = widget.state.departments
                                .contains(groups[index]['name']?.toString());
                            final fixed =
                                _alwaysAllowed(account) ||
                                (isDepartmentGroup &&
                                    _defaultDepartmentAccess(
                                      groups[index],
                                      account,
                                    ));
                            final isVirtualGroup = groups[index]['id']
                                .toString()
                                .startsWith('department:');
                            return FilterChip(
                              label: Text(account.name),
                              selected: fixed || members.contains(id),
                              onSelected: fixed || isVirtualGroup
                                  ? null
                                  : (value) =>
                                        _toggle(groups[index], id, value),
                            );
                          },
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final accounts = widget.state.accounts
        .where((a) => !a.isSystemAdministrator)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: widget.onBack,
              icon: const Icon(Icons.arrow_back),
              tooltip: '자료공유 방으로 돌아가기',
            ),
            Expanded(child: Text('자료공유 권한 관리', style: TheWeTextStyle.title)),
            FilledButton.icon(
              onPressed: pendingMembers.isEmpty ? null : _savePermissions,
              icon: const Icon(Icons.save_outlined),
              label: const Text('저장'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          '방별로 자료공유를 볼 수 있는 사원을 지정합니다. 대표와 관리자 계정은 모든 방을 볼 수 있습니다.',
          style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
        ),
        const SizedBox(height: 18),
        if (loading) const Center(child: CircularProgressIndicator()),
        if (!loading && loadError != null)
          Text(
            loadError!,
            style: TheWeTextStyle.body.copyWith(color: TheWeColor.danger),
          ),
        if (!loading && loadError == null && rooms.isEmpty)
          Text(
            '생성된 자료공유 방이 없습니다. 먼저 방을 생성해 주세요.',
            style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
          ),
        ..._permissionGroups(accounts),
      ],
    );
  }
}
