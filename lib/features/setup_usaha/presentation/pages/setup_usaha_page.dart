import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/app_exception.dart';
import '../../domain/entities/business_profile.dart';
import '../controllers/setup_usaha_controller.dart';

const _background = Color(0xFFF7F6F2);
const _primary = Color(0xFF2157D5);
const _selected = Color(0xFFDBE1FF);
const _ink = Color(0xFF1B1C1A);
const _muted = Color(0xFF434654);
const _outline = Color(0xFFC3C6D6);

const _categories = [
  (Icons.set_meal_outlined, 'Toko Ikan'),
  (Icons.local_cafe_outlined, 'Kedai Kopi'),
  (Icons.handyman_outlined, 'Toko Bangunan'),
  (Icons.shopping_basket_outlined, 'Toko Kelontong'),
  (Icons.content_cut, 'Pangkas Rambut'),
];

const _currencies = {
  'IDR': 'IDR — Rupiah (Rp)',
  'USD': r'USD — US Dollar ($)',
  'SGD': r'SGD — Singapore Dollar (S$)',
};

const _bodyStyle = TextStyle(fontSize: 14, height: 20 / 14, color: _ink);
const _labelStyle = TextStyle(
  fontSize: 13,
  height: 16 / 13,
  fontVariations: [FontVariation.weight(500)],
  color: _ink,
);

class SetupUsahaPage extends ConsumerStatefulWidget {
  const SetupUsahaPage({super.key});

  @override
  ConsumerState<SetupUsahaPage> createState() => _SetupUsahaPageState();
}

