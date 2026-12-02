import 'package:flutter/material.dart';
import 'package:the_we_system/common/components/the_we_back_button.dart';
import 'package:the_we_system/common/constants/color.dart';
import 'package:the_we_system/common/constants/text_style.dart';

class ApprovalHelpPage extends StatefulWidget {
  const ApprovalHelpPage({super.key});

  static const _items = [
    (
      '문서를 올리려면 어디에서 시작하나요?',
      '전자결재 홈에서 새 결재를 선택한 뒤 양식을 고릅니다. 제목과 내용을 입력하고 결재선, 참조자, 첨부파일을 확인한 다음 결재 요청을 누르면 상신됩니다.',
    ),
    (
      '결재선은 누구를 어떤 순서로 넣나요?',
      '실제로 승인해야 하는 사람을 승인 순서대로 추가합니다. 결재선의 앞 단계가 처리되어야 다음 단계로 넘어가므로 순서를 꼭 확인하세요. 자주 쓰는 조합은 결재선 설정에서 저장해 둘 수 있습니다.',
    ),
    (
      '결재 대기 문서는 어디에서 처리하나요?',
      '홈의 결재 대기 문서 카드나 전자결재의 결재 대기함에서 확인합니다. 문서를 열어 내용을 검토하고 결재 또는 반려를 선택하세요. 반려할 때는 사유를 남겨야 기안자가 수정할 수 있습니다.',
    ),
    (
      '결재와 반려는 어떻게 다른가요?',
      '결재는 현재 단계의 승인을 완료하는 처리입니다. 반려는 문서를 기안자에게 돌려보내는 처리이며, 기안자는 내용을 수정해 다시 상신할 수 있습니다.',
    ),
    (
      '상신한 문서를 취소하거나 수정할 수 있나요?',
      '최종 승인 전이라면 기안문서함에서 상신취소할 수 있습니다. 취소 후에는 문서를 수정해 다시 결재 요청하세요. 최종 승인된 문서는 이력 보존을 위해 직접 수정할 수 없습니다.',
    ),
    (
      '참조자와 열람자는 어떻게 다른가요?',
      '참조자는 결재가 진행되는 동안 문서를 함께 확인할 사람입니다. 열람자는 결재가 완료된 문서를 확인할 사람입니다. 승인해야 하는 사람은 참조자가 아니라 결재선에 넣어야 합니다.',
    ),
    (
      '수신자와 공문서 수신처는 언제 사용하나요?',
      '수신자는 사내 부서나 직원에게 완료 문서를 전달할 때 사용합니다. 공문서 수신처는 외부 기관에 보낼 공문을 작성할 때 사용합니다. 결재 작성 화면의 결재 정보에서 각각 지정하세요.',
    ),
    (
      '이전에 작성한 문서를 다시 사용할 수 있나요?',
      '기안문서함이나 전체 결재 내역에서 재사용을 선택하면 기존 내용을 복사해 새 문서로 작성할 수 있습니다. 복사한 문서의 결재선과 첨부파일은 상신 전에 다시 확인하세요.',
    ),
    (
      '대결자가 승인하면 바로 최종 승인되나요?',
      '부재 설정에 따라 대결자가 대신 처리할 수 있습니다. 대결 처리 후 최종 상태와 다음 결재 단계를 문서 상세에서 확인하세요.',
    ),
    (
      '문서가 어디까지 처리됐는지 어떻게 확인하나요?',
      '문서 상세의 결재선에서 현재 처리자와 완료된 단계를 확인할 수 있습니다. 변경이력에서는 결재선 변경과 문서 내용 변경 기록을 볼 수 있습니다.',
    ),
    (
      '첨부파일이나 결재선이 잘못됐을 때는 어떻게 하나요?',
      '상신 전에는 작성 화면에서 수정할 수 있습니다. 상신 후에는 상신취소가 가능한지 먼저 확인하고, 취소할 수 없다면 반려를 요청하거나 새 문서로 다시 작성하세요.',
    ),
  ];

  @override
  State<ApprovalHelpPage> createState() => _ApprovalHelpPageState();
}

class _ApprovalHelpPageState extends State<ApprovalHelpPage> {
  late final List<ExpansibleController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(
      ApprovalHelpPage._items.length,
      (_) => ExpansibleController(),
    );
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  void _handleExpansionChanged(int expandedIndex, bool expanded) {
    if (!expanded) return;

    for (var index = 0; index < _controllers.length; index++) {
      if (index != expandedIndex && _controllers[index].isExpanded) {
        _controllers[index].collapse();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TheWeColor.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const TheWeBackButton(),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '전자결재 도움말',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TheWeTextStyle.pageTitle,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '결재 업무 중 자주 필요한 질문을 정리했습니다.',
                style: TheWeTextStyle.body.copyWith(color: TheWeColor.black500),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: ListView.separated(
                  itemCount: ApprovalHelpPage._items.length,
                  separatorBuilder: (context, index) =>
                      const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = ApprovalHelpPage._items[index];

                    return ExpansionTile(
                      controller: _controllers[index],
                      onExpansionChanged: (expanded) =>
                          _handleExpansionChanged(index, expanded),
                      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                      title: Text(item.$1, style: TheWeTextStyle.subtitle),
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              item.$2,
                              style: TheWeTextStyle.body.copyWith(height: 1.6),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
