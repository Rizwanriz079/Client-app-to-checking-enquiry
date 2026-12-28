import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge/main.dart';
import 'package:ridge/tasks.dart';

void main() {
  testWidgets('Agenda, reminder, clients, quote and jobs', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final dir = Platform.environment['FLUTTER_ROOT'];
    await tester.runAsync(() async {
      if (dir != null) {
        for (final font in ['Roboto', 'MaterialIcons']) {
          final loader = FontLoader(font);
          for (final f
              in font == 'Roboto'
                  ? [
                      'Roboto-Regular.ttf',
                      'Roboto-Bold.ttf',
                      'Roboto-Black.ttf',
                    ]
                  : ['MaterialIcons-Regular.otf']) {
            final data = File('$dir/bin/cache/artifacts/material_fonts/$f')
                .readAsBytesSync();
            loader.addFont(Future.value(ByteData.sublistView(data)));
          }
          await loader.load();
        }
      }
    });
    final key = GlobalKey();
    final records = [
      Task(
        1,
        'Shashidhar',
        'Gundlupet',
        Activity.quoted,
        now.subtract(const Duration(hours: 2)),
        true,
        [],
        project: 'Homestay',
        phone: '+1 202 555 0143',
        area: 2500,
      ),
      Task(
        2,
        'Anil Kumar',
        'Calicut',
        Activity.visit,
        DateTime(now.year, now.month, now.day, 23, 55),
        false,
        [],
      ),
      Task(
        3,
        'Neha',
        'Manjeri',
        Activity.confirmed,
        now.add(const Duration(days: 1)),
        true,
        [],
      ),
    ];
    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await tester.runAsync(() async {
      await precacheImage(
        const AssetImage('assets/kerala.png'),
        tester.element(find.byType(Scaffold)),
      );
    });
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            fontFamily: 'Roboto',
            colorScheme: ColorScheme.fromSeed(seedColor: teal)
                .copyWith(primary: teal),
            scaffoldBackgroundColor: Colors.white,
            inputDecorationTheme: const InputDecorationTheme(
              border: OutlineInputBorder(),
            ),
          ),
          home: Agenda(preview: records),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> capture(String name) async {
      if (Platform.environment['RIDGE_RENDER'] != 'yes') return;
      await tester.runAsync(() async {
        final r =
            key.currentContext!.findRenderObject() as RenderRepaintBoundary;
        final img = await r.toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        File('../$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
        img.dispose();
      });
    }

    Future<void> tap(String s) async {
      await tester.ensureVisible(find.text(s).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(s).last);
      await tester.pumpAndSettle();
    }

    await tap('Shashidhar');
    await tap('24 hours');

    await tap('Save reminder');
    await tap('Leads');
    expect(find.text('Shashidhar'), findsOneWidget);
    await tap('Quotes');
    await tap('Shashidhar');
    await tester.ensureVisible(
      find.text('₹2,12,500', skipOffstage: false).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('₹2,12,500'), findsOneWidget);
    await capture('Ridge-Edit');
    await tap('Preview quotation');
    expect(find.textContaining('₹9,62,500'), findsOneWidget);
    await capture('Ridge-Preview');
    await tap('Review WhatsApp message');
    await capture('Ridge-WhatsApp');
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byType(BackButton).first);
      await tester.pumpAndSettle();
    }
    await tap('Jobs');
    expect(find.text('Neha'), findsOneWidget);
  });
}
