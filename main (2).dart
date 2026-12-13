// ═══════════════════════════════════════════════════════════════
//  মনে রাখার ডিজিটাল অ্যাপস  (Mone Rakhar Digital Apps)
//  আয় • খরচ • ধার-বাকি • হিসাব — সব এক জায়গায়, ইন্টারনেট ছাড়াই
// ═══════════════════════════════════════════════════════════════
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ───────────────────────── রং ─────────────────────────
const kEmerald = Color(0xFF10B981);
const kEmeraldDeep = Color(0xFF059669);
const kSlate = Color(0xFF0F172A);
const kSlateCard = Color(0xFF1E293B);
const kRose = Color(0xFFF43F5E);
const kSky = Color(0xFF0EA5E9);
const kAmber = Color(0xFFF59E0B);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  runApp(MoneRakharApp(state: AppState(prefs)));
}

// ───────────────────── বাংলা সহায়ক ফাংশন ─────────────────────
const _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];
const _months = [
  'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
  'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর'
];

String bn(Object v) => v
    .toString()
    .replaceAllMapped(RegExp(r'[0-9]'), (m) => _bnDigits[int.parse(m[0]!)]);

String _group(String intPart) {
  if (intPart.length <= 3) return intPart;
  final last3 = intPart.substring(intPart.length - 3);
  var rest = intPart.substring(0, intPart.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${parts.join(',')},$last3';
}

/// ৳ ১২,৩৪,৫৬৭ ধাঁচে টাকা দেখায়
String money(double v) {
  final neg = v < 0;
  final a = v.abs();
  final isInt = (a - a.roundToDouble()).abs() < 0.005;
  final parts = a.toStringAsFixed(isInt ? 0 : 2).split('.');
  final s = '৳ ${_group(parts[0])}${parts.length > 1 ? '.${parts[1]}' : ''}';
  return bn(neg ? '-$s' : s);
}

double? parseAmount(String s) {
  final t = s
      .replaceAllMapped(
          RegExp('[০-৯]'), (m) => _bnDigits.indexOf(m[0]!).toString())
      .replaceAll(',', '')
      .trim();
  return double.tryParse(t);
}

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

String fmtDate(DateTime d) => bn('${d.day} ${_months[d.month - 1]} ${d.year}');

String dayLabel(DateTime d) {
  final now = DateTime.now();
  if (sameDay(d, now)) return 'আজ';
  if (sameDay(d, now.subtract(const Duration(days: 1)))) return 'গতকাল';
  return fmtDate(d);
}

// ───────────────────────── মডেল ─────────────────────────
enum Kind { income, expense, lend, borrow }

extension KindX on Kind {
  String get label => switch (this) {
        Kind.income => 'আয়',
        Kind.expense => 'খরচ',
        Kind.lend => 'ধার দেওয়া (পাওনা)',
        Kind.borrow => 'ধার নেওয়া (দেনা)',
      };
  Color get color => switch (this) {
        Kind.income => kEmerald,
        Kind.expense => kRose,
        Kind.lend => kSky,
        Kind.borrow => kAmber,
      };
  bool get isDue => this == Kind.lend || this == Kind.borrow;
}

class Cat {
  final String id, name;
  final IconData icon;
  final Color color;
  final Kind? fixed; // ধার দেওয়া/নেওয়ার ধরন নির্দিষ্ট
  const Cat(this.id, this.name, this.icon, this.color, [this.fixed]);
}

const cats = <Cat>[
  Cat('food', 'খাবার', Icons.restaurant_rounded, Color(0xFFF97316)),
  Cat('bazar', 'বাজার', Icons.shopping_basket_rounded, Color(0xFF8B5CF6)),
  Cat('business', 'ব্যবসা', Icons.storefront_rounded, kEmeraldDeep),
  Cat('lend', 'ধার দেওয়া', Icons.call_made_rounded, kSky, Kind.lend),
  Cat('borrow', 'ধার নেওয়া', Icons.call_received_rounded, kAmber, Kind.borrow),
  Cat('other', 'অন্যান্য', Icons.more_horiz_rounded, Color(0xFF64748B)),
];

Cat catById(String id) =>
    cats.firstWhere((c) => c.id == id, orElse: () => cats.last);

class Entry {
  final String id;
  final Kind kind;
  final String cat;
  final double amount;
  final String note;
  final String person;
  final DateTime date;
  final bool settled;

  const Entry({
    required this.id,
    required this.kind,
    required this.cat,
    required this.amount,
    required this.note,
    required this.person,
    required this.date,
    this.settled = false,
  });

  Entry copyWith({bool? settled}) => Entry(
        id: id,
        kind: kind,
        cat: cat,
        amount: amount,
        note: note,
        person: person,
        date: date,
        settled: settled ?? this.settled,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'cat': cat,
        'amount': amount,
        'note': note,
        'person': person,
        'date': date.toIso8601String(),
        'settled': settled,
      };

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
        id: j['id'] as String,
        kind: Kind.values.firstWhere((k) => k.name == j['kind'],
            orElse: () => Kind.expense),
        cat: (j['cat'] as String?) ?? 'other',
        amount: (j['amount'] as num).toDouble(),
        note: (j['note'] as String?) ?? '',
        person: (j['person'] as String?) ?? '',
        date: DateTime.parse(j['date'] as String),
        settled: (j['settled'] as bool?) ?? false,
      );
}

