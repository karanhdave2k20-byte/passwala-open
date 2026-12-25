// Shared event links: which links open an event, and the link the app shares.
import 'package:flutter_test/flutter_test.dart';

import 'package:passwala/services/deep_links.dart';

void main() {
  const id = '0e239cc2-71d8-4727-8018-0f94f5621425';

  test('event id is read from App Links and the app scheme', () {
    expect(DeepLinks.eventIdOf('https://passwala-app-api.onrender.com/e/$id'), id);
    expect(DeepLinks.eventIdOf('passwala://event/$id'), id);
  });

  test('other links are ignored', () {
    expect(DeepLinks.eventIdOf('https://passwala-app-api.onrender.com/privacy'), isNull);
    expect(DeepLinks.eventIdOf('passwala://event/not-an-id'), isNull);
    expect(DeepLinks.eventIdOf('upi://pay?pa=x'), isNull);
  });

  test('the shared link points at the event', () {
    expect(DeepLinks.eventLink(id), endsWith('/e/$id'));
    expect(DeepLinks.eventIdOf(DeepLinks.eventLink(id)), id);
  });
}
