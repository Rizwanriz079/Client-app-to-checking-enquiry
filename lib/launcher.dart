part of 'main.dart';

enum Launcher {
  automatic('Follow app theme', teal),
  tealIcon('Teal', teal),
  black('Black', Color(0xff101113)),
  white('White', Colors.white),
  atlantic('Atlantic', Color(0xff2856b9)),
  terracotta('Terracotta', Color(0xffa2422a));

  final String label;
  final Color color;
  const Launcher(this.label, this.color);
  Launcher resolve(Look l) => this != automatic
      ? this
      : switch (l) {
          Look.lagoon => tealIcon,
          Look.ocean => atlantic,
          Look.clay => terracotta,
        };
  static const channel = MethodChannel('ridge/icon');
  static Future<Launcher> stored() async {
    final name = await SharedPreferencesAsync().getString('launcherChoice');
    return values.where((v) => v.name == name).firstOrNull ?? tealIcon;
  }

  Future<void> apply(Look look) async {
    await channel.invokeMethod<void>('set', resolve(look).label);
    await SharedPreferencesAsync().setString('launcherChoice', name);
  }
}

class _RoofMark extends CustomPainter {
  final bool white;
  const _RoofMark(this.white);
  @override
  void paint(Canvas c, Size s) {
    c.scale(s.width / 1254, s.height / 1254);
    final r = Path()
      ..moveTo(331, 515)
      ..lineTo(560, 341)
      ..lineTo(757, 497)
      ..lineTo(888, 497)
      ..cubicTo(950, 580, 900, 722, 780, 722)
      ..lineTo(750, 722)
      ..lineTo(902, 911)
      ..lineTo(745, 911)
      ..lineTo(599, 722)
      ..lineTo(508, 722)
      ..lineTo(508, 911)
      ..lineTo(388, 911)
      ..lineTo(388, 611)
      ..lineTo(711, 611)
      ..quadraticBezierTo(792, 611, 724, 562)
      ..lineTo(560, 441)
      ..lineTo(331, 610)
      ..close();
    c.drawPath(r, Paint()..color = white ? ink : Colors.white);
    c.drawPath(
      Path()
        ..moveTo(560, 341)
        ..lineTo(693, 341)
        ..lineTo(888, 497)
        ..lineTo(756, 497)
        ..close(),
      Paint()..color = const Color(0xfffa8b14),
    );
  }

  @override
  bool shouldRepaint(_RoofMark old) => old.white != white;
}

Future<void> chooseLauncher(BuildContext context) async {
  final look = lookOf(context);
  final messenger = ScaffoldMessenger.of(context);
  try {
    final current = await Launcher.stored();
    if (!context.mounted) return;
    final value = await showModalBottomSheet<Launcher>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 22),
          children: [
            const Text('App icon', style: heading),
            const SizedBox(height: 6),
            const Text(
              'Changes the Ridge icon on this device. Your home screen may take a moment to refresh.',
            ),
            const SizedBox(height: 12),
            for (final item in Launcher.values)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: item.resolve(look).color,
                    border: Border.all(color: line),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: CustomPaint(
                    painter: _RoofMark(item == Launcher.white),
                  ),
                ),
                title: Text(item.label),
                trailing: Icon(
                  item == current
                      ? Icons.check_circle
                      : Icons.radio_button_unchecked,
                  color: item == current ? look.main : muted,
                ),
                onTap: () => Navigator.pop(ctx, item),
              ),
          ],
        ),
      ),
    );
    if (value == null) return;
    await value.apply(look);
    if (messenger.mounted) {
      messenger.showSnackBar(
        SnackBar(content: Text('App icon · ${value.label}')),
      );
    }
  } catch (_) {
    if (messenger.mounted) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text(
            'Could not change the home screen icon on this device.',
          ),
        ),
      );
    }
  }
}
