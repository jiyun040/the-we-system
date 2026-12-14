import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_we_system/features/approval/presentation/pages/settings/approval_help_page.dart';

void main() {
  testWidgets('도움말은 한 항목만 펼친다', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ApprovalHelpPage()));

    const firstQuestion = '결재와 반려는 어떻게 다른가요?';
    const firstAnswer =
        '결재는 현재 단계의 승인을 완료하는 처리입니다. 반려는 문서를 기안자에게 돌려보내는 처리이며, 기안자는 내용을 수정해 다시 상신할 수 있습니다.';
    const secondQuestion = '결재 대기 문서는 어디에서 처리하나요?';
    const secondAnswer =
        '홈의 결재 대기 문서 카드나 전자결재의 결재 대기함에서 확인합니다. 문서를 열어 내용을 검토하고 결재 또는 반려를 선택하세요. 반려할 때는 사유를 남겨야 기안자가 수정할 수 있습니다.';

    expect(find.text(firstAnswer), findsNothing);
    expect(find.text(secondAnswer), findsNothing);

    await tester.tap(find.text(firstQuestion));
    await tester.pumpAndSettle();
    expect(find.text(firstAnswer), findsOneWidget);

    await tester.tap(find.text(secondQuestion));
    await tester.pumpAndSettle();
    expect(find.text(secondAnswer), findsOneWidget);
    expect(find.text(firstAnswer), findsNothing);
  });
}
