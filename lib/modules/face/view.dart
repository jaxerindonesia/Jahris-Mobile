import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/config/env.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_snackbar.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/primary_button.dart';
import '../../core/widgets/status_chip.dart';
import '../auth/provider.dart';
import 'model.dart';
import 'provider.dart';

// TODO-DESIGN: Stitch belum memiliki layar face enrollment/camera. Tampilan ini
// mengikuti design system Executive Deep Glass dan perlu diselaraskan bila
// desain khusus face recognition sudah tersedia.
class FaceConsentView extends ConsumerWidget {
  const FaceConsentView({required this.employeeId, super.key});

  final String employeeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(faceProvider);
    return _FaceScaffold(
      title: 'Persetujuan Data Biometrik',
      child: ListView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        children: [
          const SizedBox(height: AppSpacing.xl),
          const Icon(
            Icons.face_retouching_natural_rounded,
            size: 72,
            color: AppColors.primary,
          ),
          const SizedBox(height: AppSpacing.xl),
          Text(
            'Sebelum mendaftarkan wajah',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: AppSpacing.md),
          const GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'JAHRIS akan mengambil beberapa foto wajah untuk membuat data referensi di server perusahaan.',
                ),
                SizedBox(height: AppSpacing.md),
                _ConsentPoint(
                  icon: Icons.cloud_outlined,
                  text: 'Keputusan kecocokan wajah dilakukan oleh server, bukan di perangkat.',
                ),
                _ConsentPoint(
                  icon: Icons.delete_sweep_outlined,
                  text: 'Foto sementara dihapus dari cache setelah selesai dikirim.',
                ),
                _ConsentPoint(
                  icon: Icons.lock_outline_rounded,
                  text: 'Data dikirim melalui HTTPS dengan token akun Anda dan tidak disimpan ke galeri.',
                ),
                SizedBox(height: AppSpacing.sm),
                Text(
                  'Dengan memilih “Setuju dan lanjut”, Anda menyetujui penggunaan data biometrik untuk verifikasi kehadiran.',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          PrimaryButton(
            label: 'Setuju dan lanjut',
            icon: Icons.verified_user_outlined,
            isLoading: state.isProcessing,
            onPressed: () async {
              final saved = await ref
                  .read(faceProvider.notifier)
                  .saveConsent(employeeId, true);
              if (context.mounted && saved) {
                context.go('/face/enroll/$employeeId?self=true');
              }
            },
          ),
          if (state.errorMessage case final message?) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.danger),
            ),
          ],
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton(
            onPressed: state.isProcessing
                ? null
                : () async {
                    final saved = await ref
                        .read(faceProvider.notifier)
                        .saveConsent(employeeId, false);
                    if (!saved) return;
                    ref.read(authProvider.notifier).resolveFaceEnrollment();
                    if (context.mounted) context.go('/dashboard');
                  },
            child: const Text('Tolak'),
          ),
        ],
      ),
    );
  }
}

class FaceCameraView extends ConsumerWidget {
  const FaceCameraView({required this.args, super.key});

