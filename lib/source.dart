import 'dart:convert';

import 'package:http/http.dart' as http;

// Worker (_worker.js) ကို Dart သို့ ပြောင်းထားသည် — token/session ကို app ထဲမှာပဲ ကိုင်တွယ်သည်။
const _origin = 'https://setlive.myanmarnode.com';
const _ua =
    'Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/137.0.0.0 Mobile Safari/537.36';
const _sessionTtl = Duration(minutes: 10); // token ကို ၁၀ မိနစ်တစ်ခါ အသစ်ယူ
const _dataTtl = Duration(seconds: 5); // data ကို ၅ စက္ကန့် cache

class _Slot {
  final String key, label, time;
  const _Slot(this.key, this.label, this.time);
}

const _slots = [
  _Slot('1100', '11:00 AM', '11:00'),
  _Slot('1200', '12:01 PM', '12:01'),
  _Slot('300', '03:00 PM', '15:00'),
  _Slot('430', '04:30 PM', '16:30'),
];

class _Session {
  final String token, cookie;
  final DateTime at;
  _Session(this.token, this.cookie) : at = DateTime.now();
}

class SetLiveSource {
  static _Session? _session;
  static Map<String, dynamic>? _data;
  static DateTime? _dataAt;

  static const _hex = r'([a-f0-9]{32,128})';

  static String? _extractToken(String html) {
    final patterns = <RegExp>[
      RegExp(r'live\.json\?_st=' + _hex, caseSensitive: false),
      RegExp(r'''_st["']?\s*[=:]\s*["']?''' + _hex, caseSensitive: false),
      RegExp(
          r'''(?:live_?token|st_?token|stream_?token|signature|sig|st)["']?\s*[:=]\s*["']''' +
              _hex +
              r'''["']''',
          caseSensitive: false),
      RegExp(
          r'''<meta[^>]+name=["'][^"']*(?:st|token)[^"']*["'][^>]+content=["']''' +
              _hex +
              r'''["']''',
          caseSensitive: false),
      RegExp(r'''data-(?:st|token|live)[a-z-]*=["']''' + _hex + r'''["']''',
          caseSensitive: false),
    ];
    for (final p in patterns) {
      final m = p.firstMatch(html);
      if (m != null) return m.group(1);
    }
    return null;
  }

  static String _cookieHeader(http.Response res) {
    final raw = res.headers['set-cookie'];
    if (raw == null || raw.isEmpty) return '';
    return raw
        .split(RegExp(r',(?=\s*[^;,=\s]+=)'))
        .map((c) => c.split(';').first.trim())
        .where((c) => c.isNotEmpty)
        .join('; ');
  }

  static Future<_Session> _newSession() async {
    final res = await http.get(Uri.parse('$_origin/en/2d'), headers: {
      'User-Agent': _ua,
      'Accept': 'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
      'Accept-Language': 'en-GB,en-US;q=0.9,en;q=0.8',
    }).timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) {
      throw Exception('ဒေတာရင်းမြစ် စာမျက်နှာ ဖွင့်မရပါ (${res.statusCode})');
    }
    final token = _extractToken(res.body);
    if (token == null) throw Exception('Token ရှာမတွေ့ပါ');
    return _session = _Session(token, _cookieHeader(res));
  }

  static Future<Map<String, dynamic>> _fetchLive() async {
    if (_data != null &&
        _dataAt != null &&
        DateTime.now().difference(_dataAt!) < _dataTtl) {
      return _data!;
    }
    for (var attempt = 0; attempt < 2; attempt++) {
      var s = _session;
      if (attempt == 1 ||
          s == null ||
          DateTime.now().difference(s.at) > _sessionTtl) {
        s = await _newSession();
      }
      final res = await http.get(Uri.parse('$_origin/live.json?_st=${s.token}'),
          headers: {
            'User-Agent': _ua,
            'Accept': 'application/json',
            'Accept-Language': 'en-GB,en-US;q=0.9,en;q=0.8',
            'X-Requested-With': 'XMLHttpRequest',
            'Referer': '$_origin/en/2d',
            'Cookie': s.cookie,
          }).timeout(const Duration(seconds: 15));
      if (res.statusCode == 401 || res.statusCode == 403 || res.statusCode == 419) {
        _session = null;
        continue;
      }
      if (res.statusCode != 200) {
        throw Exception('ဒေတာရင်းမြစ် အဆင်မပြေပါ (${res.statusCode})');
      }
      dynamic body;
      try {
        body = jsonDecode(res.body);
      } catch (_) {
        _session = null;
        continue;
      }
      if (body is Map && body['data'] is Map) {
        _data = Map<String, dynamic>.from(body['data'] as Map);
        _dataAt = DateTime.now();
        return _data!;
      }
      _session = null;
    }
    throw Exception('ဒေတာရင်းမြစ် မရရှိနိုင်ပါ');
  }

  static Map<String, dynamic> _normalize(Map<String, dynamic> d) {
    final status = d['round_status'] is Map ? d['round_status'] as Map : const {};
    final pub = d['round_published_at'] is Map ? d['round_published_at'] as Map : const {};
    final held = d['held_slots'] is List
        ? (d['held_slots'] as List).map((e) => '$e').toList()
        : <String>[];
    final rounds = _slots
        .map((s) => {
              'slot': s.key,
              'label': s.label,
              'time': s.time,
              'number': d['result_${s.key}'],
              'set': d['set_${s.key}'],
              'value': d['val_${s.key}'],
              'status': status[s.key],
              'published_at': pub[s.key],
              'held': held.contains(s.key),
            })
        .toList();
    return {
      'date': d['date'],
      'server_time': d['current_date_timestamp'],
      'is_close_day': d['is_close_day'] == true,
      'is_holiday': d['is_holiday'] == true,
      'holiday_name': d['holiday_name'],
      'market_status': d['market_status'],
      'live': {'number': d['live'], 'set': d['live_set'], 'value': d['live_val']},
      'rounds': rounds,
      'extra': {
        '930': {'internet': d['internet_930'], 'modern': d['modern_930']},
        '200': {'internet': d['internet_200'], 'modern': d['modern_200']},
      },
      'next_date': d['next_date_timestamp'],
    };
  }

  /// App က သုံးတဲ့ normalized data (အရင် Worker ရဲ့ `data` နဲ့ ပုံစံတူ)
  static Future<Map<String, dynamic>> fetch() async =>
      _normalize(await _fetchLive());
}
