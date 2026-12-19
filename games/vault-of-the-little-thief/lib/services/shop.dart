/// In-game shop catalog.
///
/// Upgrades are bought with coins earned by playing and take effect
/// immediately. Real-money bundles are catalogued here for a future
/// Google Play Billing integration; they are deliberately not purchasable
/// in the APK until matching Play Console products exist.
library;

class UpgradeDef {
  const UpgradeDef({
    required this.id,
    required this.name,
    required this.description,
    required this.costs,
  });

  final String id;
  final String name;
  final String description;

  /// Coin cost for level 1, 2, ...; length is the maximum level.
  final List<int> costs;

  int get maxLevel => costs.length;
  int? costForLevel(int ownedLevel) =>
      ownedLevel >= maxLevel ? null : costs[ownedLevel];
}

const List<UpgradeDef> upgradeCatalog = [
  UpgradeDef(
    id: 'swift_boots',
    name: 'Swift Boots',
    description: '+8% speed / level',
    costs: [100, 220, 380],
  ),
  UpgradeDef(
    id: 'spring_soles',
    name: 'Spring Soles',
    description: '+6% jump / level',
    costs: [100, 220, 380],
  ),
  UpgradeDef(
    id: 'guardian_charm',
    name: 'Guardian Charm',
    description: 'Survive one fatal trap',
    costs: [260, 520],
  ),
  UpgradeDef(
    id: 'gold_magnet',
    name: 'Gold Magnet',
    description: 'Pull nearby gold toward you',
    costs: [180, 360],
  ),
  UpgradeDef(
    id: 'secret_lens',
    name: 'Secret Lens',
    description: 'Reveal hidden treasure',
    costs: [300],
  ),
];

class RealMoneyBundle {
  const RealMoneyBundle({
    required this.productId,
    required this.name,
    required this.contents,
    required this.suggestedPriceUsd,
    required this.kind,
  });

  /// Suggested Google Play product id to create in Play Console.
  final String productId;
  final String name;
  final String contents;
  final double suggestedPriceUsd;

  /// consumable / non_consumable, matching Play Billing product types.
  final String kind;

  String get priceLabel => '\$${suggestedPriceUsd.toStringAsFixed(2)}';
}

/// Suggested launch catalog. Prices are proposals for the owner to set in
/// Play Console; Google localizes the final price and taxes per country.
const List<RealMoneyBundle> realMoneyBundles = [
  RealMoneyBundle(
    productId: 'coins_pouch_500',
    name: 'Coin Pouch',
    contents: '500 coins',
    suggestedPriceUsd: 0.99,
    kind: 'consumable',
  ),
  RealMoneyBundle(
    productId: 'starter_bundle',
    name: 'Starter Bundle',
    contents: '1,200 coins + lens',
    suggestedPriceUsd: 1.99,
    kind: 'consumable',
  ),
  RealMoneyBundle(
    productId: 'remove_ads',
    name: 'Remove Ads',
    contents: 'No ads, forever',
    suggestedPriceUsd: 2.99,
    kind: 'non_consumable',
  ),
  RealMoneyBundle(
    productId: 'master_thief_bundle',
    name: 'Master Thief Bundle',
    contents: '3,000 coins + no ads + shield',
    suggestedPriceUsd: 4.99,
    kind: 'non_consumable',
  ),
  RealMoneyBundle(
    productId: 'vault_chest_8000',
    name: 'Vault Chest',
    contents: '8,000 coins',
    suggestedPriceUsd: 9.99,
    kind: 'consumable',
  ),
];