// ───────────────────── অ্যাপ স্টেট + অফলাইন সংরক্ষণ ─────────────────────
class AppState extends ChangeNotifier {
  AppState(this._p) {
    _load();
  }

  final SharedPreferences _p;
  static const _kData = 'entries_v1';
  static const _kTheme = 'theme_mode_v1';

  List<Entry> entries = [];
  ThemeMode themeMode = ThemeMode.system;

  void _load() {
    final raw = _p.getString(_kData);
    if (raw != null) {
      try {
        entries = (jsonDecode(raw) as List)
            .map((e) => Entry.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        entries = [];
      }
    }
    final t = _p.getString(_kTheme);
    themeMode = t == 'dark'
        ? ThemeMode.dark
        : t == 'light'
            ? ThemeMode.light
            : ThemeMode.system;
    _sort();
  }

  void _sort() => entries.sort((a, b) {
        final c = b.date.compareTo(a.date);
        return c != 0 ? c : b.id.compareTo(a.id);
      });

  void _save() {
    _sort();
    _p.setString(_kData, jsonEncode(entries.map((e) => e.toJson()).toList()));
    notifyListeners();
  }

  void add(Entry e) {
    entries.removeWhere((x) => x.id == e.id);
    entries.add(e);
    _save();
  }

  void update(Entry e) {
    final i = entries.indexWhere((x) => x.id == e.id);
    if (i == -1) return add(e);
    entries[i] = e;
    _save();
  }

  void remove(String id) {
    entries.removeWhere((x) => x.id == id);
    _save();
  }

  void toggleSettled(String id) {
    final i = entries.indexWhere((x) => x.id == id);
    if (i == -1) return;
    entries[i] = entries[i].copyWith(settled: !entries[i].settled);
    _save();
  }

  void setDark(bool dark) {
    themeMode = dark ? ThemeMode.dark : ThemeMode.light;
    _p.setString(_kTheme, dark ? 'dark' : 'light');
    notifyListeners();
  }

  // ── হিসাব ──
  double _sum(bool Function(Entry) f) =>
      entries.where(f).fold(0.0, (a, e) => a + e.amount);

  double get todayIncome => _sum(
      (e) => e.kind == Kind.income && sameDay(e.date, DateTime.now()));
  double get todayExpense => _sum(
      (e) => e.kind == Kind.expense && sameDay(e.date, DateTime.now()));

  double get totalLent => _sum((e) => e.kind == Kind.lend);
  double get collected => _sum((e) => e.kind == Kind.lend && e.settled);
  double get receivable => totalLent - collected; // মোট পাওনা

  double get totalBorrowed => _sum((e) => e.kind == Kind.borrow);
  double get paid => _sum((e) => e.kind == Kind.borrow && e.settled);
  double get payable => totalBorrowed - paid; // মোট দেনা

  /// হাতে থাকা টাকা: আয় − খরচ − (বাকি দেওয়া টাকা) + (বাকি নেওয়া টাকা)
  double get balance {
    var b = 0.0;
    for (final e in entries) {
      switch (e.kind) {
        case Kind.income:
          b += e.amount;
        case Kind.expense:
          b -= e.amount;
        case Kind.lend:
          if (!e.settled) b -= e.amount;
        case Kind.borrow:
          if (!e.settled) b += e.amount;
      }
    }
    return b;
  }
}

// ───────────────────────── থিম ─────────────────────────
ThemeData buildTheme(Brightness b) {
  final dark = b == Brightness.dark;
  final scheme = ColorScheme.fromSeed(seedColor: kEmerald, brightness: b)
      .copyWith(
    primary: kEmerald,
    onPrimary: Colors.white,
    surface: dark ? kSlateCard : Colors.white,
    onSurface: dark ? const Color(0xFFF1F5F9) : kSlate,
    surfaceContainerHighest:
        dark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
  );
  final bg = dark ? kSlate : const Color(0xFFF1F5F9);
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: kEmerald,
      foregroundColor: Colors.white,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
  );
}

