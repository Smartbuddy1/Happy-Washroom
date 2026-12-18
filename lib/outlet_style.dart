import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

const ink = Color(0xff112e43),
    aqua = Color(0xff59dfe3),
    blue = Color(0xff087e85),
    ember = Color(0xffcf5721);
TextStyle display(double size, {Color? color}) => TextStyle(
  fontFamily: 'SpaceGrotesk',
  fontWeight: FontWeight.w700,
  letterSpacing: -size * .045,
  height: 1.08,
  fontSize: size,
  color: color,
);

enum Appearance {
  system('System', blue, Colors.white, Brightness.light),
  glacier('Glacier', blue, Color(0xffedf4f3), Brightness.light),
  botanical(
    'Botanical',
    Color(0xff276849),
    Color(0xffeef5eb),
    Brightness.light,
  ),
  terracotta(
    'Terracotta',
    Color(0xff934634),
    Color(0xfffff1e9),
    Brightness.light,
  ),
  iris('Iris', Color(0xff6f47aa), Color(0xfff5f0fc), Brightness.light),
  midnight('Midnight', Color(0xff62b7d4), Color(0xff0b1e2b), Brightness.dark),
  graphite('Graphite', Color(0xffb6b9cc), Color(0xff1c1d22), Brightness.dark);

  const Appearance(this.label, this.seed, this.canvas, this.brightness);
  final String label;
  final Color seed, canvas;
  final Brightness brightness;
}

Color deepTone(BuildContext c) => Color.alphaBlend(
  Theme.of(c).colorScheme.primary.withValues(alpha: .33),
  const Color(0xff101922),
);
ThemeData outletTheme(
  Brightness brightness, [
  Appearance style = Appearance.glacier,
]) {
  final dark = brightness == Brightness.dark;
  final generated = ColorScheme.fromSeed(
    seedColor: style.seed,
    brightness: brightness,
  );
  final palette =
      !dark && (style == Appearance.glacier || style == Appearance.system)
      ? generated.copyWith(
          surface: Colors.white,
          primary: blue,
          primaryContainer: const Color(0xffdcf1ef),
          onPrimaryContainer: const Color(0xff08676d),
        )
      : generated;
  final base = ThemeData(
    brightness: brightness,
    colorScheme: palette,
    useMaterial3: true,
    fontFamily: 'Manrope',
  );
  return base.copyWith(
    scaffoldBackgroundColor: style == Appearance.system
        ? (dark ? Appearance.midnight.canvas : Appearance.glacier.canvas)
        : style.canvas,
    appBarTheme: AppBarTheme(
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      backgroundColor: Colors.transparent,
      foregroundColor: palette.onSurface,
      scrolledUnderElevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: palette.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: palette.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: palette.primary, width: 1.6),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 50),
        textStyle: const TextStyle(
          fontFamily: 'Manrope',
          fontSize: 15,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}

String machineName(Map row) =>
    (row['name'] ??
            row['display_machine_name'] ??
            row['machine_name'] ??
            row['machineName'] ??
            row['machineId'] ??
            'Machine')
        .toString();
bool openAlert(Map row) =>
    row['status']?.toString().toLowerCase() != 'resolved';
String valueOf(dynamic value, [String unit = '']) => value == null
    ? '—'
    : value.toString().endsWith(unit)
    ? value.toString()
    : '$value$unit';
double? number(dynamic value) =>
    double.tryParse(value.toString().replaceAll('%', '').trim());
double? waterPercent(dynamic value) {
  final n = number(value);
  return n != null && n >= 0 && n <= 100 ? n : null;
}

String waterLabel(dynamic value) {
  final n = waterPercent(value);
  if (n != null) return valueOf(value.toString().trim(), '%');
  final label = value?.toString().trim() ?? '';
  return RegExp(r'^[a-zA-Z][a-zA-Z -]*$').hasMatch(label) &&
          !{'nan', 'infinity', 'null'}.contains(label.toLowerCase())
      ? label
      : '—';
}

String clock(dynamic stamp) {
  final t = DateTime.tryParse(stamp.toString())?.toLocal();
  return t == null
      ? ''
      : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class Panel extends StatelessWidget {
  const Panel(this.child, {this.color, this.tap, this.padding = 16, super.key});
  final Widget child;
  final Color? color;
  final VoidCallback? tap;
  final double padding;
  @override
  Widget build(BuildContext c) => Material(
    color: color ?? Theme.of(c).colorScheme.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(18),
      side: BorderSide(
        color: Theme.of(c).colorScheme.outlineVariant.withValues(alpha: .5),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: tap,
      child: Padding(padding: EdgeInsets.all(padding), child: child),
    ),
  );
}

class InsetIcon extends StatelessWidget {
  const InsetIcon(this.icon, {this.warm = false, super.key});
  final IconData icon;
  final bool warm;
  @override
  Widget build(BuildContext c) => Container(
    width: 42,
    height: 42,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: warm
          ? const Color(0xffffe8dc)
          : Theme.of(c).colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(
      icon,
      size: 22,
      color: warm ? ember : Theme.of(c).colorScheme.onPrimaryContainer,
    ),
  );
}

class Entry extends StatelessWidget {
  const Entry(
    this.icon,
    this.title,
    this.note, {
    this.tap,
    this.actionLabel,
    this.warm = false,
    super.key,
  });
  final IconData icon;
  final String title, note;
  final String? actionLabel;
  final VoidCallback? tap;
  final bool warm;
  @override
  Widget build(BuildContext c) => Panel(
    Row(
      children: [
        InsetIcon(icon, warm: warm),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: display(17)),
              if (note.isNotEmpty)
                Text(note, style: Theme.of(c).textTheme.bodySmall),
            ],
          ),
        ),
        if (actionLabel != null)
          DecoratedBox(
            decoration: BoxDecoration(
              color: ink,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                actionLabel!,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          )
        else if (tap != null)
          Icon(
            Icons.chevron_right_rounded,
            size: 18,
            color: Theme.of(c).colorScheme.onSurfaceVariant,
          ),
      ],
    ),
    color: actionLabel == null ? null : Theme.of(c).colorScheme.errorContainer,
    tap: tap,
    padding: 14,
  );
}

