import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/formatters.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';
import '../pagamentos/pagamento_widgets.dart';
import 'aluno_form_page.dart';
import 'alunos_page.dart';

/// Perfil do aluno com abas.
class AlunoPage extends StatefulWidget {
  const AlunoPage({super.key, required this.alunoId});
  final String alunoId;

  @override
  State<AlunoPage> createState() => _AlunoPageState();
}

class _AlunoPageState extends State<AlunoPage> {
  Aluno? _aluno;
  Plano? _plano;
  StaffProfile? _eu;
  Object? _erro;
  int _rev = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await Future.wait([
        const AlunosRepository().get(widget.alunoId),
        const PlanosRepository().list(),
        const AuthRepository().currentProfile(),
      ]);
      if (!mounted) return;
      final a = r[0] as Aluno;
      setState(() {
        _aluno = a;
        _plano = (r[1] as List<Plano>).where((p) => p.id == a.planoId).firstOrNull;
        _eu = r[2] as StaffProfile?;
        _erro = null;
        _rev++;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = e);
    }
  }

  Future<void> _editar() async {
    final id = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => AlunoFormPage(aluno: _aluno)));
    if (id != null) _load();
  }

  Future<void> _excluir() async {
    final a = _aluno!;
    final ok = await confirmDialog(context,
        title: 'Excluir aluno',
        message: 'Excluir ${a.nome} e todo o histórico do cadastro? Esta ação não pode ser desfeita.\n\n'
            'Se o aluno só parou de frequentar, prefira mudar o status para Inativo.',
        confirmLabel: 'Excluir',
        danger: true);
    if (!ok || !mounted) return;
    final ok2 = await confirmDialog(context,
        title: 'Confirmar exclusão', message: 'Tem certeza? ${a.nome} será removido do sistema.', confirmLabel: 'Sim, excluir', danger: true);
    if (!ok2) return;
    try {
      await const AlunosRepository().delete(a.id!);
      if (!mounted) return;
      showSnack(context, 'Aluno excluído.');
      Navigator.of(context).pop();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  Future<void> _whatsapp() async {
    final n = digitsOnly(_aluno!.whatsapp ?? _aluno!.telefone);
    if (n.isEmpty) return;
    await launchUrl(Uri.parse('https://wa.me/55$n'), mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    if (_erro != null) return Scaffold(appBar: AppBar(), body: ErrorView(error: _erro!, onRetry: _load));
    if (_aluno == null || _eu == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: CircularProgressIndicator()));
    }
    final a = _aluno!;
    final eu = _eu!;
    final tabs = <(String, Widget)>[
      ('Dados pessoais', _DadosTab(aluno: a, plano: _plano)),
      if (eu.isOffice) ('Pagamentos', _PagamentosTab(key: ValueKey('pag$_rev'), aluno: a, isAdmin: eu.isAdmin)),
      ('Aulas', const _EmBreve('O histórico de aulas aparece aqui quando a agenda estiver em uso (fase 2).')),
      ('Faltas e reposições', const _EmBreve('Faltas e reposições deste aluno chegam com a fase 2.')),
      if (eu.role != StaffRole.recepcao)
        ('Evolução', const _EmBreve('Avaliações e linha do tempo de evolução chegam com a fase 3.')),
      ('Anexos e exames', const _EmBreve('Fotos de exames e PDFs chegam com a fase 3.')),
      ('Observações e histórico', _HistoricoTab(key: ValueKey('hist$_rev'), aluno: a)),
    ];

    return DefaultTabController(
      length: tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: Text(a.nome, style: heading(18)),
          actions: [
            if (a.contato != null)
              IconButton(tooltip: 'Abrir WhatsApp', onPressed: _whatsapp, icon: const Icon(Icons.chat_outlined)),
            if (eu.isOffice)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilledButton.icon(onPressed: _editar, icon: const Icon(Icons.edit_outlined), label: const Text('Editar')),
              ),
            if (eu.isAdmin)
              PopupMenuButton<String>(
                tooltip: 'Mais ações',
                onSelected: (v) => v == 'excluir' ? _excluir() : null,
                itemBuilder: (_) => const [
                  PopupMenuItem(
                      value: 'excluir',
                      child: ListTile(leading: Icon(Icons.delete_outline, color: AppColors.danger), title: Text('Excluir aluno'))),
                ],
              ),
          ],
        ),
        body: NestedScrollView(
          headerSliverBuilder: (context, _) => [
            SliverToBoxAdapter(child: _Cabecalho(aluno: a, plano: _plano)),
            SliverPersistentHeader(
              pinned: true,
              delegate: _TabBarDelegate(TabBar(
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                labelColor: AppColors.primary,
                unselectedLabelColor: AppColors.muted,
                indicatorColor: AppColors.primary,
                labelStyle: const TextStyle(fontWeight: FontWeight.w700),
                tabs: [for (final t in tabs) Tab(text: t.$1)],
              )),
            ),
          ],
          body: TabBarView(children: [for (final t in tabs) t.$2]),
        ),
      ),
    );
  }
}

