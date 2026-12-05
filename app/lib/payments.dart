// Payments: This month (coming + paid), Next month (summary + list), All (by section).
// Also the payment details sheet and the "My sections" editor.

import 'dart:math';

import 'package:flutter/material.dart';

import 'app.dart';
import 'forms.dart';
import 'home.dart';
import 'logic.dart';
import 'models.dart';
import 'settings.dart';
import 'theme.dart';
import 'ui.dart';

// ---------------------------------------------------------------------------
// Actions
// ---------------------------------------------------------------------------
Future<void> addBill(AppCtl c, {String? type}) async {
  final b = await Navigator.push<Object>(c.context, MaterialPageRoute(builder: (_) => BillForm(s: c.s, type: type)));
  if (b is! Bill) return;
  await c.change(() {
    c.s.bills.add(b);
    return '${b.name} added';
  });
}

Future<void> editBill(AppCtl c, Bill b) async {
  final res = await Navigator.push<Object>(c.context, MaterialPageRoute(builder: (_) => BillForm(s: c.s, bill: b)));
  if (res == null) return;
  if (res == 'delete') {
    await c.change(() {
      c.s.bills.remove(b);
      return '${b.name} removed';
    });
    return;
  }
  if (res is! Bill) return;
  final nb = res;
  await c.change(() {
    final s = c.s;
    final i = s.bills.indexOf(b);
    if (i < 0) return null;
    s.bills[i] = nb;
    if (nb.type == 'emi' && (nb.owed ?? 1) <= 0.005) {
      finish(s, nb);
      return '${nb.name} marked as paid off';
    }
    if (nb.type == 'chit' && (nb.monthsLeft ?? 1) <= 0) {
      finish(s, nb);
      return '${nb.name} marked as complete';
    }
    return '${nb.name} updated';
  });
}

Future<void> deleteBill(AppCtl c, Bill b) async {
  if (!await askConfirm(c.context, 'Delete ${b.name}?', 'Delete')) return;
  final i = c.s.bills.indexOf(b);
  await c.change(() {
    c.s.bills.remove(b);
    return '${b.name} removed';
  }, undo: () {
    if (!c.s.bills.contains(b)) c.s.bills.insert(min(max(0, i), c.s.bills.length), b);
  });
}

/// Mark paid (or "recharged today"), with Undo.
Future<void> payBill(AppCtl c, Bill b) async {
  await c.change(() => payAndLog(c.s, b), undo: () {
    final list = c.s.paid.where((e) => e.billId == b.id).toList();
    if (list.isNotEmpty) undoPaid(c.s, list.last);
  });
}

// ---------------------------------------------------------------------------
// The Payments tab
// ---------------------------------------------------------------------------
class PaymentsView extends StatelessWidget {
  const PaymentsView({super.key, required this.c, required this.view, required this.type, required this.onView, required this.onType});
  final AppCtl c;
  final String view; // this | next | all
  final String type; // 'all' or a section key
  final ValueChanged<String> onView;
  final ValueChanged<String> onType;

  bool _typeOk(String t) => type == 'all' || t == type;
  bool _keep(Bill b) => _typeOk(b.type) && bankOk(c.bank, b.acc);

  @override
  Widget build(BuildContext context) {
    final cur = currentPeriod();
    final body = switch (view) {
      'next' => _next(context),
      'all' => _all(context),
      _ => _this(context),
    };
    return ListView(
      padding: const EdgeInsets.only(bottom: 110),
      children: [
        ScreenTop(
          title: 'Payments',
          sub: periodRange(cur),
          actions: [
            SquareBtn('🎨', tooltip: 'Theme', onTap: () => openThemeSheet(c)),
            SquareBtn('🔔', tooltip: 'Reminders', onTap: () => openBell(c)),
          ],
        ),
        Seg(
          items: const [('this', 'This month'), ('next', 'Next month'), ('all', 'All')],
          selected: view,
          onSelected: onView,
        ),
        bankChips(c),
        const SizedBox(height: 8),
        ChipRow(
          small: true,
          items: [('all', 'All'), for (final x in c.s.sections) (x.key, '${x.emoji} ${x.name}')],
          selected: type,
          onSelected: onType,
          extra: [ActionChipBtn('＋ ✏️', onTap: () => openSections(c))],
        ),
        ...body,
      ],
    );
  }

