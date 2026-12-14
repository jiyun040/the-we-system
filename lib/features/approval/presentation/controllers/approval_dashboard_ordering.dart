part of 'approval_dashboard_state.dart';

bool _isPendingLeaveStatus(String status) =>
    status == '승인대기' || status == '진행중' || status == '대기' || status == '결재대기';

bool _audienceIncludesCurrentUser(
  Iterable<String> audience,
  EmployeeAccount user,
) {
  final labels = {user.id, user.name, user.department}
    ..removeWhere((label) => label.trim().isEmpty);
  return audience.any((label) => labels.contains(label.trim()));
}

const _preferredDepartmentOrder = <String>[
  '대표이사',
  '기술부',
  '연구소',
  '관리부',
  '공무',
  '경리부',
];

int _compareDepartments(String left, String right) {
  final leftIndex = _preferredDepartmentOrder.indexOf(left);
  final rightIndex = _preferredDepartmentOrder.indexOf(right);
  if (leftIndex >= 0 && rightIndex >= 0) return leftIndex.compareTo(rightIndex);
  if (leftIndex >= 0) return -1;
  if (rightIndex >= 0) return 1;
  return left.compareTo(right);
}

const _preferredPositionOrder = <String>[
  '대표',
  '회장',
  '부회장',
  '사장',
  '부사장',
  '전무',
  '상무',
  '이사',
  '본부장',
  '연구소장',
  '소장',
  '실장',
  '부장',
  '차장',
  '과장',
  '팀장',
  '대리',
  '주임',
  '사원',
  '인턴',
];

int compareEmployeeOrganizationOrder(
  EmployeeAccount left,
  EmployeeAccount right,
) {
  if (left.isRetired != right.isRetired) return left.isRetired ? 1 : -1;
  final leftRank = _positionRank(left.position);
  final rightRank = _positionRank(right.position);
  final positionComparison = leftRank.compareTo(rightRank);
  if (positionComparison != 0) return positionComparison;
  return left.name.compareTo(right.name);
}

int _positionRank(String position) {
  final normalized = position.replaceAll(' ', '');
  final index = _preferredPositionOrder.indexWhere(
    (rank) => normalized == rank || normalized.contains(rank),
  );
  return index < 0 ? _preferredPositionOrder.length : index;
}
