import 'dart:typed_data';

class BrowserUtils {
  static Future<String> requestNotificationPermission() async => 'unsupported';

  static String getNotificationPermission() => 'unsupported';

  static void showBrowserNotification(String title, String body) {}

  static void downloadBytes(Uint8List bytes, String filename, String mimeType) {}
}
