import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../theme/app_theme.dart';
import '../../utils/web_compat.dart';
import '../../widgets/common.dart';

Future<String?> showNewComplaintDialog(
  BuildContext context, {
  required bool live,
  String initialType = 'TERBUKA',
}) {
  final formKey = GlobalKey<_NewComplaintFormState>();
  return showAppDialog<String>(
    context,
    title: 'Aduan Baharu',
    subtitle: 'Aduan akan didaftarkan atas nama anda.',
    width: 540,
    actions: [
      GhostButton(label: 'Batal', onTap: () => Navigator.of(context).pop()),
      PrimaryButton(
        label: 'Hantar Aduan',
        icon: Icons.send_rounded,
        onTap: () => formKey.currentState?.submit(),
      ),
    ],
    child: _NewComplaintForm(
      key: formKey,
      live: live,
      initialType: initialType,
    ),
  );
}

class _NewComplaintForm extends StatefulWidget {
  const _NewComplaintForm({
    super.key,
    required this.live,
    this.initialType = 'TERBUKA',
  });

  final bool live;
  final String initialType;

  @override
  State<_NewComplaintForm> createState() => _NewComplaintFormState();
}

class _NewComplaintFormState extends State<_NewComplaintForm> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  late String _type = widget.initialType;
  String _priority = 'Sederhana';
  String _attachName = '';
  String _attachData = '';
  Map<String, String> _errors = const {};
  String? _error;
  bool _busy = false;

  static const _priorityValues = {
    'Rendah': 'NORMAL',
    'Sederhana': 'NORMAL',
    'Tinggi': 'URGENT',
  };

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickAttachment({bool camera = false}) async {
    final picked = await pickFileData(
      accept: camera
          ? 'image/*'
          : '.pdf,.jpg,.jpeg,.png,.webp,.doc,.docx,.xls,.xlsx,.csv,.txt',
      maxBytes: 8 * 1024 * 1024,
      camera: camera,
    );
    if (!mounted) return;
    if (picked.tooLarge) {
      showAppSnack(context, 'Saiz lampiran melebihi 8MB.', error: true);
      return;
    }
    final file = picked.file;
    if (file == null) return;
    setState(() {
      _attachName = file.name;
      _attachData = file.dataUrl;
      if (_errors['attachment'] != null) _errors = const {};
    });
  }

  Future<void> submit() async {
    if (_busy) return;
    if (!widget.live) {
      Navigator.of(context).pop('ADUAN/2026/0032');
      return;
    }
    final user = AppSession.instance.user;
    if (user == null) return;
    setState(() {
      _busy = true;
      _error = null;
      _errors = const {};
    });
    try {
      final ref = await Api.createComplaint(
        user: user.id,
        title: _title.text.trim(),
        description: _description.text.trim(),
        type: _type,
        urgency: _priorityValues[_priority] ?? 'NORMAL',
        attachmentName: _attachData.isEmpty ? null : _attachName,
        attachmentData: _attachData.isEmpty ? null : _attachData,
      );
      if (!mounted) return;
      Navigator.of(context).pop(ref);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = error.errors.isEmpty ? error.message : null;
        _errors = error.errors;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = 'Ralat tidak dijangka. Sila cuba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) ...[
          InfoBanner(
            text: _error!,
            icon: Icons.error_outline_rounded,
            tone: StatusTone.danger,
          ),
          const SizedBox(height: 14),
        ],
        AppTextField(
          label: 'Tajuk aduan',
          hint: 'Ringkasan ringkas aduan',
          controller: _title,
          errorText: _errors['title'],
          onChanged: (_) {
            if (_errors.isNotEmpty) setState(() => _errors = const {});
          },
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Kategori',
                    style: T.label.copyWith(
                      fontSize: 12,
                      color: AppColors.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppDropdown(
                    value: _type,
                    width: double.infinity,
                    items: const ['TERBUKA', 'SYSTEM', 'DISPLIN', 'ORGANISASI'],
                    onChanged: (v) => setState(() => _type = v ?? _type),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Keutamaan',
                    style: T.label.copyWith(
                      fontSize: 12,
                      color: AppColors.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppDropdown(
                    value: _priority,
                    width: double.infinity,
                    items: const ['Rendah', 'Sederhana', 'Tinggi'],
                    onChanged: (v) =>
                        setState(() => _priority = v ?? _priority),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        AppTextField(
          label: 'Butiran aduan',
          hint: 'Terangkan isu dengan jelas...',
          maxLines: 4,
          controller: _description,
          errorText: _errors['description'],
          onChanged: (_) {
            if (_errors.isNotEmpty) setState(() => _errors = const {});
          },
        ),
        const SizedBox(height: 14),
        Text(
          'Lampiran (pilihan)',
          style: T.label.copyWith(fontSize: 12, color: AppColors.inkSoft),
        ),
        const SizedBox(height: 8),
        if (_attachData.isEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              GhostButton(
                label: 'Pilih Fail',
                icon: Icons.upload_file_rounded,
                small: true,
                onTap: _pickAttachment,
              ),
              GhostButton(
                label: 'Ambil Gambar',
                icon: Icons.photo_camera_outlined,
                small: true,
                onTap: () => _pickAttachment(camera: true),
              ),
            ],
          )
        else
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF9FAFC),
              borderRadius: BorderRadius.circular(AppRadius.button),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.attach_file_rounded,
                  size: 15,
                  color: AppColors.brand,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _attachName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: T.label.copyWith(
                      fontSize: 11.5,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => setState(() {
                    _attachName = '';
                    _attachData = '';
                  }),
                  child: const Padding(
                    padding: EdgeInsets.all(3),
                    child: Icon(
                      Icons.close_rounded,
                      size: 15,
                      color: AppColors.muted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        if (_errors['attachment'] != null) ...[
          const SizedBox(height: 6),
          Text(
            _errors['attachment']!,
            style: T.label.copyWith(fontSize: 11, color: AppColors.danger),
          ),
        ],
        const SizedBox(height: 14),
        const InfoBanner(
          text: 'Urus setia akan menghubungi anda dalam tempoh 3 hari bekerja.',
        ),
      ],
    );
  }
}
