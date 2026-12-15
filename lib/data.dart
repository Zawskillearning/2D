import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'ui.dart' show mmToday;

// ═════════════════════════════════════════════════════════════════════════
//  Models
// ═════════════════════════════════════════════════════════════════════════

class Loaded<T> {
  final T value;

  /// true = network မရလို့ သိမ်းထားသော (အဟောင်း) ဒေတာကို ပြနေသည်
  final bool stale;
  const Loaded(this.value, {this.stale = false});
}

/// အိပ်မက်ဟောစာတမ်း — ဂဏန်း ၂ လုံးနဲ့ ဆက်စပ်ပုံ
class Dream {
  final String number, related, title, titleMm, image;
  Dream.fromJson(Map<String, dynamic> j)
      : number = '${j['number'] ?? ''}'.padLeft(2, '0'),
        related = '${j['related_number'] ?? j['related'] ?? ''}',
        title = '${j['title'] ?? ''}',
        titleMm = '${j['title_mm'] ?? ''}',
        image = '${j['image_url'] ?? j['image'] ?? ''}';
}

class Prize {
  final String key, label;
  final num amount;
  final List<String> numbers;
  Prize(this.key, this.label, this.amount, this.numbers);
}

class TicketHit {
  final Prize prize;
  final String matched;
  TicketHit(this.prize, this.matched);
}

/// Thai 3D (GLO) draw — list row (prizes empty) or full detail.
class ThreeDDraw {
  final String date, first, threed, youtube, pdf;
  final List<int> period;
  final bool hasFull;
  final List<Prize> prizes;

  ThreeDDraw.fromJson(Map<String, dynamic> j)
      : date = '${j['draw_date'] ?? ''}',
        first = '${j['first_prize_number'] ?? ''}',
        threed = '${j['threed_number'] ?? ''}',
        youtube = '${j['youtube_url'] ?? ''}',
        pdf = '${j['pdf_url'] ?? ''}',
        hasFull = j['has_full_prize_data'] == true,
        period = ((j['period'] as List?) ?? const [])
            .map((e) => e is num ? e.toInt() : int.tryParse('$e') ?? 0)
            .toList(),
        prizes = _prizes(j['prize_data']);

  static const _order = ['first', 'near1', 'second', 'third', 'fourth', 'fifth', 'last3f', 'last3b', 'last2'];

  static List<Prize> _prizes(dynamic pd) {
    if (pd is! Map) return const [];
    final out = <Prize>[];
    final keys = <String>[..._order, ...pd.keys.map((e) => '$e').where((k) => !_order.contains(k))];
    for (final k in keys) {
      final v = pd[k];
      if (v is! Map) continue;
      out.add(Prize(
        k,
        '${v['label'] ?? k}',
        v['amount'] is num ? v['amount'] as num : num.tryParse('${v['amount']}') ?? 0,
        ((v['numbers'] as List?) ?? const []).map((e) => '$e').toList(),
      ));
    }
    return out;
  }

  /// ဆုအမျိုးအစားအလိုက် လက်မှတ်ရဲ့ ဘယ်အပိုင်းကို တိုက်စစ်ရမလဲ
  static String probeFor(String key, String t) {
    if (t.length != 6) return '';
    switch (key) {
      case 'last3f':
        return t.substring(0, 3);
      case 'last3b':
        return t.substring(3);
      case 'last2':
        return t.substring(4);
      default:
        return t;
    }
  }

  /// လက်မှတ် ၆ လုံးကို ဆုအားလုံးနဲ့ တိုက်စစ်သည်။
  List<TicketHit> check(String ticket) {
    if (ticket.length != 6) return const [];
    final hits = <TicketHit>[];
    for (final p in prizes) {
      final probe = probeFor(p.key, ticket);
      if (p.numbers.contains(probe)) hits.add(TicketHit(p, probe));
    }
    return hits;
  }
}

class ThreeDPage {
  final List<ThreeDDraw> draws;
  final int selectedYear;
  final List<int> years;
  final String? nextDrawDate;
  final bool isDrawDay;
  final String? resultBy;