  final FaceFlowArgs args;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(faceProvider);
    final controller = ref.read(faceProvider.notifier).cameraController;
    // Gagal scan/layanan: tampilkan toast seperti halaman lain, bukan teks
    // di bawah. Halaman hasil (result) sudah punya pesannya sendiri.
    ref.listen(faceProvider, (previous, next) {
      // Verifikasi berhasil: langsung kembali ke Home; Home yang
      // mengirim absensi dan menampilkan toast "berhasil".
      final result = next.result;
      if (args.mode == FaceFlowMode.verify &&
          result != null &&
          result.matched &&
          previous?.result == null) {
        context.pop(result);
        return;
      }
      final message = next.errorMessage;
      if (message == null ||
          message == previous?.errorMessage ||
          next.result != null) {
        return;
      }
      showAppSnackBar(context, message, type: AppSnackType.error);
    });
    return _FaceCameraLifecycle(
      args: args,
      child: _FaceScaffold(
        title: args.mode == FaceFlowMode.enroll
            ? 'Daftarkan Wajah'
            : 'Verifikasi Wajah',
        // Hasil berhasil (verify) tidak ditampilkan: halaman langsung
        // ditutup oleh ref.listen di atas.
        child:
            state.result != null &&
                !(args.mode == FaceFlowMode.verify && state.result!.matched)
            ? _FaceResult(args: args, state: state)
            : Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.lg,
                  AppSpacing.lg,
                ),
                // Satu layar tanpa scroll: kamera mengisi sisa ruang,
                // instruksi & status ringkas di bawahnya.
                child: Column(
                  children: [
                    Expanded(
                      child: Center(
                        child: _CameraFrame(
                          state: state,
                          controller: controller,
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _InstructionCard(args: args, state: state),
                    const SizedBox(height: AppSpacing.sm),
                    _QualityIndicators(state: state),
                    // Pesan gagal tampil sebagai toast (lihat ref.listen);
                    // tombol pengaturan tetap ada bila izin kamera ditolak.
                    if (state.errorMessage?.contains('Izin kamera') ?? false)
                      TextButton(
                        onPressed: openAppSettings,
                        child: const Text('Buka Pengaturan'),
                      ),
                    if (Env.useMock && args.mode == FaceFlowMode.verify) ...[
                      const SizedBox(height: AppSpacing.sm),
                      _MockResultSelector(selected: state.mockVerifyMode),
                    ],
                    if (args.mode == FaceFlowMode.enroll) ...[
                      const SizedBox(height: AppSpacing.md),
                      PrimaryButton(
                        label: 'Ambil Foto',
                        icon: Icons.camera_alt_rounded,
                        isLoading: state.isProcessing,
                        onPressed: !state.isCameraReady || state.isProcessing
                            ? null
                            : () {
                                if (state.isReadyToCapture) {
                                  ref
                                      .read(faceProvider.notifier)
                                      .captureAndSubmit();
                                  return;
                                }
                                showAppSnackBar(
                                  context,
                                  _captureGuidance(state),
                                );
                              },
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }
}

String _captureGuidance(FaceFlowState state) {
  if (!state.singleFace) {
    return state.faceDetected
        ? 'Pastikan hanya satu wajah berada di dalam bingkai.'
        : 'Posisikan wajah di dalam bingkai kamera.';
  }
  if (!state.lightingEnough) {
    return 'Pencahayaan belum cukup. Pindah ke tempat yang lebih terang.';
  }
  if (!state.sharpEnough) {
    return 'Gambar belum tajam. Tahan ponsel dengan stabil.';
  }
  return 'Ikuti instruksi liveness terlebih dahulu: ${state.instruction}.';
}

class _FaceCameraLifecycle extends ConsumerStatefulWidget {
  const _FaceCameraLifecycle({required this.args, required this.child});

  final FaceFlowArgs args;
  final Widget child;

  @override
  ConsumerState<_FaceCameraLifecycle> createState() =>
      _FaceCameraLifecycleState();
}

class _FaceCameraLifecycleState extends ConsumerState<_FaceCameraLifecycle> {
  late final FaceController _notifier;
  late final int _session;

  @override
  void initState() {
    super.initState();
    _notifier = ref.read(faceProvider.notifier);
    _session = _notifier.beginSession();
    Future<void>.microtask(() => _notifier.initialize(widget.args));
  }

  @override
  void dispose() {
    unawaited(_notifier.disposeCameraFor(_session));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _CameraFrame extends StatelessWidget {
  const _CameraFrame({required this.state, required this.controller});

  final FaceFlowState state;
  final CameraController? controller;

  @override
  Widget build(BuildContext context) {
    final borderColor = state.singleFace && state.lightingEnough
        ? AppColors.success
        : AppColors.warning;
    // Bingkai mengikuti rasio kamera (portrait) agar gambar utuh: tidak
    // gepeng dan tidak ter-zoom. Fallback 3:4 sebelum kamera siap.
    final cameraRatio = controller?.value.isInitialized == true
        ? controller!.value.aspectRatio
        : null;
    return AspectRatio(
      aspectRatio: cameraRatio != null && cameraRatio > 0
          ? 1 / cameraRatio
          : 3 / 4,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: DecoratedBox(
          decoration: const BoxDecoration(color: AppColors.darkBackground),
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (state.isCameraReady && controller != null)
                _CoverPreview(controller: controller!)
              else
                const Center(child: CircularProgressIndicator()),
              CustomPaint(
                painter: _FaceGuidePainter(
                  overlayColor: AppColors.darkBackground.withValues(
                    alpha: 0.58,
                  ),
                  guideColor: borderColor,
                ),
              ),
              Positioned(
                top: AppSpacing.md,
                left: AppSpacing.md,
                right: AppSpacing.md,
                child: Center(
                  child: StatusChip(
                    label: state.singleFace
                        ? 'Satu wajah terdeteksi'
                        : 'Posisikan satu wajah',
                    color: borderColor,
                  ),
                ),
              ),
              // Setelah tengok kanan & kiri selesai, tampilkan status
              // verifikasi di tengah kamera agar user tahu prosesnya.
              if (state.isVerifying)
                ColoredBox(
                  color: AppColors.darkBackground.withValues(alpha: 0.72),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: AppSpacing.md),
                        Text(
                          'Memverifikasi wajah...',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(color: AppColors.onPrimary),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Kartu instruksi di bawah kamera: ikon arah + teks + progres langkah.
class _InstructionCard extends StatelessWidget {
  const _InstructionCard({required this.args, required this.state});

  final FaceFlowArgs args;
  final FaceFlowState state;

  @override
  Widget build(BuildContext context) {
    final isVerify = args.mode == FaceFlowMode.verify;
    final icon = !isVerify
        ? Icons.face_retouching_natural_rounded
        : switch (state.autoCapturePose) {
            FaceAutoCapturePose.tengahPertama ||
            FaceAutoCapturePose.tengokKanan => Icons.arrow_forward_rounded,
            FaceAutoCapturePose.tengokKiri => Icons.arrow_back_rounded,
            FaceAutoCapturePose.mengirim => Icons.verified_user_rounded,
          };
    final done = isVerify
        ? (state.capturedCount - 1).clamp(0, 2)
        : state.capturedCount;
    final total = isVerify ? 2 : state.requiredCaptures;
    final textTheme = Theme.of(context).textTheme;
    return GlassCard(
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: AppSizes.avatar,
                height: AppSizes.avatar,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: AppColors.primary),
              ),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      state.isVerifying
                          ? 'Mohon tunggu sebentar'
                          : state.instruction,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      isVerify
                          ? 'Langkah $done dari $total selesai'
                          : '$done dari $total foto terambil',
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          LinearProgressIndicator(
            value: total == 0 ? 0 : done / total,
            minHeight: AppSizes.progress,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
        ],
      ),
    );
  }
}

class _QualityIndicators extends StatelessWidget {
  const _QualityIndicators({required this.state});

  final FaceFlowState state;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: AppSpacing.sm,
    runSpacing: AppSpacing.sm,
    children: [
      StatusChip(
        label: state.lightingEnough
            ? 'Pencahayaan cukup'
            : 'Pencahayaan kurang',
        color: state.lightingEnough ? AppColors.success : AppColors.warning,
      ),
      StatusChip(
        label: state.sharpEnough ? 'Gambar tajam' : 'Gambar belum tajam',
        color: state.sharpEnough ? AppColors.success : AppColors.warning,
      ),
      StatusChip(
        label: state.step == FaceLivenessStep.siap
            ? 'Liveness lolos'
            : 'Liveness berlangsung',
        color: state.step == FaceLivenessStep.siap
            ? AppColors.success
            : AppColors.info,
      ),
    ],
  );
}

class _FaceResult extends ConsumerWidget {
  const _FaceResult({required this.args, required this.state});

  final FaceFlowArgs args;
  final FaceFlowState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = state.result!;
    final successful = result.matched;
    return ListView(
      padding: const EdgeInsets.all(AppSpacing.lg),
      children: [
        const SizedBox(height: AppSpacing.xl),
        Icon(
          successful ? Icons.verified_rounded : Icons.face_retouching_off,
          size: 84,
          color: successful ? AppColors.success : AppColors.danger,
        ),
        const SizedBox(height: AppSpacing.xl),
        Text(
          successful ? 'Berhasil' : 'Verifikasi Gagal',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.headlineMedium,
        ),
        const SizedBox(height: AppSpacing.sm),
        Text(
          result.message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyLarge,
        ),
        if (!successful && args.mode == FaceFlowMode.verify) ...[
          const SizedBox(height: AppSpacing.sm),
          Text(
            'Percobaan ${state.verifyAttempts} dari 3',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: AppSpacing.xl),
        if (successful)
          PrimaryButton(
            label: args.mode == FaceFlowMode.verify ? 'Lanjutkan' : 'Selesai',
            icon: Icons.check_rounded,
            onPressed: () {
              if (args.mode == FaceFlowMode.verify) {
                context.pop(result);
              } else if (args.selfEnrollment) {
                ref.read(authProvider.notifier).resolveFaceEnrollment();
                context.go('/dashboard');
              } else {
                context.pop(true);
              }
            },
          )
        else if (!state.attemptsExhausted)
          PrimaryButton(
            label: 'Coba Lagi',
            icon: Icons.refresh_rounded,
            onPressed: ref.read(faceProvider.notifier).retryVerification,
          )
        else ...[
          const GlassCard(
            child: Text(
              'Batas tiga percobaan telah tercapai. Hubungi admin untuk memeriksa atau mendaftarkan ulang data wajah Anda.',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          OutlinedButton.icon(
            onPressed: () => context.pop(),
            icon: const Icon(Icons.support_agent_rounded),
            label: const Text('Hubungi admin'),
          ),
        ],
      ],
    );
  }
}

class _MockResultSelector extends ConsumerWidget {
  const _MockResultSelector({required this.selected});

  final MockFaceVerifyMode selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) => GlassCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Mode uji mock', style: Theme.of(context).textTheme.titleSmall),
        const SizedBox(height: AppSpacing.sm),
        SegmentedButton<MockFaceVerifyMode>(
          segments: const [
            ButtonSegment(
              value: MockFaceVerifyMode.sukses,
              label: Text('Sukses'),
            ),
            ButtonSegment(
              value: MockFaceVerifyMode.gagal,
              label: Text('Gagal'),
            ),
          ],
          selected: {selected},
          onSelectionChanged: (selection) => ref
              .read(faceProvider.notifier)
              .setMockVerifyMode(selection.first),
        ),
      ],
    ),
  );
}

class _ConsentPoint extends StatelessWidget {
  const _ConsentPoint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: AppColors.info),
        const SizedBox(width: AppSpacing.sm),
        Expanded(child: Text(text)),
      ],
    ),
  );
}

class _FaceScaffold extends StatelessWidget {
  const _FaceScaffold({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: BoxDecoration(
        gradient: Theme.of(context).brightness == Brightness.dark
            ? const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.darkBackground, AppColors.darkGradientEnd],
              )
            : const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [AppColors.lightBackground, AppColors.lightGradientEnd],
              ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.md,
                AppSpacing.lg,
                0,
              ),
              child: _FaceHeader(title: title),
            ),
            Expanded(child: child),
          ],
        ),
      ),
    ),
  );
}

