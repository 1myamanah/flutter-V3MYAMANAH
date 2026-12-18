import 'package:flutter/widgets.dart';

import 'map_embed_stub.dart'
    if (dart.library.js_interop) 'map_embed_web.dart'
    as impl;

String mapsEmbedUrl(String address) =>
    'https://maps.google.com/maps?q=${Uri.encodeComponent(address)}&z=16&output=embed';

String mapsOpenUrl(String address) =>
    'https://www.google.com/maps/search/?api=1&query=${Uri.encodeQueryComponent(address)}';

Widget addressMap(String address, {double height = 160}) =>
    impl.addressMap(mapsEmbedUrl(address), height: height);

void openMaps(String address) => impl.openExternal(mapsOpenUrl(address));
