import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';
import '../shell/home_shell.dart';
import 'login_page.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = Supabase.instance.client.auth;
    return StreamBuilder<AuthState>(
      stream: auth.onAuthStateChange,
      builder: (context, _) {
        final session = auth.currentSession;
        if (session == null) return const LoginPage();
        return _StaffLoader(key: ValueKey(session.user.id));
      },
    );
  }
}

class _StaffLoader extends StatefulWidget {
  const _StaffLoader({super.key});

  @override
  State<_StaffLoader> createState() => _StaffLoaderState();
}

class _StaffLoaderState extends State<_StaffLoader> {
  late Future<StaffProfile?> _future = const AuthRepository().currentProfile();

  void _reload() => setState(() => _future = const AuthRepository().currentProfile());

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<StaffProfile?>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snap.hasError) {
          return Scaffold(body: ErrorView(error: snap.error!, onRetry: _reload));
        }
        final profile = snap.data;
        if (profile == null || !profile.hasAccess) {
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: SectionCard(
                    padding: const EdgeInsets.all(28),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.hourglass_top_rounded, size: 40, color: AppColors.gold),
                      const SizedBox(height: 12),
                      Text('Aguardando liberação', style: heading(20)),
                      const SizedBox(height: 8),
                      const Text(
                        'Seu login foi criado, mas o administrador do estúdio ainda precisa definir o seu perfil '
                        'de acesso em Configurações > Usuários.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted, height: 1.5),
                      ),
                      const SizedBox(height: 18),
                      Wrap(spacing: 8, children: [
                        OutlinedButton(onPressed: _reload, child: const Text('Verificar de novo')),
                        FilledButton(onPressed: () => const AuthRepository().signOut(), child: const Text('Sair')),
                      ]),
                    ]),
                  ),
                ),
              ),
            ),
          );
        }
        return HomeShell(profile: profile);
      },
    );
  }
}
