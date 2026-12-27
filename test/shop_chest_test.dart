import 'package:emu_acik_artirma/app/config.dart';
import 'package:emu_acik_artirma/core/wallet.dart';
import 'package:emu_acik_artirma/screens/friends_screen.dart';
import 'package:emu_acik_artirma/screens/shop_screen.dart';
import 'package:emu_acik_artirma/social/referral.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppSettings.init();
  });

  Future<void> open(WidgetTester t, Widget page) async {
    t.view.physicalSize = const Size(360, 740);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(home: page));
    await t.pump(const Duration(milliseconds: 500));
  }

  testWidgets('mağazada günlük sandık görünür, haklar bitince düğme kalkar', (t) async {
    await open(t, const ShopScreen());
    // Vitrin en üstte: sandık onun altında, biraz kaydırınca gelir.
    t.state<ScrollableState>(find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).first).position.jumpTo(450);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.text('Günlük sandık'), findsOneWidget);
    expect(find.text('AÇ'), findsOneWidget);
    for (var i = 0; i < 3; i++) {
      Wallet.instance.openChest();
    }
    await t.pump();
    expect(find.text('AÇ'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('davet kartı yalnız kod gelince görünür', (t) async {
    addTearDown(() => Referral.instance.code = null);
    await open(t, const FriendsScreen());
    expect(find.text('Davet kodun mu var? Gir'), findsNothing);
    await t.pumpWidget(const SizedBox());
    Referral.instance.code = 'A1B2C3D';
    await open(t, const FriendsScreen());
    expect(find.text('A1B2C3D'), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
  });
}
