import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/formatters.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';
import '../alunos/aluno_page.dart';
import '../shell/home_shell.dart';
import 'charts.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<DashboardData> _future = const DashboardRepository().load();
  final _busca = TextEditingController();

  void _reload() => setState(() => _future = const DashboardRepository().load());

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _abrirAluno(String id) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AlunoPage(alunoId: id)));
    if (mounted) _reload();
  }

  String _saudacao() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Bom dia';
    if (h < 18) return 'Boa tarde';
    return 'Boa noite';
  }

  @override
  Widget build(BuildContext context) {
    final nav = ShellNav.of(context);
    return FutureBuilder<DashboardData>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return ErrorView(error: snap.error!, onRetry: _reload);
        final d = snap.data!;
        final hoje = DateFormat("EEEE, d 'de' MMMM", 'pt_BR').format(DateTime.now());

        return RefreshIndicator(
          onRefresh: () async => _reload(),
          child: ListView(padding: const EdgeInsets.fromLTRB(24, 28, 24, 40), children: [
            ContentWidth(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                PageHeader(
                  overline: hoje,
                  title: '${_saudacao()}, ${nav.profile.displayName.split(' ').first}!',
                  actions: [
                    SizedBox(
                      width: 300,
                      child: TextField(
                        controller: _busca,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (v) => nav.go(Secao.alunos, busca: v),
                        decoration: const InputDecoration(
                          hintText: 'Buscar aluno por nome ou telefone',
                          prefixIcon: Icon(Icons.search),
                          isDense: true,
                        ),
                      ),
                    ),
                    if (nav.profile.isOffice)
                      FilledButton.icon(
                        onPressed: () => nav.go(Secao.alunos, busca: '__novo__'),
                        icon: const Icon(Icons.person_add_alt_1_outlined),
                        label: const Text('Novo aluno'),
                      ),
                  ],
                ),
                ResponsiveGrid(minItemWidth: 210, children: [
                  StatTile(
                    label: 'Alunos cadastrados',
                    value: '${d.total}',
                    icon: Icons.people_outline,
                    sub: '${d.ativos} ativos · ${d.pausados} pausados · ${d.inativos} inativos',
                    onTap: () => nav.go(Secao.alunos),
                  ),
                  StatTile(
                    label: 'Alunos ativos',
                    value: '${d.ativos}',
                    icon: Icons.check_circle_outline,
                    color: AppColors.primary,
                    sub: d.total == 0 ? 'Nenhum aluno ainda' : '${(d.ativos * 100 / d.total).round()}% do total',
                    onTap: () => nav.go(Secao.alunos),
                  ),
                  if (d.temFinanceiro) ...[
                    StatTile(
                      label: 'Recebido no mês',
                      value: formatMoney(d.recebidoMesCents!),
                      icon: Icons.account_balance_wallet_outlined,
                      color: AppColors.success,
                      sub: 'Falta receber ${formatMoney(d.aReceberMesCents!)}',
                      onTap: () => nav.go(Secao.pagamentos),
                    ),
                    StatTile(
                      label: 'Pagamentos atrasados',
                      value: '${d.atrasados}',
                      icon: Icons.warning_amber_rounded,
                      color: (d.atrasados ?? 0) > 0 ? AppColors.danger : AppColors.success,
                      sub: (d.atrasados ?? 0) == 1 ? 'aluno com pendência' : 'alunos com pendência',
                      onTap: () => nav.go(Secao.pagamentos),
                    ),
                  ],
                  StatTile(
                    label: 'Aulas hoje',
                    value: '—',
                    icon: Icons.calendar_today_outlined,
                    color: AppColors.muted,
                    sub: 'Chega com a agenda (fase 2)',
                  ),
                ]),
                const SizedBox(height: 16),
                _Avisos(d: d, onAluno: _abrirAluno, financeiro: d.temFinanceiro),
                const SizedBox(height: 16),
                ResponsiveGrid(minItemWidth: 360, gap: 16, children: [
                  if (d.temFinanceiro)
                    SectionCard(
                      title: 'Faturamento mensal',
                      icon: Icons.show_chart_rounded,
                      child: MonthBars(serie: d.faturamento),
                    ),
                  SectionCard(
                    title: 'Planos contratados',
                    icon: Icons.donut_small_outlined,
                    child: d.planos.isEmpty
                        ? const EmptyState(icon: Icons.inventory_2_outlined, message: 'Nenhum aluno ativo com plano.')
                        : HorizontalBars(items: [for (final p in d.planos) (p.nome, p.qtd)]),
                  ),
                  SectionCard(
                    title: 'Situação dos alunos',
                    icon: Icons.people_alt_outlined,
                    child: StackedStatus(items: [
                      ('Ativos', d.ativos, AppColors.primary),
                      ('Pausados', d.pausados, AppColors.gold),
                      ('Inativos', d.inativos, const Color(0xFFB9B4A8)),
                    ]),
                  ),
                  const SectionCard(
                    title: 'Frequência dos alunos',
                    icon: Icons.insights_outlined,
                    child: EmptyState(
                        icon: Icons.event_available_outlined,
                        message: 'O gráfico de frequência aparece quando a agenda e as presenças estiverem em uso (fase 2).'),
                  ),
                ]),
              ]),
            ),
          ]),
        );
      },
    );
  }
}