class PdfReportHeader extends StatelessWidget {
  const PdfReportHeader(
    this.heading, {
    required this.onExport,
    this.busy = false,
    this.onDark = false,
    super.key,
  });
  final String heading;
  final VoidCallback? onExport;
  final bool busy, onDark;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          heading,
          style: onDark ? const TextStyle(color: Colors.white) : display(20),
        ),
      ),
      const SizedBox(width: 6),
      IconButton(
        tooltip: busy ? 'Preparing PDF' : 'Export PDF',
        constraints: const BoxConstraints.tightFor(width: 48, height: 48),
        color: onDark ? Colors.white : Theme.of(context).colorScheme.primary,
        onPressed: busy ? null : onExport,
        icon: busy
            ? SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: onDark ? Colors.white : null,
                ),
              )
            : const Icon(Icons.picture_as_pdf_outlined, size: 22),
      ),
    ],
  );
}

class SettingsGroup extends StatelessWidget {
  const SettingsGroup(this.children, {super.key});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Panel(
    Column(
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const Divider(indent: 54, height: 1),
          child,
        ],
      ],
    ),
    padding: 0,
  );
}

class SettingsRow extends StatelessWidget {
  const SettingsRow(
    this.icon,
    this.label, {
    this.detail,
    this.leading,
    this.tap,
    this.destructive = false,
    super.key,
  });
  final IconData icon;
  final Widget? leading;
  final String label;
  final String? detail;
  final VoidCallback? tap;
  final bool destructive;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tint = destructive
        ? theme.colorScheme.error
        : theme.colorScheme.primary;
    return ListTile(
      onTap: tap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      minLeadingWidth: 24,
      leading: leading ?? Icon(icon, color: tint, size: 21),
      title: Text(
        label,
        style: theme.textTheme.titleSmall?.copyWith(
          fontWeight: FontWeight.w700,
          color: destructive ? tint : null,
        ),
      ),
      subtitle: detail == null
          ? null
          : Text(detail!, style: theme.textTheme.bodySmall),
      trailing: tap != null && !destructive
          ? Icon(
              Icons.chevron_right_rounded,
              color: theme.colorScheme.onSurfaceVariant,
              size: 18,
            )
          : null,
    );
  }
}

