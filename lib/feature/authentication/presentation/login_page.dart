import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:registro_elettronico/core/data/remote/api/argo_client.dart';
import 'package:registro_elettronico/core/data/remote/api/mastercom_client.dart';
import 'package:registro_elettronico/core/data/remote/api/axios_client.dart';
import 'package:registro_elettronico/core/data/remote/api/nuvola_client.dart';
import 'package:registro_elettronico/core/infrastructure/app_injection.dart';
import 'package:registro_elettronico/core/infrastructure/localizations/app_localizations.dart';
import 'package:registro_elettronico/core/infrastructure/notification/fcm_service.dart';
import 'package:registro_elettronico/core/presentation/widgets/gradient_red_button.dart';
import 'package:registro_elettronico/feature/authentication/data/model/login/parent_response_remote_model.dart';
import 'package:registro_elettronico/feature/authentication/domain/model/login_request_domain_model.dart';
import 'package:registro_elettronico/feature/authentication/domain/model/registry_provider.dart';
import 'package:registro_elettronico/feature/authentication/presentation/bloc/authentication_bloc.dart';
import 'package:registro_elettronico/feature/authentication/presentation/didup_pages.dart';
import 'package:registro_elettronico/feature/authentication/presentation/simple_register_dashboard.dart';
import 'package:registro_elettronico/feature/authentication/presentation/help_page.dart';
import 'package:registro_elettronico/feature/debug/presentation/debug_page.dart';
import 'package:registro_elettronico/feature/navigator/navigator_page.dart';
import 'package:registro_elettronico/utils/constants/registro_constants.dart';
import 'package:registro_elettronico/utils/date_utils.dart';
import 'package:registro_elettronico/utils/url_utils.dart';

class LoginPage extends StatefulWidget {
  final bool fromChangeAccount;
  final RegistryProvider provider;

  LoginPage({
    Key? key,
    this.fromChangeAccount = false,
    this.provider = RegistryProvider.classeViva,
  }) : super(key: key);

  @override
  _LoginPageState createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();

  /// Axios Italia only: codice fiscale della scuola.
  final TextEditingController _schoolCodeController = TextEditingController();

  /// This becomes `true` when a login error is thrown
  bool _invalid = false;

