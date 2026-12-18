import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

final Set<String> _registeredViews = {};

Widget addressMap(String url, {double height = 160}) {
  final viewType = 'myamanah-map-${url.hashCode}';
  if (_registeredViews.add(viewType)) {
    ui_web.platformViewRegistry.registerViewFactory(viewType, (int viewId) {
      final iframe = web.HTMLIFrameElement()
        ..src = url
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..style.borderRadius = '14px';
      return iframe;
    });
  }
  return SizedBox(
    height: height,
    child: HtmlElementView(viewType: viewType),
  );
}

void openExternal(String url) {
  web.window.open(url, '_blank');
}
