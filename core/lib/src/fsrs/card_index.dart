/// 卡片索引与卡片绑定。
///
/// 卡片索引存于 `.notecode/cards.json`，记录每张卡的：
/// - 来源（笔记路径 + 锚点）
/// - 卡型（基础卡 / 挖空卡 / 导图卡）
/// - 所属卡组
/// - FSRS 记忆状态
/// - 绑定关系（组 / 关联 / 合并）
///
/// 卡片内容仍写在正文里，改正文即改卡；本模块只管理「元数据 + 调度状态」。
library;

import 'dart:convert';

import '../fsrs/fsrs.dart';

/// 卡片类型。
enum CardType { basic, cloze, mindmap }

/// 卡片类型字符串转换。
String cardTypeToString(CardType t) => t.name;

CardType cardTypeFromString(String s) {
  switch (s) {
    case 'basic':
      return CardType.basic;
    case 'cloze':
      return CardType.cloze;
    case 'mindmap':
      return CardType.mindmap;
    default:
      return CardType.basic;
  }
}

/// 绑定类型。
enum BindingType { group, link, merge }

String bindingTypeToString(BindingType t) => t.name;

BindingType bindingTypeFromString(String s) {
  switch (s) {
    case 'group':
      return BindingType.group;
    case 'link':
      return BindingType.link;
    case 'merge':
      return BindingType.merge;
    default:
      return BindingType.group;
  }
}

/// 一张卡片的元数据（含 FSRS 状态）。
class CardInfo {
  CardInfo({
    required this.id,
    required this.type,
    required this.deck,
    required this.source,
    this.anchor,
    this.state = CardState.newCard,
    this.stability = 0,
    this.difficulty = 0,
    this.due,
    this.reps = 0,
    this.lapses = 0,
    this.tags = const [],
  });

  final String id;

  /// 卡片类型。
  final CardType type;

  /// 所属卡组名。
  final String deck;

  /// 来源笔记路径。
  final String source;

  /// 来源锚点（段落 ID 或挖空序号）。
  final String? anchor;

  /// FSRS 状态。
  CardState state;
  double stability;
  double difficulty;
  DateTime? due;
  int reps;
  int lapses;

  /// 附加标签。
  final List<String> tags;

  /// 转为 FSRS 卡（用于调度）。
  FsrsCard toFsrsCard() => FsrsCard(
        id: id,
        state: state,
        stability: stability,
        difficulty: difficulty,
        due: due,
        reps: reps,
        lapses: lapses,
      );

  /// 从 FSRS 卡同步回状态。
  void syncFromFsrs(FsrsCard c) {
    state = c.state;
    stability = c.stability;
    difficulty = c.difficulty;
    due = c.due;
    reps = c.reps;
    lapses = c.lapses;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': cardTypeToString(type),
        'deck': deck,
        'source': source,
        if (anchor != null) 'anchor': anchor,
        'state': state.name,
        'stability': stability,
        'difficulty': difficulty,
        if (due != null) 'due': due!.toIso8601String(),
        'reps': reps,
        'lapses': lapses,
        if (tags.isNotEmpty) 'tags': tags,
      };

  factory CardInfo.fromJson(Map<String, dynamic> json) {
    final card = CardInfo(
      id: json['id'] as String,
      type: cardTypeFromString(json['type'] as String? ?? 'basic'),
      deck: json['deck'] as String? ?? '默认',
      source: json['source'] as String? ?? '',
      anchor: json['anchor'] as String?,
      state: _stateFromString(json['state'] as String?),
      stability: (json['stability'] as num?)?.toDouble() ?? 0,
      difficulty: (json['difficulty'] as num?)?.toDouble() ?? 0,
      reps: (json['reps'] as num?)?.toInt() ?? 0,
      lapses: (json['lapses'] as num?)?.toInt() ?? 0,
      tags: (json['tags'] as List?)?.cast<String>() ?? const [],
    );
    final due = json['due'] as String?;
    if (due != null) {
      card.due = DateTime.tryParse(due);
    }
    return card;
  }
}

CardState _stateFromString(String? s) {
  switch (s) {
    case 'learning':
      return CardState.learning;
    case 'review':
      return CardState.review;
    case 'relearning':
      return CardState.relearning;
    default:
      return CardState.newCard;
  }
}

/// 一条绑定关系。
class CardBinding {
  CardBinding({
    required this.type,
    required this.cardIds,
    this.name,
  });

  /// 绑定类型：组 / 关联 / 合并。
  final BindingType type;

  /// 参与绑定的卡片 ID。
  final List<String> cardIds;

  /// 绑定组名称（可选，group 类型可用）。
  final String? name;

  Map<String, dynamic> toJson() => {
        'type': bindingTypeToString(type),
        'cardIds': cardIds,
        if (name != null) 'name': name,
      };

  factory CardBinding.fromJson(Map<String, dynamic> json) => CardBinding(
        type: bindingTypeFromString(json['type'] as String? ?? 'group'),
        cardIds: (json['cardIds'] as List).cast<String>(),
        name: json['name'] as String?,
      );
}

/// 卡组统计（新 / 学习 / 复习 计数）。
class DeckStats {
  const DeckStats({this.newCount = 0, this.learningCount = 0, this.reviewCount = 0});