  ThreeDPage.fromProps(Map<String, dynamic> p)
      : draws = ((p['results'] as List?) ?? const [])
            .whereType<Map>()
            .map((m) => ThreeDDraw.fromJson(m.cast<String, dynamic>()))
            .toList(),
        selectedYear = (p['selectedYear'] as num?)?.toInt() ?? DateTime.now().year,
        years = ((p['availableYears'] as List?) ?? const []).whereType<num>().map((e) => e.toInt()).toList(),
        nextDrawDate = p['nextDrawDate']?.toString(),
        isDrawDay = p['drawDay'] is Map && (p['drawDay'] as Map)['is_draw_day'] == true,
        resultBy = p['drawDay'] is Map ? (p['drawDay'] as Map)['result_by']?.toString() : null;
}

class CalDay {
  final String date;
  final bool hasResults, isClose;
  final Map<String, String?> v;
  CalDay(this.date, Map<String, dynamic> j)
      : hasResults = j['has_results'] == true,
        isClose = j['is_close_day'] == true,
        v = {
          for (final k in _keys) k: _clean(j[k]),
        };

  static const _keys = [
    'twod_1100',
    'twod_1200',
    'twod_300',
    'twod_430',
    'internet_930',
    'internet_200',
    'modern_930',
    'modern_200',
  ];

  static String? _clean(dynamic x) {
    final s = x?.toString().trim() ?? '';
    return (s.isEmpty || s == 'null' || s == '--' || s == '??') ? null : s;
  }

  /// နောက်ဆုံး ထွက်ပြီးသား 2D (4:30 → 3:00 → 12:01 → 11:00)
  String? get lastTwoD => v['twod_430'] ?? v['twod_300'] ?? v['twod_1200'] ?? v['twod_1100'];
}

class CalMonth {
  final String month, display, today;
  final String? prev, next, firstDate, minMonth;
  final int startDay, daysInMonth; // startDay: 1=Mon … 7=Sun
  final Map<String, CalDay> days;
  final Map<String, String> holidays;

  CalMonth.fromProps(Map<String, dynamic> p)
      : month = '${p['month'] ?? ''}',
        display = '${p['monthDisplay'] ?? p['month'] ?? ''}',
        today = '${p['today'] ?? ''}',
        prev = p['prevMonth']?.toString(),
        next = p['nextMonth']?.toString(),
        firstDate = p['firstDate']?.toString(),
        minMonth = p['minMonth']?.toString(),
        startDay = ((p['startDay'] as num?)?.toInt() ?? 1).clamp(1, 7).toInt(),
        daysInMonth = (p['daysInMonth'] as num?)?.toInt() ?? 30,
        days = {
          if (p['tradingDates'] is Map)
            for (final e in (p['tradingDates'] as Map).entries)
              if (e.value is Map) '${e.key}': CalDay('${e.key}', (e.value as Map).cast<String, dynamic>()),
        },
        holidays = {
          if (p['holidays'] is Map)
            for (final e in (p['holidays'] as Map).entries) '${e.key}': '${e.value}',
        };
}

class Holiday {
  final String date, description;
  Holiday(this.date, this.description);
}

// ═════════════════════════════════════════════════════════════════════════
//  Network (Inertia pages of setlive.myanmarnode.com)
// ═════════════════════════════════════════════════════════════════════════

class _Mem {
  final Map<String, dynamic> data;
  final DateTime at = DateTime.now();
  _Mem(this.data);
}

class Net {
  static const origin = 'https://setlive.myanmarnode.com';
  static const _ua =
      'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/137.0.0.0 Mobile Safari/537.36';
  static const _fallbackVersion = 'a6e34339e5a52e358cc8d0a3b441d4ab';

  /// Page တိုင်းမှာ ပါတဲ့ shared props (cache မလုပ်ပါ)
  static const _shared = {
    'errors', 'name', 'auth', 'sidebarOpen', 'streamToken', 'trackActivity', 'seo', 'locale',
    'supportedLocales', 'translations', 'ads', 'adsShowSponsored', 'publicDemo', 'publicFeatures',
    'support', 'trialOffer', 'couponPromo', 'chatUnread', 'notificationsUnread', 'guestChat', 'flash',
  };

  static final Map<String, String> _jar = {};
  static String? _version;
  static final Map<String, _Mem> _mem = {};
  static final Map<String, Future<Loaded<Map<String, dynamic>>>> _inflight = {};

