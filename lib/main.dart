import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'setlive.dart';
import 'source.dart';
import 'tab_3d.dart';
import 'tab_calendar.dart';
import 'tab_tools.dart';
import 'ui.dart';

const appVersion = '2.4.0';

// ───────────────────────── Notifications ─────────────────────────
class NoticeService {
  static final plugin = FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    try {
      const android = AndroidInitializationSettings('@mipmap/ic_launcher');
      await plugin.initialize(const InitializationSettings(android: android));
      await plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    } catch (_) {}
  }

  static Future<void> show(String title, String body) async {
    try {
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          'two_d_result_channel',
          '2D Result Updates',
          channelDescription: 'Notifications when a new 2D result is detected',
          importance: Importance.high,
          priority: Priority.high,
        ),
      );
      await plugin.show(10, title, body, details);
    } catch (_) {}
  }
}

// ───────────────────────── Models ─────────────────────────
class Round {
  final String slot, label, time, number, setValue, value, status, publishedAt;
  final bool held;

  Round.fromJson(Map<String, dynamic> j)
      : slot = '${j['slot'] ?? ''}',
        label = '${j['label'] ?? ''}',
        time = '${j['time'] ?? ''}',
        number = clean(j['number']),
        setValue = '${j['set'] ?? '--'}',
        value = '${j['value'] ?? '--'}',
        status = '${j['status'] ?? 'unknown'}',
        publishedAt = '${j['published_at'] ?? '--'}',
        held = j['held'] == true;

  static String clean(dynamic v) {
    final s = v?.toString().trim() ?? '';
    if (s.isEmpty || s == '??' || s == '--' || s == 'null') return '--';
    return s.padLeft(2, '0');
  }

  bool get confirmed => status.toLowerCase() == 'confirmed' && number != '--';

  Map<String, dynamic> toJson() => {
        'slot': slot,
        'label': label,
        'time': time,
        'number': number,
        'set': setValue,
        'value': value,
        'status': status,
        'published_at': publishedAt,
        'held': held,
      };

  /// Today's (Myanmar) target time of this round, or null if unparsable.
  DateTime? targetOn(DateTime mm) {
    final m = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(time);
    if (m == null) return null;
    var h = int.parse(m.group(1)!);
    final mi = int.parse(m.group(2)!);
    if (h < 9) h += 12; // 2:00 / 4:30 → PM
    return DateTime.utc(mm.year, mm.month, mm.day, h, mi);
  }
}

class Data {
  final String date, serverTime, marketStatus, nextDate, liveNumber;
  final bool isCloseDay, isHoliday;
  final String? holidayName;
  final List<Round> rounds;
  final Map<String, dynamic> extra;

  Data.fromJson(Map<String, dynamic> j)
      : date = '${j['date'] ?? '--'}',
        serverTime = '${j['server_time'] ?? '--'}',
        marketStatus = '${j['market_status'] ?? 'unknown'}',
        nextDate = '${j['next_date'] ?? '--'}',
        liveNumber = Round.clean(j['live'] is Map ? (j['live'] as Map)['number'] : null),
        isCloseDay = j['is_close_day'] == true,
        isHoliday = j['is_holiday'] == true,
        holidayName = j['holiday_name']?.toString(),
        rounds = ((j['rounds'] as List?) ?? [])
            .whereType<Map>()
            .map((m) => Round.fromJson(m.cast<String, dynamic>()))
            .toList(),
        extra = (j['extra'] as Map?)?.cast<String, dynamic>() ?? {};

  Round? get latest {
    for (final r in rounds.reversed) {
      if (r.confirmed) return r;
    }
    return null;
  }
}

class Api {
  static Future<Map<String, dynamic>> fetch() => SetLiveSource.fetch();
}

(Color, String) statusOf(Round r) {
  if (r.held) return (C.orange, 'ဆိုင်းငံ့');
  if (r.confirmed) return (C.green, 'အတည်ပြုပြီး');
  return (C.muted, 'စောင့်ဆိုင်းဆဲ');
}

