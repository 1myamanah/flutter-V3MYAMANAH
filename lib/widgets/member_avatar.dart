import 'package:material_ui/material_ui.dart';

import 'common.dart';

const _photoIndex = <(String, String)>[
  ('Mohamad Sabu', 'assets/images/avatars/mohamad_sabu.jpg'),
  ('Ahmad Faizal', 'assets/images/avatars/a1.png'),
  ('Tan Mei Ling', 'assets/images/avatars/a2.png'),
  ('Arvind Kumar', 'assets/images/avatars/a3.png'),
  ('Nurul Aina', 'assets/images/avatars/a4.png'),
  ('Hafizah', 'assets/images/avatars/a4.png'),
  ('Lim Wei Jian', 'assets/images/avatars/a5.png'),
  ('Siti Zubaidah', 'assets/images/avatars/a6.png'),
  ('Farah Nabila', 'assets/images/avatars/a6.png'),
  ('Muhammad Haziq', 'assets/images/avatars/a8.png'),
  ('Syafiq Roslan', 'assets/images/avatars/a11.png'),
];

String? avatarAssetFor(String name) {
  for (final (needle, asset) in _photoIndex) {
    if (name.contains(needle)) return asset;
  }
  return null;
}

/// Photo avatar for known members, falling back to the initials avatar.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar({
    super.key,
    required this.name,
    this.size = 38,
    this.square = false,
    this.ring = false,
    this.photoUrl,
  });

  final String name;
  final double size;
  final bool square;
  final bool ring;
  final String? photoUrl;

  @override
  Widget build(BuildContext context) {
    final asset = avatarAssetFor(name);
    final fallback = InitialsAvatar(name: name, size: size, square: square);
    final url = photoUrl;
    final Widget image;
    if (url != null && url.isNotEmpty) {
      image = Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => asset == null
            ? fallback
            : Image.asset(asset, width: size, height: size, fit: BoxFit.cover),
      );
    } else if (asset != null) {
      image = Image.asset(
        asset,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      );
    } else {
      return fallback;
    }
    final radius = BorderRadius.circular(square ? size * 0.28 : size / 2);
    return Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: radius,
        border: ring
            ? Border.all(color: Colors.white.withValues(alpha: 0.92), width: 2)
            : null,
        boxShadow: ring
            ? const [
                BoxShadow(
                  color: Color(0x33101828),
                  blurRadius: 10,
                  offset: Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: ClipRRect(borderRadius: radius, child: image),
    );
  }
}
