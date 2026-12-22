import '../models/product.dart';
import '../models/shoe.dart';
import '../services/permissions.dart';
import '../services/session.dart';
import 'app_database.dart';
import 'cash_repository.dart' show incomeReasonLike;
import 'dashboard_repository.dart' show showsProfitCard;

/// Naye dashboard ka data: figure cards (pichhli muddat se muqabla), sale / kharcha chart, live sales, top maal.
/// Figures Reports wale hi asool se: wapas hui bills bahar; Net profit = sale - laagat + income - kharcha.
/// Muddat ka hisaab PURE hai ([DashSpan.of], [bucketTotals]) — test/dashboard_board_test.dart.

enum DashPeriod { today, days30, months3, year }

/// Muddat: [start]..[end) aur us se pehle ki barabar muddat [prevStart]..[prevEnd). [buckets] = chart ke nuqte.
class DashSpan {
  const DashSpan(this.start, this.end, this.prevStart, this.prevEnd, this.buckets);
  final DateTime start, end, prevStart, prevEnd;

  /// Har nuqte ka shuru (tarteeb se).
  final List<DateTime> buckets;

  static DashSpan of(DashPeriod period, DateTime now) {
    DateTime d(int back) => DateTime(now.year, now.month, now.day - back);
    final end = d(-1);
    switch (period) {
      case DashPeriod.today:
        return DashSpan(d(0), end, d(1), d(0), [d(0)]);
      case DashPeriod.days30:
        return DashSpan(d(29), end, d(59), d(29), [for (var i = 29; i >= 0; i--) d(i)]);
      case DashPeriod.months3: // 13 hafte
        return DashSpan(d(90), end, d(181), d(90), [for (var i = 12; i >= 0; i--) d(i * 7 + 6)]);
      case DashPeriod.year: // 12 mahine; muqabla pichhle saal ki isi tareekh tak
        return DashSpan(DateTime(now.year, now.month - 11, 1), end, DateTime(now.year - 1, now.month - 11, 1),
            DateTime(now.year - 1, now.month, now.day + 1), [for (var i = 11; i >= 0; i--) DateTime(now.year, now.month - i, 1)]);
    }
  }
}

/// Din ke jor ('2026-12-23' -> raqam) ko chart ke nuqton mein: har din us aakhri nuqte mein jo us se pehle / barabar ho.
List<double> bucketTotals(List<DateTime> buckets, Map<String, double> byDay) {
  final out = List<double>.filled(buckets.length, 0);
  byDay.forEach((day, v) {
    final t = DateTime.tryParse(day);
    if (t == null) return;
    for (var i = buckets.length - 1; i >= 0; i--) {
      if (!t.isBefore(buckets[i])) {
        out[i] += v;
        break;
      }
    }
  });
  return out;
}

/// Pichhli muddat se kitna % ooper / neeche. Pehle kuch na tha to null (nishaan nahi dikhta).
int? percentChange(double now, double before) => before.abs() < 0.5 ? null : ((now - before) / before.abs() * 100).round();

class DashFigures {
  const DashFigures({this.sale = 0, this.bills = 0, this.pieces = 0, this.expenses, this.profit});
  final double sale, pieces;
  final int bills;

  /// null = is user ko ijazat nahi.
  final double? expenses, profit;
  double get average => bills == 0 ? 0 : sale / bills;
}

class LiveSale {
  const LiveSale(this.invoice, this.customer, this.total, this.due, this.pieces, this.at, this.returned);
  final String invoice, customer;
  final double total, due, pieces;
  final DateTime at;
  final bool returned;
}

class TopItem {
  TopItem({required this.name, required this.brand, required this.category, required this.stock, required this.price, this.articleKey, this.barcode});
  final String name, brand, category;
  final double stock, price;
  final String? articleKey, barcode;
  double sold = 0;

  /// Stock ki patti 0..1: stock ka hissa is muddat ki bikri ke muqable mein.
  double get level => stock <= 0 ? 0 : stock / (stock + sold);
}

class DashBoardData {
  const DashBoardData({
    required this.period,
    required this.span,
    required this.now,
    required this.before,
    required this.saleLine,
    required this.expenseLine,
    required this.live,
    required this.top,
  });
  final DashPeriod period;
  final DashSpan span;
  final DashFigures now, before;
  final List<double> saleLine;

  /// null = kharche ki ijazat nahi.
  final List<double>? expenseLine;
  final List<LiveSale> live;
  final List<TopItem> top;
}

class DashboardBoardRepository {
  DashboardBoardRepository._();
  static final instance = DashboardBoardRepository._();

  /// Lambi muddat ki sale, chart aur top maal: Reports wali ijazat. Baqi (cashier) ko sirf aaj ke figures.
  static bool get canSeePeriods => Permissions.can('reports_summary');
  static bool get canSeeLive => Permissions.can('sale_history');

  Future<DashBoardData> load(DashPeriod asked, {List<ShoeArticle> articles = const [], DateTime? now}) async {
    final full = canSeePeriods;
    final period = full ? asked : DashPeriod.today;
    final span = DashSpan.of(period, now ?? DateTime.now());
    final expenses = full && Permissions.can('expense');
    final byDay = full ? await _byDay('sales', 'total', "AND status!='returned'", span) : const <String, double>{};
    return DashBoardData(
      period: period,
      span: span,
      now: await _figures(span.start, span.end, expenses),
      before: await _figures(span.prevStart, span.prevEnd, expenses),
      saleLine: bucketTotals(span.buckets, byDay),
      expenseLine: expenses ? bucketTotals(span.buckets, await _byDay('expenses', 'amount', '', span)) : null,
      live: canSeeLive ? await _live() : const [],
      top: full ? await _top(span, articles) : const [],
    );
  }

