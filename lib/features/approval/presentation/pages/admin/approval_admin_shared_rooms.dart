import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';
import 'package:the_we_system/common/components/the_we_modal.dart';
import 'package:the_we_system/common/components/the_we_snack_bar.dart';
import 'package:the_we_system/core/logging/log_swallowed_error.dart';
import 'package:the_we_system/core/network/dio_provider.dart';
import 'package:the_we_system/features/approval/presentation/controllers/approval_providers.dart';
import 'package:the_we_system/features/approval/presentation/models/approval_local_models.dart';

part 'approval_admin_shared_room_permissions.dart';

enum _ShareTarget { department, employee }

class AdminSharedRooms extends ConsumerStatefulWidget {
  const AdminSharedRooms({super.key, required this.state});
  final ApprovalDashboardState state;
  @override
  ConsumerState<AdminSharedRooms> createState() => _AdminSharedRoomsState();
}

class _AdminSharedRoomsState extends ConsumerState<AdminSharedRooms> {
  final name = TextEditingController();
  final departments = <String>{};
  final users = <String>{};
  _ShareTarget target = _ShareTarget.department;
  bool saving = false;
  bool permissionMode = false;
  List<Map<String, dynamic>> rooms = [];
  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  Future<void> _loadRooms() async {
    try {
      final response = await ref
          .read<Dio>(dioProvider)
          .get<Map<String, dynamic>>('/board/rooms');
      if (mounted) {
        setState(
          () => rooms = (response.data?['rooms'] as List<dynamic>? ?? const [])
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList(),
        );
      }
    } catch (cause, stackTrace) {
      logSwallowedError(cause, stackTrace);
    }
  }

  @override
  void dispose() {
    name.dispose();
    super.dispose();
  }