  final int newCount;
  final int learningCount;
  final int reviewCount;
}

/// 卡片索引：管理所有卡片与绑定关系。
class CardIndex {
  CardIndex({List<CardInfo>? cards, List<CardBinding>? bindings, List<String>? decks})
      : cards = cards ?? [],
        bindings = bindings ?? [],
        decks = decks ?? [];

  final List<CardInfo> cards;
  final List<CardBinding> bindings;

  /// 空卡组登记表（用于支持「新建卡组」；卡组名也可由卡片反推）。
  final List<String> decks;

  /// 添加一张卡。
  void addCard(CardInfo card) => cards.add(card);

  /// 按 ID 查卡。
  CardInfo? cardById(String id) {
    for (final c in cards) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// 删除一张卡（含其绑定关系中的引用）。
  void removeCard(String id) {
    cards.removeWhere((c) => c.id == id);
    for (final b in bindings) {
      b.cardIds.removeWhere((cid) => cid == id);
    }
    bindings.removeWhere((b) => b.cardIds.length < 2);
  }

  /// 按卡组名分组卡片。
  Map<String, List<CardInfo>> cardsByDeck() {
    final result = <String, List<CardInfo>>{};
    for (final c in cards) {
      result.putIfAbsent(c.deck, () => []).add(c);
    }
    return result;
  }

  /// 所有卡组名（登记表 ∪ 卡片反推，去重，按名称排序）。
  List<String> deckNames() {
    final names = <String>{...decks, ...cards.map((c) => c.deck)};
    return names.toList()..sort();
  }

  /// 新建一个空卡组（仅登记，不建卡）。空名或重名返回 false。
  bool addDeck(String name) {
    if (name.trim().isEmpty) return false;
    if (decks.contains(name) || cards.any((c) => c.deck == name)) return false;
    decks.add(name);
    return true;
  }

  /// 删除卡组登记（不删除组内卡片；组内卡片仍会通过反推显示该组名）。
  void removeDeck(String name) {
    decks.remove(name);
  }

  /// 某卡组的统计（新 / 学习 / 复习）。
  DeckStats deckStats(String deck) {
    var newCount = 0;
    var learningCount = 0;
    var reviewCount = 0;
    for (final c in cards) {
      if (c.deck != deck) continue;
      switch (c.state) {
        case CardState.newCard:
          newCount++;
        case CardState.learning:
        case CardState.relearning:
          learningCount++;
        case CardState.review:
          reviewCount++;
      }
    }
    return DeckStats(
      newCount: newCount,
      learningCount: learningCount,
      reviewCount: reviewCount,
    );
  }

  /// 创建一条绑定（组/关联/合并）。
  ///
  /// 要求至少 2 张卡。
  void bind(BindingType type, List<String> cardIds, {String? name}) {
    if (cardIds.length < 2) {
      throw ArgumentError('绑定至少需要 2 张卡片');
    }
    // 校验卡片存在
    for (final id in cardIds) {
      if (cardById(id) == null) {
        throw ArgumentError('卡片不存在: $id');
      }
    }
    bindings.add(CardBinding(type: type, cardIds: List.from(cardIds), name: name));
  }

  /// 解除某张卡参与的所有绑定。
  void unbindCard(String cardId) {
    for (final b in bindings) {
      b.cardIds.removeWhere((cid) => cid == cardId);
    }
    bindings.removeWhere((b) => b.cardIds.length < 2);
  }

  /// 查找某张卡参与的所有绑定。
  List<CardBinding> bindingsOf(String cardId) {
    return bindings.where((b) => b.cardIds.contains(cardId)).toList();
  }

  /// 查找某张卡在某个绑定类型下的关联卡 ID（排除自身）。
  List<String> relatedCardIds(String cardId, BindingType type) {
    final result = <String>[];
    for (final b in bindings) {
      if (b.type != type) continue;
      if (!b.cardIds.contains(cardId)) continue;
      for (final id in b.cardIds) {
        if (id != cardId && !result.contains(id)) result.add(id);
      }
    }
    return result;
  }

  /// 序列化为 cards.json 的结构。
  Map<String, dynamic> toJson() => {
        'cards': cards.map((c) => c.toJson()).toList(),
        'bindings': bindings.map((b) => b.toJson()).toList(),
        'decks': decks,
      };

  /// 从 cards.json 结构解析。
  factory CardIndex.fromJson(Map<String, dynamic> json) {
    final cards = (json['cards'] as List?)
            ?.map((e) => CardInfo.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    final bindings = (json['bindings'] as List?)
            ?.map((e) => CardBinding.fromJson(e as Map<String, dynamic>))
            .toList() ??
        [];
    final decks = (json['decks'] as List?)?.cast<String>() ?? const [];
    return CardIndex(cards: cards, bindings: bindings, decks: decks);
  }

  /// 序列化为 JSON 字符串。
  String encode() => jsonEncode(toJson());

  /// 从 JSON 字符串解析。
  factory CardIndex.decode(String text) {
    if (text.trim().isEmpty) return CardIndex();
    return CardIndex.fromJson(jsonDecode(text) as Map<String, dynamic>);
  }
}