  /// Text that changes in case of a login [error]
  String? _erorrMessage = "";

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: true,
      appBar: widget.fromChangeAccount
          ? AppBar(
              title:
                  Text(AppLocalizations.of(context)!.translate('add_account')!),
            )
          : null,
      body: BlocConsumer<AuthenticationBloc, AuthenticationState>(
        listener: (context, state) async {
          if (state is AuthenticationFailure) {
            setState(() {
              _invalid = true;
              _erorrMessage = state.failure.localizedDescription(context);
            });
          } else if (state is AuthenticationSuccess) {
            await sl<PushNotificationService>().requestPermission();
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (context) => NavigatorPage(
                  fromLogin: true,
                ),
              ),
            );
          } else if (state is AuthenticationNeedsAccountSelection) {
            showDialog(
              context: context,
              builder: (context) => _MultiAccountChoiceDialog(
                choices: state.parentLoginResponseRemoteModel.choices,
                password: _passwordController.text,
              ),
            );
          }
        },
        builder: (context, state) {
          if (state is AuthenticationLoading) {
            return Center(
              child: CircularProgressIndicator(),
            );
          }

          return _buildLoginForm();
        },
      ),
    );
  }

  Widget _buildLoginForm() {
    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              32.0,
              32.0,
              32.0,
              32.0 + MediaQuery.of(context).viewInsets.bottom,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 90),
                _buildHeaderText(),
                _buildLoginInput(),
                const SizedBox(height: 24),
                TextButton(
                      style: ButtonStyle(
                        overlayColor: MaterialStateColor.resolveWith(
                          (states) => Colors.transparent,
                        ),
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => HelpPage(),
                          ),
                        );
                      },
                      child: Text(
                        AppLocalizations.of(context)!
                            .translate('help_page_title')!,
                        style: TextStyle(
                          color: Colors.grey,
                        ),
                      ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildLoginInput() {
    return AutofillGroup(
      child: Column(
        children: <Widget>[
          const SizedBox(
            height: 30,
          ),
          TextField(
            controller: _usernameController,
            decoration: InputDecoration(
              hintText: AppLocalizations.of(context)!
                  .translate('login_username_input_field'),
              errorText: _invalid ? _erorrMessage : null,
            ),
            autofillHints: [AutofillHints.username],
          ),
          if (widget.provider == RegistryProvider.axios ||
              widget.provider == RegistryProvider.argoScuolaNext ||
              widget.provider == RegistryProvider.mastercom)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: TextField(
                controller: _schoolCodeController,
                decoration: InputDecoration(
                  hintText: widget.provider == RegistryProvider.axios
                      ? 'Codice fiscale della scuola'
                      : widget.provider == RegistryProvider.mastercom
                          ? 'Sottodominio scuola (es. rosmini-tn)'
                          : 'Codice scuola Argo (es. SGxxxxx)',
                ),
              ),
            ),
          const SizedBox(
            height: 30,
          ),
          TextField(
            controller: _passwordController,
            obscureText: true,
            decoration: InputDecoration(
              hintText: 'Password',
              errorText: _invalid ? _erorrMessage : null,
            ),
            autofillHints: [AutofillHints.password],
          ),
          const SizedBox(
            height: 30,
          ),
          GradientRedButton(
            center: Text(
              AppLocalizations.of(context)!.translate('log_in')!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 19),
            ),
            onTap: () {
              FocusScopeNode currentFocus = FocusScope.of(context);
              if (!currentFocus.hasPrimaryFocus) {
                currentFocus.unfocus();
              }

              final username = _usernameController.text;
              final password = _passwordController.text;

              if (widget.provider == RegistryProvider.axios) {
                _axiosLogin(username, password);
              } else if (widget.provider == RegistryProvider.argoScuolaNext) {
                _argoLogin(username, password);
              } else if (widget.provider == RegistryProvider.nuvola) {
                _nuvolaLogin(username, password);
              } else if (widget.provider == RegistryProvider.mastercom) {
                _mastercomLogin(username, password);
              } else if (widget.provider == RegistryProvider.didUp) {
                // Login OAuth2/PKCE via WebView: nessuna credenziale passa
                // dall'app (vedi didup_pages.dart).
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const DidUpLoginWebView(),
                  ),
                );
              } else if (username != '' && password != '') {
                BlocProvider.of<AuthenticationBloc>(context).add(
                  SignIn(
                    loginRequestDomainModel: LoginRequestDomainModel(
                      ident: username,
                      pass: password,
                      uid: username,
                    ),
                  ),
                );
              } else {
                setState(() {
                  _invalid = true;
                  _erorrMessage = AppLocalizations.of(context)!
                      .translate('all_fields_message');
                });
              }
            },
          ),
          const SizedBox(
            height: 20,
          ),
          if (kDebugMode)
            TextButton(
              onPressed: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(
                    builder: (context) => DebugPage(),
                  ),
                );
              },
              child: Text('Debug'),
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Text(
                '${AppLocalizations.of(context)!.translate('secure')}. ',
                style: TextStyle(color: Colors.grey),
              ),
              GestureDetector(
                onTap: () =>
                    openExternalUrl(context, RegistroConstants.WEBSITE),
                child: Text(
                  'Open source.',
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.secondary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// Axios Italia login: protocollo verificato live (vedi AXIOS_API.md).
  /// ponytail: il login verifica le credenziali contro il server reale;
  /// la sincronizzazione dati Axios (voti, compiti, assenze) arriva in una
  /// prossima build, quando sarà testabile con un account reale.
  Future<void> _axiosLogin(String username, String password) async {
    final school = _schoolCodeController.text.trim();
    final missing = <String>[
      if (school.isEmpty) 'codice fiscale della scuola',
      if (username.isEmpty) 'nome utente',
      if (password.isEmpty) 'password',
    ];
    if (missing.isNotEmpty) {
      setState(() {
        _invalid = true;
        _erorrMessage = 'Inserisci: ${missing.join(', ')}';
      });
      return;
    }
    setState(() => _invalid = false);
    try {
      final client = AxiosClient();
      final res = await client.login(
        codiceFiscale: school,
        username: username,
        password: password,
      );
      if (!mounted) return;
      if (res.success) {
        client.logout(); // ponytail: sessione non ancora persistita
        showDialog<void>(
          context: context,
          builder: (_) => AlertDialog(
            title: const Text('Axios Italia'),
            content: const Text(
              'Credenziali Axios verificate. La sincronizzazione dei dati '
              '(voti, compiti, assenze) arriverà in una prossima build.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      } else {
        setState(() {
          _invalid = true;
          _erorrMessage =
              res.errorMessage ?? 'Credenziali Axios non valide.';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _invalid = true;
        _erorrMessage = 'Errore di rete verso Axios: verifica la connessione.';
      });
    }
  }

  /// Argo ScuolaNext login: school code + username/password, then dashboard.
  Future<void> _argoLogin(String username, String password) async {
    final school = _schoolCodeController.text.trim();
    final missing = <String>[
      if (school.isEmpty) 'codice della scuola',
      if (username.isEmpty) 'nome utente',
      if (password.isEmpty) 'password',
    ];
    if (missing.isNotEmpty) {
      setState(() {
        _invalid = true;
        _erorrMessage = 'Inserisci: ${missing.join(', ')}';
      });
      return;
    }
    setState(() => _invalid = false);
    try {
      final client = ArgoClient();
      final session = await client.login(
        codMin: school,
        username: username,
        password: password,
      );
      await ProviderSessionStore('argo_session').write(session.toMap());
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SimpleRegisterDashboardPage(
          title: 'Argo ScuolaNext',
          load: () => argoDashboardLoader(client),
        ),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _invalid = true;
        _erorrMessage =
            'Login Argo non riuscito: verifica codice scuola e credenziali.';
      });
    }
  }

  /// Nuvola (Madisoft) login: username/password, JWT, then dashboard.
  Future<void> _nuvolaLogin(String username, String password) async {
    if (username.isEmpty || password.isEmpty) {
      setState(() {
        _invalid = true;
        _erorrMessage = 'Inserisci nome utente e password.';
      });
      return;
    }
    setState(() => _invalid = false);
    try {
      final client = NuvolaClient();
      final session = await client.login(username: username, password: password);
      await ProviderSessionStore('nuvola_session').write(session.toMap());
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SimpleRegisterDashboardPage(
          title: 'Nuvola',
          load: () => nuvolaDashboardLoader(client),
        ),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _invalid = true;
        _erorrMessage =
            'Login Nuvola non riuscito: verifica le credenziali.';
      });
    }
  }

  /// Mastercom login: sottodominio scuola + username/password, then dashboard.
  Future<void> _mastercomLogin(String username, String password) async {
    final school = _schoolCodeController.text.trim();
    if (school.isEmpty || username.isEmpty || password.isEmpty) {
      setState(() {
        _invalid = true;
        _erorrMessage = 'Inserisci sottodominio scuola, nome utente e password.';
      });
      return;
    }
    setState(() => _invalid = false);
    try {
      final client = MastercomClient();
      final session = await client.login(
        apiUrl: school,
        username: username,
        password: password,
      );
      await ProviderSessionStore('mastercom_session').write(session.toMap());
      if (!mounted) return;
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => SimpleRegisterDashboardPage(
          title: 'Mastercom',
          load: () => mastercomDashboardLoader(client),
        ),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _invalid = true;
        _erorrMessage =
            'Login Mastercom non riuscito: verifica sottodominio e credenziali.';
      });
    }
  }

  /// Builds the login with classeviva [title]
  Widget _buildHeaderText() {
    return Column(
      children: <Widget>[
        _buildWelcomeText(AppLocalizations.of(context)!.translate('welcome')),
        _buildLoginMessageText(
            AppLocalizations.of(context)!.translate('login_with')),
      ],
    );
  }

  Container _buildWelcomeText(String? welcomeMessage) {
    return Container(
      //padding: const EdgeInsets.fromLTRB(0, 100, 0, 0),
      child: Align(
        alignment: Alignment.bottomLeft,
        child: Text(
          "${SRDateUtils.localizedTimeMessage(context)}, ",
          style: Theme.of(context).textTheme.headline5,
        ),
      ),
    );
  }

  Row _buildLoginMessageText(String? loginMessage) {
    return Row(
      children: <Widget>[
        Container(
          child: Text(
            '$loginMessage ',
            style: Theme.of(context).textTheme.bodyText2,
          ),
        ),
        Container(
          child: Text(widget.provider.label,
              style: TextStyle(color: Theme.of(context).colorScheme.secondary)),
        ),
      ],
    );
  }
}

class _MultiAccountChoiceDialog extends StatelessWidget {
  final List<LoginChoiceRemoteModel>? choices;
  final String password;

  const _MultiAccountChoiceDialog({
    Key? key,
    required this.choices,
    required this.password,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return SimpleDialog(
      title: Text(AppLocalizations.of(context)!.translate('select_a_profile')!),
      children: <Widget>[
        Container(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: choices!.length,
            itemBuilder: (context, index) {
              final user = choices![index];
              return ListTile(
                title: Text(user.name!),
                subtitle: Text(user.school!),
                onTap: () {
                  BlocProvider.of<AuthenticationBloc>(context).add(
                    SignIn(
                      loginRequestDomainModel: LoginRequestDomainModel(
                        ident: user.ident,
                        pass: password,
                        uid: user.ident,
                      ),
                    ),
                  );
                  Navigator.pop(context);
                },
              );
            },
          ),
        )
      ],
    );
  }
}
