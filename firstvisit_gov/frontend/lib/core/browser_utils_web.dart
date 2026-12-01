import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

class BrowserUtils {
  static Future<String> requestNotificationPermission() async {
    try {
      final result = await web.Notification.requestPermission().toDart;
      return result.toDart;
    } catch (_) {
      return 'denied';
    }
  }

  static String getNotificationPermission() {
    try {
      return web.Notification.permission;
    } catch (_) {
      return 'unsupported';
    }
  }

  static void showBrowserNotification(String title, String body) {
    try {
      if (web.Notification.permission == 'granted') {
        web.Notification(
          title,
          web.NotificationOptions(body: body),
        );
      }
    } catch (_) {}
  }

  static void downloadBytes(Uint8List bytes, String filename, String mimeType) {
    try {
      final blobParts = <JSAny>[bytes.toJS].toJS;
      final blob = web.Blob(blobParts, web.BlobPropertyBag(type: mimeType));
      final url = web.URL.createObjectURL(blob);
      final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
      anchor.href = url;
      anchor.download = filename;
      anchor.click();
      web.URL.revokeObjectURL(url);
    } catch (_) {}
  }
}