  // ---------------- This month ----------------
  List<Widget> _this(BuildContext context) {
    final b = context.br;
    final s = c.s;
    final cur = currentPeriod();
    final coming = buildEntries(s).where((e) => _keep(e.bill) && e.date.compareTo(cur.$2) <= 0).toList();
    final comingTotal = occurrencesIn(s, '0000-01-01', cur.$2).where((o) => _keep(o.bill)).fold<double>(0.0, (t, o) => t + o.amt);
    final paid = s.paid.where((e) => inPeriod(e.on, cur) && _typeOk(e.type) && bankOk(c.bank, e.acc)).toList().reversed.toList();
    final saves = <(Bill, SaveLogEntry)>[
      for (final x in s.bills)
        if (_keep(x))
          for (final e in x.saveLog)
            if (e.k == 'save' && inPeriod(e.on ?? e.d, cur)) (x, e),
    ];
    final paidTotal = paid.fold<double>(0.0, (t, e) => t + e.amt) + saves.fold<double>(0.0, (t, x) => t + x.$2.a);
    final nComing = coming.where((e) => e.save == null).length;
    final nPaid = paid.length;

    return [
      for (final f in s.freed) _freedCard(context, f),
      const SizedBox(height: 10),
      BoxCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Donut(parts: [(nPaid.toDouble(), b.paid), (nComing.toDouble(), b.c3)], size: 60, stroke: 8, center: '$nPaid/${nPaid + nComing}'),
          const SizedBox(width: 14),
          Expanded(child: _stat(context, eur(comingTotal), 'still to pay', b.pend)),
          Expanded(child: _stat(context, eur(paidTotal), 'paid', b.paid)),
        ]),
      ),
      GroupTitle('⏳ Coming', count: coming.length, trailing: eur(comingTotal)),
      if (coming.isEmpty)
        const EmptyNote('Nothing left to pay this month 🎉')
      else
        RowsCard(children: [for (final e in coming) e.save == null ? _comingRow(context, e.bill) : _saveRow(context, e.bill, e.save!)]),
      GroupTitle('✅ Paid', count: paid.length + saves.length, trailing: eur(paidTotal)),
      if (paid.isEmpty && saves.isEmpty)
        const EmptyNote('Tap ○ on a payment when you pay it.')
      else
        RowsCard(children: [
          for (final e in paid)
            PayRow(
              emoji: secEmoji(e.type),
              color: secColor(context, e.type),
              title: e.name,
              sub: '${accName[e.acc] ?? e.acc} · paid ${dayMon(e.on)}',
              amount: eur(e.amt),
              done: true,
              onTap: () => _openById(e.billId),
              check: CheckCircle(
                on: true,
                tooltip: canUndo(s, e) ? 'Undo' : null,
                onTap: canUndo(s, e) ? () => c.change(() => undoPaid(c.s, e)) : null,
              ),
            ),
          for (final x in saves)
            PayRow(
              emoji: '💰',
              color: b.paid,
              title: 'Saved for ${x.$1.name}',
              sub: '${placeOf(x.$1)} · ${dayMon(x.$2.on ?? x.$2.d)}',
              amount: eur(x.$2.a),
              done: true,
              check: const CheckCircle(on: true, onTap: null),
            ),
        ]),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Text('Tap ○ = paid · tap a row = details (edit, delete, history)', textAlign: TextAlign.center, style: TextStyle(fontSize: 11.5, color: b.mut)),
      ),
    ];
  }

  Widget _stat(BuildContext context, String value, String label, Color color) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: tabular.copyWith(fontSize: 16, fontWeight: FontWeight.w800, color: color))),
          Text(label, style: TextStyle(fontSize: 11, color: context.br.mut)),
        ],
      );

  void _openById(String id) {
    final m = c.s.bills.where((x) => x.id == id).toList();
    if (m.isEmpty) {
      c.toast('This payment is finished or was deleted');
      return;
    }
    showBillSheet(c, m.first);
  }

  Widget _comingRow(BuildContext context, Bill x) => PayRow(
        emoji: secEmoji(x.type),
        color: secColor(context, x.type),
        title: x.name,
        sub: '${accName[x.acc] ?? x.acc} · ${dayMon(x.date)}',
        amount: eur(nextAmt(x)),
        tag: whenTag(context, x.date, recharge: x.type == 'rech', remind: x.remind ?? 2),
        onTap: () => showBillSheet(c, x),
        check: CheckCircle(on: false, tooltip: x.type == 'rech' ? 'Recharged' : 'Paid', onTap: () => payBill(c, x)),
      );

  Widget _saveRow(BuildContext context, Bill x, SavePlan p) => PayRow(
        emoji: '💰',
        color: context.br.paid,
        title: 'Save for ${x.name}',
        sub: 'move to ${placeOf(x)} · ${dayMon(p.next)}',
        amount: eur(p.amt),
        tag: whenTag(context, p.next),
        onTap: () => showBillSheet(c, x),
        check: CheckCircle(on: false, tooltip: 'Saved', onTap: () => c.change(() => markSaved(x, p))),
      );

  Widget _freedCard(BuildContext context, Freed f) {
    final b = context.br;
    return BoxCard(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      color: b.goodBg,
      child: Row(children: [
        const Text('🎉', style: TextStyle(fontSize: 24)),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${f.name} is finished', style: const TextStyle(fontWeight: FontWeight.w800)),
            Text('From ${monYr(f.from)}: +${eur(f.amt)} every month. Move it to savings.', style: TextStyle(fontSize: 12, color: b.mut)),
          ]),
        ),
        TextButton(
          onPressed: () => c.change(() {
            c.s.freed.remove(f);
            return null;
          }),
          child: const Text('Got it'),
        ),
      ]),
    );
  }

  // ---------------- Next month ----------------
  List<Widget> _next(BuildContext context) {
    final b = context.br;
    final s = c.s;
    final nxt = nextPeriod();
    final occ = occurrencesIn(s, nxt.$1, nxt.$2).where((o) => _keep(o.bill)).toList();
    // a quarterly / yearly payment that was saved for comes out of the savings place, not the salary
    bool fromSavings(Occ o) => !o.saving && savePlan(o.bill) != null;
    final toPay = occ.where((o) => !fromSavings(o)).toList();
    final fromSpace = occ.where(fromSavings).toList();
    final total = toPay.fold<double>(0.0, (t, o) => t + o.amt);
    final free = s.salary - total;
    final cur = currentPeriod();
    final curTotal = occurrencesIn(s, cur.$1, cur.$2).where((o) => _keep(o.bill) && !fromSavings(o)).fold<double>(0.0, (t, o) => t + o.amt) +
        s.paid.where((e) => inPeriod(e.on, cur) && _typeOk(e.type) && bankOk(c.bank, e.acc)).fold<double>(0.0, (t, e) => t + e.amt);
    final diff = total - curTotal;
    final byType = <String, (int, double)>{};
    for (final o in toPay) {
      final v = byType[o.bill.type] ?? (0, 0.0);
      byType[o.bill.type] = (v.$1 + 1, v.$2 + o.amt);
    }
    final rows = summaryRows(s);
    final ends = rows.length > 1 ? rows[1].ends : <String>[];
    final freedNext = rows.length > 2 ? rows[2] : null;
    final pct = s.salary > 0 ? (total / s.salary * 100).round() : 0;
    final allBanks = c.bank == 'all';

    return [
      const SizedBox(height: 10),
      BoxCard(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            allBanks
                ? Donut(parts: [(total, b.pend), (max(0.0, free), b.c3)], size: 96, stroke: 12, center: '$pct%', sub: 'used')
                : Donut(
                    parts: [for (final e in byType.entries) (e.value.$2, secColor(context, e.key))],
                    size: 96,
                    stroke: 12,
                    center: '${toPay.length}',
                    sub: 'payments'),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${allBanks ? 'FREE' : 'TO PAY'} · ${periodRange(nxt).toUpperCase()}',
                    style: TextStyle(fontSize: 10.5, letterSpacing: 0.8, fontWeight: FontWeight.w800, color: b.mut)),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(allBanks ? eur(free) : eur(total),
                      style: tabular.copyWith(fontSize: 27, fontWeight: FontWeight.w800, color: allBanks ? (free < 0 ? b.bad : b.paid) : b.fg)),
                ),
                Text('${eur(total)} · ${toPay.length} payments', style: TextStyle(fontSize: 12, color: b.mut)),
                if (diff.abs() >= 0.01)
                  Text(diff < 0 ? '▼ ${eur(-diff)} vs this month' : '▲ ${eur(diff)} vs this month',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: diff < 0 ? b.paid : b.pend)),
              ]),
            ),
          ]),
          if (total > 0) ...[
            const SizedBox(height: 14),
            SplitBar(parts: [for (final e in byType.entries) (e.value.$2, secColor(context, e.key))], height: 12),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 10,
              alignment: WrapAlignment.spaceAround,
              children: [
                for (final e in byType.entries)
                  SizedBox(
                    width: 74,
                    child: Column(children: [
                      Text(secEmoji(e.key), style: const TextStyle(fontSize: 18)),
                      Text('${e.value.$1}', style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(eur(e.value.$2),
                            style: tabular.copyWith(fontSize: 11, fontWeight: FontWeight.w700, color: secColor(context, e.key))),
                      ),
                    ]),
                  ),
              ],
            ),
          ],
          for (final e in ends) _badge(context, '🎉 $e', b.goodBg),
          if (freedNext != null && freedNext.ends.isEmpty && ends.isNotEmpty) const SizedBox.shrink(),
          for (final o in fromSpace)
            _badge(context, '🛡 ${o.bill.name} ${eur(o.amt)} on ${dayMon(o.date)}, paid from ${placeOf(o.bill)}', b.c2),
        ]),
      ),
      GroupTitle('📅 Payments', count: occ.length, trailing: eur(total)),
      if (occ.isEmpty)
        const EmptyNote('Nothing due next month.')
      else
        RowsCard(children: [
          for (final o in occ)
            PayRow(
              emoji: o.saving ? '💰' : secEmoji(o.bill.type),
              color: o.saving ? b.paid : secColor(context, o.bill.type),
              title: o.saving ? 'Save for ${o.bill.name}' : o.bill.name,
              sub: '${accName[o.bill.acc] ?? o.bill.acc} · ${dayMon(o.date)}${fromSavings(o) ? ' · from ${placeOf(o.bill)}' : ''}',
              amount: eur(o.amt),
              tag: ends.any((e) => e.startsWith('${o.bill.name} ends')) && !o.saving ? Tag('last 🎉', color: b.paid) : null,
              onTap: () => showBillSheet(c, o.bill),
            ),
        ]),
    ];
  }

  Widget _badge(BuildContext context, String text, Color bg) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
      );

  // ---------------- All ----------------
  List<Widget> _all(BuildContext context) {
    final s = c.s;
    final out = <Widget>[];
    final keys = [for (final x in s.sections) x.key, ...s.bills.map((b) => b.type).where((t) => !s.sections.any((x) => x.key == t))];
    final seen = <String>{};
    for (final k in keys) {
      if (!seen.add(k)) continue;
      if (!_typeOk(k)) continue;
      final list = s.bills.where((b) => b.type == k && bankOk(c.bank, b.acc)).toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      if (list.isEmpty) continue;
      final perMo = list.fold<double>(0.0, (t, b) => t + b.amt * perMonthOf(b.rep));
      out.add(GroupTitle('${secEmoji(k)} ${typeLabel[k] ?? k}', count: list.length, trailing: '${eur(perMo)} / mo'));
      out.add(RowsCard(children: [
        for (final x in list)
          PayRow(
            emoji: secEmoji(x.type),
            color: secColor(context, x.type),
            title: x.name,
            sub: [
              repText(x.rep),
              'next ${dayMon(x.date)}',
              accName[x.acc] ?? x.acc,
              if (isLoan(x)) '${paysLeft(x)} left',
              if (isChit(x)) '${x.monthsLeft} months left',
            ].join(' · '),
            amount: eur(nextAmt(x)),
            onTap: () => showBillSheet(c, x),
          ),
      ]));
    }
    if (out.isEmpty) out.addAll([const SizedBox(height: 10), const EmptyNote('No payments here. Tap ＋ Add payment.')]);
    return out;
  }
}