List<BoxShadow> softShadow(BuildContext context) {
  final dark = Theme.of(context).brightness == Brightness.dark;
  return [
    BoxShadow(
      color: Colors.black.withValues(alpha: dark ? 0.35 : 0.07),
      blurRadius: 16,
      offset: const Offset(0, 6),
    ),
  ];
}

// ───────────────────────── অ্যাপ ─────────────────────────
class MoneRakharApp extends StatelessWidget {
  const MoneRakharApp({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'মনে রাখার ডিজিটাল অ্যাপস',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        themeMode: state.themeMode,
        locale: const Locale('bn', 'BD'),
        supportedLocales: const [Locale('bn', 'BD'), Locale('en')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: HomePage(state: state),
      ),
    );
  }
}

// ───────────────────────── হোম পেজ ─────────────────────────
enum TabFilter { all, income, expense, due }

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.state});
  final AppState state;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  TabFilter _tab = TabFilter.all;
  final _search = TextEditingController();
  String _q = '';

  AppState get s => widget.state;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(Entry e) {
    switch (_tab) {
      case TabFilter.all:
        break;
      case TabFilter.income:
        if (e.kind != Kind.income) return false;
      case TabFilter.expense:
        if (e.kind != Kind.expense) return false;
      case TabFilter.due:
        if (!e.kind.isDue) return false;
    }
    if (_q.isEmpty) return true;
    final q = _q.toLowerCase();
    final hay = [
      e.note,
      e.person,
      catById(e.cat).name,
      e.kind.label,
      e.amount.toStringAsFixed(0),
      bn(e.amount.toStringAsFixed(0)),
    ].join(' ').toLowerCase();
    return hay.contains(q);
  }

  static const _tabs = <TabFilter, (String, IconData)>{
    TabFilter.all: ('সব', Icons.apps_rounded),
    TabFilter.income: ('আয়', Icons.trending_up_rounded),
    TabFilter.expense: ('খরচ', Icons.trending_down_rounded),
    TabFilter.due: ('বাকি হিসাব', Icons.handshake_rounded),
  };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) {
        final cs = Theme.of(context).colorScheme;
        final dark = Theme.of(context).brightness == Brightness.dark;

        final list = s.entries.where(_matches).toList();
        final items = <Object>[];
        DateTime? last;
        for (final e in list) {
          if (last == null || !sameDay(last, e.date)) {
            items.add(e.date);
            last = e.date;
          }
          items.add(e);
        }

        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: kEmerald,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.menu_book_rounded,
                      color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'মনে রাখার ডিজিটাল অ্যাপস',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                tooltip: dark ? 'লাইট মোড' : 'ডার্ক মোড',
                onPressed: () => s.setDark(!dark),
                icon: Icon(
                    dark ? Icons.light_mode_rounded : Icons.dark_mode_rounded),
              ),
              const SizedBox(width: 4),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => openEntrySheet(context, s),
            icon: const Icon(Icons.add_rounded, size: 28),
            label: const Text('নতুন হিসাব',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          ),
          body: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: DashboardCard(s: s),
                ),
              ),
              // সার্চ + রিপোর্ট শেয়ার
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _search,
                          onChanged: (v) => setState(() => _q = v.trim()),
                          decoration: InputDecoration(
                            hintText: 'খুঁজুন: নাম, নোট, টাকা…',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _q.isEmpty
                                ? null
                                : IconButton(
                                    icon: const Icon(Icons.close_rounded),
                                    onPressed: () => setState(() {
                                      _search.clear();
                                      _q = '';
                                    }),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Tooltip(
                        message: 'রিপোর্ট কপি / শেয়ার',
                        child: IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: kEmerald,
                            foregroundColor: Colors.white,
                            fixedSize: const Size(52, 52),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16)),
                          ),
                          onPressed: () => showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            useSafeArea: true,
                            showDragHandle: true,
                            builder: (_) => SummarySheet(s: s),
                          ),
                          icon: const Icon(Icons.ios_share_rounded),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // ফিল্টার ট্যাব
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 56,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    children: [
                      for (final t in _tabs.entries)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            showCheckmark: false,
                            selected: _tab == t.key,
                            onSelected: (_) => setState(() => _tab = t.key),
                            selectedColor: kEmerald,
                            backgroundColor: cs.surface,
                            side: BorderSide(
                              color: _tab == t.key
                                  ? kEmerald
                                  : cs.outlineVariant,
                            ),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14)),
                            avatar: Icon(
                              t.value.$2,
                              size: 18,
                              color: _tab == t.key
                                  ? Colors.white
                                  : cs.onSurfaceVariant,
                            ),
                            label: Text(
                              t.value.$1,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                color:
                                    _tab == t.key ? Colors.white : cs.onSurface,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (items.isEmpty)
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyState(searching: _q.isNotEmpty),
                )
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                  sliver: SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (context, i) {
                      final it = items[i];
                      if (it is DateTime) {
                        return Padding(
                          padding: const EdgeInsets.only(top: 12, bottom: 8),
                          child: Text(
                            dayLabel(it),
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        );
                      }
                      final e = it as Entry;
                      return _dismissibleTile(context, e);
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _dismissibleTile(BuildContext context, Entry e) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dismissible(
        key: ValueKey(e.id),
        background: _swipeBg(Alignment.centerLeft),
        secondaryBackground: _swipeBg(Alignment.centerRight),
        onDismissed: (_) {
          s.remove(e.id);
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(SnackBar(
              content: const Text('হিসাবটি মুছে ফেলা হয়েছে'),
              action: SnackBarAction(
                label: 'ফিরিয়ে আনুন',
                onPressed: () => s.add(e),
              ),
            ));
        },
        child: EntryTile(
          e: e,
          onTap: () => openEntrySheet(context, s, edit: e),
          onToggle: () {
            s.toggleSettled(e.id);
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(SnackBar(
                content: Text(!e.settled
                    ? (e.kind == Kind.lend
                        ? 'টাকা আদায় হয়েছে ✔'
                        : 'দেনা পরিশোধ হয়েছে ✔')
                    : 'আবার বাকি হিসেবে রাখা হলো'),
                duration: const Duration(seconds: 2),
              ));
          },
        ),
      ),
    );
  }

  Widget _swipeBg(Alignment a) => Container(
        alignment: a,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        decoration: BoxDecoration(
          color: kRose,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_rounded, color: Colors.white),
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.searching});
  final bool searching;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            searching ? Icons.search_off_rounded : Icons.edit_note_rounded,
            size: 72,
            color: kEmerald.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 12),
          Text(
            searching ? 'কিছু খুঁজে পাওয়া যায়নি' : 'এখনো কোনো হিসাব নেই',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            searching
                ? 'অন্য শব্দ দিয়ে খুঁজে দেখুন'
                : 'নিচের "নতুন হিসাব" বাটনে চেপে\nপ্রথম হিসাবটি লিখে রাখুন',
            textAlign: TextAlign.center,
            style: TextStyle(color: cs.onSurfaceVariant, height: 1.4),
          ),
        ],
      ),
    );
  }
}

