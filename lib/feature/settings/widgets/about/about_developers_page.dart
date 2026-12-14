import 'package:flutter/material.dart';
import 'package:registro_elettronico/core/infrastructure/localizations/app_localizations.dart';
import 'package:registro_elettronico/utils/url_utils.dart';

import '../header_text.dart';

class AboutDevelopersPage extends StatelessWidget {
  const AboutDevelopersPage({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final trans = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(trans.translate('about_developers_title')!),
      ),
      body: Container(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.only(left: 16.0, top: 8.0, bottom: 8.0),
              child: HeaderText(
                text: trans.translate('about_developers_title'),
              ),
            ),
            ListTile(
              leading: CircleAvatar(
                radius: 30.0,
                backgroundImage: NetworkImage(
                  'https://github.com/LNLenost.png?size=460',
                ),
                backgroundColor: Colors.transparent,
              ),
              title: Text(trans.translate('lnlenost')!),
              subtitle: Text(trans.translate('fork_maintainer')!),
              trailing: IconButton(
                icon: Icon(Icons.send),
                onPressed: () => openExternalUrl(
                    context, 'mailto:LNLenost@users.noreply.github.com'),
              ),
            ),
            ListTile(
              leading: CircleAvatar(
                radius: 30.0,
                backgroundImage: NetworkImage(
                  "https://avatars3.githubusercontent.com/u/18463831?s=460&v=4",
                ),
                backgroundColor: Colors.transparent,
              ),
              title: Text(AppLocalizations.of(context)!
                  .translate('riccardo_calligaro')!),
              subtitle:
                  Text(trans.translate('riccardo_calligaro_description')!),
              trailing: IconButton(
                icon: Icon(Icons.send),
                onPressed: () => openExternalUrl(
                    context, 'mailto:riccardocalligaro@gmail.com'),
              ),
            ),
            ListTile(
              leading: CircleAvatar(
                radius: 30.0,
                backgroundImage: NetworkImage(
                  "https://avatars1.githubusercontent.com/u/33131807?s=460&v=4",
                ),
                backgroundColor: Colors.transparent,
              ),
              title: Text(
                  AppLocalizations.of(context)!.translate('filippo_veggo')!),
              subtitle:
                  Text(AppLocalizations.of(context)!.translate('design')!),
              trailing: IconButton(
                icon: Icon(Icons.send),
                onPressed: () => openExternalUrl(
                    context, 'mailto:filippoveggo@gmail.com'),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 16.0, top: 8.0, bottom: 8.0),
              child: HeaderText(
                text: 'Telegram',
              ),
            ),
            ListTile(
              title: Text('@lnlenost'),
              subtitle: Text('Scrivimi velocemente via chat'),
              onTap: () =>
                  openExternalUrl(context, 'https://t.me/lnlenost'),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 16.0, top: 8.0),
              child: HeaderText(
                text: AppLocalizations.of(context)!.translate('thanks_to'),
              ),
            ),
            ListTile(
              title: Text(
                  'Jacopo Ferian, Samuele Zanella, Andrea Nocco, Leone Bacciu, Diego Caspi'),
            ),
          ],
        ),
      ),
    );
  }
}
