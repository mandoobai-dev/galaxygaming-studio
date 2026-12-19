import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:thief_vault/engine/levels.dart';
import 'package:thief_vault/engine/world.dart';
import 'package:thief_vault/main.dart';
import 'package:thief_vault/services/monetization.dart';
import 'package:thief_vault/services/progress_store.dart';
import 'package:thief_vault/services/shop.dart';
import 'package:thief_vault/services/sound_service.dart';

Future<void> pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

void main() {
  test('coins are earned by completing vaults and spent on upgrades', () {
    final progress = Progress();
    final award = progress.recordCompletion(
        1,
        const LevelResult(gold: 8, treasures: 1, deaths: 0, seconds: 31),
        allLevels.length);
    expect(award, 150 + 8 * 20 + 100);
    expect(progress.coins, award);
    final boots = upgradeCatalog.firstWhere((u) => u.id == 'swift_boots');
    expect(progress.buyUpgrade(boots), isTrue);
    expect(progress.upgradeLevel('swift_boots'), 1);
    expect(progress.coins, award - 100);
    // Replay pays less than a first clear but still pays.
    final replay = progress.recordCompletion(
        1,
        const LevelResult(gold: 8, treasures: 1, deaths: 0, seconds: 31),
        allLevels.length);
    expect(replay, 40);
    // Unaffordable and maxed upgrades never spend coins.
    final poor = Progress(coins: 10);
    expect(poor.buyUpgrade(boots), isFalse);
    expect(poor.coins, 10);
  });

  test('pre-shop progress seeds coins from gold already stolen', () {
    final progress = Progress.fromJson({
      'unlockedLevels': 3,
      'best': {
        '1': {'gold': 8, 'treasures': 1, 'deaths': 0, 'seconds': 31.0},
      },
    });
    expect(progress.coins, 8 * 20 + 100);
    expect(progress.musicMuted, isFalse);
    expect(progress.adsRemoved, isFalse);
  });

  test('upgrades change the thief: speed, jump, magnet, shield', () {
    const upgrades = PlayerUpgrades(
        swiftBoots: 3, springSoles: 3, guardianCharm: 1, goldMagnet: 2);
    expect(upgrades.runSpeedMultiplier, greaterThan(1.2));
    expect(upgrades.jumpMultiplier, greaterThan(1.15));
    expect(upgrades.goldMagnetRadius, greaterThan(100));
    final world = World(level1, upgrades: upgrades);
    expect(world.shieldCharges, 1);
    // Walk into the floor spikes: the charm saves the thief once.
    world.px = 480;
    world.py = 492 - World.playerH;
    for (var i = 0; i < 10 && world.shieldCharges > 0; i++) {
      world.step(const Input());
    }
    expect(world.shieldCharges, 0);
    expect(world.dead, isFalse);
    expect(world.deaths, 0);
  });

  test('ads stay off until AdMob is linked, and off for Remove Ads', () {
    const ads = DisabledAdService();
    expect(ads.isConfigured, isFalse);
    expect(
        ads.canShow(AdPlacement.interstitialAfterLevel,
            adsRemoved: false, completions: 3),
        isFalse);
    expect(
        ads.canShow(AdPlacement.rewardedRevive, adsRemoved: true),
        isFalse);
    const configured = DisabledAdService(MonetizationConfig(
      adMobAppId: 'app',
      rewardedUnitId: 'rewarded',
      interstitialUnitId: 'interstitial',
    ));
    expect(
        configured.canShow(AdPlacement.interstitialAfterLevel,
            adsRemoved: false, completions: 3),
        isTrue);
    expect(
        configured.canShow(AdPlacement.interstitialAfterLevel,
            adsRemoved: false, completions: 4),
        isFalse);
    expect(
        configured.canShow(AdPlacement.interstitialAfterLevel,
            adsRemoved: true, completions: 3),
        isFalse);
  });

  test('music tracks: menu plus a mood per world, mute is separate', () {
    expect(MusicTrack.forLevel(1), MusicTrack.level1);
    expect(MusicTrack.forLevel(2), MusicTrack.level2);
    expect(MusicTrack.forLevel(3), MusicTrack.level3);
    final sound = SilentSoundService();
    sound.startMusic(MusicTrack.level2);
    expect(sound.currentTrack, MusicTrack.level2);
    expect(sound.musicPlaying, isTrue);
    sound.musicMuted = true;
    sound.startMusic(MusicTrack.level3);
    expect(sound.musicPlaying, isFalse);
  });

  testWidgets('shop fits a short phone, buys with coins, bundles honest',
      (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final progress = Progress(coins: 500);
    await tester.pumpWidget(ThiefVaultApp(
      store: MemoryProgressStore(),
      sound: SilentSoundService(),
      initialProgress: progress,
      showIntro: false,
    ));
    await pumpFrames(tester, 5);
    await tester.tap(find.text('Shop'));
    await pumpFrames(tester, 5);
    expect(find.text('Thief Shop'), findsOneWidget);
    expect(find.byType(Scrollable), findsNothing);
    expect(find.text('Swift Boots'), findsOneWidget);
    expect(find.text('Remove Ads'), findsOneWidget);
    expect(find.text(r'$2.99'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Buy Swift Boots with earned coins.
    await tester.tap(find.text('100 coins').first);
    await pumpFrames(tester, 5);
    expect(progress.upgradeLevel('swift_boots'), 1);
    expect(progress.coins, 400);
    // A real-money bundle never fakes a payment.
    await tester.tap(find.text('Soon').first);
    await pumpFrames(tester, 5);
    expect(find.textContaining('Google Play Billing'), findsOneWidget);
    expect(progress.adsRemoved, isFalse);
    // System back returns to the menu.
    await tester.binding.handlePopRoute();
    await pumpFrames(tester, 5);
    expect(find.text('Start heist'), findsOneWidget);
  });
}
