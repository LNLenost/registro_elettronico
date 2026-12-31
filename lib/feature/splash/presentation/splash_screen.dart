import 'package:flutter/material.dart';
import 'package:registro_elettronico/core/infrastructure/app_injection.dart';
import 'package:registro_elettronico/core/presentation/custom/no_animation_route.dart';
import 'package:registro_elettronico/feature/authentication/data/datasource/didup_session_store.dart';
import 'package:registro_elettronico/feature/authentication/data/datasource/registry_provider_preferences.dart';
import 'package:registro_elettronico/feature/authentication/domain/model/registry_provider.dart';
import 'package:registro_elettronico/feature/authentication/domain/repository/authentication_repository.dart';
import 'package:registro_elettronico/feature/authentication/presentation/didup_pages.dart';
import 'package:registro_elettronico/feature/authentication/presentation/registry_provider_page.dart';
import 'package:registro_elettronico/feature/docente/data/docente_session_store.dart';
import 'package:registro_elettronico/feature/docente/presentation/docente_navigator_page.dart';
import 'package:registro_elettronico/feature/docente/presentation/docente_login_page.dart';
import 'package:registro_elettronico/feature/navigator/navigator_page.dart';

class SplashScreen extends StatefulWidget {
  SplashScreen({Key? key}) : super(key: key);

  @override
  _SplashScreenState createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();

    _checkAuthentication();
  }

  void _checkAuthentication() async {
    final AuthenticationRepository authenticationRepository = sl();
    final providerPreferences = RegistryProviderPreferences(sl());
    final provider = providerPreferences.read();

    // Il registro docente ha una sessione propria (SPID/CIE), indipendente dal
    // login ClasseViva studente.
    if (provider == RegistryProvider.classeVivaDocente) {
      final hasSession = await DocenteSessionStore(sl()).read() != null;
      await Navigator.of(context).pushReplacement(NoAnimationMaterialPageRoute(
        builder: (context) => hasSession
            ? const DocenteNavigatorPage()
            : const DocenteLoginPage(),
      ));
      return;
    }

    // didUP ha una sessione OAuth propria, indipendente dal login ClasseViva.
    if (provider == RegistryProvider.didUp) {
      final session = await DidUpSessionStore(sl()).read();
      await Navigator.of(context).pushReplacement(NoAnimationMaterialPageRoute(
        builder: (context) => session != null
            ? DidUpDashboardPage(session: session)
            : LoginPage(provider: provider),
      ));
      return;
    }

    final authenticated = await authenticationRepository.isLoggedIn();

    // Finché non c'è stato un login riuscito, ogni riapertura chiede quale
    // registro usare.
    if (!authenticated) {
      await Navigator.of(context).pushReplacement(NoAnimationMaterialPageRoute(
        builder: (context) => const RegistryProviderPage(),
      ));
      return;
    }

    // Existing installs predate provider selection and are ClasseViva accounts.
    if (provider == null) {
      await providerPreferences.write(RegistryProvider.classeViva);
    }

    await Navigator.of(context).pushReplacement(NoAnimationMaterialPageRoute(
      builder: (context) => NavigatorPage(
        fromLogin: true,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Icon(
          Icons.school,
          color: Colors.red,
          size: 64.0,
        ),
      ),
    );
  }
}
