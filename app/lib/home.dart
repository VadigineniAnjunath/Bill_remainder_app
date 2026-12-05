// Home: remaining balance, ring breakdown, and a slider with
// "Next 5 payments" and "This month's payments".

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app.dart';
import 'logic.dart';
import 'models.dart';
import 'payments.dart';
import 'settings.dart';
import 'theme.dart';
import 'ui.dart';

// ---------------------------------------------------------------------------
// Numbers
// ---------------------------------------------------------------------------
class TypeSum {
  TypeSum(this.key);
  final String key;
  int done = 0;
  int total = 0;
  double tot = 0; // whole month for this section
  double paid = 0;
  double get left => max(0.0, tot - paid);
}

class Dash {
  Dash(this.period, this.paid, this.pending, this.spent, this.salary, this.types, this.next, this.comingCount);
  final (String, String) period;
  final double paid; // paid this month (payments + savings moved)
  final double pending; // still to pay until the month ends (overdue included)
  final double spent;
  final double salary;
  final List<TypeSum> types;
  final List<Occ> next; // the next 5 unpaid
  final int comingCount; // unpaid this month
  double get free => salary - paid - pending - spent;
  int get done => types.fold<int>(0, (t, x) => t + x.done);
  int get total => types.fold<int>(0, (t, x) => t + x.total);
}

bool bankOk(String bank, String acc) => bank == 'all' || acc == bank;

Dash buildDash(AppState s, String bank) {
  final cur = currentPeriod();
  final paidEntries = s.paid.where((e) => inPeriod(e.on, cur) && bankOk(bank, e.acc)).toList();
  final saves = <(Bill, SaveLogEntry)>[
    for (final b in s.bills)
      if (bankOk(bank, b.acc))
        for (final e in b.saveLog)
          if (e.k == 'save' && inPeriod(e.on ?? e.d, cur)) (b, e),
  ];
  final paid = paidEntries.fold<double>(0.0, (t, e) => t + e.amt) + saves.fold<double>(0.0, (t, x) => t + x.$2.a);
  final pendingOcc = occurrencesIn(s, '0000-01-01', cur.$2).where((o) => bankOk(bank, o.bill.acc)).toList();
  final pending = pendingOcc.fold<double>(0.0, (t, o) => t + o.amt);
  final spent = s.spends.where((x) => inPeriod(x.date, cur) && bankOk(bank, x.acc)).fold<double>(0.0, (t, x) => t + x.amt);

  final map = <String, TypeSum>{};
  TypeSum t(String k) => map.putIfAbsent(k, () => TypeSum(k));
  for (final e in paidEntries) {
    final x = t(e.type);
    x.done++;
    x.total++;
    x.tot += e.amt;
    x.paid += e.amt;
  }
  for (final v in saves) {
    final x = t(v.$1.type);
    x.tot += v.$2.a;
    x.paid += v.$2.a;
  }
  for (final o in pendingOcc) {
    final x = t(o.bill.type);
    if (!o.saving) x.total++;
    x.tot += o.amt;
  }
  final order = [for (final x in s.sections) x.key];
  final types = map.values.where((x) => x.tot > 0.005 || x.total > 0).toList()
    ..sort((a, b) {
      final ia = order.indexOf(a.key);
      final ib = order.indexOf(b.key);
      return (ia < 0 ? 99 : ia).compareTo(ib < 0 ? 99 : ib);
    });

  final next = occurrencesIn(s, '0000-01-01', iso(todayD().add(const Duration(days: 75))))
      .where((o) => bankOk(bank, o.bill.acc))
      .take(5)
      .toList();
  return Dash(cur, r2(paid), r2(pending), r2(spent), s.salary, types, next, pendingOcc.length);
}

