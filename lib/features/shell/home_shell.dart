import 'package:flutter/material.dart';

import '../../core/env.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';
import '../alunos/alunos_page.dart';
import '../common/brand.dart';
import '../config/config_page.dart';
import '../dashboard/dashboard_page.dart';
import '../dashboard/notificacoes_page.dart';
import '../pagamentos/pagamentos_page.dart';

enum Secao {
  dashboard('Dashboard', Icons.space_dashboard_outlined),
  alunos('Alunos', Icons.people_outline),
  agenda('Agenda', Icons.calendar_month_outlined),
  pagamentos('Pagamentos', Icons.payments_outlined),
  faltas('Faltas e reposições', Icons.event_repeat_outlined),
  evolucao('Evolução dos alunos', Icons.trending_up_rounded),
  documentos('Documentos e exames', Icons.folder_open_outlined),
  notificacoes('Notificações', Icons.notifications_none_rounded),
  relatorios('Relatórios', Icons.bar_chart_rounded),
  configuracoes('Configurações', Icons.settings_outlined);

  const Secao(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Controla a navegação entre seções a partir de qualquer página.
class ShellNav extends InheritedWidget {
  const ShellNav({super.key, required this.go, required this.profile, required super.child});
  final void Function(Secao, {String? busca}) go;
  final StaffProfile profile;

  static ShellNav of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ShellNav>()!;

  @override
  bool updateShouldNotify(ShellNav old) => old.profile != profile;
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.profile});
  final StaffProfile profile;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  Secao _secao = Secao.dashboard;
  int _tick = 0;
  String? _busca;
  late StaffProfile _profile = widget.profile;
  final _scaffold = GlobalKey<ScaffoldState>();

  bool _visivel(Secao s) => switch (s) {
        Secao.pagamentos => _profile.isOffice,
        Secao.evolucao => _profile.role != StaffRole.recepcao,
        Secao.relatorios => _profile.isAdmin,
        _ => true,
      };

  void _go(Secao s, {String? busca}) {
    setState(() {
      _secao = s;
      _busca = busca;
      _tick++;
    });
    if (_scaffold.currentState?.isDrawerOpen ?? false) Navigator.of(context).pop();
  }

  Future<void> _signOut() async {
    final ok = await confirmDialog(context, title: 'Sair', message: 'Deseja sair do sistema?', confirmLabel: 'Sair');
    if (ok) await const AuthRepository().signOut();
  }

  Widget _page() {
    final key = ValueKey('${_secao.name}-$_tick');
    return switch (_secao) {
      Secao.dashboard => DashboardPage(key: key),
      Secao.alunos => AlunosPage(key: key, buscaInicial: _busca),
      Secao.pagamentos => PagamentosPage(key: key),
      Secao.notificacoes => NotificacoesPage(key: key),
      Secao.configuracoes => ConfigPage(
          key: key,
          profile: _profile,
          onProfileChanged: (p) => setState(() => _profile = p),
        ),
      Secao.agenda => const ComingSoon(
          title: 'Agenda',
          icon: Icons.calendar_month_outlined,
          phase: 'Fase 2',
          description:
              'Agenda diária, semanal e mensal, com horários de 4 a 5 alunos, vagas livres e lotadas, '
              'transferência de horário e capacidade por turma.'),
      Secao.faltas => const ComingSoon(
          title: 'Faltas e reposições',
          icon: Icons.event_repeat_outlined,
          phase: 'Fase 2',
          description:
              'Presença, falta, falta justificada e aula cancelada em cada aula, com controle de reposições '
              'pendentes, agendadas, realizadas e expiradas.'),
      Secao.evolucao => const ComingSoon(
          title: 'Evolução dos alunos',
          icon: Icons.trending_up_rounded,
          phase: 'Fase 3',
          description:
              'Avaliações periódicas (mobilidade, flexibilidade, equilíbrio, postura e coordenação), linha do '
              'tempo e comparação entre datas.'),
      Secao.documentos => const ComingSoon(
          title: 'Documentos e exames',
          icon: Icons.folder_open_outlined,
          phase: 'Fase 3',
          description:
              'Foto de exames pelo celular, envio da galeria e de PDF, com descrição e data, tudo protegido na '
              'ficha de cada aluno.'),
      Secao.relatorios => const ComingSoon(
          title: 'Relatórios',
          icon: Icons.bar_chart_rounded,
          phase: 'Fase 3',
          description:
              'Relatórios financeiros, de alunos e de frequência, com exportação em PDF e Excel.'),
    };
  }

  Widget _menu({required bool inDrawer}) {
    return Container(
      width: 264,
      color: Colors.white,
      child: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
            child: Row(children: [
              const BrandMark(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(Env.studioName, style: heading(16, weight: FontWeight.w800), overflow: TextOverflow.ellipsis),
                  const Text('Gestão do estúdio', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                ]),
              ),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              for (final s in Secao.values)
                if (_visivel(s))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Material(
                      color: _secao == s ? AppColors.primarySoft : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _go(s),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                          child: Row(children: [
                            Icon(s.icon, size: 21, color: _secao == s ? AppColors.primary : AppColors.muted),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(s.label,
                                  style: TextStyle(
                                      fontWeight: _secao == s ? FontWeight.w700 : FontWeight.w500,
                                      color: _secao == s ? AppColors.primary : AppColors.ink)),
                            ),
                          ]),
                        ),
                      ),
                    ),
                  ),
            ]),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 14),
            child: Row(children: [
              InitialsAvatar(_profile.displayName, radius: 18),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(_profile.displayName, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(_profile.role?.label ?? '', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                ]),
              ),
              IconButton(tooltip: 'Sair', onPressed: _signOut, icon: const Icon(Icons.logout_rounded)),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ShellNav(
      go: _go,
      profile: _profile,
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 1000;
        if (wide) {
          return Scaffold(
            body: Row(children: [
              _menu(inDrawer: false),
              const VerticalDivider(width: 1),
              Expanded(child: _page()),
            ]),
          );
        }
        return Scaffold(
          key: _scaffold,
          appBar: AppBar(
            title: Text(_secao.label, style: heading(18)),
            leading: IconButton(
              tooltip: 'Menu',
              icon: const Icon(Icons.menu_rounded),
              onPressed: () => _scaffold.currentState?.openDrawer(),
            ),
          ),
          drawer: Drawer(backgroundColor: Colors.white, child: _menu(inDrawer: true)),
          body: _page(),
        );
      }),
    );
  }
}