// ---------------------------------------------------------------------------
// Details sheet for one payment
// ---------------------------------------------------------------------------
void showBillSheet(AppCtl c, Bill b) {
  showSheet<void>(c.context, (ctx, setS) {
    final br = ctx.br;
    final s = c.s;
    final (kind, label) = status(daysUntil(b.date));
    final kindColor = kind == 'over' ? br.bad : (kind == 'soon' ? br.pend : br.mut);
    final rows = <Widget>[];
    if (b.type == 'rech' && repDays(b.rep) != null) {
      final days = repDays(b.rep)!;
      final remind = b.remind ?? 2;
      rows.add(KV('Plan', '$days days'));
      rows.add(KV('Last recharge', fmtDate(iso(parseD(b.date).subtract(Duration(days: days))))));
      rows.add(KV('Runs out', '${fmtDate(b.date)} · $label', color: kindColor));
      rows.add(KV('🔔 Reminder', '$remind day${remind == 1 ? '' : 's'} before · ${dayMon(iso(parseD(b.date).subtract(Duration(days: remind))))}'));
    } else {
      rows.add(KV('Next due', '${fmtDate(b.date)} · $label', color: kindColor));
      rows.add(KV('Repeats', repText(b.rep)));
    }
    rows.add(KV('Bank', accName[b.acc] ?? b.acc));
    if (isLoan(b)) {
      final n = paysLeft(b);
      final rem = r2(b.owed! - b.amt * (n - 1));
      final end = emiEnd(b);
      rows.add(KV('Balance left', eur(b.owed!)));
      rows.add(KV('Payments left', n == 1 ? '1 (${eur(b.owed!)})' : (rem < b.amt - 0.005 ? '$n (${n - 1} × ${eur(b.amt)} + ${eur(rem)})' : '$n × ${eur(b.amt)}')));
      rows.add(KV('Last payment', fmtDate(end)));
      if (b.orig != null && b.orig! > 0) rows.add(KV('Original loan', '${eur(b.orig!)} · ${((1 - b.owed! / b.orig!) * 100).clamp(0, 100).round()}% paid'));
      if (b.endDate != null) rows.add(KV('End date (bank)', fmtDate(b.endDate!)));
      rows.add(KV('Money free from', '${monYr(nextFirst(end))} · +${eur(b.amt)}/month', color: br.paid));
    }
    if (isChit(b)) {
      final end = chitEnd(b);
      rows.add(KV('Months left', '${b.monthsLeft}'));
      rows.add(KV('Last payment', fmtDate(end)));
      rows.add(KV('Still to pay', eur(b.amt * b.monthsLeft!)));
      rows.add(KV('Money free from', '${monYr(nextFirst(end))} · +${eur(b.amt)}/month', color: br.paid));
    }
    final p = savePlan(b);
    if (p != null) {
      rows.add(KV('Saving in', placeOf(b)));
      rows.add(KV('Saved so far', '${eur(p.saved)} of ${eur(b.amt)}'));
      if (p.remain > 0.005) rows.add(KV('Next saving', '${eur(p.amt)} on ${fmtDate(p.next)}'));
    }
    if (b.note != null) rows.add(KV('Note', b.note!));
    final hist = s.paid.where((e) => e.billId == b.id).toList().reversed.take(8).toList();
    final saves = b.saveLog.reversed.take(6).toList();
    final last = (isLoan(b) && b.owed! <= b.amt + 0.005) || (isChit(b) && b.monthsLeft == 1);
    final payLabel = b.type == 'rech' && repDays(b.rep) != null ? '📶 Recharged today' : (b.rep == 'none' || last ? '✓ Paid' : '✓ Paid → next');
    final loanProgress = isLoan(b) && b.orig != null && b.orig! > 0 ? (b.orig! - b.owed!) / b.orig! : null;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        IconTile(secEmoji(b.type), color: secColor(ctx, b.type), size: 52),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(b.name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            Text('${typeLabel[b.type] ?? b.type} · ${accName[b.acc] ?? b.acc}', style: TextStyle(color: br.mut, fontSize: 12.5)),
          ]),
        ),
      ]),
      const SizedBox(height: 12),
      Text(eur(nextAmt(b)), style: tabular.copyWith(fontSize: 32, fontWeight: FontWeight.w800)),
      if (loanProgress != null) ...[
        const SizedBox(height: 8),
        ProgressBar(value: loanProgress, color: br.paid, height: 8),
      ],
      const SizedBox(height: 6),
      ...rows,
      if (hist.isNotEmpty) ...[
        sheetLabel(ctx, 'PAID HISTORY'),
        for (final e in hist) KV(fmtDate(e.on), '${eur(e.amt)} · due ${dayMon(e.due)}', color: br.paid),
      ],
      if (saves.isNotEmpty) ...[
        sheetLabel(ctx, 'SAVING HISTORY'),
        for (final e in saves)
          KV(e.k == 'save' ? monYr(e.d) : fmtDate(e.d), '${e.k == 'save' ? '+' : '−'}${eur(e.a)}${e.k == 'save' ? '' : ' paid'}',
              color: e.k == 'save' ? br.paid : br.bad),
        if (b.saveLog.isNotEmpty && b.saveLog.last.k == 'save')
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                c.change(() {
                  final e = b.saveLog.removeLast();
                  b.saved = r2(max(0.0, b.saved - e.a));
                  b.saveNext = e.d;
                  return 'Removed saving of ${eur(e.a)}';
                });
              },
              child: const Text('Undo last saving'),
            ),
          ),
      ],
      const SizedBox(height: 8),
      FilledButton(
        onPressed: () {
          Navigator.pop(ctx);
          payBill(c, b);
        },
        child: Text(payLabel),
      ),
      btnRow([
        OutlinedButton(
          onPressed: () {
            Navigator.pop(ctx);
            editBill(c, b);
          },
          child: const Text('✏️ Edit'),
        ),
        OutlinedButton(
          onPressed: () {
            Navigator.pop(ctx);
            deleteBill(c, b);
          },
          child: Text('🗑 Delete', style: TextStyle(color: br.bad)),
        ),
      ]),
    ]);
  });
}

