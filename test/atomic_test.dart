import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:ah_developer_kiryana_store/db/app_database.dart';
import 'package:ah_developer_kiryana_store/db/product_repository.dart';
import 'package:ah_developer_kiryana_store/db/sale_repository.dart';
import 'package:ah_developer_kiryana_store/db/shoe_repository.dart';
import 'package:ah_developer_kiryana_store/models/product.dart';
import 'package:ah_developer_kiryana_store/models/shoe.dart';
import 'package:ah_developer_kiryana_store/services/session.dart';

/// Beech mein ghalti (light jana, app band, disk bhari): kuch bhi adhoora na bache. Ghalti asal database mein
/// TRIGGER se dali jati hai aur har table pehle / baad mein lafz ba lafz milai jati hai.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfiNoIsolate;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppDatabase.instance.close();
    await databaseFactory.setDatabasesPath((await Directory.systemTemp.createTemp('atomic_')).path);
    Session.username = 'malik';
    Session.role = 'admin';
  });

  tearDown(() {
    Session.username = null;
    Session.role = 'cashier';
  });

  Future<Map<String, String>> snapshot() async {
    final db = await AppDatabase.instance.database;
    final tables = await db.rawQuery("SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name");
    return {for (final t in tables) '${t['name']}': '${await db.rawQuery('SELECT * FROM "${t['name']}" ORDER BY rowid')}'};
  }

  Future<void> failOn(String when) async => (await AppDatabase.instance.database)
      .execute("CREATE TEMP TRIGGER boom BEFORE INSERT ON $when BEGIN SELECT RAISE(ABORT, 'boom'); END");
  Future<void> heal() async => (await AppDatabase.instance.database).execute('DROP TRIGGER boom');

  Future<String> sell(Product p, double qty, {String customer = '', double? paid}) => SaleRepository.instance.saveSale(
        lines: [SaleLine(itemName: p.name, barcode: p.barcode, qty: qty, unit: p.unit, unitPrice: p.salePrice, cost: p.cost * qty, amount: p.salePrice * qty)],
        customerName: customer,
        discountInput: 0,
        paidInput: paid ?? p.salePrice * qty,
        saleType: 'retail',
        saleDateMillis: DateTime.now().millisecondsSinceEpoch,
      );

  group('shoe', () {
  final repo = ShoeRepository.instance;
  const draft = ShoeArticleDraft(article: '102', brand: 'Local', category: 'Casual', colors: ['Black', 'Navy'], sizes: ['8', '9'], cost: 700, salePrice: 1200);
  const opening = <String, double>{'Black|8': 10, 'Black|9': 10};

  test('naya article: beech mein ruk jaye to ek bhi size nahi banta', () async {
    final before = await snapshot();
    await failOn("products WHEN NEW.searchTag LIKE '%Navy%'");
    await expectLater(repo.createArticle(draft, opening: opening), throwsA(isA<DatabaseException>()));
    expect(await snapshot(), before);
    await heal();
    expect(await repo.createArticle(draft, opening: opening), draft.colors.length * draft.sizes.length);
  });

  test('rate, naam aur sale: aadhe size badal kar ruk jaye to sab pehle jaise', () async {
    await repo.createArticle(draft, opening: opening);
    final a = (await repo.articles()).single;
    final before = await snapshot();
    await failOn("products WHEN NEW.searchTag LIKE '%Navy%'");
    await expectLater(repo.updatePrices(a, salePrice: 1500), throwsA(isA<DatabaseException>()));
    await expectLater(repo.startSale(a, percent: 20), throwsA(isA<DatabaseException>()));
    await expectLater(repo.updateArticleInfo(a, article: 'Naya'), throwsA(isA<DatabaseException>()));
    expect(await snapshot(), before);
    await heal();
    expect(await repo.updatePrices(a, salePrice: 1500), 4);
  });

  test('exchange: naya bill na ban sake to wapsi bhi nahi hoti (naqad, udhaar, poora aur adhoora)', () async {
    await repo.createArticle(draft, opening: opening);
    final v = (await repo.articles()).single.variants;
    for (final (customer, qty, back) in const [('', 1.0, 1.0), ('Ali', 3.0, 2.0), ('Ali', 1.0, 1.0)]) {
      final inv = await sell(v[0].product, qty, customer: customer, paid: customer.isEmpty ? null : 100);
      final db = await AppDatabase.instance.database;
      final item = (await db.query('sale_items', where: 'invoice=?', whereArgs: [inv])).single['id'] as int;
      final before = await snapshot();
      await failOn('sale_items');
      await expectLater(repo.exchange(invoice: inv, saleItemId: item, newItem: v[1].product, qty: back), throwsA(isA<DatabaseException>()));
      expect(await snapshot(), before, reason: 'customer=$customer qty=$qty');
      await heal();
      final r = await repo.exchange(invoice: inv, saleItemId: item, newItem: v[1].product, qty: back);
      expect(r.newInvoice, isNotNull);
      expect((await db.query('sale_items', where: 'invoice=?', whereArgs: [r.newInvoice])).single['qty'], back);
    }
  });

  test('exchange do dafa dab jaye: doosri dafa rad, stock ek hi dafa badalta hai', () async {
    await repo.createArticle(draft, opening: opening);
    final v = (await repo.articles()).single.variants;
    final inv = await sell(v[0].product, 1);
    final db = await AppDatabase.instance.database;
    final item = (await db.query('sale_items', where: 'invoice=?', whereArgs: [inv])).single['id'] as int;
    Future<Object?> go() async {
      try {
        return await repo.exchange(invoice: inv, saleItemId: item, newItem: v[1].product);
      } catch (e) {
        return e;
      }
    }

    final out = await Future.wait([go(), go()]);
    expect(out.whereType<ArgumentError>().length, 1);
    expect((await ProductRepository.instance.find(v[0].product.barcode))!.stock, 10);
    expect((await ProductRepository.instance.find(v[1].product.barcode))!.stock, 9);
  });
  });

  test('naye item ka barcode pehle se ho to purana item nahi mitta (shoe)', () async {
    const p = Product(barcode: 'B1', name: 'Purana', salePrice: 10, stock: 5);
    await ProductRepository.instance.upsert(p, isNew: true);
    await expectLater(ProductRepository.instance.upsert(const Product(barcode: 'B1', name: 'Naya'), isNew: true), throwsStateError);
    expect((await ProductRepository.instance.find('B1'))!.name, 'Purana');
  });
}
