import 'package:flutter/material.dart';
import 'package:the_we_system/common/components/the_we_modal.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';

/// 방·부서·내 글 선택 칩 목록
class ApprovalBoardFilterBar extends StatelessWidget {
  const ApprovalBoardFilterBar({
    super.key,
    required this.rooms,
    required this.departments,
    required this.selectedRoomId,
    required this.selectedDepartment,
    required this.onlyMyPosts,
    required this.onRoomSelected,
    required this.onDepartmentSelected,
    required this.onMyPostsSelected,
  });

  final List<Map<String, dynamic>> rooms;
  final List<String> departments;
  final String? selectedRoomId;
  final String selectedDepartment;
  final bool onlyMyPosts;
  final ValueChanged<Map<String, dynamic>> onRoomSelected;
  final ValueChanged<String> onDepartmentSelected;
  final VoidCallback onMyPostsSelected;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final room in rooms)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text('방 · ${room['name']}'),
                selected: selectedRoomId == room['id'].toString(),
                onSelected: (_) => onRoomSelected(room),
              ),
            ),
          for (final department in ['', ...departments])
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(department.isEmpty ? '전체게시판' : department),
                selected:
                    selectedRoomId == null &&
                    !onlyMyPosts &&
                    selectedDepartment == department,
                onSelected: (_) => onDepartmentSelected(department),
              ),
            ),
          ChoiceChip(
            key: const ValueKey('board-my-posts-filter'),
            avatar: const Icon(Icons.person_outline, size: 18),
            label: const Text('내 자료공유'),
            selected: onlyMyPosts,
            onSelected: (_) => onMyPostsSelected(),
          ),
        ],
      ),
    );
  }
}

/// 접근 권한이 없는 방을 선택했을 때 안내
Future<void> showBoardRoomPermissionDialog(
  BuildContext context,
  String roomName,
) async {
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (context) => TheWeModalSurface(
      width: 420,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TheWeModalHeader(title: '자료공유 방 접근 권한'),
          const SizedBox(height: 18),
          const TheWeModalAlertIcon(),
          const SizedBox(height: 14),
          Text('“$roomName” 방을 볼 권한이 없습니다.', style: TheWeTextStyle.subtitle),
          const SizedBox(height: 8),
          Text(
            '소속 부서 방이 아니거나 관리자가 권한을 부여하지 않은 방입니다.',
            style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
          ),
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('확인'),
            ),
          ),
        ],
      ),
    ),
  );
}
