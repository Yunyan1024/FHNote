import 'package:flutter/material.dart';
import 'package:notecode_core/notecode_core.dart' as nc;

import '../app_state.dart';
import '../media_picker.dart';
import '../theme.dart';
import '../util.dart';

/// 卡片模板（添加卡片弹层里的三个选项）。
enum CardTemplate {
  cloze('填空题'),
  basic('问答题'),
  occlusion('图片遮挡');

  const CardTemplate(this.label);

  /// 完整名字（按钮 / 标题用）。
  final String label;
}

/// 添加卡片弹层关掉后，页面需要接着做的事。
///
/// 目前只有一种：用户选了图片要做遮挡卡，页面负责推「框选页」。
class AddCardResult {
  const AddCardResult.occlusion(this.imageUrl, this.deck);

  /// 要框选的图片（相对路径）。
  final String imageUrl;

  /// 目标卡组。
  final String deck;
}

/// 打开「添加卡片」弹层。
///
/// 弹层内部自己建卡、自己提示；返回 null 表示用户直接关掉了，
/// 返回 [AddCardResult] 表示页面要接着做（遮挡卡进框选页）。
Future<AddCardResult?> showAddCardSheet(
  BuildContext context, {
  required AppState state,
  MediaPicker? picker,
}) {
  final colors = Theme.of(context).brightness == Brightness.dark
      ? NoteTheme.darkColors
      : NoteTheme.lightColors;
  return showModalBottomSheet<AddCardResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: colors.elev,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
    ),
    builder: (_) => AddCardSheet(state: state, picker: picker),
  );
}

/// 「添加卡片」弹层：卡组 / 模板 / 标签 / 内容一屏完成。
///
/// 建卡成功后弹层不关、内容清空，可以接着加下一张；右上角「完成」退出。
class AddCardSheet extends StatefulWidget {
  const AddCardSheet({super.key, required this.state, this.picker});

  final AppState state;

  /// 相册选图器（测试可注入假实现）。
  final MediaPicker? picker;

  @override
  State<AddCardSheet> createState() => _AddCardSheetState();
}

class _AddCardSheetState extends State<AddCardSheet> {
  CardTemplate _template = CardTemplate.cloze;
  late String _deck;
  final List<String> _tags = <String>[];

  final TextEditingController _cloze = TextEditingController();
  final TextEditingController _front = TextEditingController();
  final TextEditingController _back = TextEditingController();
  final TextEditingController _tagInput = TextEditingController();

  late final MediaPicker _picker;

  @override
  void initState() {
    super.initState();
    _deck = _deckOrDefault();
    _picker = widget.picker ?? GalleryMediaPicker();
  }

  @override
  void dispose() {
    _cloze.dispose();
    _front.dispose();
    _back.dispose();
    _tagInput.dispose();
    super.dispose();
  }

  NoteColors get _colors => Theme.of(context).brightness == Brightness.dark
      ? NoteTheme.darkColors
      : NoteTheme.lightColors;

  String _deckOrDefault() {
    final decks = widget.state.cardIndex.deckNames();
    return decks.isEmpty ? '默认' : decks.first;
  }

  /// 主按钮文案随模板变化。
  String get _submitLabel {
    switch (_template) {
      case CardTemplate.cloze:
        return '添加填空卡片';
      case CardTemplate.basic:
        return '添加问答卡片';
      case CardTemplate.occlusion:
        return '选一张图片开始框选';
    }
  }

  Future<void> _createDeck() async {
    final name = await promptText(context, title: '新建卡组', hint: '卡组名称');
    if (name == null || !mounted) return;
    if (name.isEmpty) {
      toast(context, '卡组名称不能为空');
      return;
    }
    final ok = await widget.state.createDeck(name);
    if (!mounted) return;
    if (ok) {
      setState(() => _deck = name);
      toast(context, '已创建卡组「$name」');
    } else {
      toast(context, '卡组「$name」已存在');
    }
  }

