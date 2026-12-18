import 'file_download_stub.dart'
    if (dart.library.html) 'file_download_web.dart'
    as impl;

const kPerlembagaanPdf =
    'docs/PERLEMBAGAAN-PARTI-AMANAH-NEGARA-PINDAAN-2023.pdf';
const kPerlembagaanName = 'Perlembagaan Parti Amanah Negara 2023.pdf';

Future<void> downloadPerlembagaan() =>
    impl.downloadFile(kPerlembagaanPdf, kPerlembagaanName);

Future<void> downloadBytes(
  List<int> bytes,
  String filename, {
  String type = 'application/octet-stream',
}) => impl.downloadBytes(bytes, filename, type);