class _Avisos extends StatelessWidget {
  const _Avisos({required this.d, required this.onAluno, required this.financeiro});
  final DashboardData d;
  final void Function(String id) onAluno;
  final bool financeiro;

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[
      _ListaAvisos(
        title: 'Aniversariantes do mês',
        icon: Icons.cake_outlined,
        vazio: 'Ninguém faz aniversário este mês.',
        itens: [
          for (final a in d.aniversariantes)
            (a, DateFormat("d 'de' MMMM", 'pt_BR').format(a.data!), a.numero == null ? null : 'faz ${a.numero} anos'),
        ],
        onAluno: onAluno,
      ),
      _ListaAvisos(
        title: 'Completando 1 ano de estúdio',
        icon: Icons.workspace_premium_outlined,
        vazio: 'Ninguém completa aniversário de matrícula nos próximos 30 dias.',
        itens: [
          for (final a in d.umAno)
            (a, formatDate(a.data), (a.numero ?? 1) == 1 ? '1 ano · rever valor' : '${a.numero} anos · rever valor'),
        ],
        onAluno: onAluno,
      ),
      if (financeiro) ...[
        _ListaAvisos(
          title: 'Mensalidades atrasadas',
          icon: Icons.error_outline,
          vazio: 'Nenhuma mensalidade atrasada.',
          itens: [for (final a in d.atrasadosLista) (a, 'venceu ${formatDate(a.data)}', formatMoney(a.valorCents ?? 0))],
          onAluno: onAluno,
          destaque: AppColors.danger,
        ),
        _ListaAvisos(
          title: 'Vencem nos próximos 7 dias',
          icon: Icons.schedule_outlined,
          vazio: 'Nenhum vencimento nos próximos dias.',
          itens: [for (final a in d.proximos) (a, 'vence ${formatDate(a.data)}', formatMoney(a.valorCents ?? 0))],
          onAluno: onAluno,
        ),
      ],
    ];
    return ResponsiveGrid(minItemWidth: 340, gap: 16, children: cards);
  }
}

class _ListaAvisos extends StatelessWidget {
  const _ListaAvisos({
    required this.title,
    required this.icon,
    required this.vazio,
    required this.itens,
    required this.onAluno,
    this.destaque,
  });
  final String title;
  final IconData icon;
  final String vazio;
  final List<(AvisoAluno, String, String?)> itens;
  final void Function(String) onAluno;
  final Color? destaque;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: title,
      icon: icon,
      trailing: itens.isEmpty ? null : Pill('${itens.length}', bg: AppColors.neutralSoft, fg: AppColors.ink),
      child: itens.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(vazio, style: const TextStyle(color: AppColors.muted)),
            )
          : Column(children: [
              for (final (a, linha, extra) in itens.take(6))
                InkWell(
                  onTap: () => onAluno(a.alunoId),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(children: [
                      InitialsAvatar(a.nome, radius: 17),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(a.nome, style: const TextStyle(fontWeight: FontWeight.w600)),
                          Text(linha, style: TextStyle(fontSize: 12.5, color: destaque ?? AppColors.muted)),
                        ]),
                      ),
                      if (extra != null)
                        Text(extra, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                    ]),
                  ),
                ),
              if (itens.length > 6)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('e mais ${itens.length - 6}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                ),
            ]),
    );
  }
}
