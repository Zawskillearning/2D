import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const apiBase = 'https://twodgloble1.pages.dev';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NoticeService.init();
  runApp(const TwoDMyanmarApp());
}

class NoticeService {
  static final plugin = FlutterLocalNotificationsPlugin();

  static Future<void> init() async {
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    await plugin.initialize(const InitializationSettings(android: android));
    await plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
  }

  static Future<void> show(String number) async {
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'two_d_result_channel',
        '2D Result Updates',
        channelDescription: 'Notifications when a new 2D result is detected',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    await plugin.show(10, '2D Myanmar', 'ရလဒ်အသစ်: $number', details);
  }
}

class RoundResult {
  final String slot, label, time, number, setValue, value, status, publishedAt;
  final bool held;

  RoundResult.fromJson(Map<String, dynamic> json)
      : slot = '${json['slot'] ?? ''}',
        label = '${json['label'] ?? ''}',
        time = '${json['time'] ?? ''}',
        number = _cleanNumber(json['number']),
        setValue = '${json['set'] ?? '--'}',
        value = '${json['value'] ?? '--'}',
        status = '${json['status'] ?? 'unknown'}',
        publishedAt = '${json['published_at'] ?? '--'}',
        held = json['held'] == true;

  static String _cleanNumber(dynamic value) {
    final s = value?.toString().trim() ?? '';
    if (s.isEmpty || s == '??' || s == '--' || s == 'null') return '--';
    return s.padLeft(2, '0');
  }

  bool get confirmed => status.toLowerCase() == 'confirmed' && number != '--';
}

class TwoDData {
  final String date, serverTime, marketStatus, nextDate, liveNumber;
  final bool isCloseDay, isHoliday;
  final String? holidayName;
  final List<RoundResult> rounds;
  final Map<String, dynamic> extra;

  TwoDData.fromJson(Map<String, dynamic> json)
      : date = '${json['date'] ?? '--'}',
        serverTime = '${json['server_time'] ?? '--'}',
        marketStatus = '${json['market_status'] ?? 'unknown'}',
        nextDate = '${json['next_date'] ?? '--'}',
        liveNumber = RoundResult._cleanNumber(json['live']?['number']),
        isCloseDay = json['is_close_day'] == true,
        isHoliday = json['is_holiday'] == true,
        holidayName = json['holiday_name']?.toString(),
        rounds = ((json['rounds'] as List?) ?? [])
            .whereType<Map<String, dynamic>>()
            .map(RoundResult.fromJson).toList(),
        extra = (json['extra'] as Map?)?.cast<String, dynamic>() ?? {};

  String get latestConfirmed {
    for (final r in rounds.reversed) {
      if (r.confirmed) return r.number;
    }
    return '--';
  }
}

class TwoDApi {
  static Future<TwoDData> fetch() async {
    final uri = Uri.parse('$apiBase/api/2d');
    final response = await http.get(uri, headers: {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 20));
    if (response.statusCode != 200) {
      throw Exception('API HTTP ${response.statusCode}');
    }
    final decoded = jsonDecode(response.body) as Map<String, dynamic>;
    if (decoded['ok'] != true || decoded['data'] is! Map<String, dynamic>) {
      throw Exception(decoded['error']?.toString() ?? 'API response format မမှန်ပါ။');
    }
    return TwoDData.fromJson(decoded['data'] as Map<String, dynamic>);
  }
}

