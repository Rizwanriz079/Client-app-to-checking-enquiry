part of 'main.dart';

const ink = Color(0xff172538),
    muted = Color(0xff56677b),
    line = Color(0xffdce6e5),
    red = Color(0xffbf323e);

enum Look {
  lagoon('Lagoon', teal, Color(0xff073f40), Color(0xfff1f6f5)),
  ocean('Atlantic', Color(0xff2856b9), Color(0xff142e63), Color(0xfff3f6fd)),
  clay('Terracotta', Color(0xffa2422a), Color(0xff512e29), Color(0xfffaf5f1));

  const Look(this.label, this.main, this.deep, this.paper);
  final String label;
  final Color main, deep, paper;
  Color get soft => Color.lerp(Colors.white, main, .09)!;
  ThemeData get theme {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: const BorderSide(color: line),
    );
    final base = ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: main).copyWith(
        primary: main,
        secondary: main,
        onSurface: ink,
        surface: Colors.white,
        outlineVariant: line,
      ),
      scaffoldBackgroundColor: paper,
    );
    return base.copyWith(
      dividerColor: line,
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: line),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          side: BorderSide(color: main.withValues(alpha: 0.35)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
        horizontalTitleGap: 12,
        minLeadingWidth: 24,
        iconColor: main,
        titleTextStyle: const TextStyle(
          color: ink,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
        subtitleTextStyle: const TextStyle(
          color: muted,
          fontSize: 14,
          height: 1.4,
        ),
      ),
      appBarTheme: const AppBarTheme(
        centerTitle: true,
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w600,
          color: ink,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        hintStyle: const TextStyle(fontSize: 14, color: muted),
        labelStyle: const TextStyle(fontSize: 14, color: muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: BorderSide(color: main, width: 1.5),
        ),
      ),
      chipTheme: base.chipTheme.copyWith(
        selectedColor: soft,
        side: const BorderSide(color: line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(11)),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        constraints: BoxConstraints(maxWidth: 580),
      ),
    );
  }
}

Look lookOf(BuildContext context) => Look.values.firstWhere(
  (l) => l.main == Theme.of(context).colorScheme.primary,
  orElse: () => Look.lagoon,
);

class RidgeApp extends StatefulWidget {
  final Look initial;
  final List<Task>? preview;
  const RidgeApp({super.key, this.initial = Look.lagoon, this.preview});
  @override
  State<RidgeApp> createState() => _RidgeAppState();
}

class _RidgeAppState extends State<RidgeApp> {
  late Look current = widget.initial;
  Future<void> change(Look l) async {
    setState(() => current = l);
    if (widget.preview == null) {
      try {
        await SharedPreferencesAsync().setString('ridgeLook', l.name);
        if (!kIsWeb && await Launcher.stored() == Launcher.automatic) {
          try {
            await Launcher.automatic.apply(l);
          } catch (_) {
            messenger.currentState?.showSnackBar(
              const SnackBar(
                content: Text(
                  'Theme changed. Check your app icon in Settings.',
                ),
              ),
            );
          }
        }
      } catch (_) {
        if (mounted) {
          messenger.currentState?.showSnackBar(
            const SnackBar(
              content: Text('Theme changed for this session only.'),
            ),
          );
        }
      }
    }
  }

  final messenger = GlobalKey<ScaffoldMessengerState>();
  @override
  Widget build(BuildContext context) => MaterialApp(
    scaffoldMessengerKey: messenger,
    debugShowCheckedModeBanner: false,
    title: 'Ashcrest Roofings',
    theme: current.theme,
    themeAnimationDuration: Duration.zero,
    home: widget.preview == null
        ? const AshSplash()
        : Agenda(preview: widget.preview),
  );
}

TextStyle type(
  double size, {
  Color color = ink,
  FontWeight weight = FontWeight.w500,
}) => TextStyle(
  fontSize: size,
  color: color,
  fontWeight: weight,
  letterSpacing: size >= 19 ? -.6 : 0,
  height: 1.3,
);
BoxDecoration panel({
  Color color = Colors.white,
  double radius = 16,
  Color? border,
}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(radius),
  border: border == null ? null : Border.all(color: border),
);

Future<void> selectLook(BuildContext context) async {
  final app = context.findAncestorStateOfType<_RidgeAppState>();
  final current = lookOf(context);
  final choice = await showModalBottomSheet<Look>(
    context: context,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 0, 22, 26),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Appearance', style: type(22, weight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              'Choose a theme for this device.',
              style: type(14, color: muted),
            ),
            for (final l in Look.values)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Material(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(color: current == l ? l.main : line),
                  ),
                  color: l.paper,
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    leading: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final c in [l.deep, l.main, l.soft])
                          Container(
                            width: 16,
                            height: 34,
                            decoration: panel(color: c, radius: 5),
                          ),
                      ],
                    ),
                    title: Text(
                      l.label,
                      style: type(16, color: l.deep, weight: FontWeight.w600),
                    ),
                    trailing: Icon(
                      current == l ? Icons.check_circle : Icons.circle_outlined,
                      color: l.main,
                    ),
                    onTap: () => Navigator.pop(ctx, l),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
  if (choice != null && app != null && app.mounted) {
    await app.change(choice);
  }
}