class _TabBarDelegate extends SliverPersistentHeaderDelegate {
  _TabBarDelegate(this.tabBar);
  final TabBar tabBar;

  @override
  double get minExtent => tabBar.preferredSize.height + 1;
  @override
  double get maxExtent => tabBar.preferredSize.height + 1;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => Container(
        decoration: const BoxDecoration(
            color: AppColors.background, border: Border(bottom: BorderSide(color: AppColors.line))),
        child: tabBar,
      );

  @override
  bool shouldRebuild(_TabBarDelegate old) => old.tabBar != tabBar;
}

class _Cabecalho extends StatelessWidget {
  const _Cabecalho({required this.aluno, required this.plano});
  final Aluno aluno;
  final Plano? plano;

  @override
  Widget build(BuildContext context) {
    final a = aluno;
    final valor = a.valorPlanoCents ?? plano?.valorCents;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
      child: ContentWidth(
        child: SectionCard(
          padding: const EdgeInsets.all(20),
          child: Wrap(spacing: 18, runSpacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
            InitialsAvatar(a.nome, radius: 30),
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 200, maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.nome, style: heading(22, weight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                  [
                    if (a.idade != null) '${a.idade} anos',
                    'aluno desde ${formatDate(a.dataInicio)}',
                    if (a.contato != null) formatPhone(a.contato),
                  ].join(' · '),
                  style: const TextStyle(color: AppColors.muted),
                ),
              ]),
            ),
            Wrap(spacing: 8, runSpacing: 8, children: [
              AlunoStatusPill(a.status),
              Pill(plano?.nome ?? 'Sem plano', bg: AppColors.primarySoft, fg: AppColors.primary, icon: Icons.card_membership_outlined),
              if (valor != null) Pill(formatMoney(valor), bg: AppColors.goldSoft, fg: AppColors.gold),
              if (a.diaVencimento != null)
                Pill('vence dia ${a.diaVencimento}', bg: AppColors.neutralSoft, fg: AppColors.ink),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _DadosTab extends StatelessWidget {
  const _DadosTab({required this.aluno, required this.plano});
  final Aluno aluno;
  final Plano? plano;

  @override
  Widget build(BuildContext context) {
    final a = aluno;
    Widget grid(List<Widget> c) => ResponsiveGrid(minItemWidth: 220, gap: 16, children: c);
    return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 40), children: [
      ContentWidth(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionCard(
            title: 'Dados pessoais',
            icon: Icons.person_outline,
            child: grid([
              InfoField('Nome completo', a.nome),
              InfoField('Nascimento', a.nascimento == null ? null : formatDate(a.nascimento)),
              InfoField('CPF', a.cpf == null ? null : formatCpf(a.cpf)),
              InfoField('Profissão', a.profissao),
            ]),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: 'Contato',
            icon: Icons.phone_outlined,
            child: grid([
              InfoField('Telefone', formatPhone(a.telefone)),
              InfoField('WhatsApp', formatPhone(a.whatsapp)),
              InfoField('E-mail', a.email),
              InfoField('Endereço', a.endereco),
              InfoField('Contato de emergência',
                  [a.emergenciaNome, formatPhone(a.emergenciaTel)].where((s) => s != null && s.isNotEmpty).join(' · ')),
            ]),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: 'Plano e horários',
            icon: Icons.card_membership_outlined,
            child: grid([
              InfoField('Plano', plano?.nome),
              InfoField('Valor', (a.valorPlanoCents ?? plano?.valorCents) == null ? null : formatMoney((a.valorPlanoCents ?? plano!.valorCents))),
              InfoField('Dia do vencimento', a.diaVencimento?.toString()),
              InfoField('Data de início', formatDate(a.dataInicio)),
              InfoField('Dias e horários', a.diasHorarios),
              InfoField('Status', a.status.label),
            ]),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: 'Saúde e objetivos',
            icon: Icons.favorite_border,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              InfoField('Saúde e restrições', a.saude),
              const SizedBox(height: 14),
              InfoField('Objetivos', a.objetivos),
            ]),
          ),
          const SizedBox(height: 14),
          SectionCard(title: 'Observações gerais', icon: Icons.notes_outlined, child: InfoField('Observações', a.observacoes)),
          if (a.updatedAt != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text('Última alteração em ${formatDateTime(a.updatedAt)}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 12)),
            ),
        ]),
      ),
    ]);
  }
}

