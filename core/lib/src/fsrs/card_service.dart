/// 应用服务层：闪卡业务逻辑。
///
/// 把 FSRS 调度、卡片索引、绑定关系串成 UI 可直接调用的用例。
/// 纯 Dart，无 Flutter 依赖，可单元测试。
library;

import 'card_index.dart';
import 'fsrs.dart';

/// 闪卡服务：制卡、复习、卡组统计、绑定。
class CardService {
  CardService({
    required this.index,
    FsrsScheduler? scheduler,
  }) : scheduler = scheduler ?? FsrsScheduler();

  /// 卡片索引。
  final CardIndex index;

  /// FSRS 调度器。
  final FsrsScheduler scheduler;

  /// 制作一张新卡。
  ///
  /// [deck] 卡组名；[source] 来源笔记路径；[anchor] 锚点。
  CardInfo createCard({
    required CardType type,
    required String deck,
    required String source,
    String? anchor,
    String? id,
    Occlusion? occlusion,
    String? image,
    List<String> tags = const [],
  }) {
    final card = CardInfo(
      id: id ?? _generateId(),
      type: type,
      deck: deck,
      source: source,
      anchor: anchor,
      occlusion: occlusion,
      image: image,
      tags: tags,
    );
    index.addCard(card);
    return card;
  }

  /// 从笔记里的卡片候选制作闪卡。
  List<CardInfo> createCardsFromCandidates({
    required String source,
    required String deck,
    required List<(String, String)> candidates, // (文本, 卡型)
  }) {
    final result = <CardInfo>[];
    for (final (text, type) in candidates) {
      result.add(createCard(
        type: cardTypeFromString(type),
        deck: deck,
        source: source,
        anchor: text,
      ));
    }
    return result;
  }

  /// 复习一张卡。
  ///
  /// 用 FSRS 调度，返回更新后的卡与复习记录。
  ReviewLog review(String cardId, Rating rating, {DateTime? now}) {
    final info = index.cardById(cardId);
    if (info == null) {
      throw ArgumentError('卡片不存在: $cardId');
    }
    final fsrsCard = info.toFsrsCard();
    final log = scheduler.review(fsrsCard, rating, now: now);
    info.syncFromFsrs(log.card);
    return log;
  }

  /// 所有卡组名。
  List<String> deckNames() => index.deckNames();

  /// 某卡组的统计（新/学习/复习）。
  DeckStats deckStats(String deck) => index.deckStats(deck);

  /// 新建一个空卡组。空名或重名返回 false。
  bool addDeck(String name) => index.addDeck(name);

  /// 删除卡组登记。
  void removeDeck(String name) => index.removeDeck(name);

  /// 绑定卡片（组/关联/合并）。
  void bind(BindingType type, List<String> cardIds, {String? name}) {
    index.bind(type, cardIds, name: name);
  }

  /// 某张卡在指定绑定类型下的关联卡。
  List<String> relatedCards(String cardId, BindingType type) =>
      index.relatedCardIds(cardId, type);

  /// 删除一张卡。
  void deleteCard(String cardId) => index.removeCard(cardId);

  /// 卡片现在是否该复习（未被暂停、未被搁置）。
  bool isDue(CardInfo card, {DateTime? now}) {
    final at = now ?? DateTime.now();
    if (card.suspended) return false;
    final buried = card.buriedUntil;
    if (buried != null && buried.isAfter(at)) return false;
    return true;
  }

  /// 卡片是否在「暂停」状态。
  bool isSuspended(String cardId) => index.cardById(cardId)?.suspended ?? false;

  /// 暂停 / 恢复某张卡；返回是否找到。
  bool setSuspended(String cardId, bool suspended) {
    final card = index.cardById(cardId);
    if (card == null) return false;
    card.suspended = suspended;
    return true;
  }

  /// 搁置到指定时间（默认明天零点）；返回是否找到。
  bool buryCard(String cardId, {DateTime? until}) {
    final card = index.cardById(cardId);
    if (card == null) return false;
    final now = DateTime.now();
    card.buriedUntil =
        until ?? DateTime(now.year, now.month, now.day).add(const Duration(days: 1));
    return true;
  }

  /// 取消搁置。
  bool unburyCard(String cardId) {
    final card = index.cardById(cardId);
    if (card == null) return false;
    card.buriedUntil = null;
    return true;
  }

  /// 移动卡片到别的卡组；返回是否找到。
  bool moveToDeck(String cardId, String deck) {
    final card = index.cardById(cardId);
    if (card == null) return false;
    if (deck.trim().isEmpty) return false;
    card.deck = deck.trim();
    return true;
  }

  /// 改卡片内容（锚点）；返回是否找到。
  bool updateAnchor(String cardId, String? anchor) {
    final card = index.cardById(cardId);
    if (card == null) return false;
    card.anchor = anchor;
    return true;
  }

  /// 改卡片标签；返回是否找到。
  bool updateTags(String cardId, List<String> tags) {
    final card = index.cardById(cardId);
    if (card == null) return false;
    card.tags = List<String>.of(tags);
    return true;
  }

  /// 预览四档评分的下次间隔（不改卡片状态）。
  ///
  /// 复习页「显示下次复习时长」用它给四个按钮加 `1m / 6m / 10m / 4d` 文案。
  Map<Rating, Duration> previewIntervals(String cardId, {DateTime? now}) {
    final card = index.cardById(cardId);
    if (card == null) return const {};
    final at = now ?? DateTime.now();
    final result = <Rating, Duration>{};
    for (final rating in Rating.values) {
      // scheduler.review 内部先 copy，再改副本，不会动到原卡。
      final log = scheduler.review(card.toFsrsCard(), rating, now: at);
      final due = log.card.due ?? at;
      final gap = due.difference(at);
      result[rating] = gap.isNegative ? Duration.zero : gap;
    }
    return result;
  }

  String _generateId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    return 'card-$now';
  }
}
