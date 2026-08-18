import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/widgets/brand_logo.dart';
import '../../../../core/widgets/gradient_button.dart';
import '../../../../shared/api/auth_store.dart';
import '../bloc/auth_bloc.dart';

/// Connexion avec les identifiants Navidrome (l'adresse du serveur est
/// pré-remplie et repliée : elle ne change qu'en cas d'installation différente).
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _username = TextEditingController();
  final TextEditingController _password = TextEditingController();
  final TextEditingController _server =
      TextEditingController(text: AuthStore.defaultBaseUrl);
  final GlobalKey<FormState> _form = GlobalKey<FormState>();

  bool _obscure = true;
  bool _showServer = false;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _server.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    context.read<AuthBloc>().add(AuthLoginSubmitted(
          username: _username.text,
          password: _password.text,
          baseUrl: _server.text,
        ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            colors: <Color>[Color(0xFF17102E), AppColors.background],
            center: Alignment.topCenter,
            radius: 1.1,
          ),
        ),
        child: SafeArea(
          child: BlocConsumer<AuthBloc, AuthState>(
            listenWhen: (AuthState a, AuthState b) => b.errorMessage != null,
            listener: (BuildContext context, AuthState state) {
              ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(state.errorMessage!)));
            },
            builder: (BuildContext context, AuthState state) {
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
                child: Column(
                  children: <Widget>[
                    const SizedBox(height: 18),
                    const BrandLogo(size: 108),
                    const SizedBox(height: 14),
                    RichText(
                      text: TextSpan(
                        style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                        children: <InlineSpan>[
                          TextSpan(text: 'Youggy', style: TextStyle(color: AppColors.primaryOf(context))),
                          const TextSpan(text: 'Drome'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    const _Headline(),
                    const SizedBox(height: 26),
                    _formCard(state),
                    const SizedBox(height: 18),
                    const Text(
                      'Vos identifiants sont ceux de votre serveur Navidrome.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textFaint, fontSize: 12.5, height: 1.5),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _formCard(AuthState state) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.surface.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.primaryOf(context).withValues(alpha: 0.22)),
      ),
      child: Form(
        key: _form,
        child: Column(
          children: <Widget>[
            TextFormField(
              controller: _username,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                hintText: 'Nom d’utilisateur',
                prefixIcon: Icon(Icons.person_outline_rounded),
              ),
              validator: (String? value) =>
                  (value ?? '').trim().isEmpty ? 'Renseigne ton identifiant.' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _password,
              obscureText: _obscure,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (String _) => _submit(),
              decoration: InputDecoration(
                hintText: 'Mot de passe',
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(_obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined),
                ),
              ),
              validator: (String? value) =>
                  (value ?? '').isEmpty ? 'Renseigne ton mot de passe.' : null,
            ),
            const SizedBox(height: 16),
            GradientButton(
              label: 'Se connecter',
              busy: state.submitting,
              onPressed: _submit,
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: () => setState(() => _showServer = !_showServer),
              icon: Icon(
                _showServer ? Icons.expand_less_rounded : Icons.dns_outlined,
                size: 18,
              ),
              label: const Text('Changer de serveur'),
              style: TextButton.styleFrom(foregroundColor: AppColors.primaryOf(context)),
            ),
            if (_showServer)
              TextFormField(
                controller: _server,
                keyboardType: TextInputType.url,
                autocorrect: false,
                decoration: const InputDecoration(
                  hintText: 'https://mon-serveur',
                  prefixIcon: Icon(Icons.link_rounded),
                ),
                validator: (String? value) {
                  final Uri? uri = Uri.tryParse((value ?? '').trim());
                  if (uri == null || !uri.isAbsolute) return 'Adresse invalide.';
                  return null;
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _Headline extends StatelessWidget {
  const _Headline();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        RichText(
          textAlign: TextAlign.center,
          text: TextSpan(
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, height: 1.2),
            children: <InlineSpan>[
              const TextSpan(text: 'Retrouvez toute\nvotre '),
              TextSpan(text: 'musique', style: TextStyle(color: AppColors.primaryOf(context))),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Écoutez vos morceaux, albums et playlists\noù que vous soyez, à tout moment.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textMuted, fontSize: 14, height: 1.5),
        ),
      ],
    );
  }
}
