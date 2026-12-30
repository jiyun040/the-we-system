import 'approval_home_dependencies.dart';

part 'approval_home_draft_progress.dart';

class ApprovalHomeIconAction extends StatelessWidget {
  const ApprovalHomeIconAction({
    super.key,
    required this.icon,
    required this.message,
    required this.onPressed,
  });

  final IconData icon;
  final String message;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: message,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        color: TheWeColor.black900,
      ),
    );
  }
}

class ApprovalProcessingSection extends StatelessWidget {
  const ApprovalProcessingSection({
    super.key,
    required this.title,
    required this.documents,
    required this.controller,
    required this.onScrollLeft,
    required this.onScrollRight,
    this.mobileLimit = 3,
  });

  final String title;
  final List<ApprovalDocument> documents;
  final ScrollController controller;
  final VoidCallback onScrollLeft;
  final VoidCallback onScrollRight;

  /// 좁은 화면에서 보여줄 최대 건수. null이면 모두 보여준다.
  final int? mobileLimit;

  @override
  Widget build(BuildContext context) {
    if (documents.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionTitle(title: title, actionLabel: '0건'),
          const SizedBox(height: 12),
          const ApprovalEmptyState(),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(title: title, actionLabel: '${documents.length}건'),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 520) {
              return Column(
                children: documents
                    .take(mobileLimit ?? documents.length)
                    .map(
                      (document) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: ApprovalMobileDocumentCard(
                          document: document,
                          onTap: () => context.pushNamed(
                            AppRouteName.detail,
                            pathParameters: {'id': document.id},
                          ),
                        ),
                      ),
                    )
                    .toList(),
              );
            }

            return Column(
              children: [
                SizedBox(
                  height: 296,
                  child: ListView.separated(
                    controller: controller,
                    scrollDirection: Axis.horizontal,
                    itemCount: documents.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final document = documents[index];
                      return ProcessingCard(
                        title: document.title,
                        drafter: document.drafter,
                        date: document.draftedAt,
                        form: document.form,
                        status: document.status,
                        progress: document.progress,
                        onTap: () => context.pushNamed(
                          AppRouteName.detail,
                          pathParameters: {'id': document.id},
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _RoundMoveButton(
                      icon: Icons.chevron_left,
                      tooltip: '이전 $title',
                      onPressed: onScrollLeft,
                    ),
                    const SizedBox(width: 14),
                    _RoundMoveButton(
                      icon: Icons.chevron_right,
                      tooltip: '다음 $title',
                      onPressed: onScrollRight,
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _RoundMoveButton extends StatelessWidget {
  const _RoundMoveButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: IconButton(
        onPressed: onPressed,
        icon: Icon(icon),
        color: TheWeColor.black900,
        style: IconButton.styleFrom(
          fixedSize: const Size(38, 38),
          shape: const CircleBorder(),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, required this.actionLabel});

  final String title;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(title, style: TheWeTextStyle.title),
        const Spacer(),
        Text(
          actionLabel,
          style: TheWeTextStyle.caption.copyWith(color: TheWeColor.black500),
        ),
      ],
    );
  }
}

class ApprovalHomeLoadFailed extends StatelessWidget {
  const ApprovalHomeLoadFailed({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.cloud_off_outlined, color: TheWeColor.black500, size: 32),
          const SizedBox(height: 12),
          Text('결재 정보를 불러오지 못했습니다.', style: TheWeTextStyle.subtitle),
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ),
    );
  }
}
