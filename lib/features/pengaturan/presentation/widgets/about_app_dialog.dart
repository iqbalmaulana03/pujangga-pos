import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../controllers/app_version_provider.dart';

class AboutAppDialog extends ConsumerWidget {
  const AboutAppDialog({super.key});

  static const _ink = Color(0xFF051E2C);
  static const _secondary = Color(0xFF516778);
  static const _accent = Color(0xFF2157D5);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionLabelProvider);
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final ink = dark ? colors.onSurface : _ink;

    return Dialog(
      semanticsRole: SemanticsRole.alertDialog,
      backgroundColor: dark ? colors.surface : Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: dark ? 8 : 0,
      shadowColor: dark ? colors.shadow : null,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      constraints: const BoxConstraints(maxWidth: 358),
      shape: RoundedRectangleBorder(
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        side: BorderSide(
          color: dark ? colors.outlineVariant : const Color(0xFFC3C6D6),
        ),
      ),
      child: SizedBox(
        width: 358,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: DefaultTextStyle(
            style: TextStyle(
              fontFamily: 'Geist',
              color: dark ? colors.onSurfaceVariant : _secondary,
              fontSize: 13,
              height: 18 / 13,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Tentang Pujangga-POS',
                    style: TextStyle(
                      color: ink,
                      fontSize: 18,
                      height: 24 / 18,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Pujangga-POS',
                  style: TextStyle(
                    color: ink,
                    fontSize: 14,
                    height: 20 / 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Text(version),
                const SizedBox(height: 12),
                const Text('© 2026 Advanced Agentic Coding Team.'),
                const SizedBox(height: 24),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: dark ? colors.primary : _accent,
                      minimumSize: const Size(48, 48),
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      textStyle: const TextStyle(
                        fontFamily: 'Geist',
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Tutup'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
