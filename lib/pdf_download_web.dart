import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

Future<bool> downloadPdfBytes(Uint8List bytes, String filename) async {
  final blob = web.Blob(
    <web.BlobPart>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'application/pdf'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  anchor.click();
  web.URL.revokeObjectURL(url);
  return true;
}

Future<bool> sharePdfBytes(Uint8List bytes, String filename) async {
  final file = web.File(
    <web.BlobPart>[bytes.toJS].toJS,
    filename,
    web.FilePropertyBag(type: 'application/pdf'),
  );
  final payload = web.ShareData(
    title: 'Comprobante Cesarín',
    text: 'Muchas gracias por su visita a Cesarín.',
    files: <web.File>[file].toJS,
    url: '',
  );
  if (!web.window.navigator.canShare(payload)) return false;
  await web.window.navigator.share(payload).toDart;
  return true;
}
