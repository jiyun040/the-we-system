import 'package:flutter/material.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';

/// 자동완성 입력란 아래에 뜨는 후보 목록
class TheWeAutocompleteOptions extends StatelessWidget {
  const TheWeAutocompleteOptions({
    super.key,
    required this.options,
    required this.onSelected,
  });

  final Iterable<String> options;
  final AutocompleteOnSelected<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topLeft,
      child: Material(
        color: TheWeColor.white,
        elevation: 12,
        shadowColor: TheWeColor.black900.withValues(alpha: .18),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: TheWeColor.blue200.withValues(alpha: .7)),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 340),
          child: ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 6),
            shrinkWrap: true,
            itemCount: options.length,
            itemBuilder: (context, index) {
              final option = options.elementAt(index);
              return InkWell(
                borderRadius: BorderRadius.circular(9),
                onTap: () => onSelected(option),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Text(
                    option,
                    style: TheWeTextStyle.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: TheWeColor.black900,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
