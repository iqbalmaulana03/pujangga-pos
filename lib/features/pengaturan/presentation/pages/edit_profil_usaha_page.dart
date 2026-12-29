import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_exception.dart';
import '../../../../shared/widgets/logo_picker.dart';
import '../../../setup_usaha/domain/entities/business_profile.dart';
import '../controllers/pengaturan_profil_controller.dart';

class EditProfilUsahaPage extends ConsumerStatefulWidget {
  const EditProfilUsahaPage({super.key, required this.profile});

  final BusinessProfile? profile;

  @override
  ConsumerState<EditProfilUsahaPage> createState() =>
      _EditProfilUsahaPageState();
}

class _EditProfilUsahaPageState extends ConsumerState<EditProfilUsahaPage> {
  static const _background = Color(0xFFFAF9F5);
  static const _outline = Color(0xFFC3C6D6);
  static const _blue = Color(0xFF2157D5);
  static const _ink = Color(0xFF1B1C1A);

  final _form = GlobalKey<FormState>();
  final _nameField = GlobalKey();
  final _typeField = GlobalKey();
  late final _name = TextEditingController(text: widget.profile?.businessName);
  late final _type = TextEditingController(text: widget.profile?.businessType);
  late final _owner = TextEditingController(text: widget.profile?.ownerName);
  late final _contact = TextEditingController(
    text: widget.profile?.contactNumber,
  );
  late final _address = TextEditingController(text: widget.profile?.address);
  late String? _logoPath = widget.profile?.logoPath;
  bool _saving = false;
  bool _picking = false;
  String? _saveError;

  bool get _busy => _saving || _picking;

  @override
  void dispose() {
    _name.dispose();
    _type.dispose();
    _owner.dispose();
    _contact.dispose();
    _address.dispose();
    super.dispose();
  }

