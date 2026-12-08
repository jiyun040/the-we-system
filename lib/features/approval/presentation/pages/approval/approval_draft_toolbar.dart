import 'package:flutter/gestures.dart';

import 'approval_draft_dependencies.dart';

class ApprovalDraftToolbar extends StatelessWidget {
  const ApprovalDraftToolbar({
    super.key,
    required this.document,
    required this.onPreview,
    required this.onRequest,
    required this.onSave,
    required this.canRequest,
    this.requesting = false,
  });

  final ApprovalDocument document;
  final VoidCallback onPreview;
  final VoidCallback onRequest;
  final VoidCallback onSave;
  final bool canRequest;

  final bool requesting;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 18, 24, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const TheWeBackButton(),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  document.form,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TheWeTextStyle.pageTitle,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (canRequest)
                _DraftAction(
                  icon: Icons.edit_note,
                  label: requesting ? '결재요청 중...' : '결재요청',
                  onPressed: requesting ? null : onRequest,
                ),
              _DraftAction(
                icon: Icons.save_alt,
                label: '임시저장',
                onPressed: onSave,
              ),
              _DraftAction(
                icon: Icons.visibility_outlined,
                label: '미리보기',
                onPressed: onPreview,
              ),
              _DraftAction(
                icon: Icons.close,
                label: '취소',
                onPressed: () {
                  if (context.canPop()) {
                    context.pop();
                    return;
                  }
                  context.goNamed(AppRouteName.home);
                },
              ),
              _DraftAction(
                icon: Icons.info_outline,
                label: '결재 정보',
                onPressed: () =>
                    showApprovalInfoDialog(context, document: document),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DraftAction extends StatelessWidget {
  const _DraftAction({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label, style: TheWeTextStyle.body),
      style: TextButton.styleFrom(foregroundColor: TheWeColor.black900),
    );
  }
}

class ApprovalCompactFormSelector extends StatelessWidget {
  const ApprovalCompactFormSelector({
    super.key,
    required this.templates,
    required this.selectedFormId,
    required this.onFormSelected,
  });

  final List<ApprovalFormTemplate> templates;
  final String selectedFormId;
  final ValueChanged<String> onFormSelected;

  @override
  Widget build(BuildContext context) {
    final selected = templates
        .where((template) => template.id == selectedFormId)
        .first;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('기안 양식', style: TheWeTextStyle.section),
          const SizedBox(height: 8),
          TheWeDropdown<String>(
            value: selectedFormId,
            width: double.infinity,
            items: templates.map((template) => template.id).toList(),
            labelBuilder: (id) =>
            templates.where((template) => template.id == id).first.name,
            onChanged: (id) {
              if (id != null) {
                onFormSelected(id);
              }
            },
          ),
          const SizedBox(height: 6),
          Text(
            '${selected.category} · ${selected.description}',
            maxLines: 1,
            overflow: TextOverflow.fade,
            style: TheWeTextStyle.caption.copyWith(color: TheWeColor.black500),
          ),
        ],
      ),
    );
  }
}

class ResizableFormCatalogPanel extends StatefulWidget {
  const ResizableFormCatalogPanel({
    super.key,
    required this.templates,
    required this.selectedFormId,
    required this.onFormSelected,
    this.initialWidth = 300,
    this.minWidth = 220,
    this.maxWidth = 480,
  });

  final List<ApprovalFormTemplate> templates;
  final String selectedFormId;
  final ValueChanged<String> onFormSelected;
  final double initialWidth;
  final double minWidth;
  final double maxWidth;

  @override
  State<ResizableFormCatalogPanel> createState() =>
      _ResizableFormCatalogPanelState();
}

class _ResizableFormCatalogPanelState extends State<ResizableFormCatalogPanel> {
  late double _width;
  bool _isDragging = false;
  bool _isHovering = false;

  @override
  void initState() {
    super.initState();
    _width = widget.initialWidth.clamp(widget.minWidth, widget.maxWidth);
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    final width = _width.clamp(widget.minWidth, widget.maxWidth);
    final nextWidth = (width + details.delta.dx).clamp(
      widget.minWidth,
      widget.maxWidth,
    );
    if (nextWidth != width) {
      setState(() => _width = nextWidth);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isActive = _isDragging || _isHovering;

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: _width.clamp(widget.minWidth, widget.maxWidth),
          child: ApprovalFormCatalog(
            templates: widget.templates,
            selectedFormId: widget.selectedFormId,
            onFormSelected: widget.onFormSelected,
          ),
        ),
        MouseRegion(
          cursor: SystemMouseCursors.resizeColumn,
          onEnter: (_) => setState(() => _isHovering = true),
          onExit: (_) => setState(() => _isHovering = false),
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            dragStartBehavior: DragStartBehavior.down,
            onHorizontalDragStart: (_) => setState(() => _isDragging = true),
            onHorizontalDragUpdate: _handleDragUpdate,
            onHorizontalDragEnd: (_) => setState(() => _isDragging = false),
            onHorizontalDragCancel: () => setState(() => _isDragging = false),
            child: Container(
              width: 8,
              alignment: Alignment.center,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                width: isActive ? 3 : 1,
                color: isActive ? TheWeColor.blue300 : TheWeColor.black300,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class ApprovalFormCatalog extends StatelessWidget {
  const ApprovalFormCatalog({
    super.key,
    required this.templates,
    required this.selectedFormId,
    required this.onFormSelected,
  });

  final List<ApprovalFormTemplate> templates;
  final String selectedFormId;
  final ValueChanged<String> onFormSelected;

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<ApprovalFormTemplate>>{};
    for (final template in templates) {
      grouped.putIfAbsent(template.category, () => []).add(template);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '기안 항목선택',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TheWeTextStyle.title,
          ),
          const SizedBox(height: 12),
          Text(
            '새 결재 진행 후 선택한 양식을 이곳에서 계속 바꿀 수 있습니다.',
            style: TheWeTextStyle.caption.copyWith(color: TheWeColor.black500),
          ),
          const SizedBox(height: 18),
          ...grouped.entries.map(
                (entry) => ExpansionTile(
              initiallyExpanded: true,
              shape: const Border(),
              collapsedShape: const Border(),
              leading: Icon(Icons.folder_outlined, color: TheWeColor.black500),
              title: Text(
                entry.key,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TheWeTextStyle.body,
              ),
              children: entry.value
                  .map(
                    (form) => ListTile(
                  dense: true,
                  selected: selectedFormId == form.id,
                  selectedTileColor: TheWeColor.blue100.withValues(
                    alpha: 0.45,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  leading: Icon(
                    Icons.description_outlined,
                    color: selectedFormId == form.id
                        ? TheWeColor.blue300
                        : TheWeColor.black500,
                  ),
                  title: Text(
                    form.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TheWeTextStyle.body,
                  ),
                  subtitle: Text(
                    form.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TheWeTextStyle.caption,
                  ),
                  onTap: () => onFormSelected(form.id),
                ),
              )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }
}
