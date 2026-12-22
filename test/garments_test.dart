import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:ah_developer_kiryana_store/db/app_database.dart';
import 'package:ah_developer_kiryana_store/db/purchase_repository.dart';
import 'package:ah_developer_kiryana_store/db/sale_repository.dart';
import 'package:ah_developer_kiryana_store/db/shoe_repository.dart';
import 'package:ah_developer_kiryana_store/models/product.dart';
import 'package:ah_developer_kiryana_store/models/shoe.dart';
import 'package:ah_developer_kiryana_store/models/sized_kind.dart';
import 'package:ah_developer_kiryana_store/screens/sale_screen.dart';
import 'package:ah_developer_kiryana_store/screens/shoe_article_form_screen.dart';
import 'package:ah_developer_kiryana_store/screens/shoe_purchase_grid_screen.dart';
import 'package:ah_developer_kiryana_store/screens/about_screen.dart';
import 'package:ah_developer_kiryana_store/screens/dashboard_screen.dart';
import 'package:ah_developer_kiryana_store/screens/reports_screen.dart';
import 'package:ah_developer_kiryana_store/screens/settings_screen.dart';
import 'package:ah_developer_kiryana_store/screens/shoe_articles_screen.dart';
import 'package:ah_developer_kiryana_store/screens/shoe_exchange_screen.dart';
import 'package:ah_developer_kiryana_store/screens/shoe_old_stock_screen.dart';
import 'package:ah_developer_kiryana_store/screens/shoe_size_report_screen.dart';
import 'package:ah_developer_kiryana_store/services/session.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;
  final repo = ShoeRepository.instance;

  Future<void> open() async {
    SharedPreferences.setMockInitialValues({});
    await AppDatabase.instance.close();
    await databaseFactory.setDatabasesPath((await Directory.systemTemp.createTemp('grm_')).path);
    Session.username = 'malik';
    Session.role = 'admin';
  }

  tearDown(() {
    Session.username = null;
    Session.role = 'cashier';
  });

  const polo = ShoeArticleDraft(
      article: '102 Polo', brand: 'Local', category: 'Polo', colors: ['Black', 'Navy'], sizes: ['M', 'L', 'XL'], cost: 700, salePrice: 1200);

  Future<String> sell(ShoeVariant v, double qty) => SaleRepository.instance.saveSale(
        lines: [
          SaleLine(
              itemName: v.product.name, barcode: v.product.barcode, qty: qty, unit: 'pcs', unitPrice: v.product.salePrice,
              cost: v.product.cost, amount: qty * v.product.salePrice, mainUnit: 'pcs'),
        ],
        customerName: '',
        discountInput: 0,
        paidInput: qty * v.product.salePrice,
        saleType: 'retail',
        saleDateMillis: DateTime.now().millisecondsSinceEpoch,
      );

  test('sizes: range, chhote harf, 2XL = XXL, saal, mahine, tarteeb', () {
    expect(parseSizes('S-XXL'), ['S', 'M', 'L', 'XL', 'XXL']);
    expect(parseSizes('xl, s, 2xl, XXL, m, 3xl'), ['S', 'M', 'XL', 'XXL', '3XL']);
    expect(parseSizes('10-11Y, 2-3y, 0-3M, 6-9M, L, 32'), ['32', 'L', '0-3M', '6-9M', '2-3Y', '10-11Y']);
    expect(parseSizes('15, 14.5'), ['14.5', '15']);
    for (final v in SizedKind.garments.sizePresets.values) {
      expect(parseSizes(v), v.split(','), reason: v); // har preset pehle se tarteeb mein
    }
    expect(shoeVariantName('102 Polo', 'Black', 'XL'), '102 Polo Black (XL)');
    expect(SizedKind.t('5 pairs', '5 جوڑے'), '5 pieces');
    expect(SizedKind.t('No shoe bill found.', ''), 'No garment bill found.');
  });

  test('article, bikri, size exchange, sale, report — asli database par', () async {
    await open();
    expect(await repo.createArticle(polo, opening: {'Black|M': 5, 'Black|L': 3, 'Navy|M': 2}), 6);
    var a = (await repo.articles()).single;
    expect(a.sizes, ['M', 'L', 'XL']);
    final m = a.cell('Black', 'M')!, l = a.cell('Black', 'L')!;
    expect(m.product.barcode, startsWith('G'));
    expect(m.product.unit, 'pcs');
    expect(m.product.searchTag, 'grm|102 Polo|Black|M|Gents|Local');
    expect(m.product.matchesQuery('polo black'), isTrue);

    final inv = await sell(m, 1);
    expect((await repo.recentShoeSales()).single.invoice, inv);
    expect((await repo.sales()).single.variant.size, 'M');
    final db = await AppDatabase.instance.database;
    final item = (await db.query('sale_items', where: 'invoice=?', whereArgs: [inv])).single;
    final r = await repo.exchange(invoice: inv, saleItemId: item['id'] as int, newItem: l.product);
    expect(r.error, isNull);
    expect(r.difference, 0);
    a = (await repo.articles()).single;
    expect(a.cell('Black', 'M')!.stock, 5);
    expect(a.cell('Black', 'L')!.stock, 2);

    // Ek se zyada piece: nayi line ki laagat poori (2 x 700), warna munafa zyada dikhta.
    final two = await sell(a.cell('Black', 'M')!, 2);
    final line = (await db.query('sale_items', where: 'invoice=?', whereArgs: [two])).single;
    final r2 = await repo.exchange(invoice: two, saleItemId: line['id'] as int, newItem: a.cell('Navy', 'M')!.product, qty: 2);
    expect((await db.query('sale_items', where: 'invoice=?', whereArgs: [r2.newInvoice])).single['cost'], 1400);
    await repo.exchange(invoice: r2.newInvoice!, saleItemId: (await db.query('sale_items', where: 'invoice=?', whereArgs: [r2.newInvoice])).single['id'] as int, newItem: a.cell('Black', 'L')!.product, qty: 2);
    a = (await repo.articles()).single;

    expect(await repo.startSale(a, percent: 25), 6);
    a = (await repo.articles()).single;
    expect([a.salePrice, a.salePercent], [900, 25]);
    await repo.endSale(a);
    expect((await repo.articles()).single.salePrice, 1200);

  });

  Future<void> wait(WidgetTester t, [int n = 14]) async {
    for (var i = 0; i < n; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  void view(WidgetTester t, double w, double h) {
    t.view.physicalSize = Size(w, h);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('form se naya article bante hai (phone ki chaurai)', (t) async {
    view(t, 390, 2600);
    await t.runAsync(open);
    await t.pumpWidget(const MaterialApp(home: ShoeArticleFormScreen()));
    await wait(t);
    expect(find.text('Boys'), findsOneWidget);
    expect(find.textContaining('pair'), findsNothing);
    await t.enterText(find.widgetWithText(TextField, 'Article no. / name *'), 'Denim 501');
    await t.tap(find.text('Jeans'));
    await t.tap(find.text('Waist 28–38'));
    await t.enterText(find.widgetWithText(TextField, 'Sale price *'), '2200');
    await t.pump();
    await t.tap(find.text('Save article'));
    await wait(t);
    final a = (await t.runAsync(repo.articles))!.single;
    expect(a.sizes, ['28', '30', '32', '34', '36', '38']);
    expect(a.category, 'Jeans');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('purchase: Fill by set har rang ke khane bharta hai, stock barhta hai', (t) async {
    view(t, 500, 1600);
    await t.runAsync(open);
    await t.runAsync(() => repo.createArticle(polo));
    List<PurchaseLine>? got;
    await t.pumpWidget(MaterialApp(
        home: Builder(builder: (c) => TextButton(onPressed: () async => got = await ShoePurchaseGridScreen.open(c), child: const Text('go')))));
    await t.tap(find.text('go'));
    await wait(t);
    await t.tap(find.text('Local 102 Polo'));
    await wait(t, 3);
    await t.tap(find.text('Fill by set'));
    await wait(t, 4);
    await t.enterText(find.byKey(const ValueKey('set_L')), '2');
    await t.enterText(find.byKey(const ValueKey('set_count')), '3');
    await t.tap(find.text('Fill'));
    await wait(t, 4);
    await t.tap(find.text('Add 24 pieces to bill')); // (1+2+1) x 3 set x 2 rang
    await wait(t, 4);
    expect(got!.length, 6);
    await t.runAsync(() => PurchaseRepository.instance.savePurchase(
        supplierName: 'Azam Market', amountPaid: 0, purchaseDateMillis: DateTime.now().millisecondsSinceEpoch, lines: got!));
    final a = (await t.runAsync(repo.articles))!.single;
    expect(a.cell('Navy', 'L')!.stock, 6);
    expect(a.totalPairs, 24);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });

  testWidgets('har screen khulti hai, kahin jootay ka lafz nahi', (t) async {
    view(t, 900, 3200);
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/connectivity'), (_) async => <String>['none']);
    // Asal Roboto: test ka apna font dugna chora hai aur jhoota overflow dikhata hai.
    final fonts = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts';
    await t.runAsync(() async {
      final roboto = FontLoader('Roboto');
      for (final n in const ['Regular', 'Bold', 'Black']) {
        roboto.addFont(Future.value(ByteData.sublistView(File('$fonts/Roboto-$n.ttf').readAsBytesSync())));
      }
      await roboto.load();
    });
    await t.runAsync(open);
    await t.runAsync(() => repo.createArticle(polo, opening: {'Black|M': 5}));
    const screens = <(String, Widget)>[
      ('sale', SaleScreen()),
      ('dashboard', DashboardScreen()), ('articles', ShoeArticlesScreen()), ('sizes', ShoeSizeReportScreen()), ('old', ShoeOldStockScreen()),
      ('exchange', ShoeExchangeScreen()), ('reports', ReportsScreen()), ('about', AboutScreen()), ('settings', SettingsScreen()),
    ];
    for (final (id, w) in screens) {
      await t.pumpWidget(MaterialApp(key: ValueKey(id), theme: ThemeData(fontFamily: 'Roboto'), home: w));
      await wait(t);
      expect(t.takeException(), isNull, reason: id);
      expect(find.textContaining(RegExp(r'\b([Pp]airs?|[Ss]hoes?)\b')), findsNothing, reason: id);
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 10));
  });
}