  // ── cookies ──
  static void _absorb(http.Response res) {
    final raw = res.headers['set-cookie'];
    if (raw == null || raw.isEmpty) return;
    for (final c in raw.split(RegExp(r',(?=\s*[^;,=\s]+=)'))) {
      final kv = c.split(';').first.trim();
      final i = kv.indexOf('=');
      if (i > 0) _jar[kv.substring(0, i)] = kv.substring(i + 1);
    }
  }

  static String get _cookie => _jar.entries.map((e) => '${e.key}=${e.value}').join('; ');

  // ── Inertia page extraction ──
  static String _unescape(String s) => s
      .replaceAll('&quot;', '"')
      .replaceAll('&#039;', "'")
      .replaceAll('&#39;', "'")
      .replaceAll('&#x27;', "'")
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&amp;', '&');

  static Map<String, dynamic>? _pageFromHtml(String html) {
    // Inertia v2+: <script data-page="app" type="application/json">{…}</script>
    final sc = RegExp(r'''<script[^>]*data-page=["']app["'][^>]*>(.*?)</script>''', dotAll: true)
        .firstMatch(html);
    if (sc != null) {
      try {
        final j = jsonDecode(sc.group(1)!);
        if (j is Map) return Map<String, dynamic>.from(j);
      } catch (_) {}
    }
    // Classic: <div id="app" data-page="{&quot;…}">
    final at = RegExp(r'''<div[^>]*\bdata-page=(["'])(.*?)\1''', dotAll: true).firstMatch(html);
    if (at != null) {
      try {
        final j = jsonDecode(_unescape(at.group(2)!));
        if (j is Map) return Map<String, dynamic>.from(j);
      } catch (_) {}
    }
    return null;
  }

  static Future<Map<String, dynamic>> _fetchPage(String path) async {
    Object? htmlErr;
    // A) ပုံမှန် HTML page → data-page (CSRF / version မလို)
    try {
      final res = await http.get(Uri.parse('$origin$path'), headers: {
        'User-Agent': _ua,
        'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
        'Accept-Language': 'en-GB,en-US;q=0.9,en;q=0.8',
        if (_jar.isNotEmpty) 'Cookie': _cookie,
      }).timeout(const Duration(seconds: 15));
      _absorb(res);
      if (res.statusCode == 200) {
        final page = _pageFromHtml(res.body);
        if (page != null) {
          _version = page['version']?.toString() ?? _version;
          return page;
        }
      } else {
        htmlErr = res.statusCode;
      }
    } catch (e) {
      htmlErr = e;
    }

    // B) Inertia XHR (cookie + XSRF + version)
    final xsrf = _jar['XSRF-TOKEN'];
    final res = await http.get(Uri.parse('$origin$path'), headers: {
      'User-Agent': _ua,
      'Accept': 'text/html, application/xhtml+xml',
      'Accept-Language': 'en-GB,en-US;q=0.9,en;q=0.8',
      'X-Inertia': 'true',
      'X-Inertia-Version': _version ?? _fallbackVersion,
      'X-Requested-With': 'XMLHttpRequest',
      'Referer': '$origin/en/',
      if (xsrf != null) 'X-XSRF-TOKEN': Uri.decodeComponent(xsrf),
      if (_jar.isNotEmpty) 'Cookie': _cookie,
    }).timeout(const Duration(seconds: 15));
    _absorb(res);
    if (res.statusCode != 200) {
      throw Exception('ဒေတာရင်းမြစ် အဆင်မပြေပါ (${res.statusCode}${htmlErr == null ? '' : ' / $htmlErr'})');
    }
    final j = jsonDecode(utf8.decode(res.bodyBytes));
    if (j is! Map) throw Exception('ဒေတာပုံစံ မမှန်ပါ');
    _version = j['version']?.toString() ?? _version;
    return Map<String, dynamic>.from(j);
  }

  // ── persistent cache ──
  static Future<Map<String, dynamic>?> _readDisk(String path, {Duration? maxAge}) async {
    try {
      final p = await SharedPreferences.getInstance();
      final s = p.getString('net:$path');
      if (s == null) return null;
      final j = jsonDecode(s) as Map<String, dynamic>;
      if (maxAge != null) {
        final t = DateTime.fromMillisecondsSinceEpoch((j['t'] as num).toInt());
        if (DateTime.now().difference(t) > maxAge) return null;
      }
      return (j['d'] as Map).cast<String, dynamic>();
    } catch (_) {
      return null;
    }
  }