(Color, String) marketOf(Data d) {
  if (d.isHoliday || d.isCloseDay) return (C.orange, 'ဈေးပိတ်ရက်');
  final s = d.marketStatus.toLowerCase();
  if (s.contains('open') || s.contains('live')) return (C.green, 'ဈေးဖွင့်နေသည်');
  if (s.contains('close')) return (C.red, 'ဈေးပိတ်ပြီ');
  return (C.muted, d.marketStatus);
}

// ───────────────────────── App ─────────────────────────
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.light,
    systemNavigationBarColor: C.card,
  ));
  await NoticeService.init();
  runApp(const App());
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        title: '2D Myanmar',
        theme: ThemeData(
          brightness: Brightness.dark,
          useMaterial3: true,
          scaffoldBackgroundColor: C.bg,
          colorScheme: ColorScheme.fromSeed(seedColor: C.gold, brightness: Brightness.dark)
              .copyWith(surface: C.card, primary: C.gold, secondary: C.green),
          splashFactory: InkSparkle.splashFactory,
          pageTransitionsTheme: PageTransitionsTheme(
            builders: {
              TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
              TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
              TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
              TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
              TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
            },
          ),
        ),
        home: const MainScreen(),
      );
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> with WidgetsBindingObserver, TickerProviderStateMixin {
  int tab = 0;
  bool loading = false, autoRefresh = true, notify = true;
  String? error, lastKey;
  Data? data;
  DateTime? updated;
  final Map<String, List<Round>> history = {};
  SharedPreferences? prefs;
  Timer? timer;
  late final AnimationController _tabController;
  final Set<int> _seen = {0}; // tab တစ်ခုစီကို ပထမဆုံး ဖွင့်မှ build လုပ် (data lazy-load)
  Holiday? nextHoliday;
  ThreeDDraw? latest3d;
  String? next3d;

  @override
  void initState() {
    super.initState();
    _tabController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 360),
      value: 1,
    );
    WidgetsBinding.instance.addObserver(this);
    _boot();
    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (autoRefresh) refresh(silent: true);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    _tabController.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _selectTab(int index) {
    if (index == tab) return;
    setState(() {
      tab = index;
      _seen.add(index);
    });
    _tabController.forward(from: 0);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  Future<void> _boot() async {
    final p = await SharedPreferences.getInstance();
    prefs = p;
    autoRefresh = p.getBool('auto') ?? true;
    notify = p.getBool('notify') ?? true;
    lastKey = p.getString('last_key');
    try {
      final c = p.getString('cache');
      if (c != null) data = Data.fromJson(jsonDecode(c) as Map<String, dynamic>);
      final h = p.getString('history');
      if (h != null) {
        (jsonDecode(h) as Map<String, dynamic>).forEach((k, v) {
          history[k] = (v as List)
              .map((m) => Round.fromJson((m as Map).cast<String, dynamic>()))
              .toList();
        });
      }
    } catch (_) {}
    if (mounted) setState(() {});
    unawaited(_loadExtras());
    await refresh();
  }

  /// 3D / ပိတ်ရက် / အိပ်မက် — Live tab မှာ ပြဖို့ နောက်ကွယ်မှ ယူသည် (မရလည်း app မထိခိုက်)
  Future<void> _loadExtras() async {
    try {
      await Repo.loadBundled();
      if (mounted) setState(() {});
    } catch (_) {}
    try {
      final h = await Repo.nextHoliday();
      if (mounted) setState(() => nextHoliday = h);
    } catch (_) {}
    try {
      final r = await Repo.threeD();
      if (mounted && r.value.draws.isNotEmpty) {
        setState(() {
          latest3d = r.value.draws.first;
          next3d = r.value.nextDrawDate;
        });
      }
    } catch (_) {}
    try {
      await Repo.dreams();
      if (mounted) setState(() {});
    } catch (_) {}
  }

  bool busy = false;
  String? lastRaw;

  Future<void> refresh({bool silent = false}) async {
    if (busy) return;
    busy = true;
    if (!silent && mounted) setState(() => loading = true);
    try {
      final raw = await Api.fetch();
      final rawStr = jsonEncode(raw);
      if (silent && rawStr == lastRaw && error == null) {
        busy = false;
        return;
      }
      lastRaw = rawStr;
      final d = Data.fromJson(raw);
      final conf = d.rounds.where((r) => r.confirmed).toList();
      if (conf.isNotEmpty && d.date != '--') {
        history[d.date] = conf;
        if (history.length > 60) {
          final keys = history.keys.toList()..sort();
          for (final k in keys.take(history.length - 60)) {
            history.remove(k);
          }
        }
        await prefs?.setString(
            'history',
            jsonEncode(history.map(
                (k, v) => MapEntry(k, v.map((r) => r.toJson()).toList()))));
      }
      final latest = d.latest;
      if (latest != null) {
        final key = '${d.date}|${latest.slot}|${latest.number}';
        if (lastKey != null && key != lastKey && notify) {
          NoticeService.show('2D Myanmar • ${latest.label}', 'ရလဒ်အသစ်: ${latest.number}');
        }
        lastKey = key;
        await prefs?.setString('last_key', key);
      }
      await prefs?.setString('cache', jsonEncode(raw));
      if (!mounted) return;
      setState(() {
        data = d;
        error = null;
        updated = DateTime.now();
        loading = false;
      });
    } catch (e) {
      if (!mounted) {
        busy = false;
        return;
      }
      if (silent && data != null) {
        busy = false;
        return;
      }
      final s = e.toString();
      setState(() {
        error = s.startsWith('Exception: ')
            ? s.replaceFirst('Exception: ', '')
            : 'ချိတ်ဆက်၍မရပါ — အင်တာနက် စစ်ဆေးပါ';
        loading = false;
      });
    } finally {
      busy = false;
    }
  }

  void _copy(String n) {
    Clipboard.setData(ClipboardData(text: n));
    HapticFeedback.selectionClick();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('$n ကို ကူးယူပြီးပါပြီ'),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(milliseconds: 1400),
      ));
  }

  Future<bool> _confirm(String title, String body) async {
    final r = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.card2,
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('မလုပ်တော့ပါ')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('ဟုတ်ကဲ့')),
        ],
      ),
    );
    return r ?? false;
  }

  Future<void> _clearAll() async {
    if (!await _confirm('Cache ရှင်းမည်', 'သိမ်းထားသော မှတ်တမ်းအားလုံး ပျက်သွားပါမည်။')) return;
    await prefs?.remove('history');
    await prefs?.remove('cache');
    await prefs?.remove('last_key');
    await Net.clearCache();
    setState(() {
      nextHoliday = null;
      latest3d = null;
      history.clear();
      lastKey = null;
    });
  }

  // ───────────── build ─────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF101A33), C.bg],
            stops: [0, .45],
          ),
        ),
        child: SafeArea(
          child: Column(children: [
            _header(),
            Expanded(
              child: AnimatedBuilder(
                animation: _tabController,
                child: IndexedStack(index: tab, children: [
                  _liveTab(),
                  _seen.contains(1) ? const ThreeDTab() : const SizedBox.shrink(),
                  _seen.contains(2)
                      ? CalendarTab(historyBuilder: _historyTab)
                      : const SizedBox.shrink(),
                  _seen.contains(3)
                      ? ToolsTab(latest: data?.latest?.number)
                      : const SizedBox.shrink(),
                  _settingsTab(),
                ]),
                builder: (context, child) {
                  final progress = Curves.easeOutCubic.transform(_tabController.value);
                  return Opacity(
                    opacity: progress,
                    child: Transform.translate(
                      offset: Offset(0, 12 * (1 - progress)),
                      child: child,
                    ),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: C.card,
        indicatorColor: a(C.gold, .18),
        elevation: 0,
        height: 72,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        selectedIndex: tab,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.bolt_outlined),
              selectedIcon: Icon(Icons.bolt_rounded, color: C.gold),
              label: 'ယနေ့'),
          NavigationDestination(
              icon: Icon(Icons.view_in_ar_outlined),
              selectedIcon: Icon(Icons.view_in_ar_rounded, color: C.gold),
              label: '3D'),
          NavigationDestination(
              icon: Icon(Icons.calendar_month_outlined),
              selectedIcon: Icon(Icons.calendar_month_rounded, color: C.gold),
              label: 'ပြက္ခဒိန်'),
          NavigationDestination(
              icon: Icon(Icons.grid_view_rounded),
              selectedIcon: Icon(Icons.grid_view_rounded, color: C.gold),
              label: 'ကိရိယာ'),
          NavigationDestination(
              icon: Icon(Icons.tune_rounded),
              selectedIcon: Icon(Icons.tune_rounded, color: C.gold),
              label: 'ဆက်တင်'),
        ],
      ),
    );
  }

  Widget _header() => Padding(
        padding: const EdgeInsets.fromLTRB(18, 10, 10, 4),
        child: Row(children: [
          Container(
            width: 42,
            height: 42,
            alignment: Alignment.center,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: [C.gold, Color(0xFFFF9F43)]),
            ),
            child: const Text('2D',
                style: TextStyle(color: Color(0xFF1A1200), fontWeight: FontWeight.w900, fontSize: 16)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('2D Myanmar', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              Row(children: [
                Text(data == null ? 'ချိတ်ဆက်နေသည်...' : data!.date,
                    style: const TextStyle(color: C.muted, fontSize: 12.5)),
                if (data != null) ...[
                  const SizedBox(width: 7),
                  Container(
                    width: 5,
                    height: 5,
                    decoration: const BoxDecoration(color: C.green, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 5),
                  const Text('SYNC', style: TextStyle(color: C.green, fontSize: 9, fontWeight: FontWeight.w800, letterSpacing: 1)),
                ],
              ]),
            ]),
          ),
          loading
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: C.gold)))
              : IconButton(onPressed: () => refresh(), icon: const Icon(Icons.refresh_rounded)),
        ]),
      );

  // ───────────── Live tab ─────────────
  Widget _liveTab() {
    final d = data;
    final live = d?.liveNumber ?? '--';
    final isLive = live != '--';
    final shown = isLive ? live : (d?.latest?.number ?? '--');
    return RefreshIndicator(
      color: C.gold,
      backgroundColor: C.card2,
      onRefresh: () => refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _banner(),
          _hero(d, shown, isLive),
          _dreamChip(shown),
          const SizedBox(height: 16),
          if (d != null && (d.isHoliday || d.isCloseDay)) _holiday(d),
          _sectionTitle('ယနေ့ ရလဒ်များ',
              trailing: updated == null ? null : 'စစ်ချိန် ${pad(updated!.hour)}:${pad(updated!.minute)}'),
          if (d == null)
            ..._skeleton()
          else if (d.rounds.isEmpty)
            _empty('ယနေ့ ရလဒ် မရှိသေးပါ', Icons.hourglass_empty_rounded)
          else
            ...d.rounds.map(_roundCard),
          if (d != null && d.extra.isNotEmpty) ...[
            const SizedBox(height: 6),
            _sectionTitle('Extra ဂဏန်းများ'),
            _extras(d),
          ],
          if (nextHoliday != null || latest3d != null) ...[
            const SizedBox(height: 14),
            _sectionTitle('အခြား အချက်အလက်'),
            if (latest3d != null) _threeDCard(latest3d!),
            if (nextHoliday != null) _holidayCard(nextHoliday!),
          ],
          if (d != null)
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Text('နောက်ထွက်မည့်ရက်: ${d.nextDate}',
                  textAlign: TextAlign.center, style: const TextStyle(color: C.muted, fontSize: 12)),
            ),
        ],
      ),
    );
  }

  /// ပြထားတဲ့ ဂဏန်းနဲ့ ကိုက်တဲ့ အိပ်မက်ဟော (ဒေတာရှိမှ ပြ)
  Widget _dreamChip(String number) {
    final dr = Repo.dreamFor(number);
    if (dr == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Reveal(
        key: ValueKey('dream-$number'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: a(C.gold, .18)),
          ),
          child: Row(children: [
            const Icon(Icons.nights_stay_rounded, size: 18, color: C.gold),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                  '$number • ${dr.titleMm.isEmpty ? dr.title : dr.titleMm}'
                  '${dr.titleMm.isEmpty ? '' : '  (${dr.title})'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
            ),
            if (dr.related.isNotEmpty) Pill('ဆက်စပ် ${dr.related}', C.gold),
          ]),
        ),
      ),
    );
  }

  Widget _threeDCard(ThreeDDraw t) => Reveal(
        child: Panel(
          margin: const EdgeInsets.only(bottom: 10),
          onTap: () => _selectTab(1),
          child: Row(children: [
            Container(
              width: 66,
              height: 56,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(colors: [a(C.blue, .25), a(C.blue, .06)]),
                border: Border.all(color: a(C.blue, .4)),
              ),
              child: Text(t.threed,
                  style: const TextStyle(color: C.blue, fontSize: 24, fontWeight: FontWeight.w900, letterSpacing: 1)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Thai 3D နောက်ဆုံး', style: TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('${prettyDate(t.date)} • ပထမဆု ${t.first}',
                    style: const TextStyle(color: C.muted, fontSize: 12.5)),
                if (next3d != null)
                  Text('နောက်ထွက်မည်: ${prettyDate(next3d)}',
                      style: const TextStyle(color: C.muted, fontSize: 12)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: C.muted),
          ]),
        ),
      );

  Widget _holidayCard(Holiday h) {
    final diff = parseYmd(h.date)!.difference(parseYmd(mmToday())!).inDays;
    return Reveal(
      child: Panel(
        margin: const EdgeInsets.only(bottom: 10),
        onTap: () => _selectTab(2),
        child: Row(children: [
          Container(
            width: 66,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              color: a(C.orange, .14),
              border: Border.all(color: a(C.orange, .35)),
            ),
            child: Text(diff <= 0 ? 'ယနေ့' : '$diff ရက်',
                style: const TextStyle(color: C.orange, fontSize: 16, fontWeight: FontWeight.w900)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('နောက်ထပ် ဈေးပိတ်ရက်', style: TextStyle(color: C.muted, fontSize: 12)),
              const SizedBox(height: 2),
              Text(h.description,
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
              Text(prettyDate(h.date), style: const TextStyle(color: C.orange, fontSize: 12)),
            ]),
          ),
          const Icon(Icons.chevron_right_rounded, color: C.muted),
        ]),
      ),
    );
  }

  Widget _banner() {
    if (error == null) return const SizedBox.shrink();
    final off = data != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 8, 6, 8),
      decoration: BoxDecoration(
        color: a(C.red, .12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: a(C.red, .35)),
      ),
      child: Row(children: [
        Icon(off ? Icons.cloud_off_rounded : Icons.error_outline_rounded, color: C.red, size: 22),
        const SizedBox(width: 10),
        Expanded(
          child: Text(off ? 'ချိတ်ဆက်၍မရပါ — သိမ်းထားသော နောက်ဆုံးဒေတာကို ပြနေသည်' : error!,
              style: const TextStyle(fontSize: 13)),
        ),
        TextButton(onPressed: () => refresh(), child: const Text('ထပ်စမ်း')),
      ]),
    );
  }

  Widget _hero(Data? d, String shown, bool isLive) {
    final m = d == null ? (C.muted, '...') : marketOf(d);
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF263D70), Color(0xFF182846), Color(0xFF101A30)],
          stops: [0, .52, 1],
        ),
        border: Border.all(color: a(C.gold, .42)),
        boxShadow: [
          BoxShadow(color: a(C.gold, .10), blurRadius: 34, spreadRadius: 1, offset: const Offset(0, 12)),
          BoxShadow(color: a(Colors.black, .22), blurRadius: 24, offset: const Offset(0, 10)),
        ],
      ),
      child: Column(children: [
        Row(children: [
          if (isLive)
            const PulseDot(color: C.red)
          else
            const Icon(Icons.verified_rounded, size: 17, color: C.gold),
          const SizedBox(width: 8),
          Text(isLive ? 'LIVE' : 'နောက်ဆုံး ရလဒ်',
              style: TextStyle(
                  color: C.gold, fontWeight: FontWeight.w800, letterSpacing: isLive ? 2.5 : 0)),
          const Spacer(),
          Pill(m.$2, m.$1),
        ]),
        const SizedBox(height: 20),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          transitionBuilder: (c, anim) =>
              ScaleTransition(scale: anim, child: FadeTransition(opacity: anim, child: c)),
          child: DigitTiles(key: ValueKey(shown), number: shown, size: 64),
        ),
        const SizedBox(height: 20),
        Countdown(data: d),
      ]),
    );
  }

  Widget _holiday(Data d) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: a(C.orange, .12),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: a(C.orange, .35)),
        ),
        child: Row(children: [
          const Icon(Icons.event_busy_rounded, color: C.orange),
          const SizedBox(width: 12),
          Expanded(
            child: Text(d.holidayName ?? 'ယနေ့ ဈေးပိတ်ရက်ဖြစ်သည်',
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ]),
      );

  Widget _sectionTitle(String t, {String? trailing}) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 10),
        child: Row(children: [
          Text(t, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          const Spacer(),
          if (trailing != null) Text(trailing, style: const TextStyle(color: C.muted, fontSize: 12)),
        ]),
      );

  Widget _roundCard(Round r) {
    final st = statusOf(r);
    return Reveal(
      child: Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: C.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: a(C.gold, .10)),
        boxShadow: [BoxShadow(color: a(Colors.black, .12), blurRadius: 16, offset: const Offset(0, 7))],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _copy(r.number),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(children: [
              Container(
                width: 66,
                height: 66,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(colors: [a(C.gold, .22), a(C.gold, .06)]),
                  border: Border.all(color: a(C.gold, .35)),
                ),
                child: Text(r.number,
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900, color: C.gold)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(r.label.isEmpty ? r.time : r.label,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(r.time, style: const TextStyle(color: C.muted, fontSize: 12.5)),
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    Pill('SET ${r.setValue}', C.muted),
                    Pill('VALUE ${r.value}', C.muted),
                  ]),
                ]),
              ),
              const SizedBox(width: 6),
              Pill(st.$2, st.$1),
            ]),
          ),
        ),
      ),
    ),
    );
  }

  Widget _extras(Data d) {
    final w = (MediaQuery.of(context).size.width - 42) / 2;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: d.extra.entries.map((e) {
        final v = e.value is Map ? (e.value as Map).cast<String, dynamic>() : <String, dynamic>{};
        return Reveal(
          child: Container(
          width: w,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: C.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.schedule_rounded, size: 15, color: C.gold),
              const SizedBox(width: 6),
              Text(fmtKey(e.key), style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 12),
            _kv('Internet', '${v['internet'] ?? '--'}'),
            const SizedBox(height: 6),
            _kv('Modern', '${v['modern'] ?? '--'}'),
          ]),
        ),
        );
      }).toList(),
    );
  }

  Widget _kv(String k, String v) => Row(children: [
        Text(k, style: const TextStyle(color: C.muted, fontSize: 12.5)),
        const Spacer(),
        Text(v, style: const TextStyle(color: C.gold, fontSize: 19, fontWeight: FontWeight.w900)),
      ]);

  List<Widget> _skeleton() => List.generate(
        3,
        (_) => Container(
          height: 94,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(color: a(C.card, .7), borderRadius: BorderRadius.circular(20)),
        ),
      );

  Widget _empty(String t, IconData i) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 36),
        child: Column(children: [
          Icon(i, size: 44, color: C.muted),
          const SizedBox(height: 12),
          Text(t, style: const TextStyle(color: C.muted)),
        ]),
      );

  // ───────────── History tab ─────────────
  Widget _historyTab() {
    final dates = history.keys.toList()..sort((x, y) => y.compareTo(x));
    final total = history.values.fold<int>(0, (s, l) => s + l.length);
    final freq = <String, int>{};
    for (final l in history.values) {
      for (final r in l) {
        freq[r.number] = (freq[r.number] ?? 0) + 1;
      }
    }
    final hot = (freq.entries.toList()..sort((x, y) => y.value.compareTo(x.value)))
        .where((e) => e.value >= 2)
        .take(8)
        .toList();

    return RefreshIndicator(
      color: C.gold,
      backgroundColor: C.card2,
      onRefresh: () => refresh(),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('မှတ်တမ်း', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('${dates.length} ရက် • $total ရလဒ် (ဖုန်းထဲတွင် သိမ်းထားသည်)',
                    style: const TextStyle(color: C.muted, fontSize: 12.5)),
              ]),
            ),
            if (dates.isNotEmpty)
              IconButton(onPressed: _clearAll, icon: const Icon(Icons.delete_outline_rounded, color: C.muted)),
          ]),
          const SizedBox(height: 14),
          if (hot.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: C.card,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: C.line),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Row(children: [
                  Icon(Icons.local_fire_department_rounded, size: 18, color: C.orange),
                  SizedBox(width: 6),
                  Text('ထပ်ခါထပ်ခါ ထွက်ဖူးသော ဂဏန်းများ', style: TextStyle(fontWeight: FontWeight.w700)),
                ]),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: hot
                      .map((e) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: a(C.gold, .12),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Text('${e.key}  ×${e.value}',
                                style: const TextStyle(color: C.gold, fontWeight: FontWeight.w800)),
                          ))
                      .toList(),
                ),
                const SizedBox(height: 8),
                const Text('ကိန်းဂဏန်းစာရင်းသာ ဖြစ်ပြီး နောက်ရလဒ်ကို ခန့်မှန်းခြင်း မဟုတ်ပါ။',
                    style: TextStyle(color: C.muted, fontSize: 11.5)),
              ]),
            ),
            const SizedBox(height: 14),
          ],
          if (dates.isEmpty) _empty('မှတ်တမ်း မရှိသေးပါ\nရလဒ်ထွက်သည့်အခါ အလိုအလျောက် သိမ်းပေးပါမည်', Icons.inbox_rounded),
          for (var i = 0; i < dates.length; i++) _historyDay(dates[i], history[dates[i]]!, i == 0),
        ],
      ),
    );
  }

  Widget _historyDay(String date, List<Round> rounds, bool open) => Reveal(
        child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: C.line),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            initiallyExpanded: open,
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: C.gold,
            collapsedIconColor: C.muted,
            title: Text(date, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(rounds.map((r) => r.number).join('   •   '),
                style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
            children: rounds
                .map((r) => Padding(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                      child: Row(children: [
                        const Icon(Icons.schedule_rounded, size: 15, color: C.muted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(r.label.isEmpty ? r.time : '${r.label} • ${r.time}',
                              style: const TextStyle(color: C.muted, fontSize: 13)),
                        ),
                        Text(r.number,
                            style: const TextStyle(color: C.gold, fontSize: 20, fontWeight: FontWeight.w900)),
                      ]),
                    ))
                .toList(),
          ),
        ),
        ),
      );

  // ───────────── Settings tab ─────────────
  Widget _card(Widget child) => Material(
        color: C.card,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: const BorderSide(color: C.line),
        ),
        child: child,
      );

  Widget _settingsTab() => ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: Text('ဆက်တင်', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          ),
          _card(Column(children: [
            SwitchListTile(
              value: autoRefresh,
              onChanged: (v) {
                setState(() => autoRefresh = v);
                prefs?.setBool('auto', v);
              },
              title: const Text('အလိုအလျောက် Refresh'),
              subtitle: const Text('App ဖွင့်ထားစဉ် ၁ စက္ကန့်တစ်ကြိမ် စစ်ဆေးမည်'),
            ),
            const Divider(height: 1, color: C.line),
            SwitchListTile(
              value: notify,
              onChanged: (v) {
                setState(() => notify = v);
                prefs?.setBool('notify', v);
              },
              title: const Text('ရလဒ်အသစ် Notification'),
              subtitle: const Text('ရလဒ်အသစ် ထွက်လာပါက အသိပေးမည်'),
            ),
          ])),
          const SizedBox(height: 12),
          _card(Column(children: [
            ListTile(
              leading: const Icon(Icons.notifications_active_outlined, color: C.gold),
              title: const Text('Test Notification'),
              onTap: () => NoticeService.show('2D Myanmar', 'Notification အလုပ်လုပ်နေပါသည် ✓'),
            ),
            const Divider(height: 1, color: C.line),
            ListTile(
              leading: const Icon(Icons.bug_report_outlined),
              title: const Text('ချိတ်ဆက်မှု Debug'),
              onTap: () => showDialog<void>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Debug log'),
                  content: SingleChildScrollView(
                    child: SelectableText(
                        SetLive.log.isEmpty ? 'မှတ်တမ်း မရှိသေးပါ' : SetLive.log.join('\n'),
                        style: const TextStyle(fontSize: 11)),
                  ),
                  actions: [
                    TextButton(
                        onPressed: () async {
                          await SetLive.reset();
                          if (c.mounted) Navigator.pop(c);
                        },
                        child: const Text('Session အသစ်')),
                    TextButton(onPressed: () => Navigator.pop(c), child: const Text('ပိတ်')),
                  ],
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.delete_sweep_outlined, color: C.red),
              title: const Text('သိမ်းထားသော Cache ရှင်းမည်'),
              subtitle: const Text('2D မှတ်တမ်း၊ 3D၊ ပြက္ခဒိန်၊ အိပ်မက် cache အားလုံး'),
              onTap: _clearAll,
            ),
          ])),
          const SizedBox(height: 12),
          _card(Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              _info('Version', appVersion),
              const SizedBox(height: 10),
              _info('Myanmar Time', () {
                final n = mmNow();
                return '${pad(n.hour)}:${pad(n.minute)}';
              }()),
            ]),
          )),
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: Text(
              'Push notification အတွက် App ကို ဖွင့်ထားရန် လိုအပ်ပါသည် (Background polling မပါသေးပါ)။',
              style: TextStyle(color: C.muted, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );

  Widget _info(String k, String v) => Row(children: [
        Text(k, style: const TextStyle(color: C.muted)),
        const Spacer(),
        Text(v, style: const TextStyle(fontWeight: FontWeight.w600)),
      ]);
}

