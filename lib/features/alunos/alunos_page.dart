import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/formatters.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';
import '../shell/home_shell.dart';
import 'aluno_form_page.dart';
import 'aluno_page.dart';

(Color, Color) statusColors(AlunoStatus s) => switch (s) {
      AlunoStatus.ativo => (AppColors.successSoft, AppColors.success),
      AlunoStatus.pausado => (AppColors.goldSoft, AppColors.gold),
      AlunoStatus.inativo => (AppColors.neutralSoft, AppColors.muted),
    };

class AlunoStatusPill extends StatelessWidget {
  const AlunoStatusPill(this.status, {super.key});
  final AlunoStatus status;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = statusColors(status);
    return Pill(status.label, bg: bg, fg: fg);
  }
}

class AlunosPage extends StatefulWidget {
  const AlunosPage({super.key, this.buscaInicial});
  final String? buscaInicial;

  @override
  State<AlunosPage> createState() => _AlunosPageState();
}

class _AlunosPageState extends State<AlunosPage> {
  late final _busca = TextEditingController(
      text: widget.buscaInicial == '__novo__' ? '' : (widget.buscaInicial ?? ''));
  AlunoStatus? _status = AlunoStatus.ativo;
  List<Aluno>? _alunos;
  Map<String, Plano> _planos = {};
  Object? _erro;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    if ((widget.buscaInicial ?? '').isNotEmpty && widget.buscaInicial != '__novo__') _status = null;
    _load();
    if (widget.buscaInicial == '__novo__') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _novo());
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _busca.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final results = await Future.wait([
        const AlunosRepository().search(_busca.text, status: _status),
        const PlanosRepository().list(),
      ]);
      if (!mounted) return;
      setState(() {
        _alunos = results[0] as List<Aluno>;
        _planos = {for (final p in results[1] as List<Plano>) p.id!: p};
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = e);
    }
  }

  void _onBusca(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), _load);
  }

  Future<void> _novo() async {
    final id = await Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => const AlunoFormPage()));
    if (!mounted) return;
    await _load();
    if (id != null && mounted) {
      await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AlunoPage(alunoId: id)));
      _load();
    }
  }

  Future<void> _abrir(Aluno a) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => AlunoPage(alunoId: a.id!)));
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final podeEditar = ShellNav.of(context).profile.isOffice;
    return ListView(padding: const EdgeInsets.fromLTRB(24, 28, 24, 40), children: [
      ContentWidth(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PageHeader(title: 'Alunos', overline: 'Cadastro', actions: [
            if (podeEditar)
              FilledButton.icon(
                  onPressed: _novo, icon: const Icon(Icons.person_add_alt_1_outlined), label: const Text('Novo aluno')),
          ]),
          Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(
              width: 380,
              child: TextField(
                controller: _busca,
                autofocus: widget.buscaInicial != null && widget.buscaInicial != '__novo__',
                onChanged: _onBusca,
                decoration: InputDecoration(
                  hintText: 'Buscar por nome ou telefone',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _busca.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Limpar',
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _busca.clear();
                            _load();
                          }),
                ),
              ),
            ),
            for (final s in <AlunoStatus?>[AlunoStatus.ativo, AlunoStatus.pausado, AlunoStatus.inativo, null])
              ChoiceChip(
                label: Text(s?.label ?? 'Todos'),
                selected: _status == s,
                onSelected: (_) {
                  setState(() => _status = s);
                  _load();
                },
              ),
          ]),
          const SizedBox(height: 16),
          if (_erro != null)
            ErrorView(error: _erro!, onRetry: _load)
          else if (_alunos == null)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (_alunos!.isEmpty)
            SectionCard(
              child: EmptyState(
                icon: Icons.person_search_outlined,
                message: _busca.text.isEmpty ? 'Nenhum aluno nesta lista.' : 'Nenhum aluno encontrado para “${_busca.text}”.',
                action: podeEditar && _busca.text.isEmpty
                    ? FilledButton(onPressed: _novo, child: const Text('Cadastrar aluno'))
                    : null,
              ),
            )
          else
            SectionCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (var i = 0; i < _alunos!.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  _AlunoTile(aluno: _alunos![i], plano: _planos[_alunos![i].planoId], onTap: () => _abrir(_alunos![i])),
                ],
              ]),
            ),
          if (_alunos != null && _alunos!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('${_alunos!.length} ${_alunos!.length == 1 ? 'aluno' : 'alunos'}',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ),
        ]),
      ),
    ]);
  }
}

class _AlunoTile extends StatelessWidget {
  const _AlunoTile({required this.aluno, required this.plano, required this.onTap});
  final Aluno aluno;
  final Plano? plano;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final valor = aluno.valorPlanoCents ?? plano?.valorCents;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: LayoutBuilder(builder: (context, c) {
          final wide = c.maxWidth > 640;
          final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(aluno.nome, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 2),
            Text(
              [
                if (aluno.contato != null) formatPhone(aluno.contato),
                if (!wide && plano != null) plano!.nome,
              ].join(' · '),
              style: const TextStyle(color: AppColors.muted, fontSize: 13),
            ),
          ]);
          return Row(children: [
            InitialsAvatar(aluno.nome),
            const SizedBox(width: 12),
            Expanded(flex: 3, child: info),
            if (wide) ...[
              Expanded(
                flex: 2,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(plano?.nome ?? 'Sem plano', style: const TextStyle(fontSize: 13.5)),
                  if (valor != null)
                    Text(formatMoney(valor), style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
                ]),
              ),
              Expanded(
                flex: 2,
                child: Text(aluno.diasHorarios ?? '—',
                    style: const TextStyle(fontSize: 13), overflow: TextOverflow.ellipsis, maxLines: 2),
              ),
            ],
            AlunoStatusPill(aluno.status),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, color: AppColors.muted),
          ]);
        }),
      ),
    );
  }
}
