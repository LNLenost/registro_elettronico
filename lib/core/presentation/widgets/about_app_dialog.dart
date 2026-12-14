import 'package:flutter/material.dart';
import 'package:package_info/package_info.dart';
import 'package:registro_elettronico/core/infrastructure/localizations/app_localizations.dart';
import 'package:registro_elettronico/utils/constants/registro_constants.dart';
import 'package:registro_elettronico/utils/url_utils.dart';

class AboutAppDialog extends StatelessWidget {
  final PackageInfo packageInfo;
  const AboutAppDialog({
    Key? key,
    required this.packageInfo,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return AboutDialog(
      applicationIcon: Icon(Icons.school),
      applicationName: AppLocalizations.of(context)!.translate('app_name'),
      applicationVersion: packageInfo.version,
      children: <Widget>[
        GestureDetector(
          onTap: () =>
              openExternalUrl(context, RegistroConstants.GITHUB_REPOSITORY),
          child: Text(
            AppLocalizations.of(context)!.translate('about_github')!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.secondary,
              fontWeight: FontWeight.bold,
            ),
          ),
        )
      ],
    );
  }
}
