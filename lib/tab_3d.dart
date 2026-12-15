import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'ui.dart';

/// Thai 3D (GLO) — နောက်ဆုံးရလဒ်၊ ဆုအားလုံး၊ လက်မှတ်စစ်ရန်၊ နှစ်အလိုက် မှတ်တမ်း
class ThreeDTab extends StatefulWidget {
  const ThreeDTab({super.key});
  @override
  State<ThreeDTab> createState() => _ThreeDTabState();
}

class _ThreeDTabState extends State<ThreeDTab> {
  ThreeDPage? page;
  bool loading = true, stale = false;
  String? error;
  int? year;

  String? sel;
  ThreeDDraw? detail;
  bool detailLoading = false;
  String? detailError;

  final ticket = TextEditingController();
  final scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    ticket.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> _load({bool force = false}) async {
    if (!mounted) return;
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final r = await Repo.threeD(year: year, force: force);
      if (!mounted) return;
      final p = r.value;
      setState(() {
        page = p;
        stale = r.stale;
        loading = false;
        year = p.selectedYear;
      });
      if (p.draws.isNotEmpty && (sel == null || !p.draws.any((d) => d.date == sel))) {
        _select(p.draws.first.date, jump: false);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = Net.clean(e);
        loading = false;
      });
    }
  }

  Future<void> _select(String date, {bool jump = true}) async {
    setState(() {
      sel = date;
      detail = null;
      detailError = null;
      detailLoading = true;
    });
    if (jump && scroll.hasClients) {
      scroll.animateTo(0, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    }
    try {
      final r = await Repo.threeDDetail(date);
      if (!mounted || sel != date) return;
      setState(() {
        detail = r.value;
        detailLoading = false;
        if (r.value == null) detailError = 'ဆုအသေးစိတ် မရှိသေးပါ';
      });
    } catch (e) {
      if (!mounted || sel != date) return;
      setState(() {
        detailError = Net.clean(e);
        detailLoading = false;
      });
    }
  }

  ThreeDDraw? get _current {
    if (detail != null && detail!.date == sel) return detail;
    final p = page;
    if (p == null) return null;
    for (final d in p.draws) {
      if (d.date == sel) return d;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = page;
    final cur = _current;
    return RefreshIndicator(
      color: C.gold,
      backgroundColor: C.card2,
      onRefresh: () => _load(force: true),
      child: ListView(
        controller: scroll,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          const Text('Thai 3D', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          const Text('GLO ထိုင်းအစိုးရ ထီ • လစဉ် ၁ ရက်နဲ့ ၁၆ ရက်',
              style: TextStyle(color: C.muted, fontSize: 12.5)),
          const SizedBox(height: 14),
          if (error != null) NoticeBar(error!, onRetry: () => _load(force: true), offline: p != null),
          if (stale && error == null)
            const NoticeBar('ချိတ်ဆက်၍မရပါ — သိမ်းထားသော နောက်ဆုံးဒေတာကို ပြနေသည်', offline: true),
          if (p == null && loading) ...const [SkeletonBox(height: 190), SkeletonBox(height: 120), SkeletonBox()],
          if (p != null && cur != null) ...[
            Reveal(child: _hero(cur, p)),
            const SizedBox(height: 14),
            _checker(cur),
            const SizedBox(height: 14),
            if (detailLoading) const SkeletonBox(height: 120),
            if (detailError != null && !detailLoading) NoticeBar(detailError!, onRetry: () => _select(cur.date, jump: false)),
            if (detail != null) ..._prizeSection(detail!),
          ],
          if (p != null && p.draws.isEmpty) const EmptyState('ဤနှစ်အတွက် ရလဒ် မရှိသေးပါ', Icons.inbox_rounded),
          if (p != null) ...[
            const SizedBox(height: 8),
            SectionTitle('ရလဒ် မှတ်တမ်း', trailing: '${p.draws.length} ကြိမ်'),
            if (p.years.length > 1) _yearChips(p),
            const SizedBox(height: 10),
            for (final d in p.draws) _drawRow(d),
          ],
        ],
      ),
    );
  }

  // ───────────── hero ─────────────
  Widget _hero(ThreeDDraw d, ThreeDPage p) {
    final first = d.first.isEmpty ? '------' : d.first;
    final next = parseYmd(p.nextDrawDate);
    final today = parseYmd(mmToday())!;
    String nextText = '';
    if (next != null) {
      final days = next.difference(today).inDays;
      nextText = days <= 0 ? 'ယနေ့ ထွက်မည်' : '$days ရက်အကြာ • ${prettyDate(p.nextDrawDate)}';
    }
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A3F6E), Color(0xFF182846), Color(0xFF101A30)],
          stops: [0, .55, 1],
        ),
        border: Border.all(color: a(C.gold, .42)),
        boxShadow: [BoxShadow(color: a(C.gold, .10), blurRadius: 30, offset: const Offset(0, 12))],
      ),
      child: Column(children: [
        Row(children: [
          const Icon(Icons.verified_rounded, size: 17, color: C.gold),
          const SizedBox(width: 8),
          Expanded(
            child: Text(prettyDate(d.date),
                style: const TextStyle(color: C.gold, fontWeight: FontWeight.w800)),
          ),
          if (p.isDrawDay) const Pill('ယနေ့ ထွက်မည့်ရက်', C.green) else const Pill('3D', C.blue),
        ]),
        const SizedBox(height: 18),
        const Align(
          alignment: Alignment.centerLeft,
          child: Text('ပထမဆု', style: TextStyle(color: C.muted, fontSize: 12.5)),
        ),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < first.length; i++) _tile(first[i], hot: i >= first.length - 3 && d.first.isNotEmpty),
          ]),
        ),
        const SizedBox(height: 14),
        Row(children: [
          const Text('3D', style: TextStyle(color: C.muted, fontWeight: FontWeight.w700)),
          const SizedBox(width: 10),
          Text(d.threed.isEmpty ? '---' : d.threed,
              style: const TextStyle(
                  color: C.gold, fontSize: 34, fontWeight: FontWeight.w900, letterSpacing: 6)),
          const Spacer(),
          IconButton(
            tooltip: 'ကူးယူမည်',
            onPressed: d.first.isEmpty ? null : () => copyText(context, d.first),
            icon: const Icon(Icons.copy_rounded, size: 20, color: C.muted),
          ),
        ]),
        if (nextText.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 14),
            decoration: BoxDecoration(color: a(Colors.white, .06), borderRadius: BorderRadius.circular(16)),
            child: Row(children: [
              const Icon(Icons.event_rounded, size: 18, color: C.gold),
              const SizedBox(width: 8),
              const Text('နောက်ထွက်မည်', style: TextStyle(color: C.muted, fontSize: 13)),
              const Spacer(),
              Text(nextText, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
            ]),
          ),
        ],
        if (d.pdf.isNotEmpty || d.youtube.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(children: [
            if (d.pdf.isNotEmpty)
              TextButton.icon(
                onPressed: () => copyText(context, d.pdf, msg: 'PDF လင့်ခ် ကူးယူပြီးပါပြီ'),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                label: const Text('PDF လင့်ခ်'),
              ),
            if (d.youtube.isNotEmpty)
              TextButton.icon(
                onPressed: () => copyText(context, d.youtube, msg: 'YouTube လင့်ခ် ကူးယူပြီးပါပြီ'),
                icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
                label: const Text('ထီဖွင့်ပွဲ'),
              ),
          ]),
        ],
      ]),
    );
  }

  Widget _tile(String ch, {bool hot = false}) => Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        width: 44,
        height: 58,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [a(C.gold, hot ? .30 : .10), a(C.gold, hot ? .08 : .03)],
          ),
          border: Border.all(color: a(C.gold, hot ? .6 : .25)),
        ),
        child: Text(ch,
            style: TextStyle(
                fontSize: 30, fontWeight: FontWeight.w900, color: hot ? C.gold : a(C.gold, .85), height: 1)),
      );

  // ───────────── ticket checker ─────────────
  Widget _checker(ThreeDDraw cur) {
    final t = ticket.text;
    final full = detail != null && detail!.date == cur.date ? detail! : null;
    List<TicketHit> hits = const [];
    if (t.length == 6 && full != null) hits = full.check(t);
    final total = hits.fold<num>(0, (s, h) => s + h.prize.amount);

    Widget result;
    if (t.length < 6) {
      result = Text('ထီလက်မှတ် ၆ လုံး ထည့်ပါ (${t.length}/6)', style: const TextStyle(color: C.muted, fontSize: 12.5));
    } else if (full == null || full.prizes.isEmpty) {
      result = Text(detailLoading ? 'ဆုစာရင်း ယူနေသည်...' : 'ဤပွဲအတွက် ဆုအသေးစိတ် မရှိသေးပါ',
          style: const TextStyle(color: C.muted, fontSize: 12.5));
    } else if (hits.isEmpty) {
      result = Row(children: [
        const Icon(Icons.sentiment_neutral_rounded, color: C.muted),
        const SizedBox(width: 8),
        Text('${prettyDate(cur.date)} ပွဲတွင် မပါဝင်ပါ', style: const TextStyle(fontWeight: FontWeight.w700)),
      ]);
    } else {
      result = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.celebration_rounded, color: C.green),
          const SizedBox(width: 8),
          const Text('ဆုပါဝင်ပါသည်!', style: TextStyle(color: C.green, fontWeight: FontWeight.w900, fontSize: 16)),
          const Spacer(),
          Text('฿${money(total)}', style: const TextStyle(color: C.gold, fontWeight: FontWeight.w900, fontSize: 18)),
        ]),
        const SizedBox(height: 8),
        for (final h in hits)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(children: [
              Expanded(child: Text('${h.prize.label}  (${h.matched})', style: const TextStyle(fontSize: 13))),
              Text('฿${money(h.prize.amount)}', style: const TextStyle(color: C.gold, fontWeight: FontWeight.w700)),
            ]),
          ),
      ]);
    }

    return Panel(
      border: hits.isNotEmpty ? a(C.green, .5) : null,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Icon(Icons.confirmation_number_outlined, size: 18, color: C.gold),
          SizedBox(width: 8),
          Text('ထီလက်မှတ် စစ်ရန်', style: TextStyle(fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 12),
        TextField(
          controller: ticket,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          maxLength: 6,
          textAlign: TextAlign.center,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, color: C.gold, letterSpacing: 8),
          decoration: InputDecoration(
            counterText: '',
            hintText: '000000',
            hintStyle: TextStyle(color: a(C.muted, .35)),
            filled: true,
            fillColor: C.bg,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: C.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: C.line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: C.gold)),
            suffixIcon: t.isEmpty
                ? null
                : IconButton(
                    onPressed: () => setState(ticket.clear),
                    icon: const Icon(Icons.close_rounded, color: C.muted),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        AnimatedSize(duration: const Duration(milliseconds: 220), alignment: Alignment.topCenter, child: result),
        const SizedBox(height: 8),
        const Text('ဒေတာအပေါ် အခြေခံ တိုက်စစ်ချက်သာ ဖြစ်သည် — ဆုထုတ်ယူမည့်အခါ GLO တရားဝင် စာရင်းနဲ့ ထပ်စစ်ပါ။',
            style: TextStyle(color: C.muted, fontSize: 11)),
      ]),
    );
  }

  // ───────────── prizes ─────────────
  List<Widget> _prizeSection(ThreeDDraw d) {
    if (d.prizes.isEmpty) return const [];
    final t = ticket.text;
    return [
      SectionTitle('ဆုစာရင်း အားလုံး', trailing: prettyDate(d.date)),
      for (final p in d.prizes) _prizeCard(p, t),
    ];
  }

  Widget _prizeCard(Prize p, String t) {
    final big = p.numbers.length > 12;
    final anyHit = t.length == 6 && p.numbers.contains(ThreeDDraw.probeFor(p.key, t));
    return Reveal(
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: anyHit ? a(C.green, .6) : C.line),
        ),
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            key: PageStorageKey('prize-${sel ?? ''}-${p.key}-$anyHit'),
            initiallyExpanded: !big || anyHit,
            shape: const Border(),
            collapsedShape: const Border(),
            iconColor: C.gold,
            collapsedIconColor: C.muted,
            tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            title: Text(p.label, style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text('฿${money(p.amount)} • ${p.numbers.length} ဂဏန်း',
                style: const TextStyle(color: C.gold, fontSize: 12.5, fontWeight: FontWeight.w700)),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            expandedAlignment: Alignment.centerLeft,
            children: [
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final n in p.numbers) _numChip(n, t.length == 6 && n == ThreeDDraw.probeFor(p.key, t)),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _numChip(String n, bool hit) => GestureDetector(
        onTap: () => copyText(context, n),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: hit ? C.green : a(C.gold, .10),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: hit ? C.green : a(C.gold, .22)),
          ),
          child: Text(n,
              style: TextStyle(
                  color: hit ? const Color(0xFF04130C) : C.gold,
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                  letterSpacing: 1)),
        ),
      );

  // ───────────── history ─────────────
  Widget _yearChips(ThreeDPage p) => SizedBox(
        height: 38,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: p.years.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (_, i) {
            final y = p.years[i];
            final on = y == p.selectedYear;
            return ChoiceChip(
              label: Text('$y'),
              selected: on,
              showCheckmark: false,
              selectedColor: a(C.gold, .22),
              backgroundColor: C.card,
              side: BorderSide(color: on ? a(C.gold, .6) : C.line),
              labelStyle: TextStyle(color: on ? C.gold : C.muted, fontWeight: FontWeight.w700),
              onSelected: (_) {
                if (on) return;
                setState(() {
                  year = y;
                  sel = null;
                  detail = null;
                });
                _load();
              },
            );
          },
        ),
      );

  Widget _drawRow(ThreeDDraw d) {
    final on = d.date == sel;
    return Reveal(
      child: Panel(
        margin: const EdgeInsets.only(bottom: 8),
        border: on ? a(C.gold, .55) : null,
        color: on ? C.card2 : null,
        onTap: () => _select(d.date),
        child: Row(children: [
          Container(
            width: 62,
            height: 50,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: LinearGradient(colors: [a(C.gold, .22), a(C.gold, .06)]),
              border: Border.all(color: a(C.gold, .35)),
            ),
            child: Text(d.threed,
                style: const TextStyle(color: C.gold, fontSize: 22, fontWeight: FontWeight.w900, letterSpacing: 1)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(prettyDate(d.date), style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text('ပထမဆု ${d.first}', style: const TextStyle(color: C.muted, fontSize: 12.5)),
            ]),
          ),
          Icon(on ? Icons.radio_button_checked_rounded : Icons.chevron_right_rounded,
              color: on ? C.gold : C.muted, size: 22),
        ]),
      ),
    );
  }
}