  Future<double> _sum(String sql, DateTime a, DateTime b) async {
    final db = await AppDatabase.instance.database;
    final r = await db.rawQuery(sql, [a.millisecondsSinceEpoch, b.millisecondsSinceEpoch]);
    return (r.first.values.first as num?)?.toDouble() ?? 0;
  }

  Future<DashFigures> _figures(DateTime a, DateTime b, bool withExpenses) async {
    const active = "createdAt >= ? AND createdAt < ? AND status!='returned'";
    const lines = "FROM sale_items si JOIN sales s ON s.invoice=si.invoice WHERE s.createdAt >= ? AND s.createdAt < ? AND s.status!='returned'";
    final sale = await _sum('SELECT SUM(total) FROM sales WHERE $active', a, b);
    final bills = await _sum('SELECT COUNT(*) FROM sales WHERE $active', a, b);
    final pieces = await _sum('SELECT SUM(si.qty) $lines', a, b);
    final spent = await _sum('SELECT SUM(amount) FROM expenses WHERE createdAt >= ? AND createdAt < ?', a, b);
    double? profit;
    if (showsProfitCard(Session.role)) {
      final cost = await _sum('SELECT SUM(si.cost) $lines', a, b);
      final income = await _sum(
          "SELECT SUM(amount) FROM cash_transactions WHERE type='IN' AND reason LIKE '$incomeReasonLike' AND createdAt >= ? AND createdAt < ?", a, b);
      profit = sale - cost + income - spent;
    }
    return DashFigures(sale: sale, bills: bills.round(), pieces: pieces, expenses: withExpenses ? spent : null, profit: profit);
  }

  Future<Map<String, double>> _byDay(String table, String column, String extra, DashSpan s) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery(
        "SELECT strftime('%Y-%m-%d', createdAt/1000, 'unixepoch', 'localtime') AS d, SUM($column) AS t FROM $table "
        'WHERE createdAt >= ? AND createdAt < ? $extra GROUP BY d',
        [s.start.millisecondsSinceEpoch, s.end.millisecondsSinceEpoch]);
    return {for (final r in rows) '${r['d']}': (r['t'] as num?)?.toDouble() ?? 0};
  }

  Future<List<LiveSale>> _live() async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery('''
      SELECT s.invoice AS invoice, s.total AS total, s.paid AS paid, s.createdAt AS createdAt, s.status AS status,
             COALESCE((SELECT name FROM customers c WHERE c.id = s.customerId), '') AS customer,
             COALESCE((SELECT SUM(qty) FROM sale_items si WHERE si.invoice = s.invoice), 0) AS pieces
      FROM sales s ORDER BY s.createdAt DESC LIMIT 5''');
    return [
      for (final r in rows)
        LiveSale(
          '${r['invoice']}',
          '${r['customer']}',
          (r['total'] as num).toDouble(),
          ((r['total'] as num) - ((r['paid'] as num?) ?? 0)).toDouble().clamp(0, double.infinity).toDouble(),
          (r['pieces'] as num).toDouble(),
          DateTime.fromMillisecondsSinceEpoch((r['createdAt'] as num).toInt()),
          r['status'] == 'returned',
        ),
    ];
  }

  /// Sab se zyada bikne wala maal: ek article ke saare rang / size ek saath; baqi items apne naam se.
  Future<List<TopItem>> _top(DashSpan s, List<ShoeArticle> articles, {int limit = 6}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.rawQuery(
        'SELECT si.barcode AS b, MAX(si.product) AS n, SUM(si.qty) AS q FROM sale_items si JOIN sales s ON s.invoice = si.invoice '
        "WHERE s.createdAt >= ? AND s.createdAt < ? AND s.status!='returned' GROUP BY si.barcode, CASE WHEN si.barcode='' THEN si.product ELSE '' END",
        [s.start.millisecondsSinceEpoch, s.end.millisecondsSinceEpoch]);
    final articleOf = {
      for (final a in articles)
        for (final v in a.variants) v.product.barcode: a,
    };
    final out = <String, TopItem>{};
    for (final r in rows) {
      final code = '${r['b']}';
      final a = articleOf[code];
      final key = a != null ? 'a:${a.key}' : (code.isEmpty ? 'n:${r['n']}' : 'p:$code');
      var item = out[key];
      if (item == null) {
        if (a != null) {
          item = TopItem(name: a.article, brand: a.brand, category: a.category, stock: a.totalPairs, price: a.salePrice, articleKey: a.key);
        } else {
          final found = code.isEmpty ? const <Map<String, Object?>>[] : await db.query('products', where: 'barcode=?', whereArgs: [code], limit: 1);
          final p = found.isEmpty ? null : Product.fromMap(found.first);
          item = TopItem(
              name: p?.name ?? '${r['n']}', brand: '', category: p?.category ?? '', stock: p?.stock ?? 0, price: p?.salePrice ?? 0, barcode: p?.barcode);
        }
        out[key] = item;
      }
      item.sold += (r['q'] as num?)?.toDouble() ?? 0;
    }
    final list = out.values.where((x) => x.sold > 0).toList()..sort((x, y) => y.sold.compareTo(x.sold));
    return list.take(limit).toList();
  }
}