  String? _optional(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  Future<void> _save() async {
    if (_busy) return;
    if (!_form.currentState!.validate()) {
      final field = _name.text.trim().isEmpty ? _nameField : _typeField;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final fieldContext = field.currentContext;
        if (fieldContext != null) {
          Scrollable.ensureVisible(fieldContext, alignment: 0.15);
        }
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await ref
          .read(pengaturanProfilControllerProvider.notifier)
          .save(
            BusinessProfile(
              businessName: _name.text.trim(),
              businessType: _type.text.trim(),
              ownerName: _optional(_owner),
              contactNumber: _optional(_contact),
              address: _optional(_address),
              logoPath: _logoPath,
              modalAwalUsaha: widget.profile?.modalAwalUsaha,
            ),
          );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _saveError = error is AppException
            ? error.message
            : 'Profil usaha gagal diperbarui.';
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final background = isDark ? theme.scaffoldBackgroundColor : _background;
    final surface = isDark ? colors.surface : Colors.white;
    final appBarColor = isDark ? surface : background;
    final divider = isDark ? colors.outlineVariant : _outline;
    final outline = isDark ? colors.outline : _outline;
    final text = isDark ? colors.onSurface : _ink;
    final secondaryText = isDark
        ? colors.onSurfaceVariant
        : const Color(0xFF444756);
    final primary = isDark ? colors.primary : _blue;
    final inputSurface = isDark ? colors.surfaceContainerHighest : null;
    final panelDecoration = BoxDecoration(
      color: surface,
      border: Border.all(color: divider),
      borderRadius: BorderRadius.circular(12),
    );
    final buttonShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
    );
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: outline),
    );
    return Theme(
      data: theme.copyWith(
        textTheme: theme.textTheme.apply(
          fontFamily: 'Geist',
          bodyColor: text,
          displayColor: text,
        ),
        textSelectionTheme: isDark
            ? theme.textSelectionTheme.copyWith(
                cursorColor: primary,
                selectionColor: primary.withValues(alpha: 0.35),
                selectionHandleColor: primary,
              )
            : null,
        inputDecorationTheme: InputDecorationTheme(
          filled: isDark,
          fillColor: inputSurface,
          hintStyle: isDark ? TextStyle(color: secondaryText) : null,
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(color: primary, width: isDark ? 2 : 1),
          ),
          errorBorder: isDark
              ? border.copyWith(borderSide: BorderSide(color: colors.error))
              : null,
          focusedErrorBorder: isDark
              ? border.copyWith(
                  borderSide: BorderSide(color: colors.error, width: 2),
                )
              : null,
          errorStyle: isDark ? TextStyle(color: colors.error) : null,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 12,
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            backgroundColor: inputSurface,
            foregroundColor: text,
            disabledForegroundColor: isDark ? secondaryText : null,
            side: BorderSide(color: outline),
            shape: buttonShape,
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            minimumSize: const Size(0, 48),
            backgroundColor: primary,
            foregroundColor: isDark ? colors.onPrimary : Colors.white,
            disabledBackgroundColor: inputSurface,
            disabledForegroundColor: isDark ? secondaryText : null,
            shape: buttonShape,
          ),
        ),
      ),
      child: PopScope(
        canPop: !_busy,
        child: Scaffold(
          backgroundColor: background,
          appBar: AppBar(
            backgroundColor: appBarColor,
            foregroundColor: text,
            surfaceTintColor: Colors.transparent,
            toolbarHeight: 64,
            leading: IconButton(
              tooltip: 'Kembali',
              onPressed: _busy ? null : () => Navigator.maybePop(context),
              icon: const BackButtonIcon(),
            ),
            titleSpacing: 8,
            title: const Text(
              'Edit Profil Usaha',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Divider(height: 1, color: divider),
            ),
          ),
          body: SafeArea(
            top: false,
            bottom: false,
            child: Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 416),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _panel(
                              panelDecoration,
                              LogoPicker(
                                path: _logoPath,
                                compact: true,
                                enabled: !_saving,
                                onChanged: (path) =>
                                    setState(() => _logoPath = path),
                                onBusyChanged: (busy) =>
                                    setState(() => _picking = busy),
                              ),
                            ),
                            const SizedBox(height: 16),
                            _panel(
                              panelDecoration,
                              Form(
                                key: _form,
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  spacing: 16,
                                  children: [
                                    _field(
                                      'Nama Usaha',
                                      _name,
                                      annotationColor: primary,
                                      fieldKey: _nameField,
                                    ),
                                    _field(
                                      'Jenis Usaha',
                                      _type,
                                      annotationColor: primary,
                                      fieldKey: _typeField,
                                    ),
                                    _field(
                                      'Nama Pemilik',
                                      _owner,
                                      annotationColor: secondaryText,
                                    ),
                                    _field(
                                      'Nomor Kontak',
                                      _contact,
                                      annotationColor: secondaryText,
                                      keyboardType: TextInputType.phone,
                                      hint: '0812-xxxx-xxxx',
                                    ),
                                    _field(
                                      'Alamat',
                                      _address,
                                      annotationColor: secondaryText,
                                      lines: 3,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: surface,
                    border: Border(top: BorderSide(color: divider)),
                  ),
                  child: SafeArea(
                    top: false,
                    minimum: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 416),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 8,
                          children: [
                            if (_saveError case final error?)
                              Semantics(
                                liveRegion: true,
                                child: Text(
                                  error,
                                  style: TextStyle(
                                    color: theme.colorScheme.error,
                                  ),
                                ),
                              ),
                            Row(
                              spacing: 12,
                              children: [
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: _busy
                                        ? null
                                        : () => Navigator.pop(context),
                                    child: const Text('Batal'),
                                  ),
                                ),
                                Expanded(
                                  child: FilledButton(
                                    onPressed: _busy ? null : _save,
                                    child: Text(
                                      _saving ? 'Menyimpan…' : 'Simpan',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(BoxDecoration decoration, Widget child) => Container(
    padding: const EdgeInsets.all(16),
    decoration: decoration,
    child: child,
  );

  Widget _field(
    String label,
    TextEditingController controller, {
    required Color annotationColor,
    GlobalKey? fieldKey,
    TextInputType? keyboardType,
    String? hint,
    int lines = 1,
  }) {
    final requiredField = fieldKey != null;
    return Column(
      key: fieldKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ExcludeSemantics(
          child: Text.rich(
            TextSpan(
              text: label,
              children: [
                TextSpan(
                  text: requiredField ? ' *' : ' (opsional)',
                  style: TextStyle(
                    color: annotationColor,
                    fontSize: requiredField ? 14 : 13,
                  ),
                ),
              ],
            ),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ),
        const SizedBox(height: 6),
        Semantics(
          label: requiredField ? '$label, wajib diisi' : '$label, opsional',
          child: TextFormField(
            controller: controller,
            enabled: !_saving,
            maxLines: lines,
            keyboardType: lines > 1 ? TextInputType.multiline : keyboardType,
            textInputAction: lines > 1
                ? TextInputAction.newline
                : TextInputAction.next,
            decoration: InputDecoration(hintText: hint),
            validator: requiredField
                ? (value) => value == null || value.trim().isEmpty
                      ? '$label wajib diisi'
                      : null
                : null,
          ),
        ),
      ],
    );
  }
}
