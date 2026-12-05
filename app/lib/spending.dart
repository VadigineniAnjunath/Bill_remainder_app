// Spending: this month by category (ring + bars), against your usual month, and a list by day.

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'app.dart';
import 'forms.dart';
import 'home.dart';
import 'logic.dart';
import 'models.dart';
import 'settings.dart';
import 'theme.dart';
import 'ui.dart';

const spendColors = {
  'food': Color(0xFF34D399),
  'eat': Color(0xFFFB923C),
  'shop': Color(0xFFF472B6),
  'travel': Color(0xFF38BDF8),
  'fun': Color(0xFFA78BFA),
  'family': Color(0xFFFACC15),
  'health': Color(0xFFF87171),
  'home': Color(0xFF2DD4BF),
  'other': Color(0xFF94A3B8),
};

String catEmoji(String k) => (spendCats[k] ?? '📦 Other').split(' ').first;
String catName(String k) => (spendCats[k] ?? '📦 Other').split(' ').skip(1).join(' ');
Color catColor(String k) => spendColors[k] ?? const Color(0xFF94A3B8);

Future<void> addSpend(AppCtl c) async {
  final x = await Navigator.push<Object>(c.context, MaterialPageRoute(builder: (_) => const SpendForm()));
  if (x is! Spend) return;
  await c.change(() {
    c.s.spends.add(x);
    return '${catEmoji(x.cat)} ${eur(x.amt)} saved';
  }, undo: () => c.s.spends.remove(x));
}

Future<void> editSpend(AppCtl c, Spend x) async {
  final res = await Navigator.push<Object>(c.context, MaterialPageRoute(builder: (_) => SpendForm(spend: x)));
  if (res == null) return;
  if (res == 'delete') {
    final i = c.s.spends.indexOf(x);
    await c.change(() {
      c.s.spends.remove(x);
      return 'Spending deleted';
    }, undo: () {
      if (!c.s.spends.contains(x)) c.s.spends.insert(min(max(0, i), c.s.spends.length), x);
    });
    return;
  }
  if (res is! Spend) return;
  await c.change(() {
    final i = c.s.spends.indexOf(x);
    if (i < 0) return null;
    c.s.spends[i] = res;
    return 'Spending updated';
  });
}

class SpendingView extends StatelessWidget {
  const SpendingView({super.key, required this.c});
  final AppCtl c;

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    final s = c.s;
    final cur = currentPeriod();
    final list = s.spends.where((x) => inPeriod(x.date, cur) && bankOk(c.bank, x.acc)).toList()..sort((a, b) => b.date.compareTo(a.date));
    final total = list.fold<double>(0.0, (t, x) => t + x.amt);
    final byCat = <String, (int, double)>{};
    for (final x in list) {
      final v = byCat[x.cat] ?? (0, 0.0);
      byCat[x.cat] = (v.$1 + 1, v.$2 + x.amt);
    }
    final cats = byCat.entries.toList()..sort((a, b) => b.value.$2.compareTo(a.value.$2));
    final maxCat = cats.isEmpty ? 1.0 : cats.first.value.$2;
    final hasPast = s.spends.any((x) => x.date.compareTo(cur.$1) < 0);
    final usual = hasPast ? avgSpending(s) : 0.0;
    final pace = usual > 0 ? total / usual : 0.0;
    final dayNo = parseD(todayS()).difference(parseD(cur.$1)).inDays + 1;
    final days = parseD(cur.$2).difference(parseD(cur.$1)).inDays + 1;

    // last months
    final months = <(String, double)>[];
    var p = cur;
    for (var i = 0; i < 6; i++) {
      final pp = p;
      final v = s.spends.where((x) => inPeriod(x.date, pp) && bankOk(c.bank, x.acc)).fold<double>(0.0, (t, x) => t + x.amt);
      months.insert(0, (DateFormat('MMM').format(parseD(pp.$2)), v));
      p = periodOf(iso(parseD(pp.$1).subtract(const Duration(days: 1))));
    }
    final maxM = months.fold<double>(1.0, (m, e) => max(m, e.$2));
    final showMonths = months.where((e) => e.$2 > 0).length > 1;

