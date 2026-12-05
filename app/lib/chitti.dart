// Chitti section: your chits, each with its own payment log, partner share
// and the amount received when you lift it.

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app.dart';
import 'forms.dart';
import 'logic.dart';
import 'models.dart';
import 'settings.dart';
import 'store.dart';
import 'theme.dart';
import 'ui.dart';

const _tab = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);

// ---------------------------------------------------------------------------
// Numbers for one chitti
// ---------------------------------------------------------------------------
class ChitStats {
  final int monthsPaid;
  final int monthsLeft;
  final double paid; // paid to the organizer so far
  final double mine;
  final double partner;
  final double avg; // average per month so far
  final double stillToPay; // estimate for the months left
  final double totalEstimate; // paid + still to pay
  final String lastMonth; // date of the last installment
  final String? nextDue; // next installment date, null when finished
  final double mePct; // your part of what was paid, %
  final double partnerPct;
  final double myRatio; // your part of what was paid (0–1); 0.5 for a shared chit with nothing paid yet
  final double saved; // auction: less than the base installment so far
  final double? profitSoFar; // received − paid so far
  final double? profitEnd; // received − total estimate

  const ChitStats({
    required this.monthsPaid,
    required this.monthsLeft,
    required this.paid,
    required this.mine,
    required this.partner,
    required this.avg,
    required this.stillToPay,
    required this.totalEstimate,
    required this.lastMonth,
    required this.nextDue,
    required this.mePct,
    required this.partnerPct,
    required this.myRatio,
    required this.saved,
    required this.profitSoFar,
    required this.profitEnd,
  });
}

String _plusMonths(String d, int n) {
  var x = d;
  for (var i = 0; i < n; i++) {
    x = advance(x, 'monthly');
  }
  return x;
}

ChitStats chitStats(Chit c) {
  final monthsPaid = c.pays.fold<int>(0, (t, p) => t + p.count);
  final monthsLeft = max(0, c.months - monthsPaid);
  final paid = c.pays.fold<double>(0.0, (t, p) => t + p.total);
  final mine = c.pays.fold<double>(0.0, (t, p) => t + p.mine);
  final partner = c.pays.fold<double>(0.0, (t, p) => t + p.partner);
  final avg = monthsPaid > 0 ? paid / monthsPaid : c.monthly;
  final per = c.kind == 'fixed' ? c.monthly : avg;
  final still = r2(per * monthsLeft);
  final total = r2(paid + still);
  final base = c.months > 0 ? c.value / c.months : c.monthly;
  return ChitStats(
    monthsPaid: monthsPaid,
    monthsLeft: monthsLeft,
    paid: r2(paid),
    mine: r2(mine),
    partner: r2(partner),
    avg: r2(avg),
    stillToPay: still,
    totalEstimate: total,
    lastMonth: _plusMonths(c.start, max(0, c.months - 1)),
    nextDue: monthsLeft > 0 ? _plusMonths(c.start, monthsPaid) : null,
    mePct: paid > 0 ? mine / paid * 100 : 0,
    partnerPct: paid > 0 ? partner / paid * 100 : 0,
    myRatio: !c.shared ? 1.0 : (paid > 0 ? mine / paid : 0.5),
    saved: r2(max(0.0, base * monthsPaid - paid)),
    profitSoFar: c.received == null ? null : r2(c.received! - paid),
    profitEnd: c.received == null ? null : r2(c.received! - total),
  );
}

String _pct(double v) => '${v.toStringAsFixed(v.roundToDouble() == v ? 0 : 1)} %';

// ---------------------------------------------------------------------------
// Chitti tab
// ---------------------------------------------------------------------------
Future<void> addChit(AppCtl c) async {
  final res = await Navigator.push<Object>(c.context, MaterialPageRoute(builder: (_) => const ChitForm()));
  if (res is! Chit) return;
  await c.change(() {
    c.s.chits.add(res);
    return '${res.name} added';
  });
}