// ---------------------------------------------------------------------------
// My sections: add your own, rename, recolour, delete
// ---------------------------------------------------------------------------
const sectionEmojis = ['🛡', '🏋️', '🎓', '🚗', '🐶', '💡', '🏥', '📦', '✈️', '👶', '🎮', '📚', '🧾', '💼'];

void openSections(AppCtl c) {
  String? editing; // section key being edited, '+' = new
  String? confirmDel;
  final name = TextEditingController();
  var emoji = '🛡';
  int? color;

  showSheet<void>(c.context, (ctx, setS) {
    final br = ctx.br;
    final s = c.s;
    int count(String k) => s.bills.where((b) => b.type == k).length;

    void startEdit(String? key) {
      if (key == null) {
        editing = '+';
        name.text = '';
        emoji = '🛡';
        color = pickColors[s.sections.length % pickColors.length];
      } else {
        final x = s.sections.firstWhere((e) => e.key == key);
        editing = key;
        name.text = x.name;
        emoji = x.emoji;
        color = x.color;
      }
      confirmDel = null;
      setS(() {});
    }

    Future<void> save() async {
      final n = name.text.trim();
      if (n.isEmpty) {
        c.toast('Type a name');
        return;
      }
      final key = editing;
      if (key == '+') {
        final k = 'u${DateTime.now().millisecondsSinceEpoch}';
        await c.change(() {
          s.sections.add(SectionDef(key: k, name: n, emoji: emoji, color: color ?? pickColors.first));
          return '$emoji $n added';
        });
      } else if (key != null) {
        await c.change(() {
          final x = s.sections.firstWhere((e) => e.key == key);
          x.name = n;
          x.emoji = emoji;
          x.color = color;
          return 'Saved';
        });
      }
      editing = null;
      setS(() {});
    }

    Widget editor(String? key) => Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: br.c2, borderRadius: BorderRadius.circular(16), border: Border.all(color: br.acc)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              IconTile(emoji, color: color != null ? Color(color!) : secColor(ctx, key ?? ''), size: 44),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: name,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(labelText: 'Section name', hintText: 'e.g. Insurance, Gym, School fees'),
                  onSubmitted: (_) => save(),
                ),
              ),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final e in {...sectionEmojis, emoji})
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setS(() => emoji = e),
                  child: Container(
                    width: 42,
                    height: 42,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: br.c,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: emoji == e ? br.acc : Colors.transparent, width: 2),
                    ),
                    child: Text(e, style: const TextStyle(fontSize: 19)),
                  ),
                ),
            ]),
            const SizedBox(height: 10),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final col in pickColors)
                GestureDetector(
                  onTap: () => setS(() => color = col),
                  child: Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: Color(col),
                      shape: BoxShape.circle,
                      border: Border.all(color: color == col ? br.fg : Colors.transparent, width: 3),
                    ),
                  ),
                ),
              if (key != null && key != '+' && builtInSections.contains(key))
                TextButton(onPressed: () => setS(() => color = null), child: const Text('Theme colour')),
            ]),
            btnRow([
              OutlinedButton(onPressed: () => setS(() => editing = null), child: const Text('Cancel')),
              FilledButton(onPressed: save, child: const Text('Save')),
            ]),
          ]),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      sheetTitle(ctx, 'My sections', 'Group payments your way. Add what you need.'),
      for (final x in s.sections) ...[
        if (editing == x.key)
          editor(x.key)
        else
          Container(
            margin: const EdgeInsets.only(bottom: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: br.c2, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              IconTile(x.emoji, color: secColor(ctx, x.key), size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(x.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(
                    '${count(x.key)} payment${count(x.key) == 1 ? '' : 's'}${x.key == 'rech' ? ' · every N days' : ''}${x.builtIn ? '' : ' · yours'}',
                    style: TextStyle(fontSize: 11.5, color: br.mut),
                  ),
                ]),
              ),
              Container(width: 12, height: 12, decoration: BoxDecoration(color: secColor(ctx, x.key), shape: BoxShape.circle)),
              IconButton(tooltip: 'Edit', onPressed: () => startEdit(x.key), icon: const Text('✏️')),
              if (!x.builtIn) IconButton(tooltip: 'Delete', onPressed: () => setS(() => confirmDel = x.key), icon: const Text('🗑')),
            ]),
          ),
        if (confirmDel == x.key)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: br.warnBg, borderRadius: BorderRadius.circular(14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(
                '${count(x.key) > 0 ? '${count(x.key)} payment${count(x.key) == 1 ? '' : 's'} will move to ${typeLabel['bill'] ?? 'Rent & bills'}. ' : ''}Delete ${x.name}?',
              ),
              btnRow([
                OutlinedButton(onPressed: () => setS(() => confirmDel = null), child: const Text('Cancel')),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: br.bad, foregroundColor: Colors.white),
                  onPressed: () async {
                    final k = x.key;
                    await c.change(() {
                      for (final b in s.bills) {
                        if (b.type == k) b.type = 'bill';
                      }
                      s.sections.removeWhere((e) => e.key == k);
                      return 'Section deleted';
                    });
                    confirmDel = null;
                    setS(() {});
                  },
                  child: const Text('Delete'),
                ),
              ]),
            ]),
          ),
      ],
      if (editing == '+')
        editor('+')
      else
        OutlinedButton(onPressed: () => startEdit(null), child: Text('＋ Add section', style: TextStyle(color: br.acc))),
      btnRow([FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))]),
    ]);
  });
}