class TwoDMyanmarApp extends StatelessWidget {
  const TwoDMyanmarApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    title: '2D Myanmar',
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: const Color(0xFF090E1B),
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFFFC857),
        brightness: Brightness.dark,
        surface: const Color(0xFF151D31),
      ),
      useMaterial3: true,
    ),
    home: const MainScreen(),
  );
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int selectedTab = 0;
  bool loading = false;
  String? error;
  TwoDData? data;
  String? lastKnownResult;

  @override
  void initState() {
    super.initState();
    _loadLastResult();
    refresh();
  }

  Future<void> _loadLastResult() async {
    final prefs = await SharedPreferences.getInstance();
    lastKnownResult = prefs.getString('last_result');
  }

  Future<void> refresh() async {
    setState(() { loading = true; error = null; });
    try {
      final result = await TwoDApi.fetch();
      final newest = result.latestConfirmed;
      if (newest != '--' && lastKnownResult != null && newest != lastKnownResult) {
        await NoticeService.show(newest);
      }
      if (newest != '--') {
        lastKnownResult = newest;
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('last_result', newest);
      }
      if (!mounted) return;
      setState(() { data = result; loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.toString().replaceFirst('Exception: ', '');
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_liveTab(), _historyTab(), const CalculatorTab(), _noticeTab()];
    return Scaffold(
      appBar: AppBar(
        title: const Text('2D MYANMAR', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.3)),
        actions: [
          IconButton(onPressed: refresh, tooltip: 'Refresh', icon: const Icon(Icons.refresh)),
          IconButton(onPressed: () => NoticeService.show(data?.latestConfirmed ?? '--'),
            tooltip: 'Test notification', icon: const Icon(Icons.notifications_outlined)),
        ],
      ),
      body: SafeArea(child: pages[selectedTab]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedTab,
        onDestinationSelected: (i) => setState(() => selectedTab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Live'),
          NavigationDestination(icon: Icon(Icons.history), label: 'History'),
          NavigationDestination(icon: Icon(Icons.calculate_outlined), label: 'တွက်ရန်'),
          NavigationDestination(icon: Icon(Icons.notifications_outlined), label: 'အသိပေးချက်'),
        ],
      ),
    );
  }

  Widget _errorBanner() {
    if (loading) return const LinearProgressIndicator();
    if (error == null) return const SizedBox.shrink();
    return Card(
      color: const Color(0xFF48252B),
      child: ListTile(
        leading: const Icon(Icons.error_outline, color: Colors.orangeAccent),
        title: Text(error!),
        trailing: IconButton(onPressed: refresh, icon: const Icon(Icons.refresh)),
      ),
    );
  }

  Widget _liveTab() => RefreshIndicator(
    onRefresh: refresh,
    child: ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        _errorBanner(),
        Text(data?.date ?? 'API ချိတ်ဆက်နေသည်...', style: const TextStyle(color: Colors.white60)),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(vertical: 26),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF253B64), Color(0xFF141F36)]),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFFFC857).withOpacity(.55)),
          ),
          child: Column(children: [
            const Text('LIVE RESULT', style: TextStyle(color: Color(0xFFFFC857), letterSpacing: 2)),
            const SizedBox(height: 8),
            Text(data?.liveNumber ?? '--',
              style: const TextStyle(fontSize: 62, fontWeight: FontWeight.w900, color: Color(0xFFFFC857))),
            Text(data?.marketStatus ?? 'unknown', style: const TextStyle(color: Colors.white60)),
          ]),
        ),
        const SizedBox(height: 18),
        if (data?.isHoliday == true || data?.isCloseDay == true)
          Card(child: ListTile(
            leading: const Icon(Icons.event_busy, color: Colors.orangeAccent),
            title: Text(data?.holidayName ?? 'စျေးပိတ်ရက်'),
          )),
        const Text('ယနေ့ 2D ရလဒ်များ', style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        if (data != null) ...data!.rounds.map(_roundCard),
        const SizedBox(height: 16),
        _extraCard(),
        if (data != null) Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Text('Next Date: ${data!.nextDate}\nServer: ${data!.serverTime}',
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
        ),
      ],
    ),
  );

  Widget _historyTab() => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text('2D History', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
      const SizedBox(height: 6),
      const Text('API က လက်ရှိရက်အတွက် ပြန်ပေးထားသော Round မှတ်တမ်းများ',
        style: TextStyle(color: Colors.white54)),
      const SizedBox(height: 12),
      _errorBanner(),
      if (data != null) ...data!.rounds.reversed.map(_roundCard),
      if (data == null && !loading) const Text('ဒေတာ မရရှိသေးပါ။'),
    ],
  );

  Widget _roundCard(RoundResult r) => Card(
    margin: const EdgeInsets.only(bottom: 9),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFFFC857).withOpacity(.15),
          child: const Icon(Icons.stars, color: Color(0xFFFFC857)),
        ),
        title: Row(children: [
          Text(r.number, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFFFFC857))),
          const SizedBox(width: 10),
          Expanded(child: Text(r.label, style: const TextStyle(fontSize: 14))),
        ]),
        subtitle: Text('SET ${r.setValue}  •  VALUE ${r.value}\n${r.status}  •  ${r.publishedAt}'),
        isThreeLine: true,
        trailing: Icon(r.held ? Icons.pause_circle_outline : Icons.check_circle_outline,
          color: r.held ? Colors.orangeAccent : Colors.greenAccent),
      ),
    ),
  );

  Widget _extraCard() {
    final e = data?.extra ?? {};
    if (e.isEmpty) return const SizedBox.shrink();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Extra Numbers', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17)),
          const SizedBox(height: 8),
          ...e.entries.map((entry) {
            final values = (entry.value as Map?)?.cast<String, dynamic>() ?? {};
            return ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text('${entry.key}'),
              subtitle: Text('Internet: ${values['internet'] ?? '--'}   •   Modern: ${values['modern'] ?? '--'}'),
            );
          }),
        ]),
      ),
    );
  }

  Widget _noticeTab() => ListView(
    padding: const EdgeInsets.all(18),
    children: [
      const Text('Notification', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      const Text('App ဖွင့်ထားစဉ် Refresh လုပ်ပြီး API မှာ နောက်ဆုံး confirmed result ပြောင်းလဲပါက Local Notification ပြပါမည်။'),
      const SizedBox(height: 16),
      FilledButton.icon(
        onPressed: () => NoticeService.show(data?.latestConfirmed ?? '--'),
        icon: const Icon(Icons.notifications_active),
        label: const Text('Test Notification'),
      ),
      OutlinedButton.icon(
        onPressed: refresh,
        icon: const Icon(Icons.sync),
        label: const Text('ရလဒ်အသစ် စစ်ဆေးရန်'),
      ),
      const SizedBox(height: 12),
      const Text('Background auto-refresh / push notification မပါသေးပါ။',
        style: TextStyle(color: Colors.white54)),
    ],
  );
}