Future<void> openChit(AppCtl c, Chit ch) async {
  final res = await Navigator.push<Object>(
    c.context,
    MaterialPageRoute(builder: (_) => ChitDetailPage(chit: ch, onChanged: () => Store.save(c.s))),
  );
  if (!c.mounted) return;
  if (res == 'delete') {
    await c.change(() {
      c.s.chits.remove(ch);
      return '${ch.name} deleted';
    });
  } else {
    c.refresh();
  }
}

class ChittiView extends StatelessWidget {
  const ChittiView({super.key, required this.c});
  final AppCtl c;

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    final s = c.s;
    final active = s.chits.where((x) => chitStats(x).monthsLeft > 0).toList();
    final paidMine = s.chits.fold<double>(0.0, (t, x) => t + chitStats(x).mine);
    final perMo = active.fold<double>(0.0, (t, x) {
      final st = chitStats(x);
      return t + (x.kind == 'auction' ? st.avg : x.monthly) * st.myRatio;
    });
    final stillMine = active.fold<double>(0.0, (t, x) => t + chitStats(x).stillToPay * chitStats(x).myRatio);
    final list = [...s.chits]..sort((a, b) {
        final da = chitStats(a).monthsLeft == 0 ? 1 : 0;
        final db = chitStats(b).monthsLeft == 0 ? 1 : 0;
        return da != db ? da.compareTo(db) : a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    Widget stat(String v, String l, Color? col) => Expanded(
          child: Column(children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(v, style: _tab.copyWith(fontSize: 16, fontWeight: FontWeight.w800, color: col))),
            Text(l, style: TextStyle(fontSize: 11, color: b.mut)),
          ]),
        );
    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        ScreenTop(
          title: 'Chitti',
          sub: '${s.chits.length} chitti · ${active.length} running',
          actions: [
            SquareBtn('🎨', tooltip: 'Theme', onTap: () => openThemeSheet(c)),
            SquareBtn('🔔', tooltip: 'Reminders', onTap: () => openBell(c)),
          ],
        ),
        if (list.isNotEmpty)
          BoxCard(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
            child: Row(children: [
              stat(eur(paidMine), 'you paid', b.paid),
              stat(eur(stillMine), 'your part left', null),
              stat(eur(perMo), '/ month', null),
            ]),
          ),
        if (list.isEmpty) ...[
          const SizedBox(height: 12),
          const EmptyNote('Tap ＋ Add chitti. Then open it every month and tap Record payment after you pay.'),
        ],
        for (final ch in list) chitTile(context, ch, () => openChit(c, ch)),
        if (list.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text('Reminders stay in Payments. Here you write what was actually paid.',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: b.mut)),
          ),
      ],
    );
  }
}

/// One chitti: months ring, paid / left bar and the shared split.
Widget chitTile(BuildContext context, Chit ch, VoidCallback onTap) {
  final b = context.br;
  final st = chitStats(ch);
  final col = secColor(context, 'chit');
  final auction = ch.kind == 'auction';
  final done = st.monthsLeft == 0;
  return BoxCard(
    margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
    onTap: onTap,
    child: Row(children: [
      Donut(
        parts: [(st.monthsPaid.toDouble(), done ? b.paid : col), (st.monthsLeft.toDouble(), b.c3)],
        size: 66,
        stroke: 8,
        center: '${st.monthsPaid}/${ch.months}',
        gap: 0,
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Flexible(
              child: Text(ch.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 6),
            Tag(auction ? 'AUCTION' : 'FIXED', color: auction ? b.spent : b.acc),
            if (done) ...[const SizedBox(width: 4), Tag('DONE', color: b.paid)],
          ]),
          Text('${ch.organizer ?? '—'} · ${eur(ch.value)}${ch.received != null ? ' · lifted ✓' : ''}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: b.mut)),
          const SizedBox(height: 8),
          ProgressBar(value: (st.paid + st.stillToPay) > 0 ? st.paid / (st.paid + st.stillToPay) : 0, color: b.paid, height: 7),
          const SizedBox(height: 4),
          Text.rich(TextSpan(children: [
            TextSpan(text: '${eur(st.paid)} paid', style: TextStyle(color: b.paid, fontWeight: FontWeight.w800)),
            TextSpan(text: ' · ${eur(st.stillToPay)} left'),
          ]), style: TextStyle(fontSize: 11.5, color: b.mut)),
          if (ch.shared) ...[
            const SizedBox(height: 6),
            SplitBar(parts: st.paid > 0 ? [(st.mine, b.acc), (st.partner, b.spent)] : [(1.0, b.acc), (1.0, b.spent)], height: 6),
            const SizedBox(height: 3),
            Text(
              st.paid > 0 ? 'You ${st.mePct.round()}% · ${ch.partner ?? 'Partner'} ${st.partnerPct.round()}%' : 'Shared with ${ch.partner ?? 'partner'}',
              style: TextStyle(fontSize: 11.5, color: b.mut),
            ),
          ],
        ]),
      ),
      Icon(Icons.chevron_right, color: b.mut),
    ]),
  );
}

