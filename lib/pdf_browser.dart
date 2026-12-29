import 'dart:async';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'dart:js_interop';

@JS('printRidge')
external bool _print(String value);
Future<bool> printQuote(String text) async => _print(text);

Future<(String, Uint8List)?> pickMedia(
  bool photo, {
  bool catalogue = false,
}) async {
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = catalogue
        ? 'application/pdf,image/jpeg,image/png,image/webp'
        : photo
        ? 'image/png,image/webp,image/jpeg'
        : 'image/png,image/webp,image/jpeg,video/mp4';
  final result = Completer<web.File?>();
  input.onChange.first.then((_) {
    if (!result.isCompleted) result.complete(input.files?.item(0));
  });
  input.addEventListener(
    'cancel',
    ((web.Event _) {
      if (!result.isCompleted) result.complete(null);
    }).toJS,
  );
  input.click();
  final file = await result.future;
  if (file == null) return null;
  if (file.size > 20971520) {
    throw Exception('Choose a file up to 20 MB');
  }
  return (file.type, (await file.arrayBuffer().toDart).toDart.asUint8List());
}

Future<(String, Uint8List, String)?> pickCatalogue() async {
  final f = await pickMedia(true, catalogue: true);
  return f == null ? null : (f.$1, f.$2, '');
}

Future<Uint8List> deflatePage(Uint8List bytes) async {
  final stream = web.Blob([bytes.toJS].toJS).stream().pipeThrough(
    web.CompressionStream('deflate') as web.ReadableWritablePair,
  );
  return (await web.Response(stream).arrayBuffer().toDart).toDart.asUint8List();
}

Future<bool> exportPages(Uint8List pdf) async {
  final url = web.URL.createObjectURL(
    web.Blob([pdf.toJS].toJS, web.BlobPropertyBag(type: 'application/pdf')),
  );
  (web.HTMLAnchorElement()
        ..href = url
        ..download = 'Quotation.pdf')
      .click();
  Timer(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
  return true;
}
