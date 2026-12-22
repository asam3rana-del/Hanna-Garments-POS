import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:ah_developer_kiryana_store/db/app_database.dart';
import 'package:ah_developer_kiryana_store/db/dashboard_board_repository.dart';
import 'package:ah_developer_kiryana_store/db/expense_repository.dart';
import 'package:ah_developer_kiryana_store/db/sale_repository.dart';
import 'package:ah_developer_kiryana_store/db/shoe_repository.dart';
import 'package:ah_developer_kiryana_store/desktop/desktop_prefs.dart';
import 'package:ah_developer_kiryana_store/models/shoe.dart';
import 'package:ah_developer_kiryana_store/screens/dashboard_screen.dart';
import 'package:ah_developer_kiryana_store/services/session.dart';
import 'package:ah_developer_kiryana_store/theme/app_theme.dart';
import 'package:ah_developer_kiryana_store/theme/theme_manager.dart';
import 'package:ah_developer_kiryana_store/utils/loc.dart';
import 'package:ah_developer_kiryana_store/widgets/dash_board.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  final board = DashboardBoardRepository.instance;
  final shoes = ShoeRepository.instance;

  Future<void> open(String role) async {
    SharedPreferences.setMockInitialValues({});
    await AppDatabase.instance.close();
    await databaseFactory.setDatabasesPath((await Directory.systemTemp.createTemp('dash_')).path);
    Session.username = 'malik';
    Session.role = 'admin';
    await shoes.createArticle(const ShoeArticleDraft(
        article: '102 Polo', brand: 'Local', category: 'Polo', colors: ['Black', 'Navy'], sizes: ['M', 'L', 'XL'], cost: 700, salePrice: 1200),
        opening: {for (final c in ['Black', 'Navy']) for (final s in ['M', 'L', 'XL']) '$c|$s': 40});
    await shoes.createArticle(
        const ShoeArticleDraft(article: 'Denim 501', brand: 'Outlaw', category: 'Jeans', colors: ['Blue'], sizes: ['30', '32', '34'], cost: 1400, salePrice: 2200),
        opening: {'Blue|30': 6, 'Blue|32': 30});
    Session.role = role;
  }

  Future<String> sell(String article, int variant, double qty, int daysAgo, {double? paid, String customer = ''}) async {
    final v = (await shoes.articles()).firstWhere((a) => a.article == article).variants[variant];
    final now = DateTime.now();
    final total = qty * v.product.salePrice;
    return SaleRepository.instance.saveSale(
      lines: [
        SaleLine(
            itemName: v.product.name, barcode: v.product.barcode, qty: qty, unit: 'pcs', unitPrice: v.product.salePrice, cost: v.product.cost * qty, amount: total, mainUnit: 'pcs'),
      ],
      customerName: customer,
      discountInput: 0,
      paidInput: paid ?? total,
      saleType: 'retail',
      saleDateMillis: (daysAgo == 0 ? now : DateTime(now.year, now.month, now.day - daysAgo, 12)).millisecondsSinceEpoch,
      overrideCreditLimit: true,
    );
  }

  tearDown(() {
    DesktopPrefs.debugIsDesktop = null;
    ThemeManager.isDark.value = false;
    Loc.language.value = 'en';
    Session.username = null;
    Session.role = 'cashier';
  });

  test('muddat aur chart ke nuqte: koi din na chhute, na dohra gina jaye', () {
    final now = DateTime(2026, 3, 31, 15);
    for (final (p, n) in const [(DashPeriod.days30, 30), (DashPeriod.months3, 13), (DashPeriod.year, 12)]) {
      final s = DashSpan.of(p, now);
      expect(s.buckets.length, n);
      expect(s.buckets.first, s.start, reason: '$p');
      expect(s.prevEnd.isAfter(s.start), isFalse);
      final days = <String, double>{};
      for (var d = s.start; d.isBefore(s.end); d = DateTime(d.year, d.month, d.day + 1)) {
        days[d.toIso8601String().substring(0, 10)] = 1;
      }
      expect(bucketTotals(s.buckets, days).fold(0.0, (a, b) => a + b), days.length, reason: '$p');
    }
    expect(DashSpan.of(DashPeriod.year, now).buckets.map((d) => d.month), [4, 5, 6, 7, 8, 9, 10, 11, 12, 1, 2, 3]);
    expect(percentChange(150, 100), 50);
    expect(percentChange(50, 100), -50);
    expect(percentChange(50, 0), isNull);
    expect([dashShort(950), dashShort(1500), dashShort(250000), dashShort(12000000)], ['950', '1.5k', '2.5L', '1.2cr']);
    expect(dashRs(-1200), '-Rs 1,200');
  });

  test('admin: figures, wapas bill bahar, kharcha aur top maal', () async {
    await open('admin');
    await sell('102 Polo', 0, 5, 0);
    await sell('102 Polo', 1, 3, 10);
    await sell('Denim 501', 0, 2, 3, paid: 1000, customer: 'Ali');
    await sell('Denim 501', 1, 1, 40); // pichhli muddat
    final back = await sell('Denim 501', 1, 9, 1);
    await (await AppDatabase.instance.database).update('sales', {'status': 'returned'}, where: 'invoice=?', whereArgs: [back]);
    await ExpenseRepository.instance.save(category: 'Rent', amount: 1500, method: 'cash');
    final d = await board.load(DashPeriod.days30, articles: await shoes.articles());
    expect([d.now.sale, d.now.bills, d.now.pieces, d.now.expenses], [14000, 3, 10, 1500]);
    expect(d.now.profit, 14000 - (8 * 700 + 2 * 1400) - 1500);
    expect(d.before.sale, 2200);
    expect(d.saleLine.last, 6000);
    expect(d.saleLine.fold(0.0, (a, b) => a + b), 14000);
    expect(d.expenseLine!.last, 1500);
    expect(d.top.map((x) => (x.name, x.sold)), [('102 Polo', 8.0), ('Denim 501', 2.0)]);
    final ali = d.live.firstWhere((x) => x.customer == 'Ali');
    expect([ali.total, ali.due, ali.pieces], [4400, 3400, 2]);
    expect(d.live.where((x) => x.returned).single.invoice, back);
    final y = await board.load(DashPeriod.year, articles: await shoes.articles());
    expect(y.saleLine.fold(0.0, (a, b) => a + b), y.now.sale);
    expect(y.now.sale, 16200);
  });

  test('cashier ko sirf aaj; manager ko munafa nahi', () async {
    await open('cashier');
    await sell('102 Polo', 0, 1, 0);
    await sell('102 Polo', 0, 1, 5);
    final d = await board.load(DashPeriod.year);
    expect([d.period, d.now.sale, d.now.profit, d.now.expenses, d.expenseLine], [DashPeriod.today, 1200, null, null, null]);
    expect([d.top, d.live], [isEmpty, isEmpty]);
    Session.role = 'manager';
    final m = await board.load(DashPeriod.days30);
    expect(m.now.sale, 2400);
    expect(m.now.profit, isNull);
  });

  Future<void> wait(WidgetTester t, [int n = 14]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  for (final (name, w, h, desktop, role, urdu) in const [
    ('phone', 360.0, 3400.0, false, 'admin', false),
    ('tablet khara', 800.0, 1700.0, false, 'admin', false),
    ('tablet leta', 1280.0, 1500.0, false, 'manager', false),
    ('pc', 1240.0, 1500.0, true, 'admin', false),
    ('phone urdu', 360.0, 3400.0, false, 'admin', true),
    ('cashier phone', 360.0, 2600.0, false, 'cashier', false),
  ]) {
    testWidgets('dashboard: $name', (t) async {
      t.view.physicalSize = Size(w, h);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      DesktopPrefs.debugIsDesktop = desktop;
      Loc.language.value = urdu ? 'ur' : 'en';
      final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
      await t.runAsync(() async {
        final roboto = FontLoader('Roboto');
        for (final n in const ['Regular', 'Bold', 'Black']) {
          roboto.addFont(Future.value(ByteData.sublistView(File('$fonts/Roboto-$n.ttf').readAsBytesSync())));
        }
        await roboto.load();
        await (FontLoader('MaterialIcons')..addFont(Future.value(ByteData.sublistView(File('$fonts/MaterialIcons-Regular.otf').readAsBytesSync())))).load();
        await open(role);
        for (var i = 0; i < 45; i += 2) {
          await sell(i % 3 == 0 ? 'Denim 501' : '102 Polo', i % 3 == 0 ? 1 : i % 5, 1 + (i * 7 % 4), i, paid: i == 4 ? 500 : null, customer: i == 4 ? 'Ali Raza' : '');
        }
        await ExpenseRepository.instance.save(category: 'Rent', amount: 3500, method: 'cash');
      });
      await t.pumpWidget(MaterialApp(theme: AppTheme.build(ThemeManager.palette, false), debugShowCheckedModeBanner: false, home: Directionality(textDirection: urdu ? TextDirection.rtl : TextDirection.ltr, child: const DashboardScreen())));
      await wait(t, 30);
      if (find.byType(AlertDialog).evaluate().isNotEmpty) {
        await t.tap(find.descendant(of: find.byType(AlertDialog), matching: find.byType(TextButton)).first);
        await wait(t, 6);
      }
      expect(t.takeException(), isNull);
      final seesPeriods = role != 'cashier';
      expect(find.byType(DashChart), seesPeriods ? findsOneWidget : findsNothing);
      expect(find.byType(DashLiveSales), seesPeriods ? findsOneWidget : findsNothing);
      expect(find.text(Loc.t('Net profit', 'خالص منافع')), role == 'admin' ? findsOneWidget : findsNothing);
      final shots = Platform.environment['DASH_SHOTS'];
      if (shots != null) await expectLater(find.byType(MaterialApp), matchesGoldenFile('$shots/$name.png'));
      if (seesPeriods) {
        await t.tap(find.text(Loc.t('Year', 'سال')).first);
        await wait(t, 8);
        await t.tapAt(t.getCenter(find.byType(DashChart)));
        await t.pump();
        expect(find.textContaining('  •  ${Loc.t('Sale', 'سیل')} Rs'), findsOneWidget);
        expect(t.takeException(), isNull);
      }
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 10));
    });
  }
}
