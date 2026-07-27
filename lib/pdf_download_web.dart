import 'dart:html' as html;
import 'dart:js_util' as js_util;
import 'dart:typed_data';

Future<bool> downloadPdfBytes(Uint8List bytes, String filename) async {
  final blob = html.Blob([bytes], 'application/pdf');
  final url = html.Url.createObjectUrlFromBlob(blob);
  final anchor = html.AnchorElement(href: url)..download = filename;
  anchor.click();
  html.Url.revokeObjectUrl(url);
  return true;
}

Future<bool> sharePdfBytes(Uint8List bytes, String filename) async {
  final file = html.File([bytes], filename, {'type': 'application/pdf'});
  final payload = js_util.jsify({
    'title': 'Comprobante Cesarín',
    'text': 'Muchas gracias por su visita a Cesarín.',
    'files': [file],
  });
  final navigator = html.window.navigator;
  final canShare = js_util.callMethod<bool?>(navigator, 'canShare', [payload]) ?? false;
  if (!canShare) return false;
  await js_util.promiseToFuture<void>(js_util.callMethod(navigator, 'share', [payload]));
  return true;
}