// ---------------------------------------------------------------------------
// Details page
// ---------------------------------------------------------------------------
class ChitDetailPage extends StatefulWidget {
  const ChitDetailPage({super.key, required this.chit, required this.onChanged});
  final Chit chit;
  final Future<void> Function() onChanged; // saves the app data

  @override
  State<ChitDetailPage> createState() => _ChitDetailPageState();
}

class _ChitDetailPageState extends State<ChitDetailPage> {
  Chit get c => widget.chit;

  Future<void> _saved(String msg) async {
    setState(() {});
    await widget.onChanged();
    if (mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _record([ChitPay? existing]) async {
    final p = await askChitPay(context, c, existing);
    if (p == null) return;
    if (existing != null) {
      final i = c.pays.indexOf(existing);
      if (i >= 0) c.pays[i] = p;
    } else {
      c.pays.add(p);
    }
    c.pays.sort((a, b) => a.date.compareTo(b.date));
    await _saved(existing == null ? 'Payment of ${eur(p.total)} recorded' : 'Payment updated');
  }

  Future<void> _deletePay(ChitPay p) async {
    if (!await askConfirm(context, 'Delete the payment of ${eur(p.total)} on ${fmtDate(p.date)}?', 'Delete')) return;
    c.pays.remove(p);
    await _saved('Payment deleted');
  }

  Future<void> _lift() async {
    final r = await askLift(context, c);
    if (r == null) return;
    if (r.$2 <= 0) {
      c.liftedOn = null;
      c.received = null;
      await _saved('Lift removed');
      return;
    }
    c.liftedOn = r.$1;
    c.received = r.$2;
    await _saved('Lift recorded: ${eur(r.$2)}');
  }

  Future<void> _edit() async {
    final res = await Navigator.push<Object>(context, MaterialPageRoute(builder: (_) => ChitForm(chit: c)));
    if (res == null || !mounted) return;
    if (res == 'delete') {
      Navigator.pop(context, 'delete');
      return;
    }
    if (res is Chit) {
      c
        ..name = res.name
        ..organizer = res.organizer
        ..kind = res.kind
        ..value = res.value
        ..months = res.months
        ..monthly = res.monthly
        ..start = res.start
        ..shared = res.shared
        ..partner = res.partner
        ..note = res.note;
      await _saved('${c.name} updated');
    }
  }

  Widget _box(String title, List<Widget> children, {Widget? action}) => BoxCard(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800))),
            if (action != null) action,
          ]),
          const SizedBox(height: 6),
          ...children,
        ]),
      );

  Widget _statBox(String label, String value, {Color? color}) {
    final b = context.br;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: b.c, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: TextStyle(fontSize: 11, color: b.mut, fontWeight: FontWeight.w600)),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: _tab.copyWith(fontSize: 17, fontWeight: FontWeight.w800, color: color))),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    final st = chitStats(c);
    final partnerName = c.partner ?? 'Partner';
    final pays = c.pays.reversed.toList();
    final col = secColor(context, 'chit');
    return Scaffold(
      appBar: AppBar(
        title: Text(c.name),
        actions: [IconButton(tooltip: 'Edit chitti', icon: const Icon(Icons.edit_outlined), onPressed: _edit)],
      ),
      floatingActionButton: st.monthsLeft > 0
          ? FloatingActionButton.extended(onPressed: () => _record(), icon: const Icon(Icons.add), label: const Text('Record payment'))
          : null,
      body: ListView(
        padding: const EdgeInsets.only(bottom: 110),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text('${c.organizer ?? '—'} · ${c.kind == 'auction' ? 'Auction' : 'Fixed'} · since ${monYr(c.start)}',
                style: TextStyle(color: b.mut, fontSize: 12.5)),
          ),
          BoxCard(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              Donut(
                parts: [(st.monthsPaid.toDouble(), st.monthsLeft == 0 ? b.paid : col), (st.monthsLeft.toDouble(), b.c3)],
                size: 104,
                stroke: 12,
                gap: 0,
                center: '${st.monthsPaid}/${c.months}',
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('MONTHS PAID', style: TextStyle(fontSize: 10.5, letterSpacing: 0.8, fontWeight: FontWeight.w800, color: b.mut)),
                  Text.rich(TextSpan(children: [
                    TextSpan(text: '${st.monthsPaid} ', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                    TextSpan(text: 'of ${c.months}', style: TextStyle(fontSize: 14, color: b.mut)),
                  ])),
                  Text('${st.monthsLeft} months left · chit value ${eur(c.value)}', style: TextStyle(fontSize: 12, color: b.mut)),
                  if (st.nextDue != null) Text('Next: ${fmtDate(st.nextDue!)}', style: TextStyle(fontSize: 12, color: b.mut)),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Column(children: [
              Row(children: [
                _statBox('Total paid', eur(st.paid)),
                const SizedBox(width: 8),
                _statBox('Still to pay (est.)', eur(st.stillToPay), color: b.pend),
              ]),
              const SizedBox(height: 8),
              Row(children: [
                _statBox(c.kind == 'auction' ? 'Average / month' : 'Monthly', eur(c.kind == 'auction' ? st.avg : c.monthly)),
                const SizedBox(width: 8),
                _statBox('Your part left', eur(st.stillToPay * st.myRatio)),
              ]),
            ]),
          ),
          if (c.shared)
            _box('Shared with $partnerName', [
              SplitBar(parts: st.paid > 0 ? [(st.mine, b.acc), (st.partner, b.spent)] : [(1.0, b.acc), (1.0, b.spent)], height: 12),
              const SizedBox(height: 8),
              Row(children: [
                Expanded(
                  child: Text.rich(TextSpan(children: [
                    TextSpan(text: '● ', style: TextStyle(color: b.acc)),
                    const TextSpan(text: 'You '),
                    TextSpan(text: eur(st.mine), style: const TextStyle(fontWeight: FontWeight.w800)),
                    TextSpan(text: ' · ${_pct(st.mePct)}'),
                  ]), style: const TextStyle(fontSize: 12.5)),
                ),
                Text.rich(TextSpan(children: [
                  TextSpan(text: '● ', style: TextStyle(color: b.spent)),
                  TextSpan(text: '$partnerName '),
                  TextSpan(text: eur(st.partner), style: const TextStyle(fontWeight: FontWeight.w800)),
                  TextSpan(text: ' · ${_pct(st.partnerPct)}'),
                ]), style: const TextStyle(fontSize: 12.5)),
              ]),
              const SizedBox(height: 6),
              Text('% is worked out from what each of you actually paid.', style: TextStyle(fontSize: 11.5, color: b.mut)),
            ]),
          _box(
            'Lift',
            [
              if (c.received == null)
                Text('Not lifted yet. When you take the chit, record the month and the amount.', style: TextStyle(fontSize: 12.5, color: b.mut))
              else ...[
                Text(eur(c.received!), style: _tab.copyWith(fontSize: 20, fontWeight: FontWeight.w800, color: b.paid)),
                Text('received ${monYr(c.liftedOn!)}${c.shared ? ' · your part ≈ ${eur(c.received! * st.myRatio)}' : ''}',
                    style: TextStyle(fontSize: 12, color: b.mut)),
                if (st.profitSoFar != null) KV('So far', _gainText(st.profitSoFar!), color: st.profitSoFar! >= 0 ? b.paid : b.bad),
                if (st.profitEnd != null) KV('At the end (est.)', _gainText(st.profitEnd!), color: st.profitEnd! >= 0 ? b.paid : b.bad),
              ],
            ],
            action: TextButton(onPressed: _lift, child: Text(c.received == null ? '＋ Record lift' : 'Edit')),
          ),
          _box('Details', [
            KV('Type', c.kind == 'auction' ? 'Auction (amount changes)' : 'Fixed'),
            KV('Chit value', eur(c.value)),
            KV('Duration', '${c.months} months'),
            KV('Usual installment', eur(c.monthly)),
            KV('Last installment', fmtDate(st.lastMonth)),
            if (c.kind == 'auction' && st.saved > 0) KV('Saved by auctions', eur(st.saved), color: b.paid),
            if (c.note != null) KV('Note', c.note!),
          ]),
          GroupTitle('🧾 Payment history', count: st.monthsPaid, trailing: eur(st.paid)),
          if (pays.isEmpty)
            const EmptyNote('No payments yet. Tap Record payment after you pay each month.')
          else
            RowsCard(children: [
              for (final p in pays)
                InkWell(
                  onTap: () => _record(p),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
                    child: Row(children: [
                      SizedBox(
                        width: 78,
                        child: Text(p.count > 1 ? '${p.count} months' : DateFormat('MMM yy').format(parseD(p.date)),
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5, color: b.mut)),
                      ),
                      Expanded(
                        child: Text(
                          [if (c.shared) 'you ${eur(p.mine)} · $partnerName ${eur(p.partner)}', if (p.note != null) p.note!].join('\n'),
                          style: TextStyle(fontSize: 11.5, color: b.mut),
                        ),
                      ),
                      Text(eur(p.total), style: _tab.copyWith(fontWeight: FontWeight.w800)),
                      IconButton(tooltip: 'Delete', icon: Icon(Icons.delete_outline, size: 19, color: b.mut), onPressed: () => _deletePay(p)),
                    ]),
                  ),
                ),
            ]),
        ],
      ),
    );
  }

  String _gainText(double v) => v >= 0 ? '+${eur(v)} gain' : '${eur(v)} (cost of the chit)';
}