  void _addTag() {
    final tag = _tagInput.text.trim();
    if (tag.isEmpty) return;
    setState(() {
      if (!_tags.contains(tag)) _tags.add(tag);
      _tagInput.clear();
    });
  }

  Future<void> _submit() async {
    if (_template == CardTemplate.occlusion) {
      await _pickImage();
      return;
    }
    final service = widget.state.cardService!;
    if (_template == CardTemplate.cloze) {
      final text = _cloze.text.trim();
      if (text.isEmpty) {
        toast(context, '先写点内容');
        return;
      }
      if (!text.contains('==')) {
        toast(context, '要用 ==双等号== 标出挖空的部分');
        return;
      }
      service.createCard(
        type: nc.CardType.cloze,
        deck: _deck,
        source: '手动添加',
        anchor: text,
        tags: List.of(_tags),
      );
      await widget.state.persistCards();
      if (!mounted) return;
      _cloze.clear();
      toast(context, '已添加 1 张填空题到「$_deck」');
    } else {
      final front = _front.text.trim();
      final back = _back.text.trim();
      if (front.isEmpty) {
        toast(context, '正面不能为空');
        return;
      }
      if (back.isEmpty) {
        toast(context, '背面不能为空');
        return;
      }
      service.createCard(
        type: nc.CardType.basic,
        deck: _deck,
        source: '手动添加',
        anchor: nc.joinBasicAnchor(front, back),
        tags: List.of(_tags),
      );
      await widget.state.persistCards();
      if (!mounted) return;
      _front.clear();
      _back.clear();
      toast(context, '已添加 1 张问答题到「$_deck」');
    }
    setState(() {});
  }

  /// 遮挡卡：选图（相册 / 已有图片）后关掉弹层，由页面推框选页。
  Future<void> _pickImage() async {
    final all = await widget.state.listAttachments();
    final images = all.where(nc.isImagePath).toList();
    if (!mounted) return;

    final source = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              key: const Key('add-pick-gallery'),
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('从相册选择'),
              onTap: () => Navigator.of(ctx).pop('gallery'),
            ),
            if (images.isNotEmpty)
              ListTile(
                key: const Key('add-pick-existing'),
                leading: const Icon(Icons.image_outlined),
                title: const Text('选一张已有图片'),
                subtitle: Text('共 ${images.length} 张'),
                onTap: () => Navigator.of(ctx).pop('existing'),
              ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;

    if (source == 'gallery') {
      await _pickFromGallery();
    } else {
      await _pickExisting(images);
    }
  }

  /// 直接从相册选一张图：写进 Attachments 后进框选页。
  Future<void> _pickFromGallery() async {
    String? rel;
    try {
      final picked = await _picker.pickImage();
      if (picked == null || !mounted) return;
      rel = await widget.state.attachMedia(picked.path);
    } catch (_) {
      rel = null;
    }
    if (!mounted) return;
    if (rel == null) {
      toast(context, '选图失败，请重试');
      return;
    }
    Navigator.of(context).pop(AddCardResult.occlusion(rel, _deck));
  }