  static Future<void> _writeDisk(String path, Map<String, dynamic> d) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString('net:$path', jsonEncode({'t': DateTime.now().millisecondsSinceEpoch, 'd': d}));
    } catch (_) {}
  }

  /// [ttl] = memory cache သက်တမ်း၊ [diskTtl] = ပေးထားရင် disk cache က အသစ်ရှိနေသရွေ့ network မခေါ်ပါ။
  /// Network မရရင် အဟောင်း (disk) ကို `stale: true` နဲ့ ပြန်ပေးသည်။
  static Future<Loaded<Map<String, dynamic>>> props(
    String path, {
    Duration ttl = const Duration(minutes: 1),
    Duration? diskTtl,
    bool force = false,
  }) {
    final m = _mem[path];
    if (!force && m != null && DateTime.now().difference(m.at) < ttl) {
      return Future.value(Loaded(m.data));
    }
    final running = _inflight[path];
    if (running != null) return running;
    final f = _load(path, diskTtl: force ? null : diskTtl).whenComplete(() => _inflight.remove(path));
    _inflight[path] = f;
    return f;
  }

  static Future<Loaded<Map<String, dynamic>>> _load(String path, {Duration? diskTtl}) async {
    if (diskTtl != null) {
      final d = await _readDisk(path, maxAge: diskTtl);
      if (d != null) {
        _mem[path] = _Mem(d);
        return Loaded(d);
      }
    }
    try {
      final page = await _fetchPage(path);
      final p = page['props'];
      if (p is! Map) throw Exception('ဒေတာပုံစံ မမှန်ပါ');
      final slim = <String, dynamic>{};
      p.forEach((k, v) {
        if (!_shared.contains('$k')) slim['$k'] = v;
      });
      _mem[path] = _Mem(slim);
      unawaited(_writeDisk(path, slim));
      return Loaded(slim);
    } catch (e) {
      final old = _mem[path]?.data ?? await _readDisk(path);
      if (old != null) return Loaded(old, stale: true);
      rethrow;
    }
  }

  static Future<void> clearCache() async {
    _mem.clear();
    try {
      final p = await SharedPreferences.getInstance();
      for (final k in p.getKeys().where((k) => k.startsWith('net:')).toList()) {
        await p.remove(k);
      }
    } catch (_) {}
    Repo._dreams = null;
    Repo._dreamMap = {};
  }

  static String clean(Object e) {
    final s = e.toString();
    return s.startsWith('Exception: ') ? s.replaceFirst('Exception: ', '') : 'ချိတ်ဆက်၍မရပါ — အင်တာနက် စစ်ဆေးပါ';
  }
}

// ═════════════════════════════════════════════════════════════════════════
//  Repository (typed access)
// ═════════════════════════════════════════════════════════════════════════

class Repo {
  static List<Dream>? _dreams;
  static Map<String, Dream> _dreamMap = {};
  static bool dreamsStale = false;

  /// ဂဏန်းနဲ့ ကိုက်ညီတဲ့ အိပ်မက် (ဒေတာ မ load ရသေးရင် null)
  static Dream? dreamFor(String? number) {
    if (number == null || number.length != 2) return null;
    return _dreamMap[number];
  }

  static List<Dream> get dreamsNow => _dreams ?? const [];

