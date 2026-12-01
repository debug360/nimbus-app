import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'hosting.dart';
import 'security.dart';
import 'theme.dart';
import 'widgets.dart';

/// Carte de console : surface plate, bordure fine (hairline) plutôt qu'ombre
/// lourde — la profondeur vient du contraste, pas du flou.
class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;

  const Panel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final box = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? cardColor(context),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: hairline(context)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
    if (onTap == null) return box;
    return Pressable(
        onTap: onTap, radius: BorderRadius.circular(20), scale: 0.98, child: box);
  }
}

Color hairline(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.07)
        : Colors.black.withValues(alpha: 0.06);

/// Pastille d'état. En construction, un halo respire doucement
/// (seul mouvement en boucle de l'interface : il signale un travail en cours).
class StatusDot extends StatefulWidget {
  final DeployStatus status;
  final double size;
  const StatusDot({super.key, required this.status, this.size = 8});

  @override
  State<StatusDot> createState() => _StatusDotState();
}

class _StatusDotState extends State<StatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(StatusDot old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.status == DeployStatus.building) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.status.color;
    final s = widget.size;
    final reduce = MediaQuery.of(context).disableAnimations;
    return SizedBox(
      width: s * 2.2,
      height: s * 2.2,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final v = Curves.easeOut.transform(_c.value);
          return Stack(
            alignment: Alignment.center,
            children: [
              if (_c.isAnimating && !reduce)
                Container(
                  width: s + s * 1.2 * v,
                  height: s + s * 1.2 * v,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: 0.35 * (1 - v)),
                  ),
                ),
              Container(
                width: s,
                height: s,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Badge d'état « pastille + libellé ».
class StatusPill extends StatelessWidget {
  final DeployStatus status;
  final String? label;
  const StatusPill({super.key, required this.status, this.label});

  @override
  Widget build(BuildContext context) {
    final c = status.color;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final textColor = dark
        ? Color.lerp(c, Colors.white, 0.28)
        : Color.lerp(c, Colors.black, 0.25);
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
      decoration: BoxDecoration(
        color: c.withValues(alpha: dark ? 0.18 : 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatusDot(status: status, size: 7),
          Text(
            label ?? status.label,
            style: TextStyle(
              color: textColor,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Icône de projet (dégradé + glyphe du type).
class ProjectIcon extends StatelessWidget {
  final Project project;
  final double size;
  const ProjectIcon({super.key, required this.project, this.size = 44});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.28),
        gradient: LinearGradient(
          colors: project.gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: project.gradient.last.withValues(alpha: 0.28),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Icon(project.kind.icon, color: Colors.white, size: size * 0.5),
    );
  }
}

/// Jauge de quota. Passe à l'ambre à 75 %, au rouge à 90 %.
class Meter extends StatelessWidget {
  final String label;
  final double used;
  final double total;
  final String unit;
  final IconData icon;

  const Meter({
    super.key,
    required this.label,
    required this.used,
    required this.total,
    required this.unit,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final ratio = total <= 0 ? 0.0 : (used / total).clamp(0.0, 1.0);
    final color = ratio > 0.9
        ? kRed
        : ratio > 0.75
            ? kAmber
            : kBrand;
    String fmt(double v) =>
        v >= 100 ? v.toStringAsFixed(0) : v.toStringAsFixed(1).replaceAll('.', ',');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: subtleText(context)),
            const SizedBox(width: 6),
            Expanded(child: Text(label, style: t.labelMedium)),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: fmt(used), style: t.labelMedium),
                TextSpan(
                    text: ' / ${fmt(total)} $unit',
                    style: t.labelSmall?.copyWith(color: subtleText(context))),
              ]),
              style: tabular,
            ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Stack(
            children: [
              Container(height: 6, color: hairline(context)),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: ratio),
                duration: const Duration(milliseconds: 700),
                curve: E.out,
                builder: (context, v, _) => FractionallySizedBox(
                  widthFactor: v,
                  child: Container(height: 6, color: color),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Graphe en aire, interactif : le doigt survole la courbe et lit la valeur
/// exacte (suivi 1:1, aucun délai). Tracé initial révélé de gauche à droite.
class AreaChart extends StatefulWidget {
  final List<double> values;
  final Color color;
  final double height;
  final String Function(int index, double value) label;
  final List<String> axis;

  const AreaChart({
    super.key,
    required this.values,
    required this.label,
    this.color = kBrand,
    this.height = 150,
    this.axis = const ['00 h', '06 h', '12 h', '18 h', 'Maint.'],
  });

  @override
  State<AreaChart> createState() => _AreaChartState();
}

class _AreaChartState extends State<AreaChart> {
  int? _hover;

  void _track(Offset local, double width) {
    final n = widget.values.length;
    if (n < 2) return;
    final i = ((local.dx / width) * (n - 1)).round().clamp(0, n - 1);
    if (i != _hover) {
      HapticFeedback.selectionClick();
      setState(() => _hover = i);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final values = widget.values;
    final i = _hover;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 20,
          child: AnimatedOpacity(
            opacity: i == null ? 0 : 1,
            duration: D.press,
            child: Text(
              i == null ? '' : widget.label(i, values[i]),
              style: t.labelMedium?.merge(tabular),
            ),
          ),
        ),
        LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (d) => _track(d.localPosition, w),
            onHorizontalDragUpdate: (d) => _track(d.localPosition, w),
            onHorizontalDragEnd: (_) => setState(() => _hover = null),
            onTapDown: (d) => _track(d.localPosition, w),
            onTapUp: (_) => setState(() => _hover = null),
            child: TweenAnimationBuilder<double>(
              key: ValueKey(values.length),
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 900),
              curve: E.out,
              builder: (context, reveal, _) => CustomPaint(
                size: Size(w, widget.height),
                painter: _AreaPainter(
                  values: values,
                  color: widget.color,
                  reveal: reveal,
                  hover: i,
                  grid: hairline(context),
                  bg: cardColor(context),
                ),
              ),
            ),
          );
        }),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final a in widget.axis)
              Text(a,
                  style: t.labelSmall?.copyWith(
                      color: subtleText(context), fontSize: 10.5)),
          ],
        ),
      ],
    );
  }
}

