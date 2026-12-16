import 'package:flutter/material.dart';

import 'data.dart';
import 'ui.dart';

/// ပြက္ခဒိန် tab — [လ ပြက္ခဒိန်] [ပိတ်ရက်များ] [မှတ်တမ်း]
class CalendarTab extends StatefulWidget {
  /// ဖုန်းထဲသိမ်းထားသော 2D မှတ်တမ်း widget (main.dart ကပေးသည်)
  final Widget Function() historyBuilder;
  const CalendarTab({super.key, required this.historyBuilder});
  @override
  State<CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<CalendarTab> {
  int seg = 0;

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Seg(
            labels: const ['လ ပြက္ခဒိန်', 'ပိတ်ရက်များ', 'မှတ်တမ်း'],
            index: seg,
            onChanged: (i) => setState(() => seg = i),
          ),
        ),
        Expanded(
          child: IndexedStack(index: seg, children: [
            const _MonthView(),
            const _HolidayView(),
            widget.historyBuilder(),
          ]),
        ),
      ]);
}

// ═════════════════════════════ Month calendar ═════════════════════════════
class _MonthView extends StatefulWidget {
  const _MonthView();
  @override
  State<_MonthView> createState() => _MonthViewState();
}

class _MonthViewState extends State<_MonthView> {
  static const _firstYear = 2017;
  static const _firstMonth = '2017-01';
  String get _nowMonth => mmToday().substring(0, 7);
  String get _shown => month ?? _nowMonth;
  CalMonth? cal;
  String? month; // null = လက်ရှိလ
  bool loading = true, stale = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool force = false}) async {
    setState(() {
      loading = true;
      error = null;
    });
    final want = month;
    try {
      final r = await Repo.calendar(want, force: force);
      if (!mounted || want != month) return;
      setState(() {
        if (want != null && r.value.month != want) {
          cal = null;
          error = 'ဒီလအတွက် server မှာ ဒေတာ မရှိပါ';
          loading = false;
          return;
        }
        cal = r.value;
        stale = r.stale;
        loading = false;
      });
    } catch (e) {
      if (!mounted || want != month) return;
      setState(() {
        error = Net.clean(e);
        loading = false;
      });
    }
  }

  void _go(String? m) {
    if (m == null || m.compareTo(_firstMonth) < 0) return;
    month = m;
    cal = null;
    stale = false;
    _load();
  }

  String _step(int by) {
    final d = DateTime.utc(int.parse(_shown.substring(0, 4)), int.parse(_shown.substring(5, 7)) + by);
    return '${d.year}-${pad(d.month)}';
  }

  Future<void> _pick() async {
    var y = int.parse(_shown.substring(0, 4));
    final lastYear = int.parse(_nowMonth.substring(0, 4)) + 1;
    final picked = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: DropdownButton<int>(
            value: y.clamp(_firstYear, lastYear).toInt(),
            isExpanded: true,
            items: [
              for (var i = lastYear; i >= _firstYear; i--) DropdownMenuItem(value: i, child: Text('$i')),
            ],
            onChanged: (v) => setD(() => y = v ?? y),
          ),
          content: SizedBox(
            width: 300,
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              for (var m = 1; m <= 12; m++)
                ActionChip(label: Text(monthsMm[m - 1]), onPressed: () => Navigator.pop(ctx, '$y-${pad(m)}')),
            ]),
          ),
        ),
      ),
    );
    if (picked != null && mounted) _go(picked);
  }

  static const _wd = ['တနင်္လာ', 'အင်္ဂါ', 'ဗုဒ္ဓဟူး', 'ကြာသပတေး', 'သောကြာ', 'စနေ', 'တနင်္ဂနွေ'];
  static const _wdShort = ['တန', 'အင်', 'ဗု', 'ကြာ', 'သော', 'စ', 'နွေ'];

  @override
  Widget build(BuildContext context) {
    final c = cal;
    return RefreshIndicator(
      color: C.gold,
      backgroundColor: C.card2,
      onRefresh: () => _load(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (error != null) NoticeBar(error!, onRetry: () => _load(force: true), offline: c != null),
          if (stale && error == null) const NoticeBar('ချိတ်ဆက်၍မရပါ — သိမ်းထားသောဒေတာကို ပြနေသည်', offline: true),
          _head(),
          const SizedBox(height: 12),
          if (c == null && loading) const SkeletonBox(height: 340),
          if (c != null) ...[
            Reveal(key: ValueKey(c.month), child: _grid(c)),
            const SizedBox(height: 12),
            _legend(),
            const SizedBox(height: 14),
            _summary(c),
          ],
        ],
      ),
    );
  }

  Widget _head() {
    final dt = parseYmd('$_shown-01');
    final title = dt == null ? _shown : '${monthsMm[dt.month - 1]} ${dt.year}';
    final lastMonth = '${int.parse(_nowMonth.substring(0, 4)) + 1}-12';
    return Row(children: [
      IconButton.filledTonal(
        onPressed: _shown.compareTo(_firstMonth) > 0 ? () => _go(_step(-1)) : null,
        icon: const Icon(Icons.chevron_left_rounded),
      ),
      Expanded(
        child: TextButton.icon(
          onPressed: _pick,
          icon: const Icon(Icons.calendar_month_rounded, size: 18),
          label: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
        ),
      ),
      IconButton.filledTonal(
        onPressed: _shown.compareTo(lastMonth) < 0 ? () => _go(_step(1)) : null,
        icon: const Icon(Icons.chevron_right_rounded),
      ),
    ]);
  }

  Widget _grid(CalMonth c) {
    final cells = <Widget>[];
    for (var i = 0; i < c.startDay - 1; i++) {
      cells.add(const SizedBox.shrink());
    }
    for (var d = 1; d <= c.daysInMonth; d++) {
      cells.add(_cell(c, d));
    }
    while (cells.length % 7 != 0) {
      cells.add(const SizedBox.shrink());
    }
    final rows = <Widget>[];
    for (var i = 0; i < cells.length; i += 7) {
      rows.add(Row(children: [
        for (var j = 0; j < 7; j++) Expanded(child: Padding(padding: const EdgeInsets.all(2), child: cells[i + j])),
      ]));
    }
    return Panel(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
      child: Column(children: [
        Row(children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Center(
                child: Text(_wdShort[i],
                    style: TextStyle(
                        color: i >= 5 ? a(C.red, .7) : C.muted, fontSize: 11.5, fontWeight: FontWeight.w700)),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        ...rows,
      ]),
    );
  }

  Widget _cell(CalMonth c, int day) {
    final date = '${c.month}-${pad(day)}';
    final cd = c.days[date];
    final hol = c.holidays[date];
    final isToday = date == c.today;
    final future = date.compareTo(c.today) > 0;
    final weekend = ((c.startDay - 1 + day - 1) % 7) >= 5;

    Color base = Colors.transparent;
    Color fg = C.muted;
    String? sub;
    Color? dot;
    if (hol != null || (cd?.isClose ?? false)) {
      base = a(C.orange, .14);
      fg = C.orange;
      dot = C.orange;
    } else if (cd != null && cd.hasResults) {
      base = a(C.green, .10);
      fg = Colors.white;
      sub = cd.lastTwoD;
      dot = C.green;
    } else if (!weekend && !future) {
      fg = Colors.white70;
    } else if (!weekend && future) {
      fg = Colors.white54;
    } else {
      fg = a(C.muted, .55);
    }

    final tappable = cd != null || hol != null;
    return GestureDetector(
      onTap: tappable ? () => _openDay(c, date) : null,
      child: AspectRatio(
        aspectRatio: .78,
        child: Container(
          decoration: BoxDecoration(
            color: base,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isToday ? C.gold : Colors.transparent, width: isToday ? 1.6 : 1),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$day',
                style: TextStyle(
                    color: isToday ? C.gold : fg,
                    fontWeight: isToday ? FontWeight.w900 : FontWeight.w700,
                    fontSize: 14)),
            const SizedBox(height: 2),
            if (sub != null)
              Text(sub, style: const TextStyle(color: C.gold, fontWeight: FontWeight.w900, fontSize: 13))
            else if (dot != null)
              Icon(Icons.circle, size: 6, color: dot)
            else
              const SizedBox(height: 13),
          ]),
        ),
      ),
    );
  }

  Widget _legend() => Wrap(spacing: 14, runSpacing: 6, alignment: WrapAlignment.center, children: [
        _lg(C.green, 'ရလဒ်ထွက်ပြီး (နောက်ဆုံး 2D)'),
        _lg(C.orange, 'ဈေးပိတ် / အားလပ်ရက်'),
        _lg(C.gold, 'ယနေ့'),
      ]);

  Widget _lg(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 9, height: 9, decoration: BoxDecoration(color: c, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(t, style: const TextStyle(color: C.muted, fontSize: 11.5)),
      ]);

  Widget _summary(CalMonth c) {
    final trading = c.days.values.where((d) => d.hasResults).length;
    final closed = {
      ...c.holidays.keys,
      ...c.days.entries.where((e) => e.value.isClose).map((e) => e.key),
    }.length;
    final hols = c.holidays.entries.toList()..sort((x, y) => x.key.compareTo(y.key));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Expanded(child: _stat('ရလဒ်ထွက်ရက်', '$trading', C.green)),
        const SizedBox(width: 10),
        Expanded(child: _stat('ဈေးပိတ်ရက်', '$closed', C.orange)),
      ]),
      if (hols.isNotEmpty) ...[
        const SizedBox(height: 16),
        const SectionTitle('ဤလ၏ အားလပ်ရက်များ'),
        for (final h in hols)
          Panel(
            margin: const EdgeInsets.only(bottom: 8),
            onTap: () => _openDay(c, h.key),
            child: Row(children: [
              Container(
                width: 46,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(color: a(C.orange, .14), borderRadius: BorderRadius.circular(12)),
                child: Text(h.key.substring(8),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: C.orange, fontWeight: FontWeight.w900, fontSize: 18)),
              ),
              const SizedBox(width: 12),
              Expanded(child: Text(h.value, style: const TextStyle(fontSize: 13.5))),
            ]),
          ),
      ],
    ]);
  }

  Widget _stat(String k, String v, Color col) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(k, style: const TextStyle(color: C.muted, fontSize: 12)),
          const SizedBox(height: 4),
          Text(v, style: TextStyle(color: col, fontSize: 26, fontWeight: FontWeight.w900)),
        ]),
      );

  // ───────────── day detail ─────────────
  void _openDay(CalMonth c, String date) {
    final cd = c.days[date];
    final hol = c.holidays[date];
    final dt = parseYmd(date);
    final wd = dt == null ? '' : _wd[dt.weekday - 1];

    Widget row(String label, String? v) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(children: [
            Expanded(child: Text(label, style: const TextStyle(color: C.muted))),
            GestureDetector(
              onTap: v == null ? null : () => copyText(context, v),
              child: Text(v ?? '--',
                  style: TextStyle(
                      color: v == null ? C.muted : C.gold, fontSize: 22, fontWeight: FontWeight.w900)),
            ),
          ]),
        );

    Widget group(String title, List<Widget> rows) => Panel(
          margin: const EdgeInsets.only(bottom: 10),
          color: C.card,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            ...rows,
          ]),
        );

    showBottomPanel(
      context,
      ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
        children: [
          Text(prettyDate(date), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          Text(wd, style: const TextStyle(color: C.muted)),
          const SizedBox(height: 12),
          if (hol != null)
            Panel(
              margin: const EdgeInsets.only(bottom: 10),
              color: a(C.orange, .12),
              border: a(C.orange, .35),
              child: Row(children: [
                const Icon(Icons.event_busy_rounded, color: C.orange),
                const SizedBox(width: 12),
                Expanded(child: Text(hol, style: const TextStyle(fontWeight: FontWeight.w600))),
              ]),
            ),
          if (cd == null || !cd.hasResults)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 18),
              child: Text(
                  (cd?.isClose ?? false) || hol != null ? 'ဤနေ့ ဈေးပိတ်ရက် — ရလဒ် မရှိပါ' : 'ရလဒ် မရှိသေးပါ',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: C.muted)),
            )
          else ...[
            group('2D', [
              row('11:00 AM', cd.v['twod_1100']),
              row('12:01 PM', cd.v['twod_1200']),
              row('03:00 PM', cd.v['twod_300']),
              row('04:30 PM', cd.v['twod_430']),
            ]),
            group('Internet', [
              row('9:30', cd.v['internet_930']),
              row('2:00', cd.v['internet_200']),
            ]),
            group('Modern', [
              row('9:30', cd.v['modern_930']),
              row('2:00', cd.v['modern_200']),
            ]),
          ],
        ],
      ),
    );
  }
}

