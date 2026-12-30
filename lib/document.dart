part of 'main.dart';

class QuotePage extends CustomPainter {
  final List<(String, int)> rows = [];
  final bool modern;
  final int number;
  QuotePage(this.modern, this.number);
  TextPainter lineText(String text, int kind) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: [14.0, 21.0, 17.0, 12.0][kind],
        height: 1.35,
        fontWeight: kind == 0 ? FontWeight.normal : FontWeight.bold,
        color: kind == 1 && modern
            ? Colors.white
            : kind == 2
            ? teal
            : kind == 3
            ? muted
            : ink,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout(maxWidth: 499);
  static List<QuotePage> layout(String message, bool modern) {
    final pages = [QuotePage(modern, 1)];
    double y = 50;
    final lines = message.replaceAll('*', '').split('\n');
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      final kind = i == 0
          ? 1
          : (line.startsWith('Estimated total') || line.startsWith('Total:'))
          ? 2
          : i == 1
          ? 3
          : 0;
      var rest = line;
      while (rest.isNotEmpty) {
        final p = pages.last.lineText(rest, kind);
        final end = p.getLineBoundary(const TextPosition(offset: 0)).end;
        final chunk = end > 0 ? rest.substring(0, end) : rest;
        p.dispose();
        final measured = pages.last.lineText(chunk.trimRight(), kind);
        final height =
            measured.height +
            (kind == 2
                ? 28
                : kind == 1
                ? 18
                : 10);
        measured.dispose();
        if (y + height > 773) {
          pages.add(QuotePage(modern, pages.length + 1));
          y = 50;
        }
        pages.last.rows.add((chunk.trimRight(), kind));
        y += height;
        rest = rest.substring(chunk.length).trimLeft();
      }
    }
    return pages;
  }

  @override
  void paint(Canvas canvas, Size size) {
    void block(double x, double y, double width, double height, Color color) =>
        canvas.drawRect(
          Rect.fromLTWH(x, y, width, height),
          Paint()..color = color,
        );
    block(0, 0, 595, 842, Colors.white);
    block(0, 0, 595, modern ? 12 : 5, modern ? const Color(0xffec782c) : teal);
    if (modern) block(0, 12, 12, 830, const Color(0xff063f40));
    double y = 50;
    for (final (line, kind) in rows) {
      final p = lineText(line, kind);
      if (kind == 1 && modern)
        block(32, y - 9, 531, p.height + 18, const Color(0xff063f40));
      if (kind == 2) {
        y += 10;
        block(32, y - 7, 531, p.height + 15, const Color(0xffe3f5ef));
        block(32, y - 7, 4, p.height + 15, teal);
      }
      final split = line.indexOf(': ');
      final amount = split > 0 ? line.substring(split + 2) : '';
      if ((kind == 0 || kind == 2) && amount.contains('₹') && p.height < 32) {
        final key = lineText(line.substring(0, split), kind);
        final value = lineText(amount, kind);
        if (key.width + value.width < 475) {
          if (kind == 0) block(48, y + p.height + 4, 499, 0.7, const Color(0xffdfe8e7));
          key.paint(canvas, Offset(48, y));
          value.paint(canvas, Offset(547 - value.width, y));
        } else {
          p.paint(canvas, Offset(48, y));
        }
        key.dispose();
        value.dispose();
      } else {
        p.paint(canvas, Offset(48, y));
      }
      y += p.height + (kind == 2 || kind == 1 ? 18 : 10);
      p.dispose();
    }
    block(48, 786, 499, 1, const Color(0xffc7d6d5));
    final foot = lineText('Page $number', 3);
    foot.paint(canvas, Offset(547 - foot.width, 797));
    final label = lineText('ROOFING   /   QUOTATION', 3);
    label.paint(canvas, const Offset(48, 797));
    label.dispose();
    foot.dispose();
  }

  @override
  bool shouldRepaint(QuotePage oldDelegate) => true;
}