class Section extends StatelessWidget {
  const Section(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext c) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Text(text, style: display(20)),
  );
}

class Pill extends StatelessWidget {
  const Pill(this.text, {this.warm = false, super.key});
  final String text;
  final bool warm;
  @override
  Widget build(BuildContext c) => DecoratedBox(
    decoration: BoxDecoration(
      color: warm
          ? const Color(0xffffe5d6)
          : Theme.of(c).colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 10),
      child: Text(
        text,
        style: TextStyle(
          color: warm ? ember : Theme.of(c).colorScheme.onPrimaryContainer,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );
}

class Tide extends CustomPainter {
  const Tide();
  @override
  void paint(Canvas c, Size s) {
    c.clipRect(Offset.zero & s);
    final pen = Paint()
      ..color = aqua.withValues(alpha: .21)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15;
    for (var i = 0; i < 13; i++) {
      final y = s.height * (.10 + i * .085);
      final p = Path()
        ..moveTo(s.width * .25, s.height + 24 + i * 5)
        ..cubicTo(
          s.width * .58,
          s.height * .98,
          s.width * .66,
          y - s.height * .6,
          s.width * 1.12,
          y,
        );
      c.drawPath(p, pen);
    }
  }

  @override
  bool shouldRepaint(Tide old) => false;
}

class HeroPanel extends StatelessWidget {
  const HeroPanel(this.child, {this.tap, super.key});
  final Widget child;
  final VoidCallback? tap;
  @override
  Widget build(BuildContext c) => Material(
    color: deepTone(c),
    borderRadius: BorderRadius.circular(26),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: tap,
      child: CustomPaint(
        painter: const Tide(),
        child: Padding(
          padding: const EdgeInsets.all(21),
          child: DefaultTextStyle(
            style: const TextStyle(
              fontFamily: 'Manrope',
              color: Colors.white,
              fontSize: 14,
            ),
            child: child,
          ),
        ),
      ),
    ),
  );
}

class WaterPlot extends CustomPainter {
  WaterPlot(this.points);
  final List<double> points;
  @override
  void paint(Canvas c, Size s) {
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeJoin = StrokeJoin.round
      ..color = const Color(0xff1592ab);
    if (points.isEmpty) return;
    final p = Path();
    var end = Offset.zero;
    for (var i = 0; i < points.length; i++) {
      end = Offset(
        4 + (s.width - 8) * i / math.max(1, points.length - 1),
        4 + (s.height - 8) * (1 - points[i].clamp(0, 100) / 100),
      );
      if (i == 0) {
        p.moveTo(end.dx, end.dy);
      } else {
        p.lineTo(end.dx, end.dy);
      }
    }
    c.drawPath(
      Path.from(p)
        ..lineTo(end.dx, s.height)
        ..lineTo(4, s.height)
        ..close(),
      Paint()..color = const Color(0x281592ab),
    );
    c.drawPath(p, line);
    c.drawCircle(end, 4, Paint()..color = const Color(0xffdf743e));
  }

  @override
  bool shouldRepaint(WaterPlot old) => old.points != points;
}

class SavedBanner extends StatelessWidget {
  const SavedBanner(this.time, this.retry, {super.key});
  final DateTime time;
  final VoidCallback retry;
  @override
  Widget build(BuildContext c) => Material(
    color: Theme.of(c).colorScheme.secondaryContainer,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Offline · Saved ${MaterialLocalizations.of(c).formatShortDate(time)} · ${TimeOfDay.fromDateTime(time).format(c)}',
              style: Theme.of(c).textTheme.bodySmall,
            ),
          ),
          IconButton(
            tooltip: 'Retry connection',
            onPressed: retry,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
    ),
  );
}