// ───────────────────────── ড্যাশবোর্ড কার্ড ─────────────────────────
class DashboardCard extends StatelessWidget {
  const DashboardCard({super.key, required this.s});
  final AppState s;

  String _pct(double p) => bn('${(p * 100).round()}');

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ti = s.todayIncome, te = s.todayExpense;
    final tt = ti + te;
    final incP = tt == 0 ? 0.0 : ti / tt;
    final expP = tt == 0 ? 0.0 : te / tt;
    final colP = s.totalLent == 0 ? 0.0 : s.collected / s.totalLent;
    final paidP = s.totalBorrowed == 0 ? 0.0 : s.paid / s.totalBorrowed;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: dark
              ? const [Color(0xFF047857), Color(0xFF064E3B)]
              : const [kEmerald, kEmeraldDeep],
        ),
        boxShadow: [
          BoxShadow(
            color: kEmerald.withValues(alpha: dark ? 0.18 : 0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.account_balance_wallet_rounded,
                  color: Colors.white70, size: 20),
              const SizedBox(width: 8),
              const Text('মোট ব্যালেন্স',
                  style: TextStyle(
                      color: Colors.white70,
                      fontWeight: FontWeight.w600,
                      fontSize: 14)),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              money(s.balance),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 36,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  icon: Icons.south_west_rounded,
                  label: 'আজকের আয়',
                  amount: money(ti),
                  progress: incP,
                  caption: 'আয় ${_pct(incP)}%',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Stat(
                  icon: Icons.north_east_rounded,
                  label: 'আজকের খরচ',
                  amount: money(te),
                  progress: expP,
                  caption: 'খরচ ${_pct(expP)}%',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _Stat(
                  icon: Icons.call_made_rounded,
                  label: 'মোট পাওনা',
                  amount: money(s.receivable),
                  progress: colP,
                  caption: 'আদায় ${_pct(colP)}%',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _Stat(
                  icon: Icons.call_received_rounded,
                  label: 'মোট দেনা',
                  amount: money(s.payable),
                  progress: paidP,
                  caption: 'পরিশোধ ${_pct(paidP)}%',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.label,
    required this.amount,
    required this.progress,
    required this.caption,
  });

  final IconData icon;
  final String label, amount, caption;
  final double progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: Colors.white),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 12.5),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              amount,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 19,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
              duration: const Duration(milliseconds: 700),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => LinearProgressIndicator(
                value: v,
                minHeight: 6,
                backgroundColor: Colors.white.withValues(alpha: 0.25),
                valueColor: const AlwaysStoppedAnimation(Colors.white),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(caption,
              style: const TextStyle(color: Colors.white70, fontSize: 11)),
        ],
      ),
    );
  }
}