/// "All banks · Commerzbank · N26 · +"
Widget bankChips(AppCtl c, {bool add = false}) => ChipRow(
      items: [('all', 'All banks'), for (final b in c.s.banks) (b.id, b.name)],
      selected: c.bank,
      onSelected: c.setBank,
      extra: add ? [ActionChipBtn('＋', onTap: () => openSettings(c, addBank: true))] : null,
    );

// ---------------------------------------------------------------------------
// The Home tab
// ---------------------------------------------------------------------------
class HomeView extends StatefulWidget {
  const HomeView({super.key, required this.c});
  final AppCtl c;

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  int _slide = 0;

  AppCtl get c => widget.c;

  @override
  Widget build(BuildContext context) {
    final s = c.s;
    final d = buildDash(s, c.bank);
    final month = DateFormat('MMMM').format(parseD(d.period.$2));
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        ScreenTop(
          title: month,
          sub: '${periodRange(d.period)} · salary ${eur(s.salary)}',
          actions: [
            SquareBtn('🎨', tooltip: 'Theme', onTap: () => openThemeSheet(c)),
            SquareBtn('🔔', tooltip: 'Reminders', onTap: () => openBell(c)),
          ],
        ),
        bankChips(c, add: true),
        const SizedBox(height: 12),
        _hero(d),
        _sliderHeader(d),
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (e) {
            final v = e.primaryVelocity ?? 0;
            if (v < -150 && _slide == 0) setState(() => _slide = 1);
            if (v > 150 && _slide == 1) setState(() => _slide = 0);
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            layoutBuilder: (cur, prev) => Stack(alignment: Alignment.topCenter, children: [...prev, if (cur != null) cur]),
            transitionBuilder: (child, anim) {
              final fromRight = (child.key == const ValueKey(1));
              final offset = Tween<Offset>(begin: Offset(fromRight ? 0.25 : -0.25, 0), end: Offset.zero).animate(anim);
              return FadeTransition(opacity: anim, child: SlideTransition(position: offset, child: child));
            },
            child: _slide == 0
                ? KeyedSubtree(key: const ValueKey(0), child: _next5(d))
                : KeyedSubtree(key: const ValueKey(1), child: _thisMonth(d)),
          ),
        ),
      ],
    );
  }

  // ---------------- balance card ----------------
  Widget _hero(Dash d) {
    final b = context.br;
    final s = c.s;
    final one = c.bank != 'all';
    final noSalary = s.salary <= 0;
    final paidPct = (d.paid + d.pending) > 0 ? (d.paid / (d.paid + d.pending) * 100).round() : 0;
    final usedPct = s.salary > 0 ? ((d.paid + d.pending + d.spent) / s.salary * 100).round() : 0;
    final label = one ? '${accName[c.bank] ?? c.bank} · still to pay' : 'Remaining balance';
    final big = one ? eur(d.pending) : (noSalary ? 'Add your salary' : eur(d.free));
    final sub = one
        ? '${eur(d.paid)} paid of ${eur(d.paid + d.pending)}'
        : 'Salary ${eur(s.salary)} → ${accName[s.salaryAcc] ?? s.salaryAcc}';
    final parts = one
        ? [(d.paid, b.paid), (d.pending, b.pend), (d.spent, b.spent)]
        : [(d.paid, b.paid), (d.pending, b.pend), (d.spent, b.spent), (max(0.0, d.free), b.line2)];
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.fromLTRB(18, 18, 14, 18),
      decoration: BoxDecoration(
        gradient: b.hero,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: b.heroBd),
        boxShadow: const [BoxShadow(color: Color(0x40000000), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label.toUpperCase(), style: TextStyle(fontSize: 11, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: b.hmut)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(big,
                  style: tabular.copyWith(
                    fontSize: 36,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: !one && d.free < 0 && !noSalary ? b.bad : b.hfg,
                  )),
            ),
            Text(sub, style: TextStyle(fontSize: 12.5, color: b.hmut)),
            const SizedBox(height: 10),
            Material(
              color: Colors.white.withValues(alpha: 0.09),
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => openSettings(c),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text('✏️ Salary, banks & theme', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: b.hfg)),
                ),
              ),
            ),
          ]),
        ),
        GestureDetector(
          onTap: () => _breakdown(d),
          child: Column(children: [
            Donut(
              parts: parts,
              size: 104,
              stroke: 13,
              center: one ? '$paidPct%' : '$usedPct%',
              sub: one ? 'paid' : 'used',
              centerColor: b.hfg,
              track: Colors.white.withValues(alpha: 0.10),
            ),
            const SizedBox(height: 4),
            Text('tap for details', style: TextStyle(fontSize: 10.5, color: b.hmut)),
          ]),
        ),
      ]),
    );
  }

  void _breakdown(Dash d) {
    final b = context.br;
    final s = c.s;
    final one = c.bank != 'all';
    final rows = one
        ? [('Paid', d.paid, b.paid), ('Still to pay', d.pending, b.pend), ('Spent', d.spent, b.spent)]
        : [('Paid', d.paid, b.paid), ('Pending', d.pending, b.pend), ('Spent', d.spent, b.spent), ('Remaining', d.free, b.line2)];
    final base = one ? max(1.0, d.paid + d.pending + d.spent) : (s.salary > 0 ? s.salary : 1.0);
    final used = one ? (d.paid / max(1.0, d.paid + d.pending) * 100).round() : ((d.paid + d.pending + d.spent) / base * 100).round();
    showSheet<void>(context, (ctx, setS) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        sheetTitle(ctx, one ? (accName[c.bank] ?? c.bank) : 'Where your salary goes',
            one ? 'This month in this bank' : 'Salary ${eur(s.salary)} · ${periodRange(d.period)}'),
        Center(
          child: Donut(
            parts: [for (final r in rows) (max(0.0, r.$2), r.$3)],
            size: 168,
            stroke: 20,
            center: '$used%',
            sub: one ? 'paid' : 'used',
          ),
        ),
        const SizedBox(height: 14),
        for (final r in rows)
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(color: ctx.br.c2, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              Container(width: 12, height: 12, decoration: BoxDecoration(color: r.$3, borderRadius: BorderRadius.circular(4))),
              const SizedBox(width: 10),
              Expanded(child: Text(r.$1, style: const TextStyle(fontWeight: FontWeight.w700))),
              Text(eur(r.$2), style: tabular.copyWith(fontWeight: FontWeight.w800, color: r.$2 < 0 ? ctx.br.bad : null)),
              SizedBox(
                width: 48,
                child: Text('${(r.$2 / base * 100).round()}%', textAlign: TextAlign.right, style: TextStyle(color: ctx.br.mut, fontSize: 12)),
              ),
            ]),
          ),
        btnRow([OutlinedButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))]),
      ]);
    });
  }

  // ---------------- slider ----------------
  Widget _sliderHeader(Dash d) {
    final b = context.br;
    Widget tab(int i, String label) => Material(
          color: _slide == i ? b.c : Colors.transparent,
          shape: const StadiumBorder(),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: () => setState(() => _slide = i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: Text(label, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: _slide == i ? b.fg : b.mut)),
            ),
          ),
        );
    Widget dot(int i) => AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.only(left: 5),
          width: _slide == i ? 18 : 7,
          height: 7,
          decoration: BoxDecoration(color: _slide == i ? b.acc : b.c3, borderRadius: BorderRadius.circular(9)),
        );
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 18, 20, 10),
      child: Row(children: [
        tab(0, '⏳ Next 5'),
        tab(1, '📊 This month'),
        const Spacer(),
        dot(0),
        dot(1),
      ]),
    );
  }

  Widget _footer(String left, VoidCallback onLeft, {String? right, VoidCallback? onRight}) {
    final b = context.br;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Row(children: [
        GestureDetector(onTap: onLeft, child: Text(left, style: TextStyle(fontSize: 11.5, color: b.mut))),
        const Spacer(),
        if (right != null)
          GestureDetector(onTap: onRight, child: Text(right, style: TextStyle(fontSize: 12, color: b.acc, fontWeight: FontWeight.w800))),
      ]),
    );
  }

  Widget _next5(Dash d) {
    final more = max(0, d.comingCount - d.next.length);
    return Column(children: [
      if (d.next.isEmpty)
        const EmptyNote('Nothing left to pay 🎉')
      else
        RowsCard(children: [
          for (final o in d.next)
            PayRow(
              emoji: secEmoji(o.bill.type),
              color: secColor(context, o.bill.type),
              title: o.saving ? 'Save for ${o.bill.name}' : o.bill.name,
              sub: '${accName[o.bill.acc] ?? o.bill.acc} · ${dayMon(o.date)}',
              amount: eur(o.amt),
              tag: whenTag(context, o.date, recharge: o.bill.type == 'rech', remind: o.bill.remind ?? 2),
              onTap: () => showBillSheet(c, o.bill),
            ),
        ]),
      _footer('Swipe for this month ›', () => setState(() => _slide = 1),
          right: more > 0 ? '+$more more ›' : 'All ›', onRight: () => c.goPayments()),
    ]);
  }

  Widget _thisMonth(Dash d) {
    final b = context.br;
    if (d.types.isEmpty) {
      return Column(children: [
        const EmptyNote('No payments this month yet. Add them in Payments.'),
        _footer('‹ Next 5', () => setState(() => _slide = 0)),
      ]);
    }
    return Column(children: [
      BoxCard(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [
            Donut(
              parts: [for (final t in d.types) (t.tot, secColor(context, t.key))],
              size: 132,
              stroke: 18,
              gap: 0.06,
              center: '${d.done}/${d.total}',
              sub: 'paid',
            ),
            const SizedBox(width: 18),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Still to pay', style: TextStyle(fontSize: 11.5, color: b.mut, fontWeight: FontWeight.w600)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(eur(d.pending), style: tabular.copyWith(fontSize: 21, fontWeight: FontWeight.w800, color: b.pend)),
                ),
                const SizedBox(height: 10),
                Text('Paid', style: TextStyle(fontSize: 11.5, color: b.mut, fontWeight: FontWeight.w600)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(eur(d.paid), style: tabular.copyWith(fontSize: 21, fontWeight: FontWeight.w800, color: b.paid)),
                ),
              ]),
            ),
          ]),
          const SizedBox(height: 10),
          for (final t in d.types) _typeRow(t),
        ]),
      ),
      _footer('‹ Next 5', () => setState(() => _slide = 0), right: '${d.done} of ${d.total} done'),
    ]);
  }

  Widget _typeRow(TypeSum t) {
    final b = context.br;
    final col = secColor(context, t.key);
    final ok = t.left < 0.01;
    return InkWell(
      onTap: () => c.goPayments(type: t.key),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: Border(top: BorderSide(color: b.line))),
        child: Row(children: [
          IconTile(secEmoji(t.key), color: col, size: 36),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(typeLabel[t.key] ?? t.key,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                ),
                const SizedBox(width: 6),
                Text('${t.done}/${t.total}', style: TextStyle(color: b.mut, fontSize: 11.5, fontWeight: FontWeight.w600)),
              ]),
              const SizedBox(height: 6),
              ProgressBar(value: t.tot > 0 ? t.paid / t.tot : 0, color: col, height: 6),
            ]),
          ),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(ok ? '✓ done' : eur(t.left), style: tabular.copyWith(fontWeight: FontWeight.w800, color: ok ? b.paid : null)),
            Text(ok ? eur(t.tot) : 'left of ${eur(t.tot)}', style: TextStyle(fontSize: 10.5, color: b.mut)),
          ]),
        ]),
      ),
    );
  }
}