// ───────────────────────── Reusable widgets ─────────────────────────
class DigitTiles extends StatelessWidget {
  final String number;
  final double size;
  const DigitTiles({super.key, required this.number, required this.size});
  @override
  Widget build(BuildContext context) {
    final chars = number == '--' ? ['-', '-'] : number.split('');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final ch in chars)
          Container(
            margin: EdgeInsets.symmetric(horizontal: size * .07),
            width: size * .84,
            height: size * 1.2,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(size * .22),
              boxShadow: [BoxShadow(color: a(C.gold, .08), blurRadius: size * .22, offset: const Offset(0, 5))],
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [a(C.gold, .22), a(C.gold, .05)],
              ),
              border: Border.all(color: a(C.gold, .45)),
            ),
            child: Text(ch,
                style: TextStyle(fontSize: size, fontWeight: FontWeight.w900, color: C.gold, height: 1)),
          ),
      ],
    );
  }
}

class PulseDot extends StatefulWidget {
  final Color color;
  const PulseDot({super.key, required this.color});
  @override
  State<PulseDot> createState() => _PulseDotState();
}

class _PulseDotState extends State<PulseDot> with SingleTickerProviderStateMixin {
  late final AnimationController c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))
        ..repeat(reverse: true);

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: c,
        builder: (_, __) => Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.color,
            boxShadow: [
              BoxShadow(
                color: a(widget.color, .6 * c.value),
                blurRadius: 4 + 8 * c.value,
                spreadRadius: 2 * c.value,
              ),
            ],
          ),
        ),
      );
}

