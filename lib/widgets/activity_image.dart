String activityImageFor(String ref) {
  if (ref.contains('KMSY/09')) return 'assets/images/akt_gotong.png';
  if (ref.contains('KMSY')) return 'assets/images/akt_bakti.png';
  if (ref.contains('PEND/08')) return 'assets/images/akt_kursus.png';
  if (ref.contains('PEND')) return 'assets/images/akt_bengkel.png';
  if (ref.contains('KEAG')) return 'assets/images/akt_majlis.png';
  if (ref.contains('SUKN')) return 'assets/images/akt_sukan.png';
  return 'assets/images/akt_bakti.png';
}
