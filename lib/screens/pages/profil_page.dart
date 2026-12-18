import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import 'member_detail_page.dart';

class ProfilPage extends StatelessWidget {
  const ProfilPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AppSession.instance.user;
    if (user == null) {
      return const SizedBox.shrink();
    }
    return MemberDetailPage(
      key: ValueKey('profil-${user.id}'),
      member: user.toMember(),
      embedded: true,
      profileMode: true,
    );
  }
}
