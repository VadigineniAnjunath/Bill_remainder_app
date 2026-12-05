// More: Wishlist (best month to buy) · Summary (month by month) · Debts (who owes whom).

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app.dart';
import 'forms.dart';
import 'logic.dart';
import 'models.dart';
import 'report.dart';
import 'settings.dart';
import 'theme.dart';
import 'ui.dart';

const personColors = [Color(0xFF7AA2FF), Color(0xFFF472B6), Color(0xFFFBBF24), Color(0xFF34D399), Color(0xFF22D3EE), Color(0xFFA78BFA), Color(0xFFFB923C)];

String _mon(String ym) => DateFormat('MMM').format(DateTime.parse('$ym-01'));
String _monYY(String ym) => DateFormat('MMM yy').format(DateTime.parse('$ym-01'));

class MoreView extends StatefulWidget {
  const MoreView({super.key, required this.c, required this.view, required this.onView});
  final AppCtl c;
  final String view; // wish | summary | debts
  final ValueChanged<String> onView;

  @override
  State<MoreView> createState() => _MoreViewState();
}

class _MoreViewState extends State<MoreView> {
  int _month = 0; // selected month in Summary

  AppCtl get c => widget.c;

  Future<void> _excel() async {
    try {
      await shareReport(c.s);
    } catch (e) {
      c.toast("Couldn't create the report: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    final title = switch (widget.view) { 'summary' => 'Summary', 'debts' => 'Debts', _ => 'Wishlist' };
    final sub = switch (widget.view) {
      'summary' => 'Month by month · day ${c.s.cycleDay} to day ${c.s.cycleDay - 1 == 0 ? 31 : c.s.cycleDay - 1}',
      'debts' => 'Who owes whom',
      _ => 'Best month to buy, from your free money',
    };
    final body = switch (widget.view) { 'summary' => _summary(context), 'debts' => _debts(context), _ => _wish(context) };
    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        ScreenTop(title: title, sub: sub, actions: [
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1F6F43),
                foregroundColor: const Color(0xFFEAFFF2),
                minimumSize: const Size(44, 44),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              onPressed: _excel,
              child: const Text('⬇ Excel'),
            ),
          ),
          SquareBtn('🎨', tooltip: 'Theme', onTap: () => openThemeSheet(c)),
        ]),
        Seg(
          items: const [('wish', '🎁 Wishlist'), ('summary', '📊 Summary'), ('debts', '🤝 Debts')],
          selected: widget.view,
          onSelected: widget.onView,
        ),
        ...body,
        if (widget.view != 'debts')
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              widget.view == 'wish'
                  ? 'Suggestions only. They use your payments for the next 12 months, your usual spending and savings, and always keep the buffer.'
                  : 'Each month runs from your salary day. Insurance and other set-aside items count the monthly saving. Debts are not included.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: b.mut),
            ),
          ),
      ],
    );
  }

  // =========================================================================
  // Wishlist
  // =========================================================================
  Future<void> _addWish() async {
    final w = await Navigator.push<WishItem>(context, MaterialPageRoute(builder: (_) => const WishForm()));
    if (w == null) return;
    await c.change(() {
      c.s.wishes.add(w);
      return '${w.emoji ?? '🎁'} ${w.name} added';
    });
  }

  Future<void> _editWish(WishItem w) async {
    final nw = await Navigator.push<WishItem>(context, MaterialPageRoute(builder: (_) => WishForm(wish: w)));
    if (nw == null) return;
    await c.change(() {
      final i = c.s.wishes.indexOf(w);
      if (i < 0) return null;
      c.s.wishes[i] = nw;
      return '${nw.name} updated';
    });
  }

  Future<void> _boughtWish(WishItem w) async {
    final s = c.s;
    final emi = w.mode == 'emi' && (w.emiAmt ?? 0) > 0 && (w.emiMonths ?? 0) > 0;
    final msg = emi
        ? 'Bought ${w.name} on EMI? It becomes an EMI in Payments: ${eur(w.emiAmt!)} × ${w.emiMonths} months, first payment in one month.'
        : 'Bought ${w.name}? ${eur(w.price)} is added to this month\'s spending and taken from your savings.';
    if (!await askConfirm(context, msg, 'Bought ✓')) return;
    await c.change(() {
      s.wishes.remove(w);
      if (emi) {
        s.bills.add(Bill(
          id: '${DateTime.now().microsecondsSinceEpoch}',
          name: w.name,
          type: 'emi',
          amt: w.emiAmt!,
          date: advance(todayS(), 'monthly'),
          rep: 'monthly',
          acc: s.salaryAcc,
          owed: r2(w.emiAmt! * w.emiMonths!),
          orig: r2(w.emiAmt! * w.emiMonths!),
          note: w.note,
        ));
        return '${w.name} added as EMI 🎉';
      }
      s.spends.add(Spend(
        id: '${DateTime.now().microsecondsSinceEpoch}s',
        date: todayS(),
        amt: w.price,
        cat: 'shop',
        acc: s.salaryAcc,
        note: w.name,
      ));
      s.wishSavings = r2(max(0.0, s.wishSavings - w.price));
      return '${w.emoji ?? '🎁'} ${w.name} bought. Enjoy!';
    });
  }

  Future<void> _wishSettings() async {
    final r = await askWishSettings(context, c.s.wishSavings, c.s.wishBuffer);
    if (r == null) return;
    await c.change(() {
      c.s.wishSavings = r.$1;
      c.s.wishBuffer = r.$2;
      return 'Saved';
    });
  }

  void _wishSheet(WishPlan p) {
    final w = p.w;
    showSheet<void>(context, (ctx, setS) {
      final b = ctx.br;
      final ok = p.index != null;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          IconTile(w.emoji ?? '🎁', color: b.acc, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(w.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text(w.prio == 'must' ? '⭐ Must have' : 'Nice to have', style: TextStyle(color: b.mut, fontSize: 12.5)),
            ]),
          ),
          Text(eur(w.price), style: tabular.copyWith(fontSize: 18, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: ok ? b.goodBg : b.c2, borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${ok ? '🗓 ' : '⏳ '}${p.text}', style: TextStyle(fontWeight: FontWeight.w800, color: ok ? b.paid : b.fg)),
            const SizedBox(height: 4),
            Text(p.detail, style: TextStyle(fontSize: 12.5, color: b.mut)),
          ]),
        ),
        KV('How', w.mode == 'emi' ? 'EMI ${eur(w.emiAmt ?? 0)} × ${w.emiMonths}' : 'Pay at once'),
        if (w.note != null) KV('Note', w.note!),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            _boughtWish(w);
          },
          child: const Text('✓ Bought'),
        ),
        btnRow([
          OutlinedButton(
            onPressed: () {
              Navigator.pop(ctx);
              _editWish(w);
            },
            child: const Text('✏️ Edit'),
          ),
          OutlinedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final i = c.s.wishes.indexOf(w);
              await c.change(() {
                c.s.wishes.remove(w);
                return '${w.name} removed';
              }, undo: () {
                if (!c.s.wishes.contains(w)) c.s.wishes.insert(min(max(0, i), c.s.wishes.length), w);
              });
            },
            child: Text('🗑 Remove', style: TextStyle(color: b.bad)),
          ),
        ]),
      ]);
    });
  }

  List<Widget> _wish(BuildContext context) {
    final b = context.br;
    final s = c.s;
    final rows = summaryRows(s);
    final free = freeByMonth(s, rows);
    final plans = planWishes(s);
    final mx = free.fold<double>(1.0, (m, v) => max(m, v.abs()));
    final marks = <int, List<String>>{};
    for (final p in plans) {
      if (p.index != null) marks.putIfAbsent(p.index!, () => []).add(p.w.emoji ?? '🎁');
    }
    return [
      BoxCard(
        margin: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('Spare money per month', style: TextStyle(fontWeight: FontWeight.w800))),
            Material(
              color: b.accBg,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: _wishSettings,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: Text('⚙️ ${eur0(s.wishBuffer)} kept', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: b.acc)),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 30),
          SizedBox(
            height: 120,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (var i = 0; i < free.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2.5),
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      if (marks[i] != null)
                        FittedBox(fit: BoxFit.scaleDown, child: Text(marks[i]!.join(), style: const TextStyle(fontSize: 15))),
                      const SizedBox(height: 2),
                      Container(
                        height: max(4.0, free[i].abs() / mx * 86),
                        decoration: BoxDecoration(
                          color: free[i] < 0 ? b.bad : (i == 0 ? b.paid.withValues(alpha: 0.55) : b.paid),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(2)),
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(fit: BoxFit.scaleDown, child: Text(_mon(rows[i].month), style: TextStyle(fontSize: 9.5, color: b.mut))),
                    ]),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 8),
          Text(
            'Salary − payments − usual spending (${eur0(avgSpending(s))}). Bars grow when EMIs end. Emoji = when a wish fits. Savings now ${eur0(s.wishSavings)}.',
            style: TextStyle(fontSize: 11.5, color: b.mut),
          ),
        ]),
      ),
      GroupTitle('🎁 Wishes', count: s.wishes.length, trailing: eur(s.wishes.fold<double>(0.0, (t, w) => t + w.price))),
      if (plans.isEmpty)
        EmptyNote('Nothing on your wishlist yet. Tap ＋ Add wish. The app suggests the best month.')
      else
        for (final p in plans) _wishTile(context, p),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: OutlinedButton(onPressed: _addWish, child: const Text('＋ Add wish')),
      ),
    ];
  }

  Widget _wishTile(BuildContext context, WishPlan p) {
    final b = context.br;
    final w = p.w;
    final ok = p.index != null;
    final soon = ok && p.index! <= 1;
    final rows = summaryRows(c.s);
    final label = !ok ? '⏳ Not within 12 months' : (p.index == 0 ? '✓ Can buy now' : '🗓 Best: ${_monYY(rows[p.index!].month)}');
    return BoxCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      onTap: () => _wishSheet(p),
      child: Row(children: [
        Container(
          width: 46,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: b.c2, borderRadius: BorderRadius.circular(14)),
          child: Text(w.emoji ?? '🎁', style: const TextStyle(fontSize: 22)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(w.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
            Text('${w.prio == 'must' ? '⭐ Must have' : 'Nice to have'}${w.mode == 'emi' ? ' · EMI ${eur0(w.emiAmt ?? 0)} × ${w.emiMonths}' : ''}',
                style: TextStyle(fontSize: 11.5, color: b.mut)),
            const SizedBox(height: 4),
            Tag(label, color: !ok ? b.mut : (soon ? b.paid : b.acc), bg: !ok ? b.c3 : null),
          ]),
        ),
        Text(eur(w.price), style: tabular.copyWith(fontWeight: FontWeight.w800)),
      ]),
    );
  }

  // =========================================================================
  // Summary
  // =========================================================================
  List<Widget> _summary(BuildContext context) {
    final b = context.br;
    final s = c.s;
    final rows = summaryRows(s);
    if (rows.isEmpty) return [const EmptyNote('No data yet.')];
    final sel = rows[min(_month, rows.length - 1)];
    final sal = s.salary;
    final maxOut = rows.fold<double>(sal > 0 ? sal : 1.0, (m, r) => max(m, r.out));
    final keys = <String>[
      for (final x in s.sections) x.key,
      for (final r in rows)
        for (final k in r.by.keys)
          if (!s.sections.any((x) => x.key == k)) k,
    ].toSet().toList();
    final freeFirst = sal - rows.first.out;
    final freeLast = sal - rows.last.out;

    // EMI / chitti finish line
    final finish = <(String, int, double)>[]; // name, months until the last payment (1 = this month), amount
    final curKey = rows.first.month;
    int monthsTo(String day) {
      final a = DateTime.parse('$curKey-01');
      final k = periodKey(day);
      final d = DateTime.parse('$k-01');
      return (d.year - a.year) * 12 + d.month - a.month + 1;
    }

    for (final x in s.bills) {
      if (isLoan(x)) finish.add((x.name, max(1, monthsTo(emiEnd(x))), x.amt));
      if (isChit(x)) finish.add((x.name, max(1, monthsTo(chitEnd(x))), x.amt));
    }
    finish.sort((a, b) => a.$2.compareTo(b.$2));
    final transfers = transferLines(s);

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Row(children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: b.goodBg, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Free after payments · ${_mon(rows.first.month)}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: b.paid)),
                FittedBox(fit: BoxFit.scaleDown, child: Text(eur(freeFirst), style: tabular.copyWith(fontSize: 21, fontWeight: FontWeight.w800))),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: b.accBg, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Free by ${_monYY(rows.last.month)}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: b.acc)),
                FittedBox(fit: BoxFit.scaleDown, child: Text(eur(freeLast), style: tabular.copyWith(fontSize: 21, fontWeight: FontWeight.w800))),
                if (freeLast - freeFirst > 0.5)
                  Text('▲ +${eur0(freeLast - freeFirst)} / month', style: TextStyle(fontSize: 11, color: b.paid, fontWeight: FontWeight.w800)),
              ]),
            ),
          ),
        ]),
      ),
      BoxCard(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text.rich(TextSpan(children: [
            const TextSpan(text: 'Payments vs salary', style: TextStyle(fontWeight: FontWeight.w800)),
            TextSpan(text: '  · tap a month', style: TextStyle(fontSize: 11.5, color: b.mut)),
          ])),
          const SizedBox(height: 22),
          SizedBox(
            height: 170,
            child: LayoutBuilder(builder: (ctx, box) {
              final h = box.maxHeight - 18;
              return Stack(children: [
                if (sal > 0)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: h - sal / maxOut * h,
                    child: Row(children: [
                      Expanded(child: Container(height: 1.5, color: b.mut.withValues(alpha: 0.6))),
                    ]),
                  ),
                if (sal > 0)
                  Positioned(
                    right: 0,
                    top: max(0.0, h - sal / maxOut * h - 16),
                    child: Text('salary ${eur0(sal)}', style: TextStyle(fontSize: 9.5, color: b.mut)),
                  ),
                Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (var i = 0; i < rows.length; i++)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setState(() => _month = i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 2),
                          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                            Container(
                              height: max(4.0, rows[i].out / maxOut * h),
                              decoration: BoxDecoration(
                                borderRadius: const BorderRadius.vertical(top: Radius.circular(6), bottom: Radius.circular(2)),
                                border: i == _month ? Border.all(color: b.fg, width: 2) : null,
                              ),
                              clipBehavior: Clip.antiAlias,
                              child: Column(verticalDirection: VerticalDirection.up, children: [
                                for (final k in keys)
                                  if ((rows[i].by[k] ?? 0) > 0.005)
                                    Expanded(flex: max(1, ((rows[i].by[k] ?? 0) * 100).round()), child: Container(color: secColor(ctx, k))),
                              ]),
                            ),
                            const SizedBox(height: 4),
                            SizedBox(
                              height: 14,
                              child: FittedBox(
                                child: Text(_mon(rows[i].month),
                                    style: TextStyle(fontSize: 9.5, color: i == _month ? b.fg : b.mut, fontWeight: i == _month ? FontWeight.w800 : FontWeight.w500)),
                              ),
                            ),
                          ]),
                        ),
                      ),
                    ),
                ]),
              ]);
            }),
          ),
          const SizedBox(height: 8),
          Wrap(spacing: 10, runSpacing: 4, children: [
            for (final k in keys)
              if (rows.any((r) => (r.by[k] ?? 0) > 0.005))
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: secColor(context, k), shape: BoxShape.circle)),
                  const SizedBox(width: 4),
                  Text(typeLabel[k] ?? k, style: TextStyle(fontSize: 10.5, color: b.mut)),
                ]),
          ]),
        ]),
      ),
      BoxCard(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Donut(
              parts: [for (final k in keys) ((sel.by[k] ?? 0), secColor(context, k))],
              size: 100,
              stroke: 13,
              center: sal > 0 ? '${(sel.out / sal * 100).round()}%' : eur0(sel.out),
              sub: sal > 0 ? 'used' : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${DateFormat('MMMM yyyy').format(DateTime.parse('${sel.month}-01'))} · ${sel.range}',
                    style: TextStyle(fontSize: 11, color: b.mut, fontWeight: FontWeight.w700)),
                if (sal > 0)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text.rich(TextSpan(children: [
                      TextSpan(text: eur(sal - sel.out), style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800, color: sal - sel.out < 0 ? b.bad : b.paid)),
                      TextSpan(text: '  free', style: TextStyle(fontSize: 12, color: b.mut)),
                    ])),
                  ),
                Text('${eur(sel.out)} payments', style: TextStyle(fontSize: 12, color: b.mut)),
              ]),
            ),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 10, alignment: WrapAlignment.spaceAround, children: [
            for (final k in keys)
              if ((sel.by[k] ?? 0) > 0.005)
                SizedBox(
                  width: 72,
                  child: Column(children: [
                    Text(secEmoji(k), style: const TextStyle(fontSize: 18)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(eur(sel.by[k]!), style: tabular.copyWith(fontSize: 11.5, fontWeight: FontWeight.w800, color: secColor(context, k))),
                    ),
                  ]),
                ),
          ]),
          for (final e in sel.ends)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(color: b.goodBg, borderRadius: BorderRadius.circular(12)),
              child: Text('🎉 $e', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
            ),
        ]),
      ),
      if (finish.isNotEmpty)
        BoxCard(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('🏁 EMI finish line', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Row(children: [
              const SizedBox(width: 96),
              Expanded(
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  for (final i in [0, 3, 6, 9, 11]) Text(_mon(rows[min(i, rows.length - 1)].month), style: TextStyle(fontSize: 9.5, color: b.mut)),
                ]),
              ),
            ]),
            for (final f in finish)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(children: [
                  SizedBox(
                    width: 96,
                    child: Text(f.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700)),
                  ),
                  Expanded(
                    child: LayoutBuilder(builder: (ctx, box) {
                      final frac = min(f.$2, 12) / 12;
                      final end = f.$2 > rows.length ? 'after ${_monYY(rows.last.month)}' : _monYY(rows[f.$2 - 1].month);
                      final label = '$end · +${eur0(f.$3)}';
                      final inside = frac > 0.55;
                      return SizedBox(
                        height: 20,
                        child: Stack(children: [
                          Positioned.fill(child: Container(decoration: BoxDecoration(color: b.c2, borderRadius: BorderRadius.circular(6)))),
                          Positioned(
                            left: 0,
                            top: 0,
                            bottom: 0,
                            width: box.maxWidth * frac,
                            child: Container(decoration: BoxDecoration(color: secColor(ctx, 'emi'), borderRadius: BorderRadius.circular(6))),
                          ),
                          Positioned(
                            left: inside ? null : box.maxWidth * frac + 6,
                            right: inside ? box.maxWidth * (1 - frac) + 6 : null,
                            top: 2,
                            child: Text(label,
                                style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w800, color: inside ? const Color(0xFF0D1117) : b.fg)),
                          ),
                        ]),
                      );
                    }),
                  ),
                ]),
              ),
            const SizedBox(height: 6),
            Text('Each bar ends in the month of the last payment. After that, the money is yours again.', style: TextStyle(fontSize: 11.5, color: b.mut)),
          ]),
        ),
      if (transfers.isNotEmpty)
        BoxCard(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('🏦 Moving money', style: TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            for (final l in transfers) Padding(padding: const EdgeInsets.only(top: 6), child: Text('• $l', style: const TextStyle(fontSize: 12.5))),
          ]),
        ),
    ];
  }

  // =========================================================================
  // Debts
  // =========================================================================
  Future<void> _addDebt() async {
    final d = await Navigator.push<Debt>(context, MaterialPageRoute(builder: (_) => const DebtForm()));
    if (d == null) return;
    await c.change(() {
      c.s.debts.add(d);
      return '${d.name} added';
    });
  }

  void _debtSheet(Debt d, Color col) {
    final amt = TextEditingController();
    showSheet<void>(context, (ctx, setS) {
      final b = ctx.br;
      final total = d.total;
      final back = max(0.0, total - d.amt);
      final owe = d.dir == 'owe';
      final settled = d.amt <= 0.005;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Avatar(d.name, color: col, size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(d.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              Text('${owe ? 'You owe' : 'Owes you'}${d.due != null ? ' · due ${fmtDate(d.due!)}' : ''}', style: TextStyle(color: b.mut, fontSize: 12.5)),
            ]),
          ),
        ]),
        const SizedBox(height: 14),
        Row(children: [
          Donut(
            parts: [(back, b.paid), (d.amt, owe ? b.bad : b.pend)],
            size: 88,
            stroke: 11,
            center: '${total > 0 ? (back / total * 100).round() : 0}%',
            sub: 'back',
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(settled ? '✓ Settled' : eur(d.amt), style: tabular.copyWith(fontSize: 28, fontWeight: FontWeight.w800, color: settled ? b.paid : null)),
              Text('left of ${eur(total)}', style: TextStyle(color: b.mut, fontSize: 12.5)),
            ]),
          ),
        ]),
        if (d.note != null) KV('Note', d.note!),
        for (final p in d.pays.reversed) KV(fmtDate(p.date), '${eur(p.amt)} back', color: b.paid),
        if (!settled) ...[
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: amt,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Paid back now (${curSym()})'),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () async {
                final v = parseNum(amt.text);
                if (v == null || v <= 0) {
                  c.toast('Type an amount');
                  return;
                }
                final pay = r2(min(v, d.amt));
                await c.change(() {
                  d.pays.add(DebtPay(date: todayS(), amt: pay));
                  d.amt = r2(d.amt - pay);
                  return d.amt <= 0.005 ? '${d.name} settled 🎉' : '${eur(pay)} recorded · ${eur(d.amt)} left';
                });
                amt.clear();
                setS(() {});
              },
              child: const Text('＋ Record'),
            ),
          ]),
        ],
        const SizedBox(height: 10),
        if (!settled)
          FilledButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final left = d.amt;
              await c.change(() {
                d.pays.add(DebtPay(date: todayS(), amt: left));
                d.amt = 0;
                return '${d.name} settled 🎉';
              }, undo: () {
                if (d.pays.isNotEmpty) d.pays.removeLast();
                d.amt = left;
              });
            },
            child: const Text('✓ Settle all'),
          ),
        btnRow([
          OutlinedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final nd = await Navigator.push<Debt>(context, MaterialPageRoute(builder: (_) => DebtForm(debt: d)));
              if (nd == null) return;
              await c.change(() {
                final i = c.s.debts.indexOf(d);
                if (i < 0) return null;
                c.s.debts[i] = nd;
                return '${nd.name} updated';
              });
            },
            child: const Text('✏️ Edit'),
          ),
          OutlinedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final i = c.s.debts.indexOf(d);
              await c.change(() {
                c.s.debts.remove(d);
                return '${d.name} deleted';
              }, undo: () {
                if (!c.s.debts.contains(d)) c.s.debts.insert(min(max(0, i), c.s.debts.length), d);
              });
            },
            child: Text('🗑 Delete', style: TextStyle(color: b.bad)),
          ),
        ]),
      ]);
    });
  }

  List<Widget> _debts(BuildContext context) {
    final b = context.br;
    final s = c.s;
    final owe = s.debts.where((d) => d.dir == 'owe').toList();
    final owed = s.debts.where((d) => d.dir == 'owed').toList();
    final to = owe.fold<double>(0.0, (t, d) => t + d.amt);
    final tf = owed.fold<double>(0.0, (t, d) => t + d.amt);
    final net = tf - to;

    Widget tile(Debt d) {
      final i = s.debts.indexOf(d);
      final col = personColors[max(0, i) % personColors.length];
      final total = d.total;
      final back = max(0.0, total - d.amt);
      final settled = d.amt <= 0.005;
      return BoxCard(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        onTap: () => _debtSheet(d, col),
        child: Opacity(
          opacity: settled ? 0.55 : 1,
          child: Row(children: [
            Avatar(d.name, color: col),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(d.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                Text([if (d.note != null) d.note!, if (d.due != null) 'due ${dayMon(d.due!)}'].join(' · '),
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: b.mut)),
                const SizedBox(height: 6),
                ProgressBar(value: total > 0 ? back / total : 0, color: b.paid),
                const SizedBox(height: 3),
                Text(settled ? '✓ settled' : '${eur(back)} back of ${eur(total)}', style: TextStyle(fontSize: 11, color: b.mut)),
              ]),
            ),
            const SizedBox(width: 10),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(eur(d.amt),
                  style: tabular.copyWith(fontWeight: FontWeight.w800, color: settled ? b.mut : (d.dir == 'owe' ? b.bad : b.paid))),
              Text('left', style: TextStyle(fontSize: 10.5, color: b.mut)),
            ]),
          ]),
        ),
      );
    }

    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
        child: Row(children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: b.badBg, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('You owe', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: b.bad)),
                FittedBox(fit: BoxFit.scaleDown, child: Text(eur(to), style: tabular.copyWith(fontSize: 22, fontWeight: FontWeight.w800))),
              ]),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: b.goodBg, borderRadius: BorderRadius.circular(18)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Owed to you', style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: b.paid)),
                FittedBox(fit: BoxFit.scaleDown, child: Text(eur(tf), style: tabular.copyWith(fontSize: 22, fontWeight: FontWeight.w800))),
              ]),
            ),
          ),
        ]),
      ),
      if (to + tf > 0)
        BoxCard(
          margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Column(children: [
            SplitBar(parts: [(to, b.bad), (tf, b.paid)], height: 14),
            const SizedBox(height: 8),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: net >= 0 ? 'Overall you get back ' : 'Overall you owe '),
                TextSpan(text: eur(net.abs()), style: TextStyle(fontWeight: FontWeight.w800, color: net >= 0 ? b.paid : b.bad)),
              ]),
              style: const TextStyle(fontSize: 12.5),
            ),
          ]),
        ),
      if (owe.isNotEmpty) ...[
        GroupTitle('↗ You owe', count: owe.length, trailing: eur(to)),
        for (final d in owe) tile(d),
      ],
      if (owed.isNotEmpty) ...[
        GroupTitle('↙ Owed to you', count: owed.length, trailing: eur(tf)),
        for (final d in owed) tile(d),
      ],
      if (s.debts.isEmpty) ...[const SizedBox(height: 12), const EmptyNote('No debts. Nice! 🎉')],
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: OutlinedButton(onPressed: _addDebt, child: const Text('＋ Add debt')),
      ),
    ];
  }
}