  static Future<List<Dream>> _bundledDreams() async {
    try {
      final s = await rootBundle.loadString('assets/dreams.json');
      return (jsonDecode(s) as List)
          .whereType<Map>()
          .map((m) => Dream.fromJson(m.cast<String, dynamic>()))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Network မစောင့်ဘဲ bundled ဒေတာကို ချက်ချင်း ရယူ (အော့ဖ်လိုင်း အတွက်)
  static Future<List<Dream>> loadBundled() async {
    if (_dreams == null) {
      final byNum = <String, Dream>{};
      for (final d in await _bundledDreams()) {
        byNum[d.number] = d;
      }
      if (_dreams == null) _publish(byNum);
    }
    return _dreams ?? const [];
  }

  /// Bundled (အော့ဖ်လိုင်း) + live ပေါင်းပြီး ဂဏန်း ၀၀–၉၉ အတွက် ဖြည့်သည်။
  static Future<List<Dream>> dreams() async {
    if (_dreams != null && !dreamsStale && _dreams!.length >= 100) return _dreams!;
    final byNum = <String, Dream>{};
    for (final d in await loadBundled()) {
      byNum[d.number] = d;
    }
    try {
      final r = await Net.props('/en/dreams', ttl: const Duration(hours: 6), diskTtl: const Duration(days: 3));
      final list = (r.value['dreams'] as List?) ?? const [];
      for (final m in list.whereType<Map>()) {
        final d = Dream.fromJson(m.cast<String, dynamic>());
        if (d.number.length == 2) byNum[d.number] = d;
      }
      dreamsStale = r.stale;
    } catch (_) {
      dreamsStale = true;
    }
    _publish(byNum);
    return _dreams!;
  }

  static void _publish(Map<String, Dream> byNum) {
    final keys = byNum.keys.toList()..sort();
    _dreams = [for (final k in keys) byNum[k]!];
    _dreamMap = Map.of(byNum);
  }

  static Future<Loaded<ThreeDPage>> threeD({int? year, bool force = false}) async {
    final r = await Net.props('/en/3d${year == null ? '' : '?year=$year'}',
        ttl: const Duration(seconds: 60), force: force);
    return Loaded(ThreeDPage.fromProps(r.value), stale: r.stale);
  }

  static Future<Loaded<ThreeDDraw?>> threeDDetail(String date) async {
    final r = await Net.props('/en/3d/$date', ttl: const Duration(minutes: 10), diskTtl: const Duration(hours: 12));
    final j = r.value['result'];
    if (j is! Map) return Loaded<ThreeDDraw?>(null, stale: r.stale);
    return Loaded<ThreeDDraw?>(ThreeDDraw.fromJson(j.cast<String, dynamic>()), stale: r.stale);
  }

  static Future<Loaded<CalMonth>> calendar(String? month, {bool force = false}) async {
    final isPast = month != null && month.compareTo(mmToday().substring(0, 7)) < 0;
    final r = await Net.props('/en/calendar${month == null ? '' : '?month=$month'}',
        ttl: const Duration(seconds: 45), diskTtl: isPast ? const Duration(hours: 12) : null, force: force);
    return Loaded(CalMonth.fromProps(r.value), stale: r.stale);
  }

  static Future<List<Holiday>> _bundledHolidays(int year) async {
    try {
      final s = await rootBundle.loadString('assets/holidays.json');
      final m = jsonDecode(s) as Map<String, dynamic>;
      return ((m['$year'] as List?) ?? const [])
          .whereType<Map>()
          .map((e) => Holiday('${e['date']}', '${e['description']}'))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<Loaded<List<Holiday>>> holidays(int year, {bool force = false}) async {
    try {
      final r = await Net.props('/en/holidays?year=$year',
          ttl: const Duration(hours: 1), diskTtl: const Duration(days: 1), force: force);
      final h = r.value['holidays'];
      final out = <Holiday>[];
      if (h is Map) {
        for (final month in h.values) {
          if (month is List) {
            for (final e in month.whereType<Map>()) {
              out.add(Holiday('${e['date']}', '${e['description']}'));
            }
          }
        }
      }
      out.sort((x, y) => x.date.compareTo(y.date));
      if (out.isNotEmpty) return Loaded(out, stale: r.stale);
    } catch (_) {}
    final b = await _bundledHolidays(year);
    if (b.isEmpty) throw Exception('ပိတ်ရက် ဒေတာ မရရှိနိုင်ပါ');
    return Loaded(b, stale: true);
  }

  /// ယနေ့ ဒါမှမဟုတ် နောက်ဆုံး လာမယ့် ပိတ်ရက်
  static Future<Holiday?> nextHoliday() async {
    final today = mmToday();
    final y = int.parse(today.substring(0, 4));
    for (final year in [y, y + 1]) {
      try {
        final r = await holidays(year);
        for (final h in r.value) {
          if (h.date.compareTo(today) >= 0) return h;
        }
      } catch (_) {}
    }
    return null;
  }
}
