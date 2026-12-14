part of 'approval_admin_people_organization.dart';

class _DepartmentAutocompleteField extends StatelessWidget {
  const _DepartmentAutocompleteField({
    required this.controller,
    required this.departments,
    this.readOnly = false,
  });

  final TextEditingController controller;
  final List<String> departments;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    return Autocomplete<String>(
      key: const ValueKey('employee-department-autocomplete'),
      initialValue: TextEditingValue(text: controller.text),
      optionsBuilder: (value) {
        final query = value.text.trim().toLowerCase();
        final options = departments
            .where((department) => department.trim().isNotEmpty)
            .where(
              (department) =>
                  query.isEmpty || department.toLowerCase().contains(query),
            )
            .toSet()
            .toList();
        options.sort((left, right) => left.compareTo(right));
        return options;
      },
      onSelected: (value) => controller.text = value,
      optionsViewBuilder: (context, onSelected, options) =>
          TheWeAutocompleteOptions(options: options, onSelected: onSelected),
      fieldViewBuilder: (context, fieldController, focusNode, onSubmitted) {
        if (fieldController.text != controller.text) {
          fieldController.value = controller.value;
        }
        return TextField(
          controller: fieldController,
          focusNode: focusNode,
          readOnly: readOnly,
          onChanged: (value) {
            if (controller.text != value) controller.text = value;
          },
          onSubmitted: (_) => onSubmitted(),
          decoration: const InputDecoration(
            labelText: '부서',
            hintText: '부서명을 입력하세요.',
            prefixIcon: Icon(Icons.apartment_outlined),
            filled: true,
            fillColor: TheWeColor.white,
            contentPadding: EdgeInsets.symmetric(horizontal: 14),
            enabledBorder: OutlineInputBorder(
              borderSide: BorderSide(color: TheWeColor.blue200),
              borderRadius: BorderRadius.all(Radius.circular(14)),
            ),
            focusedBorder: OutlineInputBorder(
              borderSide: BorderSide(color: TheWeColor.blue300, width: 1.4),
              borderRadius: BorderRadius.all(Radius.circular(14)),
            ),
          ),
        );
      },
    );
  }
}

class _AffiliationField extends StatelessWidget {
  const _AffiliationField({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => TheWeDropdown<String>(
    key: const ValueKey('employee-affiliation-dropdown'),
    value: value.isEmpty ? null : value,
    labelText: '소속',
    items: [
      ...employeeAffiliations,
      if (value.isNotEmpty && !employeeAffiliations.contains(value)) value,
    ],
    labelBuilder: (item) => item,
    onChanged: (item) {
      if (item != null) onChanged(item);
    },
  );
}

class _PasswordField extends StatelessWidget {
  const _PasswordField({
    required this.controller,
    required this.labelText,
    required this.visible,
    required this.onToggle,
    this.hintText,
  });

  final TextEditingController controller;
  final String labelText;
  final String? hintText;
  final bool visible;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    obscureText: !visible,
    decoration: InputDecoration(
      labelText: labelText,
      hintText: hintText,
      suffixIcon: IconButton(
        tooltip: visible ? '비밀번호 숨기기' : '비밀번호 표시',
        onPressed: onToggle,
        icon: Icon(
          visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
      ),
    ),
  );
}

/// 입력 창 하단의 왼쪽 정렬 오류 문구
class _DialogError extends StatelessWidget {
  const _DialogError(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Text(
      message,
      style: TheWeTextStyle.caption.copyWith(color: TheWeColor.danger),
    ),
  );
}
