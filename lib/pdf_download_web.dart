import 'dart:html' as html;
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
  final payload = <String, dynamic>{
    'title': 'Comprobante Cesarín',
    'text': 'Muchas gracias por su visita a Cesarín.',
    'files': [file],
  };
  final navigator = html.window.navigator as dynamic;
  final canShare = navigator.canShare(payload) == true;
  if (!canShare) return false;
  await navigator.share(payload);
  return true;
}