class _PagamentosTab extends StatefulWidget {
  const _PagamentosTab({super.key, required this.aluno, required this.isAdmin});
  final Aluno aluno;
  final bool isAdmin;

  @override
  State<_PagamentosTab> createState() => _PagamentosTabState();
}

class _PagamentosTabState extends State<_PagamentosTab> {
  late Future<List<Pagamento>> _future = const PagamentosRepository().list(alunoId: widget.aluno.id);

  void _reload() => setState(() => _future = const PagamentosRepository().list(alunoId: widget.aluno.id));

  Future<void> _nova() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => NovaCobrancaDialog(alunoFixo: widget.aluno));
    if (ok == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Pagamento>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) return ErrorView(error: snap.error!, onRetry: _reload);
        final list = snap.data!;
        final pago = list.where((p) => p.status == PagStatus.pago).fold<int>(0, (s, p) => s + (p.valorPagoCents ?? 0));
        final aberto = list.where((p) => p.aberto).fold<int>(0, (s, p) => s + p.valorPrevistoCents);
        return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 40), children: [
          ContentWidth(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Wrap(spacing: 12, runSpacing: 12, alignment: WrapAlignment.spaceBetween, children: [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  Pill('Total pago ${formatMoney(pago)}', bg: AppColors.successSoft, fg: AppColors.success),
                  Pill('Em aberto ${formatMoney(aberto)}',
                      bg: aberto > 0 ? AppColors.dangerSoft : AppColors.neutralSoft,
                      fg: aberto > 0 ? AppColors.danger : AppColors.muted),
                ]),
                FilledButton.icon(onPressed: _nova, icon: const Icon(Icons.add), label: const Text('Nova cobrança')),
              ]),
              const SizedBox(height: 14),
              if (list.isEmpty)
                const SectionCard(
                    child: EmptyState(
                        icon: Icons.receipt_long_outlined,
                        message: 'Nenhum lançamento ainda. As mensalidades são geradas na tela Pagamentos.'))
              else
                SectionCard(
                  padding: EdgeInsets.zero,
                  child: Column(children: [
                    for (var i = 0; i < list.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      PagamentoTile(p: list[i], onChanged: _reload, mostrarAluno: false, isAdmin: widget.isAdmin),
                    ],
                  ]),
                ),
            ]),
          ),
        ]);
      },
    );
  }
}

class _HistoricoTab extends StatefulWidget {
  const _HistoricoTab({super.key, required this.aluno});
  final Aluno aluno;

  @override
  State<_HistoricoTab> createState() => _HistoricoTabState();
}

class _HistoricoTabState extends State<_HistoricoTab> {
  late Future<List<AlunoEvento>> _future = const AlunosRepository().eventos(widget.aluno.id!);

  IconData _icon(String tipo) => switch (tipo) {
        'pagamento' => Icons.payments_outlined,
        'status' => Icons.toggle_on_outlined,
        'plano' => Icons.card_membership_outlined,
        _ => Icons.edit_note_outlined,
      };

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<AlunoEvento>>(
      future: _future,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
        if (snap.hasError) {
          return ErrorView(
              error: snap.error!,
              onRetry: () => setState(() => _future = const AlunosRepository().eventos(widget.aluno.id!)));
        }
        final evs = snap.data!;
        return ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 40), children: [
          ContentWidth(
            maxWidth: 860,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SectionCard(
                title: 'Observações',
                icon: Icons.sticky_note_2_outlined,
                child: InfoField('Observações gerais (edite pelo botão Editar)', widget.aluno.observacoes),
              ),
              const SizedBox(height: 14),
              SectionCard(
                title: 'Linha do tempo',
                icon: Icons.history,
                child: evs.isEmpty
                    ? const Text('Sem registros.', style: TextStyle(color: AppColors.muted))
                    : Column(children: [
                        for (final e in evs)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(10)),
                                child: Icon(_icon(e.tipo), size: 18, color: AppColors.primary),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(e.titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
                                  if (e.descricao != null) Text(e.descricao!),
                                  Text('${formatDateTime(e.quando)}${e.autor == null ? '' : ' · ${e.autor}'}',
                                      style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                                ]),
                              ),
                            ]),
                          ),
                      ]),
              ),
            ]),
          ),
        ]);
      },
    );
  }
}

class _EmBreve extends StatelessWidget {
  const _EmBreve(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(20), children: [
        ContentWidth(
          maxWidth: 700,
          child: SectionCard(child: EmptyState(icon: Icons.construction_outlined, message: texto)),
        ),
      ]);
}