class _AreaPainter extends CustomPainter {
  final List<double> values;
  final Color color;
  final double reveal;
  final int? hover;
  final Color grid;
  final Color bg;

  _AreaPainter({
    required this.values,
    required this.color,
    required this.reveal,
    required this.hover,
    required this.grid,
    required this.bg,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gp = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var k = 0; k <= 3; k++) {
      final y = size.height * k / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gp);
    }
    if (values.length < 2) return;
    final maxV = math.max(1.0, values.reduce(math.max)) * 1.12;
    Offset pt(int i) => Offset(
          size.width * i / (values.length - 1),
          size.height - size.height * values[i] / maxV,
        );

    // Courbe lissée (Catmull-Rom → Bézier).
    final line = Path()..moveTo(pt(0).dx, pt(0).dy);
    for (var i = 0; i < values.length - 1; i++) {
      final p0 = pt(math.max(0, i - 1));
      final p1 = pt(i);
      final p2 = pt(i + 1);
      final p3 = pt(math.min(values.length - 1, i + 2));
      final c1 = p1 + (p2 - p0) / 6;
      final c2 = p2 - (p3 - p1) / 6;
      line.cubicTo(c1.dx, c1.dy, c2.dx, c2.dy, p2.dx, p2.dy);
    }
    final area = Path.from(line)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, -4, size.width * reveal, size.height + 8));
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      line,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();

    final h = hover;
    if (h != null) {
      final p = pt(h);
      canvas.drawLine(Offset(p.dx, 0), Offset(p.dx, size.height),
          Paint()..color = color.withValues(alpha: 0.35)..strokeWidth = 1);
      canvas.drawCircle(p, 6, Paint()..color = bg);
      canvas.drawCircle(p, 4, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_AreaPainter o) =>
      o.values != values ||
      o.reveal != reveal ||
      o.hover != hover ||
      o.color != color ||
      o.bg != bg;
}

