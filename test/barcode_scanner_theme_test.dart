import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:pujangga_pos/app/theme/app_theme.dart';
import 'package:pujangga_pos/shared/widgets/barcode_scanner_page.dart';

const _guide = 'Arahkan kamera ke barcode produk';
const _prefix = 'dev.steenbakker.mobile_scanner/scanner';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  final calls = <String>[];
  final results = <String?>[];
  var permission = true;
  var torch = 0;

  setUp(() {
    calls.clear();
    results.clear();
    permission = true;
    torch = 0;
    for (final name in ['event', 'deviceOrientation', 'method']) {
      final channel = MethodChannel('$_prefix/$name');
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'state':
            return permission ? 1 : 0;
          case 'request':
            return false;
          case 'start':
            return {
              'textureId': 1,
              'cameraDirection': 1,
              'numberOfCameras': 2,
              'currentTorchState': torch,
              'size': {'width': 640.0, 'height': 480.0},
              'handlesCropAndRotation': true,
              'naturalDeviceOrientation': 'PORTRAIT_UP',
              'sensorOrientation': 90,
            };
        }
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    }
    addTearDown(binding.platformDispatcher.clearPlatformBrightnessTestValue);
  });

  Future<void> open(WidgetTester tester, Brightness brightness) async {
    binding.platformDispatcher.platformBrightnessTestValue = brightness;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async {
              results.add(await BarcodeScannerPage.scan(context));
            },
            child: const Text('Buka'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'system theme changes keep the running scanner and return one result',
    (tester) async {
      await open(tester, Brightness.light);
      final scanner = find.byType(MobileScanner);
      final controller = tester.widget<MobileScanner>(scanner).controller;
      for (final theme in [
        AppTheme.light(),
        AppTheme.dark(),
        AppTheme.light(),
      ]) {
        binding.platformDispatcher.platformBrightnessTestValue =
            theme.brightness;
        await tester.pumpAndSettle();
        final bar = tester.widget<AppBar>(find.byType(AppBar));
        final colors = theme.colorScheme;
        expect(bar.backgroundColor, colors.surface);
        expect(bar.foregroundColor, colors.onSurface);
        expect(
          tester.widget<Text>(find.text(_guide)).style!.color,
          colors.onSurface,
        );
        final a = colors.onSurface.computeLuminance();
        final b = colors.surface.computeLuminance();
        expect(
          (a > b ? (a + .05) / (b + .05) : (b + .05) / (a + .05)),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          tester.widget<MobileScanner>(scanner).controller,
          same(controller),
        );
        expect(calls.where((m) => m == 'start'), hasLength(1));
        expect(controller!.value.isRunning, isTrue);
      }
      final detect = tester.widget<MobileScanner>(scanner).onDetect!;
      for (final value in ['   ', ' 123 ', '456']) {
        detect(BarcodeCapture(barcodes: [Barcode(rawValue: value)]));
      }
      await tester.pumpAndSettle();
      expect(results, ['123']);
      expect(scanner, findsNothing);
    },
  );

  testWidgets('torch tracks native events and switching restarts the camera', (
    tester,
  ) async {
    await open(tester, Brightness.dark);
    await tester.tap(find.byTooltip('Nyalakan lampu kilat'));
    await tester.pumpAndSettle();
    expect(calls, contains('toggleTorch'));
    await messenger.handlePlatformMessage(
      '$_prefix/event',
      const StandardMethodCodec().encodeSuccessEnvelope({
        'name': 'torchState',
        'data': 1,
      }),
      null,
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Matikan lampu kilat'), findsOneWidget);
    expect(find.byIcon(Icons.flash_on), findsOneWidget);
    torch = -1;
    await tester.tap(find.byTooltip('Ganti kamera'));
    await tester.pumpAndSettle();
    expect(calls.where((m) => m == 'start'), hasLength(2));
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.flash_off))
          .onPressed,
      isNull,
    );
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(results, [null]);
  });

  testWidgets(
    'permission denial replaces guide and preserves back navigation',
    (tester) async {
      permission = false;
      await open(tester, Brightness.dark);
      for (final theme in [AppTheme.dark(), AppTheme.light()]) {
        binding.platformDispatcher.platformBrightnessTestValue =
            theme.brightness;
        await tester.pumpAndSettle();
        final error = tester.widget<Text>(
          find.textContaining('Akses kamera ditolak'),
        );
        expect(error.style!.color, theme.colorScheme.onSurface);
        expect(find.text(_guide), findsNothing);
        expect(calls, isNot(contains('start')));
      }
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(results, [null]);
    },
  );
}
