import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'scanner_session.dart';

class BarcodeScannerPage extends StatefulWidget {
  const BarcodeScannerPage({super.key, this.onReleased});

  final VoidCallback? onReleased;

  static Future<String?> scan(BuildContext context) async {
    final released = Completer<void>();
    final route = MaterialPageRoute<String>(
      builder: (_) => BarcodeScannerPage(onReleased: released.complete),
    );
    // Stock and transaction pages live inside StatefulShellRoute branch
    // navigators, while dialogs opened after scanning use the root navigator.
    // Keep the scanner on that same root overlay so its camera route is fully
    // removed before the caller opens a dialog or updates the branch page.
    final navigator = Navigator.of(context, rootNavigator: true);
    final barcode = await navigator.push<String>(route);

    // The popped future resolves before the reverse transition removes the
    // scanner route. Wait until its overlay is gone before callers open a
    // dialog or update route-dependent widgets.
    await route.completed;
    await released.future;
    return barcode;
  }

  @override
  State<BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<BarcodeScannerPage>
    with WidgetsBindingObserver {
  final _controller = MobileScannerController(
    autoStart: false,
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _didRead = false;
  late final ScannerSession _session;

  @override
  void initState() {
    super.initState();
    _session = ScannerSession(
      start: () => _controller.start(),
      stop: () => _controller.stop(),
      dispose: () => _controller.dispose(),
    );
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final lifecycleState = WidgetsBinding.instance.lifecycleState;
        unawaited(
          _session.setActive(
            lifecycleState == null ||
                lifecycleState == AppLifecycleState.resumed,
          ),
        );
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    unawaited(
      _session.setActive(state == AppLifecycleState.resumed && !_didRead),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final onReleased = widget.onReleased;
    unawaited(_session.close().whenComplete(() => onReleased?.call()));
    super.dispose();
  }

  bool _busy = false;

  Future<void> _runAction(
    Future<void> Function() action,
    String failure,
  ) async {
    if (_busy || _didRead) return;
    setState(() => _busy = true);
    try {
      await action();
    } on Exception {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(failure)));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        backgroundColor: colors.surface,
        foregroundColor: colors.onSurface,
        shape: Border(bottom: BorderSide(color: colors.outlineVariant)),
        title: const Text('Pindai Barcode'),
        actions: [
          ValueListenableBuilder<MobileScannerState>(
            valueListenable: _controller,
            builder: (context, state, _) {
              final ready = state.isRunning && !_busy && !_didRead;
              final hasTorch = state.torchState != TorchState.unavailable;
              final lit = state.torchState == TorchState.on;
              final style = IconButton.styleFrom(
                minimumSize: const Size.square(48),
                foregroundColor: colors.onSurface,
                backgroundColor: colors.surfaceContainerHighest,
              );
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    style: lit
                        ? IconButton.styleFrom(
                            minimumSize: const Size.square(48),
                            backgroundColor: colors.primary,
                            foregroundColor: colors.onPrimary,
                          )
                        : style,
                    tooltip: !hasTorch
                        ? 'Lampu tidak tersedia'
                        : lit
                        ? 'Matikan lampu kilat'
                        : 'Nyalakan lampu kilat',
                    onPressed: ready && hasTorch
                        ? () => _runAction(
                            _controller.toggleTorch,
                            'Lampu tidak dapat diubah.',
                          )
                        : null,
                    icon: Icon(lit ? Icons.flash_on : Icons.flash_off),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    style: style,
                    tooltip: 'Ganti kamera',
                    onPressed: ready && (state.availableCameras ?? 2) > 1
                        ? () => _runAction(
                            _controller.switchCamera,
                            'Kamera tidak dapat diganti.',
                          )
                        : null,
                    icon: const Icon(Icons.cameraswitch_outlined),
                  ),
                  const SizedBox(width: 16),
                ],
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: MobileScanner(
          controller: _controller,
          errorBuilder: (context, error) => Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Text(
                error.errorCode == MobileScannerErrorCode.permissionDenied
                    ? 'Akses kamera ditolak. Izinkan akses kamera di pengaturan aplikasi untuk memindai barcode.'
                    : 'Kamera tidak tersedia. Kembali dan coba lagi.',
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.onSurface),
              ),
            ),
          ),
          overlayBuilder: (context, _) => const _ScannerGuide(),
          onDetect: (capture) {
            if (_didRead) return;
            for (final barcode in capture.barcodes) {
              final value = barcode.rawValue?.trim();
              if (value == null || value.isEmpty) continue;
              _didRead = true;
              unawaited(_session.setActive(false));
              Navigator.of(context).pop(value);
              break;
            }
          },
        ),
      ),
    );
  }
}

class _ScannerGuide extends StatelessWidget {
  const _ScannerGuide();

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IgnorePointer(
      child: SizedBox.expand(
        child: CustomPaint(
          painter: _ViewfinderPainter(colors.primary, colors.scrim),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              child: DecoratedBox(
                decoration: ShapeDecoration(
                  color: colors.surface,
                  shape: StadiumBorder(
                    side: BorderSide(color: colors.outlineVariant),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.qr_code_scanner,
                        color: colors.primary,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          'Arahkan kamera ke barcode produk',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: colors.onSurface),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter(this.accent, this.scrim);
  final Color accent;
  final Color scrim;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2 - 28),
        width: (size.width - 48).clamp(0.0, 300.0),
        height: (size.height - 160).clamp(0.0, 180.0),
      ),
      const Radius.circular(12),
    );
    if (frame.isEmpty) return;
    canvas.drawDRRect(
      RRect.fromRectAndRadius(Offset.zero & size, Radius.zero),
      frame,
      Paint()..color = scrim.withValues(alpha: 0.6),
    );
    final marks = Path()
      ..moveTo(frame.left, frame.center.dy)
      ..lineTo(frame.right, frame.center.dy);
    for (final x in [frame.left, frame.right]) {
      for (final y in [frame.top, frame.bottom]) {
        final dx = x == frame.left ? 1.0 : -1.0;
        final dy = y == frame.top ? 1.0 : -1.0;
        marks
          ..moveTo(x + dx * 28, y)
          ..lineTo(x + dx * 12, y)
          ..quadraticBezierTo(x, y, x, y + dy * 12)
          ..lineTo(x, y + dy * 28);
      }
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    // Keep the marks visible over both light and dark camera images.
    canvas.drawPath(
      marks,
      stroke
        ..color = accent.computeLuminance() > 0.4 ? scrim : Colors.white
        ..strokeWidth = 5,
    );
    canvas.drawPath(
      marks,
      stroke
        ..color = accent
        ..strokeWidth = 3,
    );
  }

  @override
  bool shouldRepaint(_ViewfinderPainter oldDelegate) =>
      accent != oldDelegate.accent || scrim != oldDelegate.scrim;
}
