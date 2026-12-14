import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Apre un URL esterno.
///
/// Non passa da `canLaunch()`: su Android 11+ `canLaunch()` puo' rispondere
/// `false` anche con il blocco `<queries>` corretto, lasciando i pulsanti
/// (report bug, mail, link) completamente muti. `launch()` funziona comunque;
/// se non riesce, mostriamo l'URL cosi' l'utente puo' copiarlo.
Future<void> openExternalUrl(BuildContext context, String url) async {
  var launched = false;
  try {
    launched = await launch(url);
  } catch (_) {
    launched = false;
  }
  if (!launched) {
    try {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: SelectableText(url)));
    } catch (_) {
      // Nessun Scaffold raggiungibile: non c'e' altro da mostrare.
    }
  }
}