class CalculatorTab extends StatefulWidget {
  const CalculatorTab({super.key});
  @override
  State<CalculatorTab> createState() => _CalculatorTabState();
}

class _CalculatorTabState extends State<CalculatorTab> {
  final controller = TextEditingController();
  String result = 'တွက်ချက်ရန် ဂဏန်းထည့်ပါ။';

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(18),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('ဂဏန်းတွက်စက်', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold)),
      const SizedBox(height: 16),
      TextField(controller: controller, keyboardType: TextInputType.number,
        decoration: const InputDecoration(labelText: 'ဂဏန်းများ', hintText: 'ဥပမာ 12345', border: OutlineInputBorder())),
      const SizedBox(height: 12),
      FilledButton(onPressed: () {
        final digits = controller.text.replaceAll(RegExp(r'[^0-9]'), '');
        if (digits.isEmpty) {
          setState(() => result = 'ဂဏန်းထည့်ပေးပါ။');
          return;
        }
        final sum = digits.split('').map(int.parse).fold<int>(0, (a,b) => a+b);
        setState(() => result = 'ပေါင်းလဒ်: $sum\\nနောက်ဆုံးဂဏန်း: ${sum % 10}');
      }, child: const Text('တွက်ချက်မည်')),
      const SizedBox(height: 18),
      Card(child: Padding(padding: const EdgeInsets.all(18), child: Text(result, style: const TextStyle(fontSize: 18)))),
      const Spacer(),
      const Text('ဤသည် အခြေခံဂဏန်းပေါင်းခြင်းသာဖြစ်ပြီး 2D ရလဒ်ခန့်မှန်းခြင်း မဟုတ်ပါ။',
        style: TextStyle(color: Colors.white54)),
    ]),
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }
}