// ───────────────────────── হিসাবের কার্ড ─────────────────────────
class EntryTile extends StatelessWidget {
  const EntryTile({
    super.key,
    required this.e,
    required this.onTap,
    required this.onToggle,
  });

  final Entry e;
  final VoidCallback onTap, onToggle;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final cat = catById(e.cat);
    final color = e.kind.color;
    final title = e.kind.isDue && e.person.isNotEmpty ? e.person : cat.name;
    final sub = [e.kind.label, if (e.note.isNotEmpty) e.note].join(' • ');
    final sign = e.kind == Kind.income
        ? '+'
        : e.kind == Kind.expense
            ? '−'
            : '';

    return Material(
      color: cs.surface,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: softShadow(context),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: cat.color.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(cat.icon, color: cat.color),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 15.5),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: cs.onSurfaceVariant, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '$sign${money(e.amount)}',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        decoration:
                            e.kind.isDue && e.settled
                                ? TextDecoration.lineThrough
                                : null,
                      ),
                    ),
                    if (e.kind.isDue) ...[
                      const SizedBox(height: 6),
                      _DuePill(e: e, onToggle: onToggle),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DuePill extends StatelessWidget {
  const _DuePill({required this.e, required this.onToggle});
  final Entry e;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final lend = e.kind == Kind.lend;
    final text = e.settled
        ? (lend ? 'আদায় হয়েছে' : 'পরিশোধ হয়েছে')
        : (lend ? 'আদায় করুন' : 'পরিশোধ করুন');
    final c = e.settled ? kEmerald : e.kind.color;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onToggle,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: e.settled ? c.withValues(alpha: 0.14) : Colors.transparent,
          border: Border.all(color: c),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              e.settled
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 13,
              color: c,
            ),
            const SizedBox(width: 4),
            Text(text,
                style: TextStyle(
                    color: c, fontSize: 11.5, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

// ───────────────────── নতুন / সম্পাদনা শিট ─────────────────────
Future<void> openEntrySheet(BuildContext context, AppState s, {Entry? edit}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => EntrySheet(s: s, edit: edit),
  );
}

class EntrySheet extends StatefulWidget {
  const EntrySheet({super.key, required this.s, this.edit});
  final AppState s;
  final Entry? edit;

  @override
  State<EntrySheet> createState() => _EntrySheetState();
}

class _EntrySheetState extends State<EntrySheet> {
  late Cat _cat;
  late Kind _kind;
  late DateTime _date;
  bool _settled = false;
  String? _err;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  final _person = TextEditingController();

  @override
  void initState() {
    super.initState();
    final e = widget.edit;
    if (e != null) {
      _cat = catById(e.cat);
      _kind = e.kind;
      _date = e.date;
      _settled = e.settled;
      _amount.text = e.amount == e.amount.roundToDouble()
          ? e.amount.toStringAsFixed(0)
          : e.amount.toString();
      _note.text = e.note;
      _person.text = e.person;
    } else {
      _cat = cats.first;
      _kind = Kind.expense;
      _date = DateTime.now();
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    _person.dispose();
    super.dispose();
  }

  void _pickCat(Cat c) {
    setState(() {
      _cat = c;
      if (c.fixed != null) {
        _kind = c.fixed!;
      } else if (_kind.isDue) {
        _kind = Kind.expense;
        _settled = false;
      }
    });
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d != null) setState(() => _date = d);
  }

  void _save() {
    final a = parseAmount(_amount.text);
    if (a == null || a <= 0) {
      setState(() => _err = 'সঠিক টাকার পরিমাণ লিখুন');
      return;
    }
    final now = DateTime.now();
    final old = widget.edit;
    final when = (old != null && sameDay(old.date, _date))
        ? old.date
        : DateTime(_date.year, _date.month, _date.day, now.hour, now.minute,
            now.second);
    final entry = Entry(
      id: old?.id ?? now.microsecondsSinceEpoch.toString(),
      kind: _kind,
      cat: _cat.id,
      amount: a,
      note: _note.text.trim(),
      person: _kind.isDue ? _person.text.trim() : '',
      date: when,
      settled: _kind.isDue ? _settled : false,
    );
    old == null ? widget.s.add(entry) : widget.s.update(entry);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final editing = widget.edit != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 16),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              editing ? 'হিসাব সম্পাদনা' : 'নতুন হিসাব যোগ করুন',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.35,
              children: [for (final c in cats) _catTile(c, cs)],
            ),
            const SizedBox(height: 14),
            if (_cat.fixed == null)
              SegmentedButton<Kind>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: Kind.income,
                    label: Text('আয়'),
                    icon: Icon(Icons.south_west_rounded),
                  ),
                  ButtonSegment(
                    value: Kind.expense,
                    label: Text('খরচ'),
                    icon: Icon(Icons.north_east_rounded),
                  ),
                ],
                selected: {_kind},
                onSelectionChanged: (v) => setState(() => _kind = v.first),
              )
            else
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _kind.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded,
                        color: _kind.color, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _kind == Kind.lend
                            ? 'এটি আপনার পাওনা হিসেবে জমা হবে'
                            : 'এটি আপনার দেনা হিসেবে জমা হবে',
                        style: TextStyle(
                            color: _kind.color, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            TextField(
              controller: _amount,
              autofocus: !editing,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[0-9০-৯.]')),
              ],
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
              onChanged: (_) {
                if (_err != null) setState(() => _err = null);
              },
              decoration: InputDecoration(
                labelText: 'টাকার পরিমাণ',
                prefixText: '৳ ',
                errorText: _err,
              ),
            ),
            if (_kind.isDue) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _person,
                textCapitalization: TextCapitalization.words,
                decoration: InputDecoration(
                  labelText: _kind == Kind.lend
                      ? 'কাকে দিয়েছেন? (নাম)'
                      : 'কার কাছ থেকে নিয়েছেন? (নাম)',
                  prefixIcon: const Icon(Icons.person_rounded),
                ),
              ),
            ],
            const SizedBox(height: 10),
            TextField(
              controller: _note,
              minLines: 1,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'নোট / বিবরণ (ঐচ্ছিক)',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    icon: const Icon(Icons.calendar_month_rounded),
                    label: Text('${dayLabel(_date)} • ${fmtDate(_date)}'),
                  ),
                ),
                const SizedBox(width: 8),
                ActionChip(
                  label: const Text('আজ'),
                  onPressed: () => setState(() => _date = DateTime.now()),
                ),
              ],
            ),
            if (_kind.isDue)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeColor: kEmerald,
                title: Text(_kind == Kind.lend
                    ? 'টাকা ফেরত পেয়েছি (আদায় হয়েছে)'
                    : 'দেনা শোধ করেছি (পরিশোধ হয়েছে)'),
                value: _settled,
                onChanged: (v) => setState(() => _settled = v),
              ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _save,
              style: FilledButton.styleFrom(
                backgroundColor: kEmerald,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
              icon: const Icon(Icons.check_rounded),
              label: const Text('সংরক্ষণ করুন',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
            if (editing) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => shareText(receiptText(widget.edit!)),
                      icon: const Icon(Icons.receipt_long_rounded),
                      label: const Text('রসিদ শেয়ার'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextButton.icon(
                      style: TextButton.styleFrom(foregroundColor: kRose),
                      onPressed: () {
                        final e = widget.edit!;
                        final m = ScaffoldMessenger.of(context);
                        widget.s.remove(e.id);
                        Navigator.pop(context);
                        m.showSnackBar(SnackBar(
                          content: const Text('হিসাবটি মুছে ফেলা হয়েছে'),
                          action: SnackBarAction(
                            label: 'ফিরিয়ে আনুন',
                            onPressed: () => widget.s.add(e),
                          ),
                        ));
                      },
                      icon: const Icon(Icons.delete_outline_rounded),
                      label: const Text('মুছে ফেলুন'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _catTile(Cat c, ColorScheme cs) {
    final sel = c.id == _cat.id;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => _pickCat(c),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: sel
              ? c.color.withValues(alpha: 0.16)
              : cs.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
              color: sel ? c.color : Colors.transparent, width: 2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(c.icon, color: c.color, size: 26),
            const SizedBox(height: 4),
            Text(
              c.name,
              style: TextStyle(
                fontSize: 13,
                fontWeight: sel ? FontWeight.w800 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────── রিপোর্ট / শেয়ার ─────────────────────
Future<void> shareText(String text) =>
    SharePlus.instance.share(ShareParams(text: text));

String receiptText(Entry e) {
  final cat = catById(e.cat);
  final b = StringBuffer()
    ..writeln('🧾 রসিদ')
    ..writeln('━━━━━━━━━━━━━━')
    ..writeln('ধরন: ${e.kind.label}')
    ..writeln('ক্যাটেগরি: ${cat.name}');
  if (e.person.isNotEmpty) b.writeln('নাম: ${e.person}');
  b.writeln('পরিমাণ: ${money(e.amount)}');
  if (e.note.isNotEmpty) b.writeln('বিবরণ: ${e.note}');
  b.writeln('তারিখ: ${fmtDate(e.date)}');
  if (e.kind.isDue) {
    b.writeln(
        'অবস্থা: ${e.settled ? (e.kind == Kind.lend ? "আদায় হয়েছে ✅" : "পরিশোধ হয়েছে ✅") : "বাকি আছে ⏳"}');
  }
  b
    ..writeln('━━━━━━━━━━━━━━')
    ..write('— মনে রাখার ডিজিটাল অ্যাপস');
  return b.toString();
}

enum Period { today, month, all }

String buildReport(AppState s, Period p) {
  final now = DateTime.now();
  final list = s.entries.where((e) {
    switch (p) {
      case Period.today:
        return sameDay(e.date, now);
      case Period.month:
        return e.date.year == now.year && e.date.month == now.month;
      case Period.all:
        return true;
    }
  }).toList()
    ..sort((a, b) => a.date.compareTo(b.date));

  double sum(Kind k) =>
      list.where((e) => e.kind == k).fold(0.0, (a, e) => a + e.amount);
  final income = sum(Kind.income);
  final expense = sum(Kind.expense);

  final title = switch (p) {
    Period.today => 'আজকের হিসাব (${fmtDate(now)})',
    Period.month => 'এই মাসের হিসাব (${bn(_months[now.month - 1])} ${bn(now.year)})',
    Period.all => 'সম্পূর্ণ হিসাব',
  };

  final b = StringBuffer()
    ..writeln('📒 মনে রাখার ডিজিটাল অ্যাপস')
    ..writeln('📅 $title')
    ..writeln('━━━━━━━━━━━━━━')
    ..writeln('💰 মোট আয়: ${money(income)}')
    ..writeln('💸 মোট খরচ: ${money(expense)}')
    ..writeln('📊 আয় − খরচ: ${money(income - expense)}')
    ..writeln('━━━━━━━━━━━━━━')
    ..writeln('🤝 মোট পাওনা (বাকি): ${money(s.receivable)}')
    ..writeln('📌 মোট দেনা (বাকি): ${money(s.payable)}')
    ..writeln('👛 হাতে ব্যালেন্স: ${money(s.balance)}');

  if (list.isEmpty) {
    b
      ..writeln('━━━━━━━━━━━━━━')
      ..writeln('এই সময়ে কোনো লেনদেন নেই।');
  } else {
    b
      ..writeln('━━━━━━━━━━━━━━')
      ..writeln('বিস্তারিত:');
    const max = 40;
    for (var i = 0; i < list.length && i < max; i++) {
      final e = list[i];
      final sign = e.kind == Kind.income
          ? '+'
          : e.kind == Kind.expense
              ? '−'
              : '';
      final who = e.person.isNotEmpty ? ' • ${e.person}' : '';
      final note = e.note.isNotEmpty ? ' (${e.note})' : '';
      final st = e.kind.isDue ? (e.settled ? ' ✅' : ' ⏳') : '';
      b.writeln(
          '${bn(i + 1)}. ${bn("${e.date.day}/${e.date.month}")} ${catById(e.cat).name}$who: $sign${money(e.amount)}$note$st');
    }
    if (list.length > max) {
      b.writeln('… আরও ${bn(list.length - max)} টি হিসাব আছে');
    }
  }
  return b.toString().trimRight();
}

class SummarySheet extends StatefulWidget {
  const SummarySheet({super.key, required this.s});
  final AppState s;

  @override
  State<SummarySheet> createState() => _SummarySheetState();
}

class _SummarySheetState extends State<SummarySheet> {
  Period _p = Period.today;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final text = buildReport(widget.s, _p);
    const labels = {
      Period.today: 'আজ',
      Period.month: 'এই মাস',
      Period.all: 'সব',
    };

    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.of(context).viewInsets.bottom + 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('রিপোর্ট / সারাংশ',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text('হোয়াটসঅ্যাপ বা মেসেঞ্জারে পাঠানোর জন্য পরিষ্কার লেখা',
              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final e in labels.entries)
                ChoiceChip(
                  showCheckmark: false,
                  label: Text(e.value),
                  selected: _p == e.key,
                  selectedColor: kEmerald,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _p == e.key ? Colors.white : cs.onSurface,
                  ),
                  onSelected: (_) => setState(() => _p = e.key),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Flexible(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(16),
              ),
              child: SingleChildScrollView(
                child: SelectableText(text, style: const TextStyle(height: 1.5)),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () async {
                    final m = ScaffoldMessenger.of(context);
                    await Clipboard.setData(ClipboardData(text: text));
                    if (!context.mounted) return;
                    Navigator.pop(context);
                    m.showSnackBar(
                        const SnackBar(content: Text('রিপোর্ট কপি হয়েছে ✔')));
                  },
                  icon: const Icon(Icons.copy_rounded),
                  label: const Text('কপি করুন'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: kEmerald,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: () => shareText(text),
                  icon: const Icon(Icons.share_rounded),
                  label: const Text('শেয়ার করুন'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