  Future<void> create() async {
    if (name.text.trim().isEmpty ||
        (target == _ShareTarget.department
            ? departments.isEmpty
            : users.isEmpty)) {
      return;
    }
    setState(() => saving = true);
    try {
      await ref
          .read<Dio>(dioProvider)
          .post(
            '/board/rooms',
            data: {
              'name': name.text.trim(),
              'departments': target == _ShareTarget.department
                  ? departments.toList()
                  : <String>[],
              'userIds': target == _ShareTarget.employee
                  ? users.toList()
                  : <String>[],
            },
          );
      if (mounted) {
        name.clear();
        setState(() {
          departments.clear();
          users.clear();
          target = _ShareTarget.department;
        });
        await _loadRooms();
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _editRoom(Map<String, dynamic> room) async {
    final controller = TextEditingController(
      text: room['name']?.toString() ?? '',
    );
    final selectedUsers = <String>{
      for (final member in (room['members'] as List<dynamic>? ?? const []))
        if (member is Map && member['id'] != null) member['id'].toString(),
    };
    final selectedDepartments = <String>{
      for (final department
          in (room['departments'] as List<dynamic>? ?? const []))
        department.toString(),
    };
    var selectedTarget = selectedDepartments.isNotEmpty
        ? _ShareTarget.department
        : _ShareTarget.employee;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => TheWeModalSurface(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TheWeModalHeader(
                title: '자료공유 방 수정',
                onClose: () => Navigator.pop(context, false),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: controller,
                autofocus: true,
                decoration: const InputDecoration(labelText: '방 이름'),
              ),
              const SizedBox(height: 14),
              _targetSelector(
                selectedTarget,
                (value) => setModalState(() {
                  selectedTarget = value;
                  selectedDepartments.clear();
                  selectedUsers.clear();
                }),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: 560,
                child: Wrap(
                  spacing: 10,
                  runSpacing: 14,
                  children: selectedTarget == _ShareTarget.department
                      ? [
                          for (final department in widget.state.departments)
                            FilterChip(
                              label: Text(department),
                              selected: selectedDepartments.contains(
                                department,
                              ),
                              onSelected: (_) => setModalState(() {
                                selectedDepartments.contains(department)
                                    ? selectedDepartments.remove(department)
                                    : selectedDepartments.add(department);
                              }),
                            ),
                        ]
                      : [
                          for (final account in widget.state.accounts.where(
                            (a) => !a.isRetired && !a.isSystemAdministrator,
                          ))
                            FilterChip(
                              label: Text(account.name),
                              selected: selectedUsers.contains(account.id),
                              onSelected: (_) => setModalState(() {
                                selectedUsers.contains(account.id)
                                    ? selectedUsers.remove(account.id)
                                    : selectedUsers.add(account.id);
                              }),
                            ),
                        ],
                ),
              ),
              const SizedBox(height: 20),
              TheWeModalActions(
                primaryLabel: '저장',
                secondaryLabel: '취소',
                onPrimaryPressed: () => Navigator.pop(context, true),
                onSecondaryPressed: () => Navigator.pop(context, false),
                centered: true,
              ),
            ],
          ),
        ),
      ),
    );
    if (confirmed != true ||
        controller.text.trim().isEmpty ||
        (selectedTarget == _ShareTarget.department
            ? selectedDepartments.isEmpty
            : selectedUsers.isEmpty)) {
      controller.dispose();
      return;
    }
    await ref
        .read<Dio>(dioProvider)
        .patch(
          '/board/rooms/${room['id']}',
          data: {
            'name': controller.text.trim(),
            'departments': selectedTarget == _ShareTarget.department
                ? selectedDepartments.toList()
                : <String>[],
            'userIds': selectedTarget == _ShareTarget.employee
                ? selectedUsers.toList()
                : <String>[],
          },
        );
    controller.dispose();
    await _loadRooms();
  }

  Widget _targetSelector(
    _ShareTarget selected,
    ValueChanged<_ShareTarget> onChanged,
  ) => Row(
    children: [
      ChoiceChip(
        label: const Text('부서별'),
        selected: selected == _ShareTarget.department,
        onSelected: (_) => onChanged(_ShareTarget.department),
      ),
      const SizedBox(width: 8),
      ChoiceChip(
        label: const Text('직원별'),
        selected: selected == _ShareTarget.employee,
        onSelected: (_) => onChanged(_ShareTarget.employee),
      ),
    ],
  );

  Future<void> _deleteRoom(Map<String, dynamic> room) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => TheWeConfirmDialog(
        title: '자료공유 방 삭제',
        message: '“${room['name']}” 방을 삭제하시겠습니까?',
        primaryLabel: '삭제',
        secondaryLabel: '취소',
        onPrimaryPressed: () => Navigator.of(context).pop(true),
        onSecondaryPressed: () => Navigator.of(context).pop(false),
      ),
    );
    if (confirmed != true) return;
    await ref.read<Dio>(dioProvider).delete('/board/rooms/${room['id']}');
    await _loadRooms();
  }

  Future<void> _openCreateDialog() async {
    await showDialog<void>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (dialogContext, setModalState) => TheWeModalSurface(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TheWeModalHeader(
                title: '자료공유 방 생성',
                onClose: () => Navigator.pop(dialogContext),
              ),
              SizedBox(
                width: 560,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: name,
                        decoration: const InputDecoration(labelText: '방 이름'),
                      ),
                      const SizedBox(height: 16),
                      _targetSelector(
                        target,
                        (value) => setModalState(() {
                          target = value;
                          departments.clear();
                          users.clear();
                        }),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 14,
                        runSpacing: 12,
                        children: target == _ShareTarget.department
                            ? [
                                for (final item in widget.state.departments)
                                  FilterChip(
                                    label: Text(item),
                                    selected: departments.contains(item),
                                    onSelected: (_) => setModalState(() {
                                      departments.contains(item)
                                          ? departments.remove(item)
                                          : departments.add(item);
                                    }),
                                  ),
                              ]
                            : [
                                for (final account
                                    in widget.state.accounts.where(
                                      (a) =>
                                          !a.isRetired &&
                                          !a.isSystemAdministrator,
                                    ))
                                  FilterChip(
                                    label: Text(account.name),
                                    selected: users.contains(account.id),
                                    onSelected: (_) => setModalState(() {
                                      users.contains(account.id)
                                          ? users.remove(account.id)
                                          : users.add(account.id);
                                    }),
                                  ),
                              ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              TheWeModalActions(
                primaryLabel: '방 생성',
                secondaryLabel: '취소',
                onPrimaryPressed: () async {
                  if (name.text.trim().isEmpty ||
                      (target == _ShareTarget.department
                          ? departments.isEmpty
                          : users.isEmpty)) {
                    return;
                  }
                  await create();
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                },
                onSecondaryPressed: () => Navigator.pop(dialogContext),
                centered: true,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showMembers(Map<String, dynamic> room) async {
    final members = (room['members'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((member) => Map<String, dynamic>.from(member))
        .toList();
    await showDialog<void>(
      context: context,
      builder: (_) => TheWeModalSurface(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TheWeModalHeader(
              title: '${room['name']} 멤버',
              onClose: () => Navigator.pop(context),
            ),
            if (members.isEmpty)
              Text('등록된 멤버가 없습니다.', style: TheWeTextStyle.body)
            else
              ...members.map(
                (member) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Text(
                    '${member['name'] ?? member['id']}${(member['department'] as String? ?? '').isEmpty ? '' : ' · ${member['department']}'}',
                    style: TheWeTextStyle.body,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (permissionMode) {
      return AdminSharedRoomPermissions(
        state: widget.state,
        initialRooms: const [],
        onBack: () => setState(() => permissionMode = false),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text('생성된 자료공유 방', style: TheWeTextStyle.title)),
            OutlinedButton.icon(
              onPressed: () => setState(() => permissionMode = true),
              icon: const Icon(Icons.admin_panel_settings_outlined),
              label: const Text('권한 관리'),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _openCreateDialog,
              icon: const Icon(Icons.add),
              label: const Text('방 생성'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final room in rooms)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: TheWeColor.black300.withValues(alpha: .35),
                ),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                leading: const Icon(Icons.folder_shared_outlined),
                title: Text(room['name']?.toString() ?? ''),
                onTap: () => _showMembers(room),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    IconButton(
                      tooltip: '수정',
                      onPressed: () => _editRoom(room),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: '삭제',
                      onPressed: () => _deleteRoom(room),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}
