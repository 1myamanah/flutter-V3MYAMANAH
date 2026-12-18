import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import 'common.dart';

class ActivityStatusChip extends StatelessWidget {
  const ActivityStatusChip({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final tone = switch (status) {
      'DONE' => StatusTone.success,
      'ON PROGRESS' => StatusTone.info,
      _ => StatusTone.warning,
    };
    return StatusChip(label: activityStatusLabel(status), tone: tone);
  }
}
