import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

class WebPlatform {
  WebPlatform._();

  static String? getLocalStorageItem(String key) {
    try {
      return web.window.localStorage.getItem(key);
    } catch (_) {
      return null;
    }
  }

  static void setLocalStorageItem(String key, String value) {
    try {
      web.window.localStorage.setItem(key, value);
    } catch (_) {}
  }

  static void removeLocalStorageItem(String key) {
    try {
      web.window.localStorage.removeItem(key);
    } catch (_) {}
  }

  static void openUrl(String url, [String target = '_blank']) {
    try {
      web.window.open(url, target);
    } catch (_) {}
  }

  static void printHtmlDocument(String html) {
    try {
      final iframe =
          web.document.createElement('iframe') as web.HTMLIFrameElement;
      iframe.style.position = 'fixed';
      iframe.style.right = '0';
      iframe.style.bottom = '0';
      iframe.style.width = '0';
      iframe.style.height = '0';
      iframe.style.border = '0';
      web.document.body?.appendChild(iframe);

      final doc = iframe.contentWindow?.document;
      doc?.open();
      doc?.write(html.toJS);
      doc?.close();

      Future.delayed(const Duration(seconds: 2), () {
        iframe.remove();
      });
    } catch (_) {
      web.window.print();
    }
  }

  static void pickImageFromBrowser(
    void Function(Uint8List bytes, String fileName) onPicked,
  ) {
    try {
      final input = web.document.createElement('input') as web.HTMLInputElement
        ..type = 'file'
        ..accept = 'image/*';
      input.click();
      input.onChange.listen((_) {
        final files = input.files;
        if (files == null || files.length == 0) return;
        final file = files.item(0);
        if (file == null) return;
        final reader = web.FileReader();
        reader.readAsDataURL(file);
        reader.onLoadEnd.listen((_) {
          final result = reader.result?.dartify()?.toString() ?? '';
          final commaIdx = result.indexOf(',');
          if (commaIdx != -1) {
            final base64Str = result.substring(commaIdx + 1);
            final bytes = base64Decode(base64Str);
            onPicked(bytes, file.name);
          }
        });
      });
    } catch (_) {}
  }
}
