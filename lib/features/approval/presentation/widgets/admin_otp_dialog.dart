import 'package:flutter/material.dart';

/// 관리자 OTP 6자리
/// 사이드바의 관리자 계정 전환과 관리자 화면 인증에서 함께 사용
Future<String?> requestAdminOtp(BuildContext context) async {
  final controller = TextEditingController();
  final mobile = MediaQuery.sizeOf(context).width < 600;
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: mobile ? 22 : 40,
        vertical: 24,
      ),
      backgroundColor: Colors.white,
      title: const Text('OTP 2차 인증'),
      content: SizedBox(
        width: mobile ? double.maxFinite : 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('관리자 OTP 앱에 표시된 6자리 번호를 입력하세요.'),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              autofocus: true,
              maxLength: 6,
              obscureText: true,
              obscuringCharacter: '•',
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'OTP 인증번호'),
              onSubmitted: (_) => Navigator.pop(context, controller.text),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('취소'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: const Text('인증'),
        ),
      ],
    ),
  );
}