// ═════════════════════════════ Holidays ═════════════════════════════
class _HolidayView extends StatefulWidget {
  const _HolidayView();
  @override
  State<_HolidayView> createState() => _HolidayViewState();
}

class _HolidayViewState extends State<_HolidayView> {
  late int year = int.parse(mmToday().substring(0, 4));
  List<Holiday>? list;
  bool loading = true, stale = false;
  String? error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool force = false}) async {
    setState(() {
      loading = true;
      error = null;
    });
    final y = year;
    try {
      final r = await Repo.holidays(y, force: force);
      if (!mounted || y != year) return;
      setState(() {
        list = r.value;
        stale = r.stale;
        loading = false;
      });
    } catch (e) {
      if (!mounted || y != year) return;
      setState(() {
        error = Net.clean(e);
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final today = mmToday();
    final l = list ?? const <Holiday>[];
    final upcoming = l.where((h) => h.date.compareTo(today) >= 0).toList();
    final next = upcoming.isEmpty ? null : upcoming.first;

    // လအလိုက် အုပ်စုဖွဲ့
    final byMonth = <int, List<Holiday>>{};
    for (final h in l) {
      final m = parseYmd(h.date)?.month;
      if (m != null) byMonth.putIfAbsent(m, () => []).add(h);
    }

    return RefreshIndicator(
      color: C.gold,
      backgroundColor: C.card2,
      onRefresh: () => _load(force: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(children: [
            const Expanded(child: SectionTitle('ဈေးပိတ် / အားလပ်ရက်များ')),
            DropdownButton<int>(
              value: year,
              underline: const SizedBox.shrink(),
              items: [
                for (var y = int.parse(today.substring(0, 4)) + 1; y >= 2017; y--)
                  DropdownMenuItem(value: y, child: Text('$y')),
              ],
              onChanged: (y) {
                if (y == null || y == year) return;
                setState(() {
                  year = y;
                  list = null;
                });
                _load();
              },
            ),
          ]),
          if (error != null) NoticeBar(error!, onRetry: () => _load(force: true)),
          if (stale && error == null && list != null)
            const NoticeBar('အော့ဖ်လိုင်း စာရင်းကို ပြနေသည်', offline: true),
          if (list == null && loading) ...const [SkeletonBox(height: 100), SkeletonBox(), SkeletonBox()],
          if (next != null && year == int.parse(today.substring(0, 4))) _nextCard(next, today),
          for (final e in byMonth.entries) ...[
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 8),
              child: Text(monthsMm[e.key - 1],
                  style: const TextStyle(color: C.gold, fontWeight: FontWeight.w800, fontSize: 14)),
            ),
            for (final h in e.value) _row(h, today),
          ],
          if (list != null && l.isEmpty) const EmptyState('အားလပ်ရက် မရှိပါ', Icons.event_available_rounded),
          const Padding(
            padding: EdgeInsets.only(top: 18),
            child: Text('ဈေးပိတ်ရက်များတွင် 2D ရလဒ် မထွက်ပါ။',
                textAlign: TextAlign.center, style: TextStyle(color: C.muted, fontSize: 11.5)),
          ),
        ],
      ),
    );
  }

  Widget _nextCard(Holiday h, String today) {
    final diff = parseYmd(h.date)!.difference(parseYmd(today)!).inDays;
    return Reveal(
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: LinearGradient(colors: [a(C.orange, .22), a(C.orange, .06)]),
          border: Border.all(color: a(C.orange, .45)),
        ),
        child: Row(children: [
          Column(children: [
            Text(diff == 0 ? 'ယနေ့' : '$diff',
                style: TextStyle(color: C.orange, fontWeight: FontWeight.w900, fontSize: diff == 0 ? 22 : 34)),
            if (diff != 0) const Text('ရက်အကြာ', style: TextStyle(color: C.muted, fontSize: 11)),
          ]),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('နောက်ထပ် ပိတ်ရက်', style: TextStyle(color: C.muted, fontSize: 12)),
              const SizedBox(height: 3),
              Text(h.description, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 3),
              Text(prettyDate(h.date), style: const TextStyle(color: C.orange, fontSize: 12.5)),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _row(Holiday h, String today) {
    final past = h.date.compareTo(today) < 0;
    final isToday = h.date == today;
    final dt = parseYmd(h.date);
    final col = isToday ? C.gold : (past ? C.muted : C.orange);
    return Opacity(
      opacity: past ? .6 : 1,
      child: Panel(
        margin: const EdgeInsets.only(bottom: 8),
        border: isToday ? a(C.gold, .6) : null,
        child: Row(children: [
          Container(
            width: 48,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(color: a(col, .14), borderRadius: BorderRadius.circular(12)),
            child: Text(dt == null ? '--' : '${dt.day}',
                textAlign: TextAlign.center,
                style: TextStyle(color: col, fontWeight: FontWeight.w900, fontSize: 19)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(h.description, style: const TextStyle(fontSize: 13.5))),
          if (isToday) const Pill('ယနေ့', C.gold) else if (past) const Icon(Icons.check_rounded, size: 18, color: C.muted),
        ]),
      ),
    );
  }
}
