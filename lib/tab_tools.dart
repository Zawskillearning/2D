import 'package:flutter/material.dart';

import 'data.dart';
import 'ui.dart';

/// ကိရိယာ tab — [ဂဏန်းအချက်] [အိပ်မက်ဟော]
class ToolsTab extends StatefulWidget {
  final String? latest;
  const ToolsTab({super.key, this.latest});
  @override
  State<ToolsTab> createState() => _ToolsTabState();
}

class _ToolsTabState extends State<ToolsTab> {
  final ctrl = TextEditingController();
  final dreamQ = TextEditingController();
  int seg = 0;
  List<Dream> dreams = const [];
  bool dreamsLoading = true, dreamsStale = false;

  static const _power = {'05', '50', '16', '61', '27', '72', '38', '83', '49', '94'};
  static const _nakhat = {'07', '70', '18', '81', '24', '42', '35', '53', '69', '96'};

  String get digits => ctrl.text.replaceAll(RegExp(r'[^0-9]'), '');

  @override
  void initState() {
    super.initState();
    _loadDreams();
  }

  @override
  void dispose() {
    ctrl.dispose();
    dreamQ.dispose();
    super.dispose();
  }

  Future<void> _loadDreams() async {
    // bundled ကို ချက်ချင်းပြ၊ ပြီးမှ live နဲ့ အပြည့်အစုံ ဖြည့်
    final quick = await Repo.loadBundled();
    if (!mounted) return;
    setState(() {
      dreams = quick;
      dreamsLoading = quick.isEmpty;
    });
    final full = await Repo.dreams();
    if (!mounted) return;
    setState(() {
      dreams = full;
      dreamsLoading = false;
      dreamsStale = Repo.dreamsStale;
    });
  }

  void _useNumber(String n) {
    ctrl.text = n;
    ctrl.selection = TextSelection.collapsed(offset: n.length);
    setState(() => seg = 0);
    Navigator.of(context).maybePop();
  }

