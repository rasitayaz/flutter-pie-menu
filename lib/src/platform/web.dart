import 'package:web/web.dart' as web;

import 'base.dart';

BasePlatform getPlatform() => _WebPlatform();

/// Web implementation of [BasePlatform].
class _WebPlatform implements BasePlatform {
  @override
  dynamic listenContextMenu({required bool shouldPreventDefault}) {
    const contextMenu = web.EventStreamProvider<web.MouseEvent>('contextmenu');
    return contextMenu.forTarget(web.document).listen((event) {
      if (shouldPreventDefault) {
        event.preventDefault();
      }
    });
  }
}
