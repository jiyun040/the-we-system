import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// 숫자 8자리를 YYYY-MM-DD 모양으로 만들도록 구분자 자동 삽입
class ApprovalDateInputFormatter extends TextInputFormatter {
  const ApprovalDateInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limited = digits.substring(0, digits.length.clamp(0, 8));
    final buffer = StringBuffer();
    for (var index = 0; index < limited.length; index++) {
      if (index == 4 || index == 6) buffer.write('-');
      buffer.write(limited[index]);
    }
    final value = buffer.toString();
    return TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }
}

/// 금액 입력 즉시 천 단위 쉼표 표시
class ApprovalAmountInputFormatter extends TextInputFormatter {
  ApprovalAmountInputFormatter();

  static final NumberFormat _format = NumberFormat.decimalPattern('ko_KR');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final negative =
        newValue.text.trimLeft().startsWith('-') ||
        (oldValue.text.startsWith('-') && newValue.text.isNotEmpty);
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) {
      return negative
          ? const TextEditingValue(
              text: '-',
              selection: TextSelection.collapsed(offset: 1),
            )
          : const TextEditingValue();
    }
    final number = int.tryParse(digits);
    if (number == null) return oldValue;
    final value = '${negative ? '-' : ''}${_format.format(number)}';
    return TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }
}

/// 수량처럼 쉼표가 필요 없는 입력에서 숫자 외 문자 제거
class ApprovalDigitsInputFormatter extends TextInputFormatter {
  const ApprovalDigitsInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final value = newValue.text.replaceAll(RegExp(r'\D'), '');
    return TextEditingValue(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
    );
  }
}

String formatApprovalAmount(String value) {
  final number = int.tryParse(value.replaceAll(RegExp(r'[^0-9]'), ''));
  return number == null
      ? value
      : ApprovalAmountInputFormatter._format.format(number);
}

/// 수량과 단가가 모두 있으면 행 합계 금액 계산
String calculateApprovalLineItemTotal({
  required String quantity,
  required String amount,
}) {
  final quantityDigits = quantity.replaceAll(RegExp(r'[^0-9]'), '');
  final amountDigits = amount.replaceAll(RegExp(r'[^0-9]'), '');
  if (quantityDigits.isEmpty || amountDigits.isEmpty) {
    return '';
  }

  final parsedQuantity = BigInt.tryParse(quantityDigits);
  final parsedAmount = BigInt.tryParse(amountDigits);
  if (parsedQuantity == null || parsedAmount == null) {
    return '';
  }
  return (parsedQuantity * parsedAmount).toString();
}

/// 각 행의 합계금액 합산
///
/// 수량이 없는 양식은 [amount]만 쓰므로 [total]이 비어 있으면 금액을 합산함
/// 사용자가 직접 입력한 합계금액이 있으면 우선 적용
String calculateApprovalLineItemsTotal(List<Map<String, String>> items) {
  final sum = items.fold<BigInt>(BigInt.zero, (total, item) {
    final enteredTotal = item['total']?.trim() ?? '';
    final value = enteredTotal.isNotEmpty ? enteredTotal : item['amount'] ?? '';
    final digits = value.replaceAll(RegExp(r'[^0-9]'), '');
    return total + (BigInt.tryParse(digits) ?? BigInt.zero);
  });
  return sum == BigInt.zero ? '' : sum.toString();
}

/// 결재 문서의 금액성·서술형 항목에 공통으로 쓰는 입력 정렬
TextAlign approvalLineItemTextAlign(String key) {
  if (key == 'amount' || key == 'total') return TextAlign.end;
  if (key == 'item' || key == 'purpose') return TextAlign.start;
  return TextAlign.center;
}
