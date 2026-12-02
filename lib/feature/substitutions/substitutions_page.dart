import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:registro_elettronico/core/infrastructure/localizations/app_localizations.dart';
import 'package:registro_elettronico/feature/substitutions/data/sostituzioni_docenti_api.dart';
import 'package:registro_elettronico/feature/substitutions/substitutions_results_page.dart';

/// Native, read-only MyProf substitutions entry point.
/// ponytail: uses the existing provider adapter instead of duplicating its portal.
class SubstitutionsPage extends StatefulWidget {
  const SubstitutionsPage({Key? key}) : super(key: key);

  @override
  _SubstitutionsPageState createState() => _SubstitutionsPageState();
}

class _SubstitutionsPageState extends State<SubstitutionsPage> {
  static const _schoolCodeKey = 'substitutions_school_code';
  static const _userKey = 'substitutions_room_user';
  static const _passwordKey = 'substitutions_room_password';
  final _controller = TextEditingController();
  final _userController = TextEditingController(text: defaultRoomUser);
  final _passwordController = TextEditingController(text: defaultRoomPassword);
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadCode();
  }

  Future<void> _loadCode() async {
    final prefs = await SharedPreferences.getInstance();
    _controller.text = prefs.getString(_schoolCodeKey) ?? '';
    _userController.text = prefs.getString(_userKey) ?? defaultRoomUser;
    _passwordController.text =
        prefs.getString(_passwordKey) ?? defaultRoomPassword;
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _saveAndOpen() async {
    final code = _controller.text.trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context)!
              .translate('substitutions_empty_code')!),
        ),
      );
      return;
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_schoolCodeKey, code);
    await prefs.setString(_userKey, _userController.text.trim());
    await prefs.setString(_passwordKey, _passwordController.text);
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SubstitutionsResultsPage(
        schoolCode: code,
        user: _userController.text.trim(),
        password: _passwordController.text,
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!
            .translate('substitutions_title')!),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(AppLocalizations.of(context)!
              .translate('substitutions_description')!),
          const SizedBox(height: 20),
          TextField(
            controller: _controller,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [FilteringTextInputFormatter.deny(RegExp(r'\\s'))],
            decoration: InputDecoration(
              labelText: AppLocalizations.of(context)!
                  .translate('substitutions_school_code'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _userController,
            autocorrect: false,
            decoration: InputDecoration(
              labelText: AppLocalizations.of(context)!
                  .translate('substitutions_room_user'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _passwordController,
            autocorrect: false,
            obscureText: true,
            decoration: InputDecoration(
              labelText: AppLocalizations.of(context)!
                  .translate('substitutions_room_password'),
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          ElevatedButton.icon(
            onPressed: _saveAndOpen,
            icon: const Icon(Icons.open_in_browser),
            label: Text(AppLocalizations.of(context)!
                .translate('substitutions_open_button')!),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _userController.dispose();
    _passwordController.dispose();
    super.dispose();
  }
}