/// Mini-courbe pour les lignes de projet.
class Sparkline extends StatelessWidget {
  final List<double> values;
  final Color color;
  const Sparkline({super.key, required this.values, required this.color});

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: const Size(64, 26),
        painter: _SparkPainter(values, color),
      );
}

class _SparkPainter extends CustomPainter {
  final List<double> v;
  final Color color;
  _SparkPainter(this.v, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (v.length < 2) return;
    final maxV = math.max(1.0, v.reduce(math.max));
    final path = Path();
    for (var i = 0; i < v.length; i++) {
      final o = Offset(size.width * i / (v.length - 1),
          size.height - 2 - (size.height - 4) * v[i] / maxV);
      i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_SparkPainter o) => o.v != v || o.color != color;
}

/// Contrôle segmenté avec indicateur qui glisse (même élément, il se déplace :
/// continuité spatiale plutôt qu'un fondu entre deux états).
class Segmented extends StatelessWidget {
  final List<String> items;
  final int index;
  final ValueChanged<int> onChanged;
  const Segmented(
      {super.key,
      required this.items,
      required this.index,
      required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 36,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: 0.06) : const Color(0xFFEDEDF3),
        borderRadius: BorderRadius.circular(12),
      ),
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth / items.length;
        return Stack(
          children: [
            AnimatedPositioned(
              duration: D.ui,
              curve: E.out,
              left: w * index,
              top: 0,
              bottom: 0,
              width: w,
              child: Container(
                decoration: BoxDecoration(
                  color: dark ? const Color(0xFF2A2A33) : Colors.white,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 6,
                        offset: const Offset(0, 2)),
                  ],
                ),
              ),
            ),
            Row(
              children: [
                for (var i = 0; i < items.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (i == index) return;
                        HapticFeedback.selectionClick();
                        onChanged(i);
                      },
                      child: Center(
                        child: Text(
                          items[i],
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight:
                                i == index ? FontWeight.w700 : FontWeight.w500,
                            color: i == index
                                ? Theme.of(context).colorScheme.onSurface
                                : subtleText(context),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );
      }),
    );
  }
}

/// Toast discret en bas d'écran (confirmation d'action).
void toast(BuildContext context, String text, {IconData icon = Icons.check_circle_rounded}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    backgroundColor: const Color(0xFF17171C),
    duration: const Duration(milliseconds: 2200),
    content: Row(
      children: [
        Icon(icon, color: kGreen, size: 18),
        const SizedBox(width: 10),
        Expanded(
            child: Text(text,
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w600))),
      ],
    ),
  ));
}

/// Copie dans le presse-papiers avec confirmation.
/// Si [secret] vaut true, planifie l'effacement automatique après 30 s.
Future<void> copy(
  BuildContext context,
  String value, {
  String? what,
  bool secret = false,
}) async {
  await Clipboard.setData(ClipboardData(text: value));
  HapticFeedback.lightImpact();
  if (secret) {
    SecurityVault.instance.scheduleClipboardWipe(value);
  }
  final suffix = secret && SecurityVault.instance.clipboardAutoClear
      ? ' · effacé dans 30 s'
      : '';
  if (context.mounted) {
    toast(
      context,
      '${what ?? value} copié$suffix',
      icon: secret ? Icons.lock_clock_rounded : Icons.content_copy_rounded,
    );
  }
}

/// Feuille du bas cohérente dans toute la console.
Future<T?> sheet<T>(BuildContext context, WidgetBuilder builder) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    sheetAnimationStyle: AnimationStyle(
      duration: D.sheet,
      reverseDuration: D.ui,
      curve: E.out,
    ),
    builder: (c) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(c).viewInsets.bottom),
      child: builder(c),
    ),
  );
}
