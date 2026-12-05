// Small picture widgets used on every screen: rings, bars, tags, chips, rows, sheets.

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'logic.dart';
import 'theme.dart';

const tabular = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);

// ---------------------------------------------------------------------------
// Rings
// ---------------------------------------------------------------------------
/// A ring made of coloured parts (like a donut chart), with text in the middle.
class Donut extends StatelessWidget {
  const Donut({
    super.key,
    required this.parts,
    this.size = 100,
    this.stroke = 12,
    this.center,
    this.sub,
    this.gap = 0.03,
    this.centerColor,
    this.track,
  });

  final List<(double, Color)> parts;
  final double size;
  final double stroke;
  final String? center;
  final String? sub;
  final double gap; // gap between parts, in radians
  final Color? centerColor;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    final fg = centerColor ?? DefaultTextStyle.of(context).style.color ?? b.fg;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DonutPainter(parts, stroke, track ?? b.c3, gap),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(stroke + 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (center != null)
                  Text(center!,
                      style: tabular.copyWith(fontSize: size / 4.4, fontWeight: FontWeight.w800, color: fg, height: 1.05)),
                if (sub != null)
                  Text(sub!, style: TextStyle(fontSize: max(9.0, size / 9.5), fontWeight: FontWeight.w600, color: fg.withValues(alpha: 0.6))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.parts, this.stroke, this.track, this.gap);
  final List<(double, Color)> parts;
  final double stroke;
  final Color track;
  final double gap;

  @override
  void paint(Canvas canvas, Size size) {
    final r = (min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
    final bg = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawCircle(size.center(Offset.zero), r, bg);
    final shown = parts.where((p) => p.$1 > 0.0001).toList();
    final total = shown.fold<double>(0.0, (t, p) => t + p.$1);
    if (total <= 0) return;
    var start = -pi / 2;
    final g = shown.length > 1 ? gap : 0.0;
    for (final p in shown) {
      final sweep = p.$1 / total * 2 * pi;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = p.$2;
      canvas.drawArc(rect, start + g / 2, max(0.0, sweep - g), false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) => true;
}

// ---------------------------------------------------------------------------
// Bars
// ---------------------------------------------------------------------------
class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value, required this.color, this.height = 6, this.track});
  final double value; // 0..1
  final Color color;
  final double height;
  final Color? track;

  @override
  Widget build(BuildContext context) {
    final double v = value.isFinite ? value.clamp(0.0, 1.0).toDouble() : 0.0;
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: height,
        child: Stack(children: [
          Positioned.fill(child: ColoredBox(color: track ?? context.br.c3)),
          FractionallySizedBox(widthFactor: v, heightFactor: 1, child: ColoredBox(color: color)),
        ]),
      ),
    );
  }
}

/// A bar split into coloured parts.
class SplitBar extends StatelessWidget {
  const SplitBar({super.key, required this.parts, this.height = 10, this.gap = 2});
  final List<(double, Color)> parts;
  final double height;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final shown = parts.where((p) => p.$1 > 0.0001).toList();
    return ClipRRect(
      borderRadius: BorderRadius.circular(99),
      child: SizedBox(
        height: height,
        child: shown.isEmpty
            ? ColoredBox(color: context.br.c3)
            : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (var i = 0; i < shown.length; i++) ...[
                  if (i > 0) SizedBox(width: gap),
                  Expanded(flex: max(1, (shown[i].$1 * 1000).round()), child: ColoredBox(color: shown[i].$2)),
                ],
              ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Small pieces
// ---------------------------------------------------------------------------
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, required this.color, this.bg});
  final String text;
  final Color color;
  final Color? bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: bg ?? color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(99)),
        child: Text(text, style: TextStyle(color: color, fontSize: 10.5, fontWeight: FontWeight.w800)),
      );
}

/// A rounded square with an emoji on a soft colour.
class IconTile extends StatelessWidget {
  const IconTile(this.emoji, {super.key, required this.color, this.size = 38});
  final String emoji;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(size * 0.32)),
        child: Text(emoji, style: TextStyle(fontSize: size * 0.44)),
      );
}

/// A round letter avatar (people in Debts, banks).
class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, required this.color, this.size = 42});
  final String name;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        child: Text(name.isEmpty ? '?' : name.characters.first.toUpperCase(),
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: size * 0.4, color: const Color(0xFF0D1117))),
      );
}

