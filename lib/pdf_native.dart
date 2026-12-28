import 'package:flutter/services.dart';

Future<bool> printQuote(String text) async =>
    await const MethodChannel('ridge/pdf').invokeMethod<bool>('save', text) ??
    false;

Future<(String, Uint8List)?> pickMedia(bool photo) async {
  final data = await const MethodChannel('ridge/media')
      .invokeMapMethod<String, dynamic>(photo ? 'photo' : 'media');
  if (data == null) return null;
  return (data['mime'] as String, data['bytes'] as Uint8List);
}

Future<(String, Uint8List, String)?> pickCatalogue() async {
  final result = await const MethodChannel('ridge/media')
      .invokeMapMethod<String, dynamic>('catalogue');
  if (result == null) return null;
  return (
    result['mime'] as String,
    result['bytes'] as Uint8List,
    result['text'] as String? ?? '',
  );
}
