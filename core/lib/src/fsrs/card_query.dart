/// 卡片查询：搜索、筛选、排序、列表摘要。
///
/// 放在 core（纯 Dart）里，好处是能本机 `dart test` 全量验证——
/// app 层只负责把结果画出来。
library;

import 'card_index.dart';
import 'fsrs.dart';

/// 排序字段。
enum CardSortField {
  /// 到期时间（没有到期时间的排最后）。
  due,

  /// 卡组名，同组再按到期。
  deck,

  /// 学习状态（新 → 学习 → 重学 → 复习），同状态再按到期。
  state,

  /// 复习次数，多的在前。
  reps,
}

/// 「暂停 / 搁置」是独立于 FSRS 状态的开关，单独筛。
enum CardStatusFilter { all, suspended, buried }

/// 卡片筛选条件。
class CardFilter {
  const CardFilter({
    this.query = '',
    this.deck,
    this.type,
    this.states = const <CardState>{},
    this.status = CardStatusFilter.all,
  });

  /// 搜索词：空格分隔多个词，全部命中才算（AND），忽略大小写。
  final String query;

  /// 只留这个卡组（null / 空 = 不限）。
  final String? deck;

  /// 只留这个模板（null = 不限）。
  final CardType? type;

  /// 只留这些状态（空集 = 不限）。
  final Set<CardState> states;

  /// 暂停 / 搁置筛选。
  final CardStatusFilter status;
}

/// 卡片是否在「搁置」中（搁置到的时间还没到）。
bool isBuried(CardInfo card, {DateTime? now}) {
  final until = card.buriedUntil;
  if (until == null) return false;
  return until.isAfter(now ?? DateTime.now());
}

/// 状态文案（重学并入「学习」）。
String cardStateLabel(CardState state) => switch (state) {
      CardState.newCard => '新',
      CardState.learning => '学习',
      CardState.relearning => '学习',
      CardState.review => '复习',
    };

/// 列表里显示的内容摘要。
///
/// - 填空 / 导图：锚点原文（保留 `==`，高亮由 UI 做）
/// - 问答：只显示正面
/// - 遮挡：图片文件名（[Occlusion] 没有序号字段，不强编号）
String cardPreviewText(CardInfo card) {
  final anchor = (card.anchor ?? '').trim();
  switch (card.type) {
    case CardType.basic:
      if (anchor.isEmpty) return '（无内容）';
      return splitBasicAnchor(anchor).front;
    case CardType.occlusion:
      final name = (card.image ?? '').split('/').last;
      return name.isEmpty ? '图片遮挡卡' : '图片遮挡卡 · $name';
    case CardType.cloze:
    case CardType.mindmap:
      return anchor.isEmpty ? '（无内容）' : anchor;
  }
}

/// 搜索用的拼接串：内容 + 卡组 + 标签 + 来源，统一小写。
String cardSearchText(CardInfo card) {
  final parts = <String>[
    card.anchor ?? '',
    cardPreviewText(card),
    card.deck,
    card.tags.join(' '),
    card.source,
  ];
  return parts.join(' ').toLowerCase();
}

/// 按条件过滤卡片（保持原顺序，排序请再调 [sortCards]）。
List<CardInfo> filterCards(
  Iterable<CardInfo> cards,
  CardFilter filter, {
  DateTime? now,
}) {
  final words = filter.query
      .trim()
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((w) => w.isNotEmpty)
      .toList();
  final at = now ?? DateTime.now();
  final deck = filter.deck;
  return cards.where((card) {
    if (deck != null && deck.isNotEmpty && card.deck != deck) return false;
    if (filter.type != null && card.type != filter.type) return false;
    if (filter.states.isNotEmpty && !filter.states.contains(card.state)) {
      return false;
    }
    switch (filter.status) {
      case CardStatusFilter.all:
        break;
      case CardStatusFilter.suspended:
        if (!card.suspended) return false;
      case CardStatusFilter.buried:
        if (!isBuried(card, now: at)) return false;
    }
    if (words.isEmpty) return true;
    final hay = cardSearchText(card);
    for (final w in words) {
      if (!hay.contains(w)) return false;
    }
    return true;
  }).toList();
}

/// 排序（返回新列表，不改入参顺序）。
List<CardInfo> sortCards(List<CardInfo> cards, CardSortField field) {
  final list = List<CardInfo>.of(cards);

  int byDue(CardInfo a, CardInfo b) {
    final da = a.due;
    final db = b.due;
    if (da == null && db == null) return a.id.compareTo(b.id);
    if (da == null) return 1;
    if (db == null) return -1;
    final c = da.compareTo(db);
    return c != 0 ? c : a.id.compareTo(b.id);
  }

  switch (field) {
    case CardSortField.due:
      list.sort(byDue);
    case CardSortField.deck:
      list.sort((a, b) {
        final c = a.deck.compareTo(b.deck);
        return c != 0 ? c : byDue(a, b);
      });
    case CardSortField.state:
      list.sort((a, b) {
        final c = _stateOrder(a.state) - _stateOrder(b.state);
        return c != 0 ? c : byDue(a, b);
      });
    case CardSortField.reps:
      list.sort((a, b) {
        final c = b.reps - a.reps;
        return c != 0 ? c : byDue(a, b);
      });
  }
  return list;
}

int _stateOrder(CardState state) => switch (state) {
      CardState.newCard => 0,
      CardState.learning => 1,
      CardState.relearning => 2,
      CardState.review => 3,
    };
