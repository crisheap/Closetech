# Closetech

Aplicación Flutter de clóset digital con IA (Android).

## Ejecutar

1. `flutter create .` para generar las carpetas de plataforma que falten.
2. Colocar `google-services.json` de Firebase en `android/app/`.
3. `flutter pub get`
4. `flutter run --dart-define=GEMINI_API_KEY=... --dart-define=SERPER_API_KEY=... --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_ANON_KEY=...`

Las claves también pueden ingresarse desde Ajustes dentro de la app.
