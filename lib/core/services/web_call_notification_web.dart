import 'dart:html' as html;
import 'dart:js' as js;

html.Notification? _activeCallNotification;

/// Shows a Browser Notification when an incoming call arrives while the tab is
/// in the background (or not focused).
void showIncomingCallWebNotification({
  required String callerName,
  required bool isVideo,
  required String roomId,
}) {
  try {
    if (!html.Notification.supported) return;
    if (html.Notification.permission != 'granted') return;
    // Only notify via OS/browser banner when tab is hidden or unfocused.
    final isHidden = html.document.hidden == true;
    if (!isHidden) return;

    _activeCallNotification?.close();
    final kind = isVideo ? 'Video Call' : 'Voice Call';
    _activeCallNotification = html.Notification(
      'Incoming $kind',
      body: '$callerName is calling in Watchy room',
      icon: 'icons/Icon-192.png',
      tag: 'watchy-call-$roomId',
    );
    _activeCallNotification!.onClick.listen((_) {
      try {
        js.context.callMethod('focus');
      } catch (_) {}
      _activeCallNotification?.close();
    });
  } catch (_) {}
}

void clearIncomingCallWebNotification() {
  try {
    _activeCallNotification?.close();
  } catch (_) {}
  _activeCallNotification = null;
}
