// setlive_2d_test.php / setlive_3d_test.php ၏ Dart port
// session (cookie + version + stream token) ကို သိမ်းထားပြီး 2D နဲ့ 3D မျှသုံးသည်။
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class _Res {
  final int status;
  final String body, error;
  const _Res(this.status, this.body, [this.error = '']);
}

class SetLive {
  static const origin = 'https://setlive.myanmarnode.com';
  static const _ua =
      'Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/137.0.0.0 Safari/537.36';
  static const _key = 'setlive:session';

  static final _client = http.Client();
  static final Map<String, String> _cookies = {};
  static String _version = '', _token = '';
  static Future<void>? _restored;
  static Future<void>? _renewing;

  /// Debug log (နောက်ဆုံး ၄၀ ကြောင်း၊ token ဖျောက်ထား)
  static final List<String> log = [];

  static Future<void> _restore() => _restored ??= () async {
        try {
          final p = await SharedPreferences.getInstance();
          final j = jsonDecode(p.getString(_key) ?? '{}') as Map;
          _cookies.addAll(Map<String, String>.from(j['cookies'] as Map? ?? {}));
          _version = '${j['version'] ?? ''}';
          _token = '${j['token'] ?? ''}';
        } catch (_) {}
      }();

  static Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, jsonEncode({'cookies': _cookies, 'version': _version, 'token': _token}));
    } catch (_) {}
  }

  static Future<void> reset() async {
    await _restore();
    _cookies.clear();
    _version = _token = '';
    log.clear();
    await _save();
  }

  static Future<_Res> _get(String path, Map<String, String> headers) async {
    try {
      final req = http.Request('GET', Uri.parse('$origin$path'))
        ..followRedirects = false
        ..headers.addAll(headers);
      final res = await http.Response.fromStream(await _client.send(req).timeout(const Duration(seconds: 15)))
          .timeout(const Duration(seconds: 15));
      final raw = res.headers['set-cookie'] ?? '';
      for (final c in raw.split(RegExp(r',(?=\s*[^;,=\s]+=)'))) {
        final kv = c.split(';').first.trim();
        final i = kv.indexOf('=');
        if (i > 0) _cookies[kv.substring(0, i)] = kv.substring(i + 1);
      }
      final loc = res.headers['location'];
      if (res.statusCode >= 300 && res.statusCode < 400 && loc != null) {
        return _Res(res.statusCode, loc);
      }
      return _Res(res.statusCode, utf8.decode(res.bodyBytes, allowMalformed: true));
    } catch (e) {
      return _Res(0, '', '$e');
    }
  }

  /// Cookie jar + same-site redirect + retry (network / 5xx)
  static Future<_Res> _request(String path, {bool inertia = false, bool fresh = false}) async {
    final json = path.startsWith('/live.json');
    for (var hop = 0; hop < 4; hop++) {
      final xsrf = _cookies['XSRF-TOKEN'];
      final headers = {
        'User-Agent': _ua,
        'Accept-Language': 'en-GB,en;q=0.9',
        'Accept': json ? 'application/json' : 'text/html, application/xhtml+xml',
        'Referer': '$origin/en',
        // fresh = session အသစ်ယူရန် cookie မပို့ပါ (redirect နောက်ပိုင်းတော့ ပို့သည်)
        if (_cookies.isNotEmpty && (!fresh || hop > 0))
          'Cookie': _cookies.entries.map((e) => '${e.key}=${e.value}').join('; '),
        if (inertia) ...{
          'X-Inertia': 'true',
          'X-Inertia-Version': _version,
          'X-Requested-With': 'XMLHttpRequest',
          if (xsrf != null) 'X-XSRF-TOKEN': Uri.decodeComponent(xsrf),
        },
      };
      var res = await _get(path, headers);
      for (var t = 1; t < 3 && (res.status == 0 || res.status >= 500); t++) {
        await Future.delayed(Duration(seconds: t));
        res = await _get(path, headers);
      }
      final shown = path.replaceAll(RegExp(r'_st=[^&]+'), '_st=***');
      log.add('${inertia ? 'JSON' : 'HTML'} $shown -> ${res.status} ${res.error.replaceAll(RegExp(r'_st=[^&\s]+'), '_st=***')}');
      if (log.length > 40) log.removeAt(0);
      if (res.status >= 300 && res.status < 400) {
        var next = res.body;
        if (next.startsWith(origin)) next = next.substring(origin.length);
        if (!next.startsWith('/') || next.startsWith('//')) break;
        path = next;
        continue;
      }
      return res;
    }
    return const _Res(0, '', 'bad redirect');
  }

  static Map<String, dynamic>? _decode(String s) {
    try {
      final j = jsonDecode(s);
      return j is Map ? j.cast<String, dynamic>() : null;
    } catch (_) {
      return null;
    }
  }

  /// HTML ထဲက Inertia page object
  static Map<String, dynamic>? _parsePage(String html) {
    final sc = RegExp(r'<script[^>]*data-page[^>]*>(.*?)</script>', dotAll: true).firstMatch(html);
    if (sc != null) {
      final d = _decode(sc.group(1)!.trim());
      if (d?['component'] != null) return d;
    }
    final at = RegExp(r'data-page="([^"]+)"').firstMatch(html);
    if (at != null) {
      final d = _decode(at
          .group(1)!
          .replaceAll('&quot;', '"')
          .replaceAll('&#039;', "'")
          .replaceAll('&#39;', "'")
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&amp;', '&'));
      if (d?['component'] != null) return d;
    }
    return null;
  }

  /// Page props ကို ယူသည်။ မရရင် Exception (offline cache ကို Net က ကိုင်သည်)
  static Future<Map<String, dynamic>> page(String path, {bool forceHtml = false}) async {
    await _restore();
    // 1) သိမ်းထားသော session နဲ့ JSON အမြန်လမ်း
    if (!forceHtml && _version.isNotEmpty && _cookies.isNotEmpty) {
      final r = await _request(path, inertia: true);
      final d = r.status == 200 ? _decode(r.body) : null;
      if (d?['props'] is Map) return _remember(d!);
    }
    // 2) ပထမအကြိမ် / session ကုန် (409, 419) → HTML ကနေ အသစ်ယူ
    final r = await _request(path, fresh: true);
    final d = r.status == 200 ? _parsePage(r.body) : null;
    if (d?['props'] is Map) return _remember(d!);
    if (r.status == 0) throw Exception('ချိတ်ဆက်၍မရပါ — အင်တာနက် စစ်ဆေးပါ');
    if (r.status == 403 || r.status == 503) throw Exception('Server က ပိတ်ထားပါသည် (${r.status})');
    throw Exception('ဒေတာ မတွေ့ပါ (${r.status})');
  }

  static Future<Map<String, dynamic>> _remember(Map<String, dynamic> d) async {
    final props = (d['props'] as Map).cast<String, dynamic>();
    _version = '${d['version'] ?? _version}';
    final t = '${props['streamToken'] ?? ''}';
    if (t.isNotEmpty) _token = t;
    await _save();
    return props;
  }

  static Future<void> _renewToken() => _renewing ??= () async {
        _token = '';
        await page('/en', forceHtml: true);
        if (_token.isEmpty) throw Exception('Stream token ရှာမတွေ့ပါ');
      }()
          .whenComplete(() => _renewing = null);

  /// live.json ၏ `data`။ Token ငြင်းခံရရင် တစ်ကြိမ် အသစ်ယူသည်။
  static Future<Map<String, dynamic>> live() async {
    await _restore();
    var status = 0;
    for (var attempt = 0; attempt < 2; attempt++) {
      if (attempt > 0 || _token.isEmpty) await _renewToken();
      final r = await _request('/live.json?_st=${Uri.encodeQueryComponent(_token)}');
      status = r.status;
      final data = r.status == 200 ? _decode(r.body)?['data'] : null;
      if (data is Map) return data.cast<String, dynamic>();
      if (r.status == 0 || r.status >= 500) break;
    }
    throw Exception('Live ဒေတာ မရပါ (HTTP $status)');
  }
}
