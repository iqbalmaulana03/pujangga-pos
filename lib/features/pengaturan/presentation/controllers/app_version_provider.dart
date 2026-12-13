import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

final packageInfoProvider = FutureProvider<PackageInfo>(
  (ref) => PackageInfo.fromPlatform(),
  retry: (_, _) => null,
);

final appVersionLabelProvider = Provider<String>((ref) {
  return ref
      .watch(packageInfoProvider)
      .when(
        data: (info) {
          final version = info.version.trim();
          final buildNumber = info.buildNumber.trim();
          if (version.isEmpty) return 'Versi tidak tersedia';
          return buildNumber.isEmpty ? 'v$version' : 'v$version+$buildNumber';
        },
        loading: () => 'Memuat versi...',
        error: (_, _) => 'Versi tidak tersedia',
      );
});
