import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../core/config.dart';
import '../core/theme.dart';
import '../services/ai_service.dart';
import '../widgets/common.dart';
import 'create_look_screen.dart';
import 'digitize_screen.dart';
import 'search_items_screen.dart';

enum AddMode { closet, look }

void showAddMethodSheet(BuildContext context, AddMode mode) {
  final nav = Navigator.of(context);
  showDarkSheet(
    context,
    Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 40, height: 5, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(3))),
        const SizedBox(height: 22),
        Text(mode == AddMode.closet ? 'Agregar al clóset' : 'Agregar look',
            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Text(
          mode == AddMode.closet
              ? 'Personaliza tus futuros outfits y mira cómo combinar las prendas de tu clóset'
              : 'Crea tu historial de estilo visual con tus propias prendas',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white54, fontSize: 15),
        ),
        const SizedBox(height: 24),
        if (mode == AddMode.look)
          DarkButton(
            label: 'Crear con mi clóset (IA)',
            primary: true,
            onTap: () {
              Navigator.pop(context);
              nav.push(MaterialPageRoute(builder: (_) => const CreateLookScreen()));
            },
          ),
        DarkButton(
          label: 'Agregar con fotos',
          sub: mode == AddMode.closet ? 'La IA digitaliza las prendas de tu foto' : 'Sube una foto de tu look',
          primary: mode == AddMode.closet,
          onTap: () {
            Navigator.pop(context);
            pickPhotoAndDigitize(nav.context, mode);
          },
        ),
        DarkButton(
          label: 'Buscar artículos',
          onTap: () {
            Navigator.pop(context);
            nav.push(MaterialPageRoute(builder: (_) => const SearchItemsScreen()));
          },
        ),
      ]),
    ),
  );
}

Future<void> pickPhotoAndDigitize(BuildContext context, AddMode mode) async {
  final x = await ImagePicker().pickImage(source: ImageSource.gallery, maxWidth: 1280, maxHeight: 1280, imageQuality: 80);
  if (x == null || !context.mounted) return;
  final Uint8List bytes = await x.readAsBytes();
  if (!context.mounted) return;
  Navigator.of(context).push(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => DigitizeScreen(photo: bytes, saveOriginalAsLook: mode == AddMode.look),
  ));
}

Widget categoryDropdown(String value, ValueChanged<String> onChanged, {bool dark = false}) {
  return DropdownButton<String>(
    value: AppConfig.categories.contains(value) ? value : AppConfig.categories.first,
    dropdownColor: dark ? const Color(0xFF2E2E2E) : null,
    underline: const SizedBox.shrink(),
    isDense: true,
    style: TextStyle(color: dark ? Colors.white : AppTheme.ink, fontSize: 15),
    items: AppConfig.categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
    onChanged: (v) => v == null ? null : onChanged(v),
  );
}

String aiErrorText(Object e) => e is AiException ? e.message : 'Ocurrió un error: $e';
