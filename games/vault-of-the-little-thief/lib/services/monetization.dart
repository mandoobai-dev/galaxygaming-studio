/// Monetization seams for a future AdMob + Google Play Billing link-up.
///
/// Nothing here shows a real ad or takes a real payment. The owner must
/// create an AdMob account/app and Play Console products, then supply the
/// real app/unit/product IDs and wire the official SDKs. Until then every
/// placement is a no-op and the shop labels bundles as coming soon, so no
/// player is ever shown a fake purchase or a fake ad.
library;

enum AdPlacement {
  /// Optional, player-chosen: revive or double completion coins.
  rewardedRevive,
  rewardedDoubleCoins,

  /// At most once every three completions, never during gameplay.
  interstitialAfterLevel,
}

class MonetizationConfig {
  const MonetizationConfig({
    this.adMobAppId = '',
    this.rewardedUnitId = '',
    this.interstitialUnitId = '',
    this.billingEnabled = false,
  });

  final String adMobAppId;
  final String rewardedUnitId;
  final String interstitialUnitId;
  final bool billingEnabled;

  bool get adsConfigured =>
      adMobAppId.isNotEmpty &&
      rewardedUnitId.isNotEmpty &&
      interstitialUnitId.isNotEmpty;
}

/// Shipping configuration: intentionally unconfigured. The owner's real
/// IDs belong in a release build configuration, never invented here.
const MonetizationConfig shippingMonetization = MonetizationConfig();

abstract class AdService {
  bool get isConfigured;

  /// Whether [placement] may be offered right now. Always false until
  /// AdMob is linked, and always false for Remove Ads owners.
  bool canShow(AdPlacement placement,
      {required bool adsRemoved, int completions = 0});

  /// Show an ad; completes true only when a real ad was watched.
  Future<bool> show(AdPlacement placement);
}

/// Safe default used until the owner links AdMob.
class DisabledAdService implements AdService {
  const DisabledAdService([this.config = shippingMonetization]);
  final MonetizationConfig config;

  @override
  bool get isConfigured => config.adsConfigured;

  @override
  bool canShow(AdPlacement placement,
      {required bool adsRemoved, int completions = 0}) {
    if (adsRemoved || !isConfigured) return false;
    if (placement == AdPlacement.interstitialAfterLevel) {
      return completions > 0 && completions % 3 == 0;
    }
    return true;
  }

  @override
  Future<bool> show(AdPlacement placement) async => false;
}
