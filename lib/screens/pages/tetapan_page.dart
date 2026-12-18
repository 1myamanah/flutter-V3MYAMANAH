import 'package:material_ui/material_ui.dart';

import '../../data/api.dart';
import '../../data/mock_data.dart';
import '../../theme/app_theme.dart';
import '../../utils/phone.dart';
import '../../widgets/common.dart';
import '../../widgets/face_capture.dart';
import '../../widgets/member_avatar.dart';
import '../../widgets/loading.dart';

class TetapanPage extends StatefulWidget {
  const TetapanPage({super.key});

  @override
  State<TetapanPage> createState() => _TetapanPageState();
}

class _TetapanPageState extends State<TetapanPage> {
  final _name = TextEditingController(text: 'Ahmad Faizal bin Ismail');
  final _email = TextEditingController(text: myAmanahEmail);
  final _phone = TextEditingController(
    text: formatNationalPhone('012-345 6789'),
  );
  final _orgName = TextEditingController(text: 'Parti Amanah Negara');
  final _orgReg = TextEditingController(text: 'PPM-025-14-12052018');
  final _orgEmail = TextEditingController(text: myAmanahEmail);
  String _orgState = 'Melaka';

  final Map<String, bool> _notify = {
    'Permohonan ahli baharu': true,
    'Yuran & resit bayaran': true,
    'Aduan baharu': true,
    'Ringkasan mingguan': false,
  };
  bool _twoFactor = true;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _orgName.dispose();
    _orgReg.dispose();
    _orgEmail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageHeader(
          eyebrow: 'Tetapan · Akaun & Sistem',
          title: 'Tetapan',
          subtitle: 'Urus profil pentadbir, maklumat pertubuhan, notifikasi dan keselamatan akaun portal.',
          actions: [
            GhostButton(
              label: 'Set Semula',
              icon: Icons.restart_alt_rounded,
              onTap: () => showAppSnack(
                context,
                'Perubahan yang belum disimpan telah dibuang.',
              ),
            ),
            PrimaryButton(
              label: 'Simpan Perubahan',
              icon: Icons.check_rounded,
              onTap: () =>
                  showAppSnack(context, 'Tetapan akaun berjaya disimpan.'),
            ),
          ],
        ),
        const SizedBox(height: 22),
        ResponsiveSplit(
          breakpoint: 1020,
          firstFlex: 3,
          secondFlex: 2,
          first: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                title: 'Profil Pentadbir',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const MemberAvatar(name: 'Ahmad Faizal', size: 56),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ahmad Faizal bin Ismail',
                                style: T.h3.copyWith(fontSize: 14),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Pentadbir · MYA-MLK-0001',
                                style: T.bodySm.copyWith(
                                  fontSize: 11,
                                  color: AppColors.faint,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const StatusChip(
                          label: 'Pentadbir',
                          tone: StatusTone.brand,
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    AppTextField(label: 'Nama penuh', controller: _name),
                    const SizedBox(height: 14),
                    AppTextField(
                      label: 'E-mel akaun',
                      hint: 'youremail@gmail.com',
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                    ),
                    const SizedBox(height: 14),
                    PhoneTextField(label: 'No. telefon', controller: _phone),
                    if (AppSession.instance.user != null) ...[
                      const SizedBox(height: 16),
                      FaceRecordTile(
                        userId: AppSession.instance.user!.id,
                        registeredAt:
                            AppSession.instance.user!.faceRegisteredAt,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: 'Maklumat Organisasi',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      label: 'Nama pertubuhan',
                      controller: _orgName,
                      inputFormatters: const [UpperCaseTextFormatter()],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: AppTextField(
                            label: 'No. pendaftaran',
                            controller: _orgReg,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Negeri',
                                style: T.label.copyWith(
                                  fontSize: 12,
                                  color: AppColors.inkSoft,
                                ),
                              ),
                              const SizedBox(height: 8),
                              AppDropdown(
                                value: _orgState,
                                items: malaysiaStates,
                                onChanged: (v) =>
                                    setState(() => _orgState = v ?? _orgState),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    AppTextField(label: 'E-mel rasmi', controller: _orgEmail),
                    const SizedBox(height: 14),
                    AppTextField(
                      label: 'Alamat berdaftar',
                      controller: TextEditingController(
                        text: 'Wisma Amanah, Jalan Merdeka, 75450 Melaka',
                      ),
                      maxLines: 2,
                    ),
                  ],
                ),
              ),
            ],
          ),
          second: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionCard(
                title: 'Notifikasi',
                trailing: LinkText(
                  label: 'Urus e-mel',
                  onTap: () => showAppSnack(
                    context,
                    'Keutamaan notifikasi e-mel dibuka...',
                  ),
                ),
                child: Column(
                  children: [
                    for (final entry in _notify.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    entry.key,
                                    style: T.label.copyWith(
                                      fontSize: 11.5,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  Text(
                                    entry.value
                                        ? 'Dihantar ke e-mel'
                                        : 'Tidak dihantar',
                                    style: T.bodySm.copyWith(
                                      fontSize: 9.5,
                                      color: AppColors.faint,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: entry.value,
                              activeTrackColor: AppColors.brand,
                              onChanged: (v) =>
                                  setState(() => _notify[entry.key] = v),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: 'Keselamatan',
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Kata laluan',
                                style: T.label.copyWith(
                                  fontSize: 11.5,
                                  color: AppColors.ink,
                                ),
                              ),
                              Text(
                                'Kemas kini terakhir 14 Nov 2026',
                                style: T.bodySm.copyWith(
                                  fontSize: 9.5,
                                  color: AppColors.faint,
                                ),
                              ),
                            ],
                          ),
                        ),
                        LinkText(
                          label: 'Tukar',
                          onTap: () => _changePassword(context),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Pengesahan dua faktor',
                                style: T.label.copyWith(
                                  fontSize: 11.5,
                                  color: AppColors.ink,
                                ),
                              ),
                              Text(
                                _twoFactor
                                    ? 'Aktif melalui e-mel OTP'
                                    : 'Tidak aktif',
                                style: T.bodySm.copyWith(
                                  fontSize: 9.5,
                                  color: AppColors.faint,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          value: _twoFactor,
                          activeTrackColor: AppColors.brand,
                          onChanged: (v) => setState(() => _twoFactor = v),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Sesi aktif',
                                style: T.label.copyWith(
                                  fontSize: 11.5,
                                  color: AppColors.ink,
                                ),
                              ),
                              Text(
                                '2 peranti · Chrome, Android',
                                style: T.bodySm.copyWith(
                                  fontSize: 9.5,
                                  color: AppColors.faint,
                                ),
                              ),
                            ],
                          ),
                        ),
                        LinkText(
                          label: 'Urus',
                          onTap: () => showAppSnack(
                            context,
                            'Senarai sesi aktif dipaparkan...',
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 24),
                    Row(
                      children: [
                        const Icon(
                          Icons.logout_rounded,
                          size: 16,
                          color: AppColors.danger,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Log keluar semua peranti',
                            style: T.label.copyWith(
                              fontSize: 11,
                              color: AppColors.danger,
                            ),
                          ),
                        ),
                        LinkText(
                          label: 'Log keluar',
                          color: AppColors.danger,
                          onTap: () => showAppSnack(
                            context,
                            'Semua sesi lain telah ditamatkan.',
                            error: true,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              SectionCard(
                title: 'Paparan & Demo',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const InfoBanner(
                      icon: Icons.hourglass_bottom_rounded,
                      text:
                          'Pemuat penuh skrin hanya dipaparkan apabila proses melebihi 3 saat, '
                          'dengan logo dan bar kemajuan MYAMANAH.',
                    ),
                    const SizedBox(height: 14),
                    PrimaryButton(
                      label: 'Pratonton Pemuat',
                      icon: Icons.play_circle_outline_rounded,
                      expand: true,
                      onTap: () => AppLoader.demo(context),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Simulasi 4.6 saat · overlay muncul selepas 3 saat',
                      textAlign: TextAlign.center,
                      style: T.bodySm.copyWith(
                        fontSize: 9.5,
                        color: AppColors.faint,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _changePassword(BuildContext context) {
    showAppDialog<void>(
      context,
      title: 'Tukar Kata Laluan',
      width: 460,
      actions: [
        GhostButton(label: 'Batal', onTap: () => Navigator.of(context).pop()),
        PrimaryButton(
          label: 'Kemas Kini',
          onTap: () {
            Navigator.of(context).pop();
            showAppSnack(context, 'Kata laluan berjaya dikemas kini.');
          },
        ),
      ],
      child: Column(
        children: [
          AppTextField(
            label: 'Kata laluan semasa',
            obscure: true,
            controller: TextEditingController(),
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Kata laluan baharu',
            obscure: true,
            controller: TextEditingController(),
          ),
          const SizedBox(height: 14),
          AppTextField(
            label: 'Sahkan kata laluan baharu',
            obscure: true,
            controller: TextEditingController(),
          ),
        ],
      ),
    );
  }
}