// ---------------------------------------------------------------------------
// Add / edit a chitti
// ---------------------------------------------------------------------------
class ChitForm extends StatefulWidget {
  const ChitForm({super.key, this.chit});
  final Chit? chit;

  @override
  State<ChitForm> createState() => _ChitFormState();
}

class _ChitFormState extends State<ChitForm> {
  final _name = TextEditingController();
  final _org = TextEditingController();
  final _value = TextEditingController();
  final _months = TextEditingController();
  final _monthly = TextEditingController();
  final _partner = TextEditingController();
  final _earlierMine = TextEditingController();
  final _earlier = TextEditingController();
  final _note = TextEditingController();
  String _kind = 'fixed';
  bool _shared = false;
  String _start = firstOfThisMonth();

  bool get _isNew => widget.chit == null;

  @override
  void initState() {
    super.initState();
    final c = widget.chit;
    if (c != null) {
      _name.text = c.name;
      _org.text = c.organizer ?? '';
      _value.text = numText(c.value);
      _months.text = '${c.months}';
      _monthly.text = numText(c.monthly);
      _partner.text = c.partner ?? '';
      _note.text = c.note ?? '';
      _kind = c.kind;
      _shared = c.shared;
      _start = c.start;
    }
  }

  @override
  void dispose() {
    for (final x in [_name, _org, _value, _months, _monthly, _partner, _earlierMine, _earlier, _note]) {
      x.dispose();
    }
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    final value = parseNum(_value.text);
    final months = int.tryParse(_months.text.trim());
    if (name.isEmpty) return showError(context, 'Enter a name');
    if (value == null || value <= 0) return showError(context, 'Enter the chit value');
    if (months == null || months < 1) return showError(context, 'Enter the number of months');
    final monthly = parseNum(_monthly.text) ?? r2(value / months);
    final c = Chit(
      id: widget.chit?.id ?? '${DateTime.now().microsecondsSinceEpoch}c',
      name: name,
      kind: _kind,
      value: r2(value),
      months: months,
      monthly: r2(monthly),
      start: _start,
      shared: _shared,
      pays: widget.chit?.pays,
      liftedOn: widget.chit?.liftedOn,
      received: widget.chit?.received,
    );
    final org = _org.text.trim();
    if (org.isNotEmpty) c.organizer = org;
    final partner = _partner.text.trim();
    if (_shared && partner.isNotEmpty) c.partner = partner;
    final note = _note.text.trim();
    if (note.isNotEmpty) c.note = note;
    // months already paid before using the app → one summary entry
    final earlier = int.tryParse(_earlier.text.trim()) ?? 0;
    if (_isNew && earlier > 0) {
      final n = min(earlier, months);
      final total = r2(c.monthly * n);
      final em = parseNum(_earlierMine.text);
      if (_shared && em != null && (em < 0 || em > total)) {
        return showError(context, 'Your part of the earlier months must be between 0 and ${eur(total)}');
      }
      final mine = !_shared ? total : r2(em ?? total / 2);
      c.pays.add(ChitPay(
        id: '${DateTime.now().microsecondsSinceEpoch}p',
        date: _plusMonths(_start, n - 1),
        total: total,
        mine: mine,
        partner: r2(total - mine),
        count: n,
        note: 'Entered when adding the chitti',
      ));
    }
    Navigator.pop(context, c);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    final sym = curSym();
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Add chitti' : 'Edit chitti'),
        actions: [
          if (!_isNew)
            IconButton(
              tooltip: 'Delete chitti',
              icon: const Icon(Icons.delete_outline),
              onPressed: () async {
                if (await askConfirm(context, 'Delete ${widget.chit!.name} and all its payments?', 'Delete') && context.mounted) {
                  Navigator.pop(context, 'delete');
                }
              },
            ),
          TextButton(onPressed: _save, child: const Text('Save')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          textField(_name, 'Name', hint: 'e.g. 2 Lakh chitti'),
          gap,
          textField(_org, 'Organizer (optional)', hint: 'e.g. Lakshmi Garu'),
          gap,
          dropField('Type', _kind, const {'fixed': 'Fixed (same amount every month)', 'auction': 'Auction (amount changes)'},
              (v) => setState(() => _kind = v)),
          gap,
          textField(_value, 'Chit value ($sym)', number: true, hint: 'e.g. 200000'),
          gap,
          textField(_months, 'Number of months', number: true, hint: 'e.g. 20'),
          gap,
          textField(_monthly, 'Usual monthly installment ($sym)', number: true, hint: 'Empty = value ÷ months'),
          gap,
          dateField(context, 'First month', _start, (v) => setState(() => _start = v ?? _start)),
          gap,
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Shared with another person'),
            value: _shared,
            onChanged: (v) => setState(() => _shared = v),
          ),
          if (_shared) ...[
            textField(_partner, 'Partner name', hint: 'e.g. Ravi'),
            gap,
          ],
          if (_isNew) ...[
            textField(_earlier, 'Months already paid (optional)', number: true, hint: 'e.g. 9: saved as one entry'),
            gap,
            if (_shared) ...[
              textField(_earlierMine, 'My part of those months (${curSym()}, optional)', number: true, hint: 'Empty = half each'),
              gap,
            ],
          ],
          textField(_note, 'Note (optional)'),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: Text(_isNew ? 'Add chitti' : 'Save changes')),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Record one payment
// ---------------------------------------------------------------------------
Future<ChitPay?> askChitPay(BuildContext context, Chit c, ChitPay? existing) {
  final last = c.pays.isNotEmpty ? c.pays.last : null;
  // pre-fill: the entry being edited, else last month (one tap for a repeat month), else the usual installment
  final startTotal = existing?.total ?? (c.kind == 'fixed' || last == null ? c.monthly : last.total);
  final total = TextEditingController(text: numText(startTotal));
  final mine = TextEditingController(text: numText(existing?.mine ?? (last != null && last.count == 1 ? last.mine : (c.shared ? null : startTotal))));
  final partner = TextEditingController(text: numText(existing?.partner ?? (last != null && last.count == 1 ? last.partner : null)));
  final note = TextEditingController(text: existing?.note ?? '');
  var date = existing?.date ?? todayS();
  final partnerName = c.partner ?? 'Partner';
  return showDialog<ChitPay>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) {
        final m = parseNum(mine.text) ?? 0;
        final pt = parseNum(partner.text) ?? 0;
        final sum = r2(m + pt);
        return AlertDialog(
          title: Text(existing == null ? 'Record payment' : 'Edit payment'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (!c.shared)
                TextField(
                  controller: total,
                  autofocus: existing == null && c.kind == 'auction',
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Paid this month (${curSym()})',
                    helperText: c.kind == 'auction' ? 'Auction: enter the actual amount' : null,
                  ),
                )
              else ...[
                TextField(
                  controller: mine,
                  autofocus: existing == null,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: 'I paid (${curSym()})'),
                  onChanged: (_) => setD(() {}),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: partner,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(labelText: '$partnerName paid (${curSym()})'),
                  onChanged: (_) => setD(() {}),
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    sum > 0
                        ? 'Total ${eur(sum)} · you ${_pct(m / sum * 100)} · $partnerName ${_pct(pt / sum * 100)}'
                        : 'Total ${eur(0)}',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              dateField(ctx, 'Date paid', date, (v) => setD(() => date = v ?? date)),
              const SizedBox(height: 12),
              TextField(controller: note, decoration: const InputDecoration(labelText: 'Note (optional)')),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                double tt;
                double mm;
                if (c.shared) {
                  mm = parseNum(mine.text.isEmpty ? '0' : mine.text) ?? -1;
                  final pp = parseNum(partner.text.isEmpty ? '0' : partner.text) ?? -1;
                  if (mm < 0 || pp < 0 || mm + pp <= 0) return;
                  tt = mm + pp;
                } else {
                  tt = parseNum(total.text) ?? 0;
                  if (tt <= 0) return;
                  mm = tt;
                }
                final n = note.text.trim();
                Navigator.pop(
                  ctx,
                  ChitPay(
                    id: existing?.id ?? '${DateTime.now().microsecondsSinceEpoch}p',
                    date: date,
                    total: r2(tt),
                    mine: r2(mm),
                    partner: r2(tt - mm),
                    count: existing?.count ?? 1,
                    note: n.isEmpty ? null : n,
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    ),
  );
}

/// Month you lifted the chitti and the amount received (amount 0 removes it).
Future<(String, double)?> askLift(BuildContext context, Chit c) {
  final amt = TextEditingController(text: c.received != null ? numText(c.received) : '');
  var date = c.liftedOn ?? todayS();
  return showDialog<(String, double)>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setD) => AlertDialog(
        title: const Text('Lifted / received'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: amt,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Amount received (${curSym()})',
              helperText: 'Enter 0 to remove the lift',
            ),
          ),
          const SizedBox(height: 12),
          dateField(ctx, 'Date received', date, (v) => setD(() => date = v ?? date)),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final v = parseNum(amt.text.isEmpty ? '0' : amt.text);
              if (v == null || v < 0) return;
              Navigator.pop(ctx, (date, r2(v)));
            },
            child: const Text('Save'),
          ),
        ],
      ),
    ),
  );
}
