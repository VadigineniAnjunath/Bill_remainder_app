// Excel report: months, payments, spending, upcoming, next 12 months, chitti, debts, wishlist.

import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';

import 'chitti.dart';
import 'logic.dart';
import 'models.dart';

String _monthName((String, String) p) => DateFormat('MMM yyyy').format(parseD(p.$2));

void _header(Sheet sh, List<String> cols) {
  sh.appendRow([for (final c in cols) TextCellValue(c)]);
  for (var i = 0; i < cols.length; i++) {
    sh.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0)).cellStyle = CellStyle(bold: true);
  }
}

CellValue _t(String v) => TextCellValue(v);
CellValue _m(double v) => DoubleCellValue(r2(v));

List<int> buildReport(AppState s) {
  final x = Excel.createExcel();
  final def = x.getDefaultSheet() ?? 'Sheet1';
  x.rename(def, 'Months');
  final months = x['Months'];
  final payments = x['Payments'];
  final spending = x['Spending'];
  final upcoming = x['Upcoming'];
  final next12 = x['Next 12 months'];
  final chitSum = x['Chitti'];
  final chitPays = x['Chitti payments'];
  final debtSheet = x['Debts'];
  final wishSheet = x['Wishlist'];

  // savings done (insurance etc.), from each item's saving history
  final saves = <(Bill, SaveLogEntry)>[
    for (final b in s.bills)
      for (final e in b.saveLog)
        if (e.k == 'save') (b, e),
  ];

  // ---- Months ----
  final cur = currentPeriod();
  var first = cur.$1;
  for (final e in s.paid) {
    if (e.on.compareTo(first) < 0) first = e.on;
  }
  for (final sp in s.spends) {
    if (sp.date.compareTo(first) < 0) first = sp.date;
  }
  for (final v in saves) {
    final d = v.$2.on ?? v.$2.d;
    if (d.compareTo(first) < 0) first = d;
  }
  _header(months, ['Month', 'From', 'To', 'Salary', 'Payments paid', 'Saved (insurance)', 'Spending', 'Still to pay', 'Left']);
  var p = periodOf(first);
  var guard = 0;
  while (p.$1.compareTo(cur.$1) <= 0 && guard++ < 240) {
    final paid = s.paid.where((e) => inPeriod(e.on, p)).fold<double>(0.0, (t, e) => t + e.amt);
    final saved = saves.where((v) => inPeriod(v.$2.on ?? v.$2.d, p)).fold<double>(0.0, (t, v) => t + v.$2.a);
    final spent = spentIn(s, p);
    final coming = p == cur
        ? occurrencesIn(s, '0000-01-01', cur.$2).fold<double>(0.0, (t, o) => t + o.amt)
        : 0.0;
    months.appendRow([
      _t(_monthName(p)),
      _t(fmtDate(p.$1)),
      _t(fmtDate(p.$2)),
      _m(s.salary),
      _m(paid),
      _m(saved),
      _m(spent),
      _m(coming),
      _m(s.salary - paid - saved - spent - coming),
    ]);
    p = periodAfter(p);
  }

  // ---- Payments ----
  _header(payments, ['Month', 'Due date', 'Paid on', 'Name', 'Type', 'Account', 'Amount']);
  final rows = <(String, List<CellValue>)>[
    for (final e in s.paid)
      (
        e.on,
        [
          _t(_monthName(periodOf(e.on))),
          _t(fmtDate(e.due)),
          _t(fmtDate(e.on)),
          _t(e.name),
          _t(typeLabel[e.type] ?? e.type),
          _t(accName[e.acc] ?? e.acc),
          _m(e.amt),
        ]
      ),
    for (final v in saves)
      (
        v.$2.on ?? v.$2.d,
        [
          _t(_monthName(periodOf(v.$2.on ?? v.$2.d))),
          _t(fmtDate(v.$2.d)),
          _t(fmtDate(v.$2.on ?? v.$2.d)),
          _t('Save for ${v.$1.name}'),
          _t('Saving'),
          _t(placeOf(v.$1)),
          _m(v.$2.a),
        ]
      ),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  for (final r in rows) {
    payments.appendRow(r.$2);
  }

  // ---- Spending ----
  _header(spending, ['Month', 'Date', 'Category', 'Account', 'Note', 'Amount']);
  final sp = [...s.spends]..sort((a, b) => a.date.compareTo(b.date));
  for (final e in sp) {
    spending.appendRow([
      _t(_monthName(periodOf(e.date))),
      _t(fmtDate(e.date)),
      _t(spendCats[e.cat] ?? e.cat),
      _t(accName[e.acc] ?? e.acc),
      _t(e.note ?? ''),
      _m(e.amt),
    ]);
  }

  // ---- Upcoming ----
  _header(upcoming, ['Month', 'Date', 'Name', 'Type', 'Account', 'Amount']);
  for (final o in occurrencesIn(s, '0000-01-01', nextPeriod().$2)) {
    upcoming.appendRow([
      _t(_monthName(periodOf(o.date))),
      _t(fmtDate(o.date)),
      _t(o.saving ? 'Save for ${o.bill.name}' : o.bill.name),
      _t(o.saving ? 'Saving' : (typeLabel[o.bill.type] ?? o.bill.type)),
      _t(o.saving ? placeOf(o.bill) : (accName[o.bill.acc] ?? o.bill.acc)),
      _m(o.amt),
    ]);
  }

  // ---- Chitti ----
  _header(chitSum, ['Chitti', 'Type', 'Chit value', 'Months', 'Months paid', 'Months left', 'Paid till today', 'You paid', 'Partner', 'Partner paid', 'Still to pay (est.)', 'Received', 'Gain / cost so far']);
  for (final c in s.chits) {
    final st = chitStats(c);
    chitSum.appendRow([
      _t(c.name),
      _t(c.kind == 'auction' ? 'Auction' : 'Fixed'),
      _m(c.value),
      IntCellValue(c.months),
      IntCellValue(st.monthsPaid),
      IntCellValue(st.monthsLeft),
      _m(st.paid),
      _m(st.mine),
      _t(c.shared ? (c.partner ?? 'Partner') : ''),
      _m(st.partner),
      _m(st.stillToPay),
      _m(c.received ?? 0),
      _m(st.profitSoFar ?? 0),
    ]);
  }
  _header(chitPays, ['Chitti', 'Date', 'Months', 'Paid', 'You', 'Partner', 'Note']);
  for (final c in s.chits) {
    for (final p in c.pays) {
      chitPays.appendRow([
        _t(c.name),
        _t(fmtDate(p.date)),
        IntCellValue(p.count),
        _m(p.total),
        _m(p.mine),
        _m(p.partner),
        _t(p.note ?? ''),
      ]);
    }
  }

  // ---- Next 12 months, by section ----
  final rows12 = summaryRows(s);
  final keys = <String>[
    for (final sec in s.sections)
      if (rows12.any((r) => (r.by[sec.key] ?? 0) > 0.005)) sec.key,
    for (final r in rows12)
      for (final k in r.by.keys)
        if (!s.sections.any((sec) => sec.key == k) && (r.by[k] ?? 0) > 0.005) k,
  ].toSet().toList();
  _header(next12, ['Month', 'From – to', 'Salary', for (final k in keys) typeLabel[k] ?? k, 'Total payments', 'Free', 'Changes']);
  for (final r in rows12) {
    next12.appendRow([
      _t(DateFormat('MMM yyyy').format(DateTime.parse('${r.month}-01'))),
      _t(r.range),
      _m(s.salary),
      for (final k in keys) _m(r.by[k] ?? 0),
      _m(r.out),
      _m(s.salary - r.out),
      _t(r.ends.join('; ')),
    ]);
  }

  // ---- Debts ----
  _header(debtSheet, ['Person', 'Direction', 'Full amount', 'Paid back', 'Left', 'Due', 'Note']);
  for (final d in s.debts) {
    debtSheet.appendRow([
      _t(d.name),
      _t(d.dir == 'owe' ? 'I owe' : 'Owes me'),
      _m(d.total),
      _m(d.total - d.amt),
      _m(d.amt),
      _t(d.due == null ? '' : fmtDate(d.due!)),
      _t(d.note ?? ''),
    ]);
  }

  // ---- Wishlist ----
  _header(wishSheet, ['Wish', 'Price', 'Priority', 'How', 'Suggestion', 'Why']);
  for (final p in planWishes(s)) {
    wishSheet.appendRow([
      _t('${p.w.emoji ?? ''} ${p.w.name}'.trim()),
      _m(p.w.price),
      _t(p.w.prio == 'must' ? 'Must have' : 'Nice to have'),
      _t(p.w.mode == 'emi' ? 'EMI ${eur(p.w.emiAmt ?? 0)} × ${p.w.emiMonths}' : 'Pay at once'),
      _t(p.text),
      _t(p.detail),
    ]);
  }

  x.setDefaultSheet('Months');
  return x.encode()!;
}

/// Builds the report and opens the share menu (save to Files / Drive, WhatsApp, email …).
/// Works on the phone and in the browser (iPhone users of the web app).
Future<void> shareReport(AppState s) async {
  final bytes = Uint8List.fromList(buildReport(s));
  final name = 'BillRadar_${todayS()}.xlsx';
  await SharePlus.instance.share(ShareParams(
    files: [XFile.fromData(bytes, name: name, mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet')],
    fileNameOverrides: [name],
    subject: 'Bill Radar report ${todayS()}',
  ));
}