/// A rounded card in the theme colour.
class BoxCard extends StatelessWidget {
  const BoxCard({super.key, required this.child, this.padding = const EdgeInsets.all(14), this.margin, this.onTap, this.color});
  final Widget child;
  final EdgeInsets padding;
  final EdgeInsets? margin;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: margin ?? const EdgeInsets.symmetric(horizontal: 16),
        child: Material(
          color: color ?? context.br.c,
          borderRadius: BorderRadius.circular(20),
          clipBehavior: Clip.antiAlias,
          child: InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
        ),
      );
}

/// "⏳ Coming 14 ……… 866,83 €"
class GroupTitle extends StatelessWidget {
  const GroupTitle(this.title, {super.key, this.count, this.trailing});
  final String title;
  final int? count;
  final String? trailing;

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
      child: Row(children: [
        Flexible(child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700), overflow: TextOverflow.ellipsis)),
        if (count != null) ...[
          const SizedBox(width: 6),
          Text('$count', style: TextStyle(fontSize: 12, color: b.mut, fontWeight: FontWeight.w600)),
        ],
        const Spacer(),
        if (trailing != null) Text(trailing!, style: tabular.copyWith(fontWeight: FontWeight.w700)),
      ]),
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => BoxCard(
        child: Text(text, style: TextStyle(color: context.br.mut)),
      );
}

// ---------------------------------------------------------------------------
// Chips and segments
// ---------------------------------------------------------------------------
class ChipRow extends StatelessWidget {
  const ChipRow({super.key, required this.items, required this.selected, required this.onSelected, this.extra, this.small = false});
  final List<(String, String)> items; // (key, label)
  final String selected;
  final ValueChanged<String> onSelected;
  final List<Widget>? extra;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(children: [
        for (final it in items)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _ChipBtn(
              label: it.$2,
              on: it.$1 == selected,
              small: small,
              onTap: () => onSelected(it.$1),
              b: b,
            ),
          ),
        ...?extra,
      ]),
    );
  }
}

class _ChipBtn extends StatelessWidget {
  const _ChipBtn({required this.label, required this.on, required this.onTap, required this.b, this.small = false});
  final String label;
  final bool on;
  final bool small;
  final VoidCallback onTap;
  final BRColors b;

  @override
  Widget build(BuildContext context) => Material(
        color: on ? b.acc : b.c,
        shape: StadiumBorder(side: BorderSide(color: on ? b.acc : b.line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: small ? 12 : 14, vertical: small ? 6 : 8),
            child: Text(label,
                style: TextStyle(fontSize: small ? 12 : 13, fontWeight: FontWeight.w700, color: on ? b.onAcc : b.mut)),
          ),
        ),
      );
}

/// A chip that does something (e.g. "+" to add a bank).
class ActionChipBtn extends StatelessWidget {
  const ActionChipBtn(this.label, {super.key, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: b.c,
        shape: StadiumBorder(side: BorderSide(color: b.line)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: b.acc)),
          ),
        ),
      ),
    );
  }
}

class Seg extends StatelessWidget {
  const Seg({super.key, required this.items, required this.selected, required this.onSelected});
  final List<(String, String)> items;
  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: b.c, borderRadius: BorderRadius.circular(99)),
      child: Row(children: [
        for (final it in items)
          Expanded(
            child: GestureDetector(
              onTap: () => onSelected(it.$1),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(color: it.$1 == selected ? b.c3 : Colors.transparent, borderRadius: BorderRadius.circular(99)),
                child: Text(it.$2,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: it.$1 == selected ? b.fg : b.mut)),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Screen title with the 🎨 and 🔔 buttons.
class ScreenTop extends StatelessWidget {
  const ScreenTop({super.key, required this.title, this.sub, this.actions = const []});
  final String title;
  final String? sub;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 14, 6),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5)),
            if (sub != null) Text(sub!, style: TextStyle(color: b.mut, fontSize: 13)),
          ]),
        ),
        ...actions,
      ]),
    );
  }
}

class SquareBtn extends StatelessWidget {
  const SquareBtn(this.emoji, {super.key, required this.onTap, this.tooltip});
  final String emoji;
  final VoidCallback onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final w = Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Material(
        color: context.br.c,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(width: 44, height: 44, child: Center(child: Text(emoji, style: const TextStyle(fontSize: 18)))),
        ),
      ),
    );
    return tooltip == null ? w : Tooltip(message: tooltip!, child: w);
  }
}

// ---------------------------------------------------------------------------
// Rows
// ---------------------------------------------------------------------------
/// One payment row: icon · name / sub · amount / tag · optional round check.
class PayRow extends StatelessWidget {
  const PayRow({
    super.key,
    required this.emoji,
    required this.color,
    required this.title,
    required this.sub,
    required this.amount,
    this.tag,
    this.done = false,
    this.check,
    this.onTap,
    this.amountColor,
  });