    final byDay = <String, List<Spend>>{};
    for (final x in list) {
      byDay.putIfAbsent(x.date, () => []).add(x);
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        ScreenTop(
          title: 'Spending',
          sub: '${periodRange(cur)} · day $dayNo of $days',
          actions: [
            SquareBtn('🎨', tooltip: 'Theme', onTap: () => openThemeSheet(c)),
            SquareBtn('🔔', tooltip: 'Reminders', onTap: () => openBell(c)),
          ],
        ),
        bankChips(c),
        const SizedBox(height: 12),
        BoxCard(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Row(children: [
              Donut(
                parts: cats.isEmpty ? [(1.0, b.c3)] : [for (final e in cats) (e.value.$2, catColor(e.key))],
                size: 108,
                stroke: 14,
                center: eur0(total),
                sub: 'spent',
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('SPENT THIS MONTH', style: TextStyle(fontSize: 10.5, letterSpacing: 0.8, fontWeight: FontWeight.w800, color: b.mut)),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(eur(total), style: tabular.copyWith(fontSize: 27, fontWeight: FontWeight.w800, color: b.spent)),
                  ),
                  const SizedBox(height: 6),
                  if (usual > 0) ...[
                    ProgressBar(value: pace, color: pace > 1 ? b.bad : b.spent, height: 9),
                    const SizedBox(height: 4),
                    Text('${pace > 1 ? '⚠️ over' : 'of'} your usual ${eur(usual)} / month', style: TextStyle(fontSize: 11.5, color: b.mut)),
                  ] else
                    Text('Your usual month shows after your first month.', style: TextStyle(fontSize: 11.5, color: b.mut)),
                ]),
              ),
            ]),
            if (cats.isNotEmpty) const SizedBox(height: 8),
            for (final e in cats)
              Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                decoration: BoxDecoration(border: Border(top: BorderSide(color: b.line))),
                child: Row(children: [
                  IconTile(catEmoji(e.key), color: catColor(e.key), size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${catName(e.key)}  ${e.value.$1}×', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      const SizedBox(height: 5),
                      ProgressBar(value: e.value.$2 / maxCat, color: catColor(e.key)),
                    ]),
                  ),
                  const SizedBox(width: 12),
                  Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(eur(e.value.$2), style: tabular.copyWith(fontWeight: FontWeight.w800)),
                    Text('${total > 0 ? (e.value.$2 / total * 100).round() : 0}%', style: TextStyle(fontSize: 10.5, color: b.mut)),
                  ]),
                ]),
              ),
          ]),
        ),
        if (showMonths) ...[
          const GroupTitle('📆 Last months'),
          BoxCard(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: SizedBox(
              height: 120,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                for (var i = 0; i < months.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(months[i].$2 > 0 ? eur0(months[i].$2) : '', style: TextStyle(fontSize: 10, color: b.mut, fontWeight: FontWeight.w700)),
                        ),
                        const SizedBox(height: 3),
                        Container(
                          height: max(4.0, months[i].$2 / maxM * 72),
                          decoration: BoxDecoration(
                            color: i == months.length - 1 ? b.spent : b.spent.withValues(alpha: 0.45),
                            borderRadius: const BorderRadius.vertical(top: Radius.circular(7), bottom: Radius.circular(3)),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(months[i].$1, style: TextStyle(fontSize: 10.5, color: b.mut)),
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
        ],
        if (list.isEmpty) ...[
          const SizedBox(height: 12),
          const EmptyNote('No spending yet this month. Tap ＋ Add spending.'),
        ],
        for (final day in byDay.keys) ...[
          GroupTitle(
            '${day == todayS() ? 'Today · ' : ''}${dayMon(day)}',
            trailing: eur(byDay[day]!.fold<double>(0.0, (t, x) => t + x.amt)),
          ),
          RowsCard(children: [
            for (final x in byDay[day]!)
              PayRow(
                emoji: catEmoji(x.cat),
                color: catColor(x.cat),
                title: x.note ?? catName(x.cat),
                sub: '${catName(x.cat)} · ${accName[x.acc] ?? x.acc}',
                amount: '−${eur(x.amt)}',
                onTap: () => editSpend(c, x),
              ),
          ]),
        ],
        Padding(
          padding: const EdgeInsets.all(16),
          child: Text('Spending lowers your Remaining balance on Home.', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: b.mut)),
        ),
      ],
    );
  }
}
