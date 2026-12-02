import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../theme/miteru_theme.dart';

/// Las páginas legales viven en web/ (privacy.html, terms.html) para tener una sola versión del texto,
/// accesible también sin abrir la app (Google y las tiendas piden una URL pública).
Uri legalUri(String page) =>
    kIsWeb ? Uri.base.resolve('/$page') : Uri.parse('https://miteru-6c107.web.app/$page');

void showCredits(BuildContext context) => showAboutDialog(
      context: context,
      applicationName: 'Miteru',
      applicationVersion: '1.0.0',
      applicationLegalese: 'Miteru no está afiliado a AniList, MyAnimeList, Kitsu, YouTube ni a los estudios de anime.',
      children: const [
        SizedBox(height: 16),
        Text(
          'Datos: AniList (anilist.co), MyAnimeList a través de Jikan (jikan.moe) y Kitsu (kitsu.app). '
          'Tráileres: YouTube. Sinopsis traducidas automáticamente.\n\n'
          'Las portadas, banners e imágenes de personajes pertenecen a sus estudios y titulares de derechos. '
          'Se muestran solo para identificar cada serie, tal como las sirven esas plataformas. '
          'Si eres titular y quieres que retiremos una imagen, escríbenos (ver Política de privacidad).\n\n'
          'Fuentes: Manrope y Shippori Mincho B1 (SIL Open Font License), incluidas en la app.',
          style: TextStyle(color: MiteruColors.inkMuted, fontSize: 13, height: 1.4),
        ),
      ],
    );

/// "Privacidad · Términos · Créditos y licencias", con una frase opcional delante.
class LegalLinks extends StatelessWidget {
  final String? lead;
  const LegalLinks({super.key, this.lead});

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(color: MiteruColors.inkFaint, fontSize: 12, height: 1.4);
    Widget link(String label, VoidCallback onTap) => TextButton(
          onPressed: onTap,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            minimumSize: const Size(44, 36),
            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
          ),
          child: Text(label),
        );
    return Column(
      children: [
        if (lead != null) Text(lead!, textAlign: TextAlign.center, style: style),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            link('Privacidad', () => launchUrl(legalUri('privacy.html'))),
            const Text('·', style: style),
            link('Términos', () => launchUrl(legalUri('terms.html'))),
            const Text('·', style: style),
            link('Créditos y licencias', () => showCredits(context)),
          ],
        ),
      ],
    );
  }
}