  List<(String, String)> _facts(String d) {
    if (d.isEmpty) return [];
    final sum = d.split('').map(int.parse).fold<int>(0, (x, y) => x + y);
    final out = <(String, String)>[
      ('ဂဏန်းပေါင်း', '$sum'),
      ('ပေါင်းလဒ် နောက်ဂဏန်း', '${sum % 10}'),
    ];
    if (d.length == 2) {
      final n = int.parse(d);
      out.addAll([
        ('ထိပ်စီး', d[0]),
        ('နောက်ပိတ်', d[1]),
        ('R (ပြောင်းပြန်)', d[1] + d[0]),
        ('စုံ / မ', n.isEven ? 'စုံ' : 'မ'),
        ('အကြီး / အသေး', n >= 50 ? 'အကြီး' : 'အသေး'),
        ('အပူး', d[0] == d[1] ? 'ဟုတ်' : 'မဟုတ်'),
        ('ပါဝါ', _power.contains(d) ? 'ဟုတ်' : 'မဟုတ်'),
        ('နက္ခတ်', _nakhat.contains(d) ? 'ဟုတ်' : 'မဟုတ်'),
      ]);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
          child: Seg(
            labels: const ['ဂဏန်း အချက်အလက်', 'အိပ်မက်ဟော'],
            index: seg,
            onChanged: (i) => setState(() => seg = i),
          ),
        ),
        Expanded(
          child: IndexedStack(index: seg, children: [
            _numberTool(),
            _dreamBook(),
          ]),
        ),
      ]);

  // ═════════════ number info ═════════════
  Widget _numberTool() {
    final w = (MediaQuery.of(context).size.width - 42) / 2;
    final d = digits;
    final facts = _facts(d);
    final latest = widget.latest;
    final dream = Repo.dreamFor(d.length == 2 ? d : null);
    final rev = d.length == 2 ? Repo.dreamFor(d[1] + d[0]) : null;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        const Text('ဂဏန်း အချက်အလက်', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        const Text('ဂဏန်း ၂ လုံးထည့်ပါက သဘောသဘာဝနဲ့ အိပ်မက်ဟောကို ပြပေးမည်',
            style: TextStyle(color: C.muted, fontSize: 12.5)),
        const SizedBox(height: 16),
        TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          maxLength: 12,
          textAlign: TextAlign.center,
          onChanged: (_) => setState(() {}),
          style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w900, color: C.gold, letterSpacing: 6),
          decoration: InputDecoration(
            counterText: '',
            hintText: '00',
            hintStyle: TextStyle(color: a(C.muted, .4)),
            filled: true,
            fillColor: C.card,
            contentPadding: const EdgeInsets.symmetric(vertical: 20),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: C.line)),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: C.line)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22), borderSide: const BorderSide(color: C.gold)),
          ),
        ),
        if (latest != null && latest != '--')
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                ctrl.text = latest;
                setState(() {});
              },
              icon: const Icon(Icons.download_rounded, size: 18),
              label: Text('နောက်ဆုံးရလဒ် ($latest) ထည့်ရန်'),
            ),
          ),
        const SizedBox(height: 10),
        if (dream != null) ...[
          _dreamLine(dream, '${dream.number} ၏ အိပ်မက်ဟော'),
          if (rev != null && rev.number != dream.number) ...[
            const SizedBox(height: 8),
            _dreamLine(rev, '${rev.number} (R) ၏ အိပ်မက်ဟော'),
          ],
          const SizedBox(height: 12),
        ],
        if (facts.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 30),
            child: Column(children: [
              Icon(Icons.dialpad_rounded, size: 44, color: C.muted),
              SizedBox(height: 12),
              Text('ဂဏန်းထည့်ပါ', style: TextStyle(color: C.muted)),
            ]),
          )
        else
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: facts
                .map((f) => Container(
                      width: w,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: C.card,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: C.line),
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(f.$1, style: const TextStyle(color: C.muted, fontSize: 12)),
                        const SizedBox(height: 6),
                        Text(f.$2, style: const TextStyle(color: C.gold, fontSize: 22, fontWeight: FontWeight.w900)),
                      ]),
                    ))
                .toList(),
          ),
        const Padding(
          padding: EdgeInsets.only(top: 20),
          child: Text(
            'ဤကိရိယာသည် ဂဏန်း၏ သဘောသဘာဝကို ပြရုံသာ ဖြစ်ပြီး ရလဒ်ကို ခန့်မှန်းခြင်း မဟုတ်ပါ။',
            textAlign: TextAlign.center,
            style: TextStyle(color: C.muted, fontSize: 11.5),
          ),
        ),
      ],
    );
  }

  Widget _dreamLine(Dream d, String caption) => Panel(
        onTap: () => _showDream(d),
        child: Row(children: [
          _thumb(d, 54),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(caption, style: const TextStyle(color: C.muted, fontSize: 11.5)),
              const SizedBox(height: 2),
              Text(d.titleMm.isEmpty ? d.title : d.titleMm,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
              if (d.titleMm.isNotEmpty) Text(d.title, style: const TextStyle(color: C.muted, fontSize: 12)),
            ]),
          ),
          if (d.related.isNotEmpty) Pill('ဆက်စပ် ${d.related}', C.gold),
        ]),
      );

  Widget _thumb(Dream d, double size) => ClipRRect(
        borderRadius: BorderRadius.circular(size * .28),
        child: SizedBox(
          width: size,
          height: size,
          child: d.image.isEmpty
              ? _imgPlaceholder()
              : Image.network(d.image,
                  fit: BoxFit.cover,
                  cacheWidth: (size * 3).round(),
                  errorBuilder: (_, __, ___) => _imgPlaceholder(),
                  loadingBuilder: (c, child, p) => p == null ? child : _imgPlaceholder(loading: true)),
        ),
      );

  Widget _imgPlaceholder({bool loading = false}) => Container(
        color: C.card2,
        alignment: Alignment.center,
        child: Icon(loading ? Icons.hourglass_empty_rounded : Icons.image_not_supported_outlined,
            color: C.muted, size: 20),
      );

  // ═════════════ dream book ═════════════
  List<Dream> get _filtered {
    final q = dreamQ.text.trim().toLowerCase();
    if (q.isEmpty) return dreams;
    final numeric = RegExp(r'^\d+$').hasMatch(q);
    return dreams.where((d) {
      if (numeric) return d.number.startsWith(q) || d.related == q;
      return d.title.toLowerCase().contains(q) || d.titleMm.contains(q);
    }).toList();
  }

  Widget _dreamBook() {
    final list = _filtered;
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: TextField(
          controller: dreamQ,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            hintText: 'ဂဏန်း / အိပ်မက် ရှာရန် (မြန်မာ / English)',
            hintStyle: const TextStyle(color: C.muted, fontSize: 13.5),
            prefixIcon: const Icon(Icons.search_rounded, color: C.muted),
            suffixIcon: dreamQ.text.isEmpty
                ? null
                : IconButton(
                    onPressed: () => setState(dreamQ.clear),
                    icon: const Icon(Icons.close_rounded, color: C.muted),
                  ),
            filled: true,
            fillColor: C.card,
            contentPadding: const EdgeInsets.symmetric(vertical: 14),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: C.line)),
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: C.line)),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: C.gold)),
          ),
        ),
      ),
      if (dreamsStale)
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: NoticeBar('ချိတ်ဆက်၍မရပါ — သိမ်းထားသော စာရင်းကို ပြနေသည်', offline: true),
        ),
      Expanded(
        child: dreamsLoading
            ? const Center(child: CircularProgressIndicator(color: C.gold))
            : list.isEmpty
                ? const EmptyState('ရှာမတွေ့ပါ', Icons.search_off_rounded)
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: 10,
                      crossAxisSpacing: 10,
                      childAspectRatio: .8,
                    ),
                    itemCount: list.length,
                    itemBuilder: (_, i) => _dreamCard(list[i]),
                  ),
      ),
    ]);
  }

  Widget _dreamCard(Dream d) => GestureDetector(
        onTap: () => _showDream(d),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: C.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: C.line),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(
              child: Stack(fit: StackFit.expand, children: [
                d.image.isEmpty
                    ? _imgPlaceholder()
                    : Image.network(d.image,
                        fit: BoxFit.cover,
                        cacheWidth: 480,
                        errorBuilder: (_, __, ___) => _imgPlaceholder(),
                        loadingBuilder: (c, child, p) => p == null ? child : _imgPlaceholder(loading: true)),
                Positioned(
                  left: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(color: a(Colors.black, .6), borderRadius: BorderRadius.circular(12)),
                    child: Text(d.number,
                        style: const TextStyle(color: C.gold, fontWeight: FontWeight.w900, fontSize: 18)),
                  ),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(d.titleMm.isEmpty ? d.title : d.titleMm,
                        maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                    Text(d.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: C.muted, fontSize: 11.5)),
                  ]),
                ),
                if (d.related.isNotEmpty)
                  Text(d.related, style: const TextStyle(color: C.gold, fontWeight: FontWeight.w900, fontSize: 16)),
              ]),
            ),
          ]),
        ),
      );

  void _showDream(Dream d) {
    final rel = Repo.dreamFor(d.related);
    showBottomPanel(
      context,
      ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: SizedBox(
              height: 210,
              child: d.image.isEmpty
                  ? _imgPlaceholder()
                  : Image.network(d.image,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _imgPlaceholder(),
                      loadingBuilder: (c, child, p) => p == null ? child : _imgPlaceholder(loading: true)),
            ),
          ),
          const SizedBox(height: 14),
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: a(C.gold, .14),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: a(C.gold, .4)),
              ),
              child: Text(d.number,
                  style: const TextStyle(color: C.gold, fontSize: 30, fontWeight: FontWeight.w900, letterSpacing: 2)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.titleMm.isEmpty ? d.title : d.titleMm,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                if (d.titleMm.isNotEmpty) Text(d.title, style: const TextStyle(color: C.muted)),
              ]),
            ),
          ]),
          if (d.related.isNotEmpty) ...[
            const SizedBox(height: 14),
            Panel(
              color: C.card,
              onTap: rel == null ? null : () {
                Navigator.of(context).pop();
                _showDream(rel);
              },
              child: Row(children: [
                const Icon(Icons.link_rounded, color: C.gold),
                const SizedBox(width: 10),
                const Text('ဆက်စပ်ဂဏန်း', style: TextStyle(color: C.muted)),
                const Spacer(),
                Text(d.related, style: const TextStyle(color: C.gold, fontSize: 22, fontWeight: FontWeight.w900)),
                if (rel != null) ...[
                  const SizedBox(width: 8),
                  Text(rel.titleMm.isEmpty ? rel.title : rel.titleMm, style: const TextStyle(fontSize: 12.5)),
                ],
              ]),
            ),
          ],
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => copyText(context, d.number),
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: const Text('ကူးယူမည်'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: C.gold, foregroundColor: const Color(0xFF1A1200)),
                onPressed: () => _useNumber(d.number),
                icon: const Icon(Icons.analytics_outlined, size: 18),
                label: const Text('ဂဏန်းအချက် ကြည့်မည်'),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
