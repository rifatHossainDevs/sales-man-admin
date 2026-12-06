import 'dart:typed_data';

class WebPlatform {
  WebPlatform._();

  static final Map<String, String> _memoryStorage = {};

  static String? getLocalStorageItem(String key) => _memoryStorage[key];

  static void setLocalStorageItem(String key, String value) {
    _memoryStorage[key] = value;
  }

  static void removeLocalStorageItem(String key) {
    _memoryStorage.remove(key);
  }

  static void openUrl(String url, [String target = '_blank']) {}

  static void printHtmlDocument(String html) {}

  static void pickImageFromBrowser(
    void Function(Uint8List bytes, String fileName) onPicked,
  ) {}
}