/// Header seragam dengan halaman lain: tombol kembali bulat + judul tengah.
class _FaceHeader extends StatelessWidget {
  const _FaceHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        Tooltip(
          message: 'Kembali',
          child: Material(
            color: scheme.surface,
            shape: CircleBorder(side: BorderSide(color: scheme.outlineVariant)),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: () => Navigator.of(context).maybePop(),
              child: SizedBox.square(
                dimension: AppSizes.avatarSmall,
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: scheme.onSurface,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
            ),
          ),
        ),
        const SizedBox.square(dimension: AppSizes.avatarSmall),
      ],
    );
  }
}

class _FaceGuidePainter extends CustomPainter {
  const _FaceGuidePainter({
    required this.overlayColor,
    required this.guideColor,
  });

  final Color overlayColor;
  final Color guideColor;

  @override
  void paint(Canvas canvas, Size size) {
    final oval = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: size.width * 0.68,
      height: size.height * 0.58,
    );
    final mask = Path()
      ..addRect(Offset.zero & size)
      ..addOval(oval)
      ..fillType = PathFillType.evenOdd;
    canvas.drawPath(mask, Paint()..color = overlayColor);
    canvas.drawOval(
      oval,
      Paint()
        ..color = guideColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
  }

  @override
  bool shouldRepaint(covariant _FaceGuidePainter oldDelegate) =>
      oldDelegate.overlayColor != overlayColor ||
      oldDelegate.guideColor != guideColor;
}

/// Preview kamera yang mengisi bingkai tanpa gepeng (seperti BoxFit.cover).
class _CoverPreview extends StatelessWidget {
  const _CoverPreview({required this.controller});

  final CameraController controller;

  @override
  Widget build(BuildContext context) {
    final size = controller.value.previewSize;
    if (size == null) return CameraPreview(controller);
    // previewSize dilaporkan dalam orientasi landscape; tukar untuk portrait.
    return ClipRect(
      child: FittedBox(
        fit: BoxFit.cover,
        child: SizedBox(
          width: size.height,
          height: size.width,
          child: CameraPreview(controller),
        ),
      ),
    );
  }
}
