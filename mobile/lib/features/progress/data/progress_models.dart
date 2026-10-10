class AchievementItem {
  const AchievementItem({
    required this.id,
    required this.code,
    required this.name,
    required this.description,
    required this.rewardCoins,
    required this.unlocked,
    required this.badgeAssetKey,
  });

  final String id;
  final String code;
  final String name;
  final String description;
  final int rewardCoins;
  final bool unlocked;
  final String? badgeAssetKey;

  factory AchievementItem.fromJson(Map<String, dynamic> json) => AchievementItem(
        id: json['id'] as String,
        code: json['code'] as String,
        name: json['name'] as String,
        description: json['description'] as String? ?? '',
        rewardCoins: json['reward_coins'] as int,
        unlocked: json['unlocked'] as bool,
        badgeAssetKey: json['badge_asset_key'] as String?,
      );
}

class AchievementList {
  const AchievementList({required this.coins, required this.items});

  final int coins;
  final List<AchievementItem> items;

  static const empty = AchievementList(coins: 0, items: []);

  factory AchievementList.fromJson(Map<String, dynamic> json) => AchievementList(
        coins: json['coins'] as int,
        items: [
          for (final row in json['items'] as List<dynamic>)
            AchievementItem.fromJson(row as Map<String, dynamic>),
        ],
      );
}

class MilestoneItem {
  const MilestoneItem({
    required this.id,
    required this.code,
    required this.orderIndex,
    required this.name,
    required this.description,
    required this.priceCoins,
    required this.unlocked,
    required this.available,
  });

  final String id;
  final String code;
  final int orderIndex;
  final String name;
  final String description;
  final int priceCoins;
  final bool unlocked;
  final bool available;

  factory MilestoneItem.fromJson(Map<String, dynamic> json) => MilestoneItem(
        id: json['id'] as String,
        code: json['code'] as String,
        orderIndex: json['order_index'] as int,
        name: json['name'] as String,
        description: json['description'] as String? ?? '',
        priceCoins: json['price_coins'] as int,
        unlocked: json['unlocked'] as bool,
        available: json['available'] as bool,
      );
}

class MilestoneList {
  const MilestoneList({required this.coins, required this.items});

  final int coins;
  final List<MilestoneItem> items;

  factory MilestoneList.fromJson(Map<String, dynamic> json) => MilestoneList(
        coins: json['coins'] as int,
        items: [
          for (final row in json['items'] as List<dynamic>)
            MilestoneItem.fromJson(row as Map<String, dynamic>),
        ],
      );
}

class UnlockResult {
  const UnlockResult({required this.coins, required this.item});

  final int coins;
  final MilestoneItem item;

  factory UnlockResult.fromJson(Map<String, dynamic> json) => UnlockResult(
        coins: json['coins'] as int,
        item: MilestoneItem.fromJson(json['item'] as Map<String, dynamic>),
      );
}

class AdviceItem {
  const AdviceItem({
    required this.id,
    required this.milestoneLevel,
    required this.severity,
    required this.title,
    required this.body,
    required this.locked,
  });

  final String id;
  final int milestoneLevel;
  final String severity;
  final String title;
  final String body;
  final bool locked;

  factory AdviceItem.fromJson(Map<String, dynamic> json) => AdviceItem(
        id: json['id'] as String,
        milestoneLevel: json['milestone_level'] as int,
        severity: json['severity'] as String,
        title: json['title'] as String,
        body: json['body'] as String? ?? '',
        locked: json['locked'] as bool,
      );
}

class AdviceList {
  const AdviceList({required this.disclaimer, required this.items});

  final String disclaimer;
  final List<AdviceItem> items;

  static const empty = AdviceList(
    disclaimer: 'Bu içerik genel bilgilendirme amaçlıdır, yatırım tavsiyesi değildir.',
    items: [],
  );

  factory AdviceList.fromJson(Map<String, dynamic> json) => AdviceList(
        disclaimer: json['disclaimer'] as String,
        items: [
          for (final row in json['items'] as List<dynamic>) AdviceItem.fromJson(row as Map<String, dynamic>),
        ],
      );
}
