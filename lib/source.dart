import 'setlive.dart';

// Live 2D — session/token ကို setlive.dart က ကိုင်သည်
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

class SetLiveSource {
  static Map<String, dynamic>? _data;
  static DateTime? _dataAt;

  static Future<Map<String, dynamic>> _fetchLive() async {
    if (_data != null && _dataAt != null && DateTime.now().difference(_dataAt!) < _dataTtl) {
      return _data!;
    }
    _data = await SetLive.live();
    _dataAt = DateTime.now();
    return _data!;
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
