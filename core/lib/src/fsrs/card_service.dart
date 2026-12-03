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

  String _generateId() {
    final now = DateTime.now().microsecondsSinceEpoch;
    return 'card-$now';
  }
}