// A4 pages use the same Flutter text shaping for the preview and export.
Future<Uint8List> quoteFile(List<QuotePage> pages) async {
  final out = BytesBuilder(copy: false), offsets = <int>[];
  void write(String s) => out.add(ascii.encode(s));
  void obj(String s) {
    offsets.add(out.length);
    write('${offsets.length} 0 obj\n$s\n');
  }

  write('%PDF-1.4\n');
  obj('<< /Type /Catalog /Pages 2 0 R >>\nendobj');
  obj(
    '<< /Type /Pages /Count ${pages.length} /Kids [${List.generate(pages.length, (i) => "${3 + i * 3} 0 R").join(" ")}] >>\nendobj',
  );
  for (final page in pages) {
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder)..scale(2);
    page.paint(c, const Size(595, 842));
    final pic = recorder.endRecording();
    final image = await pic.toImage(1190, 1684);
    pic.dispose();
    final rgba = (await image.toByteData())!.buffer.asUint8List();
    image.dispose();
    final rgb = Uint8List(1190 * 1684 * 3);
    for (int i = 0, j = 0; i < rgba.length; i += 4) {
      rgb[j++] = rgba[i];
      rgb[j++] = rgba[i + 1];
      rgb[j++] = rgba[i + 2];
    }
    final data = await deflatePage(rgb);
    final n = offsets.length + 1;
    obj(
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /XObject << /Picture ${n + 2} 0 R >> >> /Contents ${n + 1} 0 R >>\nendobj',
    );
    const draw = 'q 595 0 0 842 0 0 cm /Picture Do Q';
    obj('<< /Length ${draw.length} >>\nstream\n$draw\nendstream\nendobj');
    obj(
      '<< /Type /XObject /Subtype /Image /Width 1190 /Height 1684 /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /FlateDecode /Length ${data.length} >>\nstream',
    );
    out.add(data);
    write('\nendstream\nendobj\n');
  }
  final start = out.length;
  write('xref\n0 ${offsets.length + 1}\n0000000000 65535 f \n');
  for (final o in offsets) {
    write('${o.toString().padLeft(10, "0")} 00000 n \n');
  }
  write(
    'trailer\n<< /Size ${offsets.length + 1} /Root 1 0 R >>\nstartxref\n$start\n%%EOF\n',
  );
  return out.takeBytes();
}

class PdfChoice extends StatefulWidget {
  final String message;
  final Data design;
  final VoidCallback change;
  const PdfChoice(this.message, this.design, this.change, {super.key});
  @override
  State<PdfChoice> createState() => _PdfChoiceState();
}

class _PdfChoiceState extends State<PdfChoice> {
  bool busy = false;
  @override
  Widget build(BuildContext context) {
    final enabled = widget.design['pdf'] == true,
        modern = widget.design['style'] == 'modern';
    final pages = enabled
        ? QuotePage.layout(widget.message, modern)
        : <QuotePage>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Share quotation as PDF'),
          subtitle: Text(enabled ? 'PDF document · select a style' : 'WhatsApp text message'),
          value: enabled,
          onChanged: busy
              ? null
              : (v) {
                  widget.design['pdf'] = v;
                  widget.change();
                },
        ),
        if (!enabled)
          SelectableText(widget.message.replaceAll('*', ''))
        else ...[
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Classic')),
              ButtonSegment(value: true, label: Text('Modern')),
            ],
            selected: {modern},
            onSelectionChanged: busy
                ? null
                : (v) {
                    widget.design['style'] = v.first ? 'modern' : 'classic';
                    widget.change();
                  },
          ),
          for (final p in pages)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: DecoratedBox(
                decoration: BoxDecoration(border: Border.all(color: line)),
                child: Padding(
                  padding: const EdgeInsets.all(1),
                  child: AspectRatio(
                    aspectRatio: 595 / 842,
                    child: FittedBox(
                      child: CustomPaint(
                        size: const Size(595, 842),
                        painter: p,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          OutlinedButton.icon(
            icon: const Icon(Icons.picture_as_pdf),
            label: Text(
              busy
                  ? 'Preparing PDF…'
                  : kIsWeb
                  ? 'Download PDF'
                  : 'Save & share PDF',
            ),
            onPressed: busy
                ? null
                : () async {
                    setState(() => busy = true);
                    String info;
                    try {
                      final bytes = await quoteFile(pages);
                      if (!mounted) return;
                      final saved = await exportPages(bytes);
                      info = saved
                          ? '${kIsWeb ? "Download started" : "Saved in Downloads"} · ${(bytes.length / 1024).ceil()} KB'
                          : 'Styled PDF needs Android 10 or newer.';
                      if (!saved)
                        await printQuote(widget.message.replaceAll('*', ''));
                    } catch (e) {
                      info = e is PlatformException && e.code == 'share'
                          ? 'Saved in Downloads. Share from Files.'
                          : 'Unable to export PDF. Please try again.';
                    }
                    if (mounted) {
                      setState(() => busy = false);
                      ScaffoldMessenger.of(this.context)
                          .showSnackBar(SnackBar(content: Text(info)));
                    }
                  },
          ),
        ],
      ],
    );
  }
}