class _SetupUsahaPageState extends ConsumerState<SetupUsahaPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _scroll = ScrollController();
  String? _category;
  String _currency = 'IDR';
  bool _keyboardOpen = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (_keyboardOpen && !keyboardOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_keyboardOpen && _scroll.hasClients) {
          _scroll.jumpTo(0);
        }
      });
    }
    _keyboardOpen = keyboardOpen;
  }

  @override
  void dispose() {
    _name.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (ref.read(setupUsahaControllerProvider).isLoading) return;
    final form = _form.currentState!;
    if (!form.validate()) return;
    form.save();
    FocusScope.of(context).unfocus();

    try {
      await ref
          .read(setupUsahaControllerProvider.notifier)
          .submit(
            businessProfile: BusinessProfile(
              businessName: _name.text.trim(),
              businessType: _category!,
            ),
            currencyCode: _currency,
          );
    } catch (error) {
      if (!mounted) return;
      final message = error is AppException
          ? error.message
          : 'Terjadi kesalahan saat menyimpan profil usaha.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message, style: const TextStyle(fontFamily: 'Geist')),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final saving = ref.watch(setupUsahaControllerProvider).isLoading;
    final inherited = Theme.of(context);
    final theme = inherited.copyWith(
      colorScheme: inherited.colorScheme.copyWith(primary: _primary),
      textTheme: inherited.textTheme.apply(fontFamily: 'Geist'),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: Colors.white,
        hintStyle: _bodyStyle.copyWith(color: _muted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 13,
        ),
        border: _inputBorder(_outline),
        enabledBorder: _inputBorder(_outline),
        focusedBorder: _inputBorder(_primary),
      ),
    );

    return Theme(
      data: theme,
      child: Scaffold(
        backgroundColor: _background,
        body: SafeArea(
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(bottom: BorderSide(color: _outline)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.storefront_outlined, size: 22, color: _primary),
                    SizedBox(width: 12),
                    Flexible(
                      child: Text(
                        'Pujangga-POS',
                        style: TextStyle(
                          fontSize: 18,
                          height: 24 / 18,
                          fontVariations: [FontVariation.weight(600)],
                          color: _ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxHeight < 680;
                    return SingleChildScrollView(
                      controller: _scroll,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: constraints.maxHeight,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Center(
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxWidth: 360,
                                ),
                                child: Padding(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: compact ? 16 : 24,
                                  ),
                                  child: _buildForm(compact, saving),
                                ),
                              ),
                            ),
                            _buildFooter(compact, saving),
                          ],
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
    );
  }

  Widget _buildForm(bool compact, bool saving) {
    final fieldGap = SizedBox(height: compact ? 4 : 8);
    final groupGap = SizedBox(height: compact ? 12 : 20);
    final categoryGap = SizedBox(height: compact ? 8 : 12);
    return Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Siapkan bisnis Anda',
            style: TextStyle(
              fontSize: 24,
              height: 30 / 24,
              letterSpacing: -.36,
              fontVariations: [FontVariation.weight(600)],
              color: _ink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Isi profil usaha untuk mulai menggunakan Pujangga-POS.',
            style: _bodyStyle.copyWith(color: _muted),
          ),
          SizedBox(height: compact ? 16 : 24),
          const Text('Nama usaha', style: _labelStyle),
          fieldGap,
          Semantics(
            label: 'Nama usaha',
            child: TextFormField(
              controller: _name,
              enabled: !saving,
              style: _bodyStyle,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Contoh: Kedai Kopi Senja',
                constraints: BoxConstraints(minHeight: 48),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Nama usaha wajib diisi.'
                  : null,
            ),
          ),
          groupGap,
          const Text('Kategori bisnis', style: _labelStyle),
          fieldGap,
          FormField<String>(
            enabled: !saving,
            onSaved: (value) => _category = value,
            validator: (value) =>
                value == null ? 'Pilih kategori bisnis.' : null,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            builder: (field) {
              Widget tile(int index) {
                final (icon, label) = _categories[index];
                final selected = field.value == label;
                return Semantics(
                  button: true,
                  selected: selected,
                  child: OutlinedButton(
                    onPressed: saving
                        ? null
                        : () => field.didChange(selected ? null : label),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 48),
                      elevation: 0,
                      padding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: compact ? 6 : 12,
                      ),
                      backgroundColor: selected ? _selected : Colors.white,
                      side: BorderSide(color: selected ? _primary : _outline),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          icon,
                          size: 20,
                          color: selected ? _primary : _muted,
                        ),
                        SizedBox(height: compact ? 4 : 6),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          style: _labelStyle.copyWith(
                            color: selected ? _primary : _ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              final error = field.errorText;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final start in [0, 2]) ...[
                    Row(
                      children: [
                        Expanded(child: tile(start)),
                        SizedBox(width: compact ? 8 : 12),
                        Expanded(child: tile(start + 1)),
                      ],
                    ),
                    categoryGap,
                  ],
                  tile(4),
                  if (error != null) ...[
                    const SizedBox(height: 4),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        error,
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(field.context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
          groupGap,
          const Text('Mata uang', style: _labelStyle),
          fieldGap,
          Semantics(
            label: 'Mata uang',
            child: DropdownButtonFormField<String>(
              initialValue: _currency,
              isExpanded: true,
              style: _bodyStyle.copyWith(fontFamily: 'Geist'),
              icon: const Icon(Icons.expand_more, size: 20, color: _muted),
              dropdownColor: Colors.white,
              decoration: const InputDecoration(
                constraints: BoxConstraints(minHeight: 48),
              ),
              items: [
                for (final entry in _currencies.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: saving
                  ? null
                  : (value) {
                      if (value != null) _currency = value;
                    },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFooter(bool compact, bool saving) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: _outline)),
    ),
    child: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            compact ? 8 : 12,
            16,
            compact ? 8 : 24,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FilledButton.icon(
                onPressed: saving ? null : _submit,
                iconAlignment: IconAlignment.end,
                icon: saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.arrow_forward, size: 20),
                label: Text(saving ? 'Menyimpan…' : 'Mulai Bisnis Saya'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 48),
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  textStyle: const TextStyle(
                    fontFamily: 'Geist',
                    fontSize: 15,
                    fontVariations: [FontVariation.weight(600)],
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
              SizedBox(height: compact ? 6 : 10),
              const Text(
                'Data usaha tersimpan di perangkat ini.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, height: 18 / 13, color: _muted),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  OutlineInputBorder _inputBorder(Color color) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(8),
    borderSide: BorderSide(color: color),
  );
}
