import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../data/api.dart';
import '../data/face_engine.dart';
import '../theme/app_theme.dart';
import 'common.dart';

Future<Uint8List?> pickFaceCapture(BuildContext context) {
  return showDialog<Uint8List>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0x990D1526),
    builder: (_) => const FaceCaptureDialog(),
  );
}

class FaceCaptureDialog extends StatefulWidget {
  const FaceCaptureDialog({super.key});

  @override
  State<FaceCaptureDialog> createState() => _FaceCaptureDialogState();
}

class _FaceCaptureDialogState extends State<FaceCaptureDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scan = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );
  CameraController? _camera;
  String? _error;
  bool _starting = false;
  bool _capturing = false;

  @override
  void initState() {
    super.initState();
    _open();
  }

  @override
  void dispose() {
    _scan.dispose();
    _camera?.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final previous = _camera;
    _camera = null;
    await previous?.dispose();
    if (!mounted) return;
    setState(() {
      _error = null;
      _starting = true;
    });
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('no-camera', 'Tiada kamera.');
      }
      final front = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        front,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _camera = controller;
        _starting = false;
      });
      _scan.repeat(reverse: true);
    } on CameraException catch (error) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error = _friendlyError(error);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _starting = false;
        _error = 'Kamera tidak dapat dibuka. Sila cuba lagi.';
      });
    }
  }

  String _friendlyError(CameraException error) {
    switch (error.code) {
      case 'CameraAccessDenied':
      case 'CameraAccessDeniedWithoutPrompt':
      case 'CameraAccessRestricted':
      case 'cameraPermission':
        return 'Akses kamera ditolak. Benarkan akses kamera pada peranti atau pelayar anda, kemudian cuba lagi.';
      case 'CameraNotFound':
      case 'no-camera':
        return 'Tiada kamera dikesan pada peranti ini.';
      default:
        return 'Kamera tidak dapat dibuka. Sila cuba lagi.';
    }
  }

  Future<void> _capture() async {
    final camera = _camera;
    if (camera == null || _capturing) return;
    setState(() => _capturing = true);
    try {
      final shot = await camera.takePicture();
      final bytes = await shot.readAsBytes();
      if (!mounted) return;
      Navigator.of(context).pop(bytes);
    } on CameraException {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _error = 'Gagal mengambil gambar. Sila cuba lagi.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _capturing = false;
        _error = 'Gagal mengambil gambar. Sila cuba lagi.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = _camera != null;
    return Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Imbas Muka',
                      style: T.h3.copyWith(fontSize: 17),
                    ),
                  ),
                  InkWell(
                    onTap: () => Navigator.of(context).pop(),
                    borderRadius: BorderRadius.circular(8),
                    child: const SizedBox(
                      width: 32,
                      height: 32,
                      child: Icon(
                        Icons.close_rounded,
                        size: 19,
                        color: AppColors.faint,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Letakkan wajah anda di tengah bingkai. Pastikan pencahayaan mencukupi.',
                  style: T.bodySm.copyWith(fontSize: 11.5, height: 1.45),
                ),
              ),
              const SizedBox(height: 14),
              _preview(),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.dangerSoft,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: AppColors.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 16,
                        color: AppColors.danger,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: T.bodySm.copyWith(
                            fontSize: 11,
                            color: AppColors.danger,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: GhostButton(
                      label: 'Batal',
                      onTap: _capturing
                          ? null
                          : () => Navigator.of(context).pop(),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: PrimaryButton(
                      label: _error != null ? 'Cuba Lagi' : 'Tangkap Muka',
                      icon: _error != null
                          ? Icons.refresh_rounded
                          : Icons.camera_front_rounded,
                      busy: _starting || _capturing,
                      onTap: _error != null ? _open : (ready ? _capture : null),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preview() {
    final camera = _camera;
    if (camera == null) {
      return Container(
        height: 280,
        decoration: BoxDecoration(
          color: const Color(0xFF0D1526),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_starting)
                const SizedBox(
                  width: 26,
                  height: 26,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white70,
                  ),
                )
              else
                const Icon(
                  Icons.videocam_off_outlined,
                  size: 30,
                  color: Colors.white54,
                ),
              const SizedBox(height: 12),
              Text(
                _starting ? 'Menyediakan kamera...' : 'Kamera tidak tersedia',
                style: T.bodySm.copyWith(fontSize: 12, color: Colors.white70),
              ),
            ],
          ),
        ),
      );
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: SizedBox(
        height: 300,
        child: LayoutBuilder(
          builder: (context, box) {
            final ratio = camera.value.aspectRatio;
            return Stack(
              fit: StackFit.expand,
              children: [
                FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: box.maxWidth,
                    height: box.maxWidth / ratio,
                    child: CameraPreview(camera),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x33000000),
                        Color(0x00000000),
                        Color(0x33000000),
                      ],
                      stops: [0, 0.35, 1],
                    ),
                  ),
                ),
                Center(
                  child: SizedBox(
                    width: 200,
                    height: 262,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: const BorderRadius.all(
                              Radius.elliptical(100, 131),
                            ),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.9),
                              width: 3,
                            ),
                          ),
                        ),
                        ClipRRect(
                          borderRadius: const BorderRadius.all(
                            Radius.elliptical(100, 131),
                          ),
                          child: AnimatedBuilder(
                            animation: _scan,
                            builder: (context, child) {
                              return Align(
                                alignment: Alignment(0, _scan.value * 2 - 1),
                                child: Container(
                                  height: 2,
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.85),
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class FaceRecordTile extends StatefulWidget {
  const FaceRecordTile({
    super.key,
    required this.userId,
    this.registeredAt,
    this.onRecorded,
  });

  final int userId;
  final String? registeredAt;
  final VoidCallback? onRecorded;

  @override
  State<FaceRecordTile> createState() => _FaceRecordTileState();
}

class _FaceRecordTileState extends State<FaceRecordTile> {
  String? _registeredAt;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _registeredAt =
        AppSession.instance.faceStampFor(widget.userId) ?? widget.registeredAt;
  }

  Future<void> _record() async {
    final bytes = await pickFaceCapture(context);
    if (bytes == null || !mounted) return;
    setState(() => _saving = true);
    FaceScan? scan;
    try {
      scan = await describeFace(bytes);
    } on FaceScanException catch (error) {
      if (!mounted) return;
      if (!error.engineUnavailable) {
        setState(() => _saving = false);
        showAppSnack(context, faceScanError(error), error: true);
        return;
      }
    }
    if (!mounted) return;
    if (scan != null) {
      final issue = faceScanIssue(scan);
      if (issue != null) {
        setState(() => _saving = false);
        showAppSnack(context, issue, error: true);
        return;
      }
    }
    try {
      final enrollment = await Api.registerFace(
        userId: widget.userId,
        image: bytes,
        descriptor: scan?.descriptor,
      );
      if (!mounted) return;
      AppSession.instance.faceRecorded(widget.userId, enrollment.registeredAt);
      setState(() {
        _saving = false;
        _registeredAt = enrollment.registeredAt;
      });
      widget.onRecorded?.call();
      showAppSnack(
        context,
        scan == null
            ? 'Foto muka direkod. Pengenalan automatik tidak tersedia pada pelayar ini.'
            : 'Muka direkod (${enrollment.samples} sampel). Rakam semula dengan cermin mata atau pelitup untuk ketepatan lebih baik.',
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnack(context, error.message, error: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      showAppSnack(
        context,
        'Rekod muka gagal disimpan. Sila cuba lagi.',
        error: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final registered = (_registeredAt ?? '').isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.line),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: registered ? AppColors.successSoft : AppColors.brandSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.face_retouching_natural_rounded,
              size: 21,
              color: registered ? AppColors.success : AppColors.brandDeep,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pengesahan Muka',
                  style: T.label.copyWith(fontSize: 12.5, color: AppColors.ink),
                ),
                const SizedBox(height: 2),
                Text(
                  registered ? 'Direkod pada ${formatApiDate(_registeredAt!)}' : 'Belum direkod · imbas 2–3 kali (tanpa/dengan cermin mata atau pelitup)',
                  style: T.bodySm.copyWith(
                    fontSize: 10.5,
                    color: AppColors.faint,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          GhostButton(
            label: registered ? 'Kemas Kini' : 'Rekod Muka',
            icon: Icons.camera_front_rounded,
            small: true,
            onTap: _saving ? null : _record,
          ),
        ],
      ),
    );
  }
}