  /// 从已经插入过的图片里选一张。
  Future<void> _pickExisting(List<String> images) async {
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('选一张图片'),
        children: [
          for (final img in images)
            SimpleDialogOption(
              key: Key('add-pick-image-$img'),
              onPressed: () => Navigator.of(ctx).pop(img),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(img, style: const TextStyle(fontSize: 13)),
              ),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    Navigator.of(context).pop(AddCardResult.occlusion(picked, _deck));
  }

  @override
  Widget build(BuildContext context) {
    final colors = _colors;
    final decks = widget.state.cardIndex.deckNames();

    return Padding(
      // 键盘弹起时把内容顶上去，输入框不被挡。
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          key: const Key('add-sheet'),
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colors.border,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '添加卡片',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            color: colors.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '保存到：$_deck',
                          style: TextStyle(fontSize: 12, color: colors.text3),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    key: const Key('add-done'),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('完成'),
                  ),
                ],
              ),
              _sectionLabel(colors, '卡组'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final deck in decks.isEmpty ? <String>['默认'] : decks)
                    ChoiceChip(
                      key: Key('add-deck-$deck'),
                      label: Text(deck),
                      selected: deck == _deck,
                      onSelected: (_) => setState(() => _deck = deck),
                    ),
                  ActionChip(
                    key: const Key('add-new-deck'),
                    avatar: Icon(Icons.add, size: 16, color: colors.accent),
                    label: const Text('新建'),
                    onPressed: _createDeck,
                  ),
                ],
              ),
              _sectionLabel(colors, '模板'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final t in CardTemplate.values)
                    ChoiceChip(
                      key: Key('add-template-${t.name}'),
                      label: Text(t.label),
                      selected: t == _template,
                      onSelected: (_) => setState(() => _template = t),
                    ),
                ],
              ),
              ..._content(colors),
              _sectionLabel(colors, '标签', hint: '可以留空'),
              if (_tags.isNotEmpty) ...[
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in _tags)
                      InputChip(
                        key: Key('add-tag-chip-$tag'),
                        label: Text(tag, style: const TextStyle(fontSize: 12)),
                        visualDensity: VisualDensity.compact,
                        onDeleted: () => setState(() => _tags.remove(tag)),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('add-tag-input'),
                      controller: _tagInput,
                      style: TextStyle(fontSize: 13, color: colors.text),
                      decoration: const InputDecoration(hintText: '标签名'),
                      onSubmitted: (_) => _addTag(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    key: const Key('add-tag-confirm'),
                    onPressed: _addTag,
                    child: const Text('添加'),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FilledButton(
                key: const Key('add-submit'),
                onPressed: _submit,
                child: Text(_submitLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 按模板切换的内容区。
  List<Widget> _content(NoteColors colors) {
    switch (_template) {
      case CardTemplate.cloze:
        return [
          _sectionLabel(colors, '内容', hint: '要背的地方用 ==双等号== 包起来'),
          TextField(
            key: const Key('add-cloze-input'),
            controller: _cloze,
            minLines: 2,
            maxLines: 4,
            style: TextStyle(fontSize: 13.5, color: colors.text),
            decoration: const InputDecoration(
              hintText: '例如：Flutter 的状态管理常用 ==Provider==。',
            ),
          ),
        ];
      case CardTemplate.basic:
        return [
          _sectionLabel(colors, '正面（问题）'),
          TextField(
            key: const Key('add-front-input'),
            controller: _front,
            style: TextStyle(fontSize: 13.5, color: colors.text),
            decoration: const InputDecoration(hintText: '例如：什么是闭包？'),
          ),
          _sectionLabel(colors, '背面（答案）'),
          TextField(
            key: const Key('add-back-input'),
            controller: _back,
            style: TextStyle(fontSize: 13.5, color: colors.text),
            decoration: const InputDecoration(hintText: '函数 + 它捕获的词法环境'),
          ),
        ];
      case CardTemplate.occlusion:
        return [
          _sectionLabel(colors, '图片'),
          InkWell(
            key: const Key('add-occ-pick'),
            borderRadius: BorderRadius.circular(8),
            onTap: _pickImage,
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: colors.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.image_outlined, color: colors.accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '选一张图片开始框选',
                          style: TextStyle(fontSize: 13.5, color: colors.text),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '用笔记里已插入的图片，框出要背的区域',
                          style: TextStyle(fontSize: 11, color: colors.text3),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ];
    }
  }

  Widget _sectionLabel(NoteColors colors, String text, {String? hint}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Row(
        children: [
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: colors.text3,
            ),
          ),
          if (hint != null) ...[
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                hint,
                style: TextStyle(fontSize: 11, color: colors.text3),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
