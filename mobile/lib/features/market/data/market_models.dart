class MarketItem {
  const MarketItem({
    required this.id,
    required this.code,
    required this.type,
    required this.name,
    required this.description,
    required this.price,
    required this.assetKey,
    required this.owned,
    required this.equipped,
  });

  final String id;
  final String code;
  final String type;
  final String name;
  final String description;
  final int price;
  final String assetKey;
  final bool owned;
  final bool equipped;

  MarketItem copyWith({bool? owned, bool? equipped}) => MarketItem(
        id: id,
        code: code,
        type: type,
        name: name,
        description: description,
        price: price,
        assetKey: assetKey,
        owned: owned ?? this.owned,
        equipped: equipped ?? this.equipped,
      );

  factory MarketItem.fromJson(Map<String, dynamic> json) => MarketItem(
        id: json['id'] as String,
        code: json['code'] as String,
        type: json['type'] as String,
        name: json['name'] as String,
        description: json['description'] as String? ?? '',
        price: json['price'] as int,
        assetKey: json['asset_key'] as String,
        owned: json['owned'] as bool,
        equipped: json['equipped'] as bool,
      );
}

class Inventory {
  const Inventory({
    required this.coins,
    required this.items,
    this.theme,
    this.frame,
    this.avatar,
    this.streakIcon,
    this.badges = const [],
  });

  static const empty = Inventory(coins: 0, items: []);

  final int coins;
  final List<MarketItem> items;
  final MarketItem? theme;
  final MarketItem? frame;
  final MarketItem? avatar;
  final MarketItem? streakIcon;
  final List<MarketItem> badges;

  factory Inventory.fromJson(Map<String, dynamic> json) => Inventory(
        coins: json['coins'] as int,
        items: [
          for (final row in json['items'] as List<dynamic>)
            MarketItem.fromJson(row as Map<String, dynamic>),
        ],
        theme: _item(json['theme']),
        frame: _item(json['frame']),
        avatar: _item(json['avatar']),
        streakIcon: _item(json['streak_icon']),
        badges: [
          for (final row in json['badges'] as List<dynamic>? ?? const [])
            MarketItem.fromJson(row as Map<String, dynamic>),
        ],
      );
}

MarketItem? _item(Object? value) =>
    value is Map<String, dynamic> ? MarketItem.fromJson(value) : null;

class PurchaseResult {
  const PurchaseResult({required this.item, required this.coins});

  final MarketItem item;
  final int coins;

  factory PurchaseResult.fromJson(Map<String, dynamic> json) => PurchaseResult(
        item: MarketItem.fromJson(json['item'] as Map<String, dynamic>),
        coins: json['coins'] as int,
      );
}