class Countdown extends StatefulWidget {
  final Data? data;
  const Countdown({super.key, required this.data});
  @override
  State<Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<Countdown> {
  Timer? t;

  @override
  void initState() {
    super.initState();
    t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.data;
    if (d == null) return const SizedBox.shrink();
    final now = mmNow();
    Duration? next;
    String? label;
    if (!d.isHoliday && !d.isCloseDay) {
      for (final r in d.rounds) {
        if (r.confirmed) continue;
        final target = r.targetOn(now);
        if (target == null) continue;
        final diff = target.difference(now);
        if (diff > Duration.zero && (next == null || diff < next)) {
          next = diff;
          label = r.label.isEmpty ? r.time : r.label;
        }
      }
    }
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
      decoration: BoxDecoration(color: a(Colors.white, .06), borderRadius: BorderRadius.circular(16)),
      child: next == null
          ? Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.event_rounded, size: 18, color: C.muted),
              const SizedBox(width: 8),
              Text('နောက်ပွဲ: ${d.nextDate}', style: const TextStyle(color: C.muted)),
            ])
          : Row(children: [
              const Icon(Icons.timer_outlined, size: 18, color: C.gold),
              const SizedBox(width: 8),
              Expanded(
                child: Text('$label ထွက်ရန်',
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: C.muted, fontSize: 13)),
              ),
              Text('${pad(next.inHours)}:${pad(next.inMinutes % 60)}:${pad(next.inSeconds % 60)}',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            ]),
    );
  }
}