  final String emoji;
  final Color color;
  final String title;
  final String sub;
  final String amount;
  final Widget? tag;
  final bool done; // greyed + crossed out
  final Widget? check;
  final VoidCallback? onTap;
  final Color? amountColor;

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    return InkWell(
      onTap: onTap,
      child: Opacity(
        opacity: done ? 0.62 : 1,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(children: [
            IconTile(emoji, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      decoration: done ? TextDecoration.lineThrough : null,
                    )),
                const SizedBox(height: 1),
                Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 11.5, color: b.mut)),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(amount, style: tabular.copyWith(fontSize: 14, fontWeight: FontWeight.w800, color: amountColor)),
              if (tag != null) Padding(padding: const EdgeInsets.only(top: 3), child: tag!),
            ]),
            if (check != null) ...[const SizedBox(width: 10), check!],
          ]),
        ),
      ),
    );
  }
}

/// Rows inside one card with thin lines between them.
class RowsCard extends StatelessWidget {
  const RowsCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    return BoxCard(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) Divider(height: 1, indent: 14, endIndent: 14, color: b.line),
          children[i],
        ],
      ]),
    );
  }
}

/// The round "mark paid" button.
class CheckCircle extends StatelessWidget {
  const CheckCircle({super.key, required this.on, required this.onTap, this.tooltip});
  final bool on;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    final w = InkResponse(
      onTap: onTap,
      radius: 24,
      child: Container(
        width: 30,
        height: 30,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: on ? b.paid : Colors.transparent,
          border: Border.all(color: on ? b.paid : b.line2, width: 2),
        ),
        child: on ? Icon(Icons.check, size: 16, color: b.light ? Colors.white : const Color(0xFF0D1117)) : null,
      ),
    );
    return tooltip == null ? w : Tooltip(message: tooltip!, child: w);
  }
}

/// "tomorrow" / "in 5 days" / "3 days overdue" tag for a due date.
Widget whenTag(BuildContext context, String date, {bool recharge = false, int remind = 2}) {
  final b = context.br;
  final n = daysUntil(date);
  if (recharge) {
    if (n < 0) return Tag('ran out', color: b.bad);
    if (n == 0) return Tag('runs out today', color: b.bad);
    if (n <= remind) return Tag('runs out in $n day${n == 1 ? '' : 's'}', color: b.bad);
    return Tag('runs out in $n days', color: n <= 7 ? b.pend : b.mut, bg: n <= 7 ? null : b.c3);
  }
  if (n < 0) return Tag('${-n} day${n == -1 ? '' : 's'} overdue', color: b.bad);
  if (n == 0) return Tag('today', color: b.bad);
  if (n == 1) return Tag('tomorrow', color: b.pend);
  if (n <= 7) return Tag('in $n days', color: b.pend);
  return Tag('in $n days', color: b.mut, bg: b.c3);
}

String dayMon(String d) => DateFormat('d MMM').format(parseD(d));

/// Label / value line in a details sheet.
class KV extends StatelessWidget {
  const KV(this.k, this.v, {super.key, this.color});
  final String k;
  final String v;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final b = context.br;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: b.line))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(k, style: TextStyle(color: b.mut, fontSize: 13.5)),
        const SizedBox(width: 16),
        Expanded(
          child: Text(v, textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5, color: color)),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Sheets
// ---------------------------------------------------------------------------
/// Opens a bottom sheet that can grow tall and scroll.
Future<T?> showSheet<T>(BuildContext context, Widget Function(BuildContext ctx, StateSetter setS) builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setS) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.9),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
            child: builder(ctx, setS),
          ),
        ),
      ),
    ),
  );
}

Widget sheetTitle(BuildContext context, String title, [String? sub]) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        if (sub != null) Text(sub, style: TextStyle(color: context.br.mut, fontSize: 12.5)),
      ]),
    );

/// Small grey label above a group in a sheet ("MY BANKS").
Widget sheetLabel(BuildContext context, String text, [String? right]) => Padding(
      padding: const EdgeInsets.fromLTRB(2, 16, 2, 8),
      child: Row(children: [
        Text(text, style: TextStyle(fontSize: 11, letterSpacing: 0.8, fontWeight: FontWeight.w800, color: context.br.mut)),
        const Spacer(),
        if (right != null) Text(right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: context.br.mut)),
      ]),
    );

/// Two buttons side by side.
Widget btnRow(List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: children[i]),
        ],
      ]),
    );
