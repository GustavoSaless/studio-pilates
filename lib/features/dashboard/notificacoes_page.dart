import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/formatters.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';
import '../alunos/aluno_page.dart';

/// Central de notificações: avisos calculados a partir dos dados do estúdio.
class NotificacoesPage extends StatefulWidget {
  const NotificacoesPage({super.key});

  @override
  State<NotificacoesPage> createState() => _NotificacoesPageState();
}

class _Aviso {
  const _Aviso(this.icon, this.cor, this.fundo, this.titulo, this.texto, this.data, this.alunoId);
  final IconData icon;
  final Color cor;
  final Color fundo;
  final String titulo;
  final String texto;
  final DateTime data;
  final String alunoId;
}

class _NotificacoesPageState extends State<NotificacoesPage> {
  late Future<DashboardData> _future = const DashboardRepository().load();

  void _reload() => setState(() => _future = const DashboardRepository().load());

  List<_Aviso> _montar(DashboardData d) {
    final hoje = DateTime.now();
    final dia = DateTime(hoje.year, hoje.month, hoje.day);
    final fmt = DateFormat("d 'de' MMMM", 'pt_BR');
    final out = <_Aviso>[
      for (final a in d.atrasadosLista)
        _Aviso(Icons.error_outline, AppColors.danger, AppColors.dangerSoft, 'Pagamento atrasado',
            '${a.nome} · ${formatMoney(a.valorCents ?? 0)} venceu em ${formatDate(a.data)}', a.data!, a.alunoId),
      for (final a in d.proximos)
        _Aviso(Icons.schedule_outlined, AppColors.warning, AppColors.warningSoft, 'Mensalidade vencendo',
            '${a.nome} · ${formatMoney(a.valorCents ?? 0)} vence em ${formatDate(a.data)}', a.data!, a.alunoId),
      for (final a in d.aniversariantes)
        if (!a.data!.isBefore(dia))
          _Aviso(Icons.cake_outlined, AppColors.gold, AppColors.goldSoft, 'Aniversário',
              '${a.nome} faz ${a.numero ?? ''} anos em ${fmt.format(a.data!)}', a.data!, a.alunoId),
      for (final a in d.umAno)
        _Aviso(Icons.workspace_premium_outlined, AppColors.info, AppColors.infoSoft, 'Aniversário de matrícula',
            '${a.nome} completa ${a.numero ?? 1} ${(a.numero ?? 1) == 1 ? 'ano' : 'anos'} de estúdio em ${formatDate(a.data)}. '
                'Hora de rever o valor do plano.',
            a.data!, a.alunoId),
    ];
    out.sort((x, y) => x.data.compareTo(y.data));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DashboardData>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return ErrorView(error: snap.error!, onRetry: _reload);
        final avisos = _montar(snap.data!);
        return ListView(padding: const EdgeInsets.fromLTRB(24, 28, 24, 40), children: [
          ContentWidth(
            maxWidth: 860,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const PageHeader(title: 'Notificações', overline: 'Central de avisos'),
              const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: Text(
                  'Pagamentos atrasados e que vencem em 7 dias, aniversários do mês e alunos que completam 1 ano '
                  'de estúdio nos próximos 30 dias.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
              if (avisos.isEmpty)
                const SectionCard(child: EmptyState(icon: Icons.notifications_none, message: 'Nenhum aviso no momento.')),
              for (final a in avisos)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AlunoPage(alunoId: a.alunoId)));
                        if (mounted) _reload();
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                            border: Border.all(color: AppColors.line), borderRadius: BorderRadius.circular(14)),
                        child: Row(children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(color: a.fundo, borderRadius: BorderRadius.circular(12)),
                            child: Icon(a.icon, color: a.cor, size: 20),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(a.titulo, style: TextStyle(fontWeight: FontWeight.w700, color: a.cor)),
                              const SizedBox(height: 2),
                              Text(a.texto),
                            ]),
                          ),
                          const Icon(Icons.chevron_right, color: AppColors.muted),
                        ]),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
        ]);
      },
    );
  }
}
