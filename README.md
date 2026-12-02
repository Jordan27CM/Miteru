# Miteru

Miteru es una app para descubrir anime y llevar tu lista y tu progreso de episodios. Está hecha con Flutter para **Android, iOS y web**, y la publica **LifeSync Apps**.

- Explora tendencias, estrenos y búsquedas con filtros por género, formato y estado.
- Ficha de cada serie: sinopsis traducida al español, ficha técnica, personajes, relaciones, recomendaciones y tráiler.
- Mi Lista con estados (Viendo, Por ver, Completado) y progreso de episodios.
- Perfil con resumen de lo visto, "Continuar viendo" y géneros favoritos.
- Match: elige qué ver en grupo según los gustos de cada uno.
- Acceso con Google o como invitado, sin contraseñas. Un invitado puede pasar su lista a Google sin perderla.

## Tecnologías

| Área | Qué se usa |
|---|---|
| App | Flutter 3.44 / Dart 3.10 |
| Cuentas | Firebase Authentication (Google y anónimo) |
| Datos del usuario | Firebase Realtime Database, con reglas en [`database.rules.json`](database.rules.json) |
| Errores | Firebase Crashlytics (Android e iOS) |
| Protección | Firebase App Check con reCAPTCHA v3 (web, opcional) |
| Web | Firebase Hosting |
| Datos de anime | [AniList](https://anilist.co) (GraphQL), [Jikan](https://jikan.moe) (MyAnimeList) y [Kitsu](https://kitsu.app) |
| Tráileres | Reproductor de YouTube |

## Estructura

```
lib/
  main.dart                 Arranque: Firebase, Crashlytics, App Check, idioma y licencias
  models/anime_model.dart   Lectura de los datos de AniList
  screens/                  Pantallas: inicio, búsqueda, ficha, Mi Lista, perfil, Match y navegación
  services/
    anilist_service.dart    Consultas a AniList, Jikan y Kitsu
    api_client.dart         Cliente HTTP común: límites de peticiones, reintentos, caché y UTF-8
    firebase_service.dart   Cuenta (Google / invitado), lista, episodios vistos y fecha de nacimiento
    age_rating.dart         Clasificación por edad
    text_clean.dart         Limpieza de textos de las APIs (HTML, entidades, codificación)
    error_reporter.dart     Envío de errores manejados a Crashlytics
  theme/miteru_theme.dart   Colores y tipografías del sistema de diseño
  widgets/                  Tarjeta de anime, episodios, verificación de edad y enlaces legales
web/                        index.html, ícono, política de privacidad y términos
assets/fonts/               Manrope y Shippori Mincho B1 (licencia OFL), incluidas en la app
test/                       Tests (flutter test)
scripts/deploy-web.ps1      Compila y publica la web en Firebase Hosting
.github/workflows/ci.yml    Integración continua
```

## Puesta en marcha

### Requisitos
- [Flutter](https://docs.flutter.dev/get-started/install) 3.44 o superior.
- Para Android: Android Studio con el SDK de Android. Para iOS: un Mac con Xcode.
- [Firebase CLI](https://firebase.google.com/docs/cli) (`npm install -g firebase-tools`) para reglas y despliegues.

### Instalación
```bash
git clone https://github.com/Jordan27CM/Miteru.git
cd Miteru
flutter pub get
```

### Configuración de Firebase
Los archivos de configuración de Firebase no están en el repositorio. Hay que generarlos o descargarlos del proyecto `miteru-6c107`:

| Archivo | Para qué |
|---|---|
| `lib/firebase_options.dart` | Todas las plataformas |
| `android/app/google-services.json` | Android |
| `ios/Runner/GoogleService-Info.plist` | iOS |

La forma más rápida es con FlutterFire:
```bash
firebase login
dart pub global activate flutterfire_cli
flutterfire configure --project=miteru-6c107
```

En la consola de Firebase deben estar activados:
- Authentication con los proveedores **Google** y **Anónimo**.
- Realtime Database.
- Crashlytics.

Para que el inicio con Google funcione en Android, registra en Firebase la huella SHA-1 y SHA-256 de cada clave con la que firmes la app.

### Ejecutar
```bash
flutter run              # en el dispositivo o emulador conectado
flutter run -d chrome    # en el navegador
```

## Identidad y firma

- **Identificador:** `com.lifesyncapps.miteru` en Android e iOS. No se puede cambiar una vez publicada la app.
- **Firma de Android:** se lee de `android/key.properties`, que está fuera de git. El archivo tiene cuatro líneas:
  ```properties
  storeFile=C:/ruta/a/miteru-upload.jks
  storePassword=...
  keyAlias=upload
  keyPassword=...
  ```
  Sin ese archivo, la versión release se firma con la clave de depuración. Sirve para probar, pero Play Store no la acepta.
- **iOS:** en Xcode hay que elegir el equipo de Apple y añadir el paso que sube los símbolos a Crashlytics. `flutterfire configure` lo hace en un Mac.

## Compilar y publicar

```bash
flutter build appbundle    # Android (Play Store)
flutter build ipa          # iOS (en un Mac)
```

Web, en PowerShell:
```powershell
./scripts/deploy-web.ps1 -Preview   # URL de prueba temporal (7 días)
./scripts/deploy-web.ps1            # publica en https://miteru-6c107.web.app
```
El script ejecuta los tests antes de compilar. Para activar App Check en web, define antes la clave pública de reCAPTCHA v3 en `$env:RECAPTCHA_SITE_KEY`.

Reglas de la base de datos:
```bash
firebase deploy --only database
```

## Calidad

```bash
flutter analyze   # debe terminar sin avisos
flutter test
```
GitHub Actions ejecuta el análisis, los tests y la compilación web en cada pull request y en cada push a `main`. Usa una copia de `firebase_options.dart` con valores ficticios ([`.github/ci/`](.github/ci/firebase_options.dart)), así que no necesita secretos.

## APIs externas

- **Límites:** todas las peticiones pasan por `ApiClient`. Espacia las llamadas a cada servidor (AniList unas 90 por minuto, Jikan 3 por segundo), reintenta las respuestas 429 y 5xx y guarda las respuestas 10 minutos.
- **AniList:** gratis para uso comercial con ingresos menores de 150 USD al mes; por encima hace falta licencia.
- **Jikan:** no tiene relación con MyAnimeList, y los términos de MyAnimeList no permiten extraer sus datos sin permiso. Hay que revisarlo antes de monetizar.
- **Traducción:** el paquete `translator` usa un acceso no oficial a Google Translate. Para producción conviene cambiarlo por la API oficial (Cloud Translation).

## Legal

- [Política de privacidad](web/privacy.html) y [Términos de uso](web/terms.html), publicados en `/privacy.html` y `/terms.html`.
- Los créditos, el aviso sobre imágenes y las licencias de las librerías están en la app, en **Perfil › Créditos y licencias**.
- El contenido sexual explícito no se muestra. El anime 17+ y 18+ pide la fecha de nacimiento una sola vez.

## Licencia

Software propietario de LifeSync Apps. Ver [LICENSE](LICENSE).
