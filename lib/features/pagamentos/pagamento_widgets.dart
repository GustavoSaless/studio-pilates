import 'package:flutter/material.dart';

import '../../core/formatters.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';

(Color, Color) pagColors(PagStatus s) => switch (s) {
      PagStatus.pago => (AppColors.successSoft, AppColors.success),
      PagStatus.pendente => (AppColors.warningSoft, AppColors.warning),
      PagStatus.atrasado => (AppColors.dangerSoft, AppColors.danger),
      PagStatus.cancelado => (AppColors.neutralSoft, AppColors.muted),
    };

class PagStatusPill extends StatelessWidget {
  const PagStatusPill(this.p, {super.key});
  final Pagamento p;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = pagColors(p.status);
    var label = p.status.label;
    if (p.status == PagStatus.pendente && p.diasParaVencer == 0) label = 'Vence hoje';
    if (p.status == PagStatus.pendente && p.diasParaVencer > 0 && p.diasParaVencer <= 5) {
      label = 'Vence em ${p.diasParaVencer} ${p.diasParaVencer == 1 ? 'dia' : 'dias'}';
    }
    return Pill(label, bg: bg, fg: fg);
  }
}

/// Linha de pagamento com ações (registrar, editar, cancelar, excluir).
class PagamentoTile extends StatelessWidget {
  const PagamentoTile({super.key, required this.p, required this.onChanged, this.mostrarAluno = true, required this.isAdmin});
  final Pagamento p;
  final VoidCallback onChanged;
  final bool mostrarAluno;
  final bool isAdmin;

  @override
  Widget build(BuildContext context) {
    final titulo = mostrarAluno ? p.alunoNome : '${p.descricao} · ${_mesAno(p.referencia)}';
    final sub = <String>[
      if (mostrarAluno) p.descricao,
      if (p.planoNome != null) p.planoNome!,
      'Vence ${formatDate(p.vencimento)}',
      if (p.pagoEm != null) 'Pago em ${formatDate(p.pagoEm)}${p.forma == null ? '' : ' (${p.forma!.label})'}',
      if (p.cancelado && p.cancelMotivo != null) 'Cancelado: ${p.cancelMotivo}',
    ].join(' · ');
    return InkWell(
      onTap: () => showPagamentoAcoes(context, p, onChanged: onChanged, isAdmin: isAdmin),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(sub, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
              if (p.observacoes != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text('OBS: ${p.observacoes}', style: const TextStyle(fontSize: 12.5, color: AppColors.ink)),
                ),
            ]),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(formatMoney(p.valorPagoCents ?? p.valorPrevistoCents),
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  decoration: p.cancelado ? TextDecoration.lineThrough : null,
                )),
            if (p.valorPagoCents != null && p.valorPagoCents != p.valorPrevistoCents)
              Text('previsto ${formatMoney(p.valorPrevistoCents)}',
                  style: const TextStyle(fontSize: 11.5, color: AppColors.muted)),
            const SizedBox(height: 4),
            PagStatusPill(p),
          ]),
        ]),
      ),
    );
  }
}

String _mesAno(DateTime d) => '${d.month.toString().padLeft(2, '0')}/${d.year}';

Future<void> showPagamentoAcoes(BuildContext context, Pagamento p,
    {required VoidCallback onChanged, required bool isAdmin}) async {
  final acao = await showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.white,
    showDragHandle: true,
    builder: (c) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          title: Text(p.alunoNome, style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text('${p.descricao} · vence ${formatDate(p.vencimento)} · ${formatMoney(p.valorPrevistoCents)}'),
        ),
        const Divider(),
        if (p.aberto)
          ListTile(
              leading: const Icon(Icons.check_circle_outline, color: AppColors.success),
              title: const Text('Registrar pagamento'),
              onTap: () => Navigator.pop(c, 'pagar')),
        if (p.status == PagStatus.pago)
          ListTile(
              leading: const Icon(Icons.undo),
              title: const Text('Desfazer pagamento'),
              subtitle: const Text('Volta a ficar em aberto'),
              onTap: () => Navigator.pop(c, 'desfazer')),
        if (!p.cancelado)
          ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Editar vencimento, valor ou observação'),
              onTap: () => Navigator.pop(c, 'editar')),
        if (p.aberto)
          ListTile(
              leading: const Icon(Icons.block, color: AppColors.warning),
              title: const Text('Cancelar cobrança'),
              onTap: () => Navigator.pop(c, 'cancelar')),
        if (isAdmin)
          ListTile(
              leading: const Icon(Icons.delete_outline, color: AppColors.danger),
              title: const Text('Excluir lançamento'),
              onTap: () => Navigator.pop(c, 'excluir')),
      ]),
    ),
  );
  if (acao == null || !context.mounted) return;
  const repo = PagamentosRepository();
  try {
    switch (acao) {
      case 'pagar':
        final ok = await showDialog<bool>(context: context, builder: (_) => _RegistrarPagamentoDialog(p: p));
        if (ok != true) return;
        if (context.mounted) showSnack(context, 'Pagamento registrado.');
      case 'desfazer':
        final ok = await confirmDialog(context,
            title: 'Desfazer pagamento',
            message: 'O pagamento de ${p.alunoNome} volta a ficar em aberto. Continuar?',
            confirmLabel: 'Desfazer');
        if (!ok) return;
        await repo.desfazerPagamento(p.id);
      case 'editar':
        final ok = await showDialog<bool>(context: context, builder: (_) => _EditarPagamentoDialog(p: p));
        if (ok != true) return;
      case 'cancelar':
        if (!context.mounted) return;
        final motivo = await pedirTexto(context,
            titulo: 'Cancelar cobrança', rotulo: 'Motivo do cancelamento', confirmar: 'Cancelar cobrança');
        if (motivo == null) return;
        await repo.cancelar(p.id, motivo);
        if (context.mounted) showSnack(context, 'Cobrança cancelada.');
      case 'excluir':
        final ok = await confirmDialog(context,
            title: 'Excluir lançamento',
            message: 'Excluir de vez este lançamento de ${p.alunoNome}? Para manter o histórico, prefira cancelar.',
            confirmLabel: 'Excluir',
            danger: true);
        if (!ok) return;
        await repo.excluir(p.id);
        if (context.mounted) showSnack(context, 'Lançamento excluído.');
    }
    onChanged();
  } catch (e) {
    if (context.mounted) showSnack(context, friendlyError(e), error: true);
  }
}

Future<String?> pedirTexto(BuildContext context,
    {required String titulo, required String rotulo, String confirmar = 'Confirmar'}) async {
  final ctrl = TextEditingController();
  final r = await showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(titulo),
      content: SizedBox(
        width: 420,
        child: TextField(controller: ctrl, autofocus: true, maxLines: 2, decoration: InputDecoration(labelText: rotulo)),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c), child: const Text('Voltar')),
        FilledButton(
            onPressed: () {
              if (ctrl.text.trim().length < 3) return;
              Navigator.pop(c, ctrl.text.trim());
            },
            child: Text(confirmar)),
      ],
    ),
  );
  ctrl.dispose();
  return r;
}

class _RegistrarPagamentoDialog extends StatefulWidget {
  const _RegistrarPagamentoDialog({required this.p});
  final Pagamento p;

  @override
  State<_RegistrarPagamentoDialog> createState() => _RegistrarPagamentoDialogState();
}

class _RegistrarPagamentoDialogState extends State<_RegistrarPagamentoDialog> {
  late final _valor = TextEditingController(text: formatMoneyPlain(widget.p.valorPrevistoCents));
  final _data = TextEditingController(text: formatDate(DateTime.now()));
  late final _obs = TextEditingController(text: widget.p.observacoes);
  FormaPagamento _forma = FormaPagamento.pix;
  bool _busy = false;
  String? _erro;

  @override
  void dispose() {
    _valor.dispose();
    _data.dispose();
    _obs.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final v = parseMoney(_valor.text);
    final d = parseBrDate(_data.text);
    if (v == null || v <= 0) { setState(() => _erro = 'Informe o valor pago.'); return; }
    if (d == null) { setState(() => _erro = 'Data no formato dd/mm/aaaa.'); return; }
    setState(() {
      _busy = true;
      _erro = null;
    });
    try {
      await const PagamentosRepository()
          .registrarPagamento(widget.p.id, valorPagoCents: v, pagoEm: d, forma: _forma, observacoes: _obs.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _erro = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Registrar pagamento'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${widget.p.alunoNome} · ${widget.p.descricao} · previsto ${formatMoney(widget.p.valorPrevistoCents)}',
                style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 16),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _valor,
                  keyboardType: TextInputType.number,
                  inputFormatters: [MoneyInputFormatter()],
                  decoration: const InputDecoration(labelText: 'Valor pago (R\$)'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _data,
                  keyboardType: TextInputType.number,
                  inputFormatters: [dateInputFormatter],
                  decoration: const InputDecoration(labelText: 'Data do pagamento'),
                ),
              ),
            ]),
            const SizedBox(height: 14),
            const Text('Forma de pagamento', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final f in FormaPagamento.values)
                ChoiceChip(label: Text(f.label), selected: _forma == f, onSelected: (_) => setState(() => _forma = f)),
            ]),
            const SizedBox(height: 14),
            TextField(controller: _obs, maxLines: 2, decoration: const InputDecoration(labelText: 'Observações')),
            if (_erro != null) ...[
              const SizedBox(height: 10),
              Text(_erro!, style: const TextStyle(color: AppColors.danger)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Voltar')),
        FilledButton(onPressed: _busy ? null : _salvar, child: const Text('Confirmar pagamento')),
      ],
    );
  }
}

class _EditarPagamentoDialog extends StatefulWidget {
  const _EditarPagamentoDialog({required this.p});
  final Pagamento p;

  @override
  State<_EditarPagamentoDialog> createState() => _EditarPagamentoDialogState();
}

class _EditarPagamentoDialogState extends State<_EditarPagamentoDialog> {
  late final _desc = TextEditingController(text: widget.p.descricao);
  late final _venc = TextEditingController(text: formatDate(widget.p.vencimento));
  late final _valor = TextEditingController(text: formatMoneyPlain(widget.p.valorPrevistoCents));
  late final _obs = TextEditingController(text: widget.p.observacoes);
  bool _busy = false;
  String? _erro;

  @override
  void dispose() {
    for (final c in [_desc, _venc, _valor, _obs]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    final v = parseMoney(_valor.text);
    final d = parseBrDate(_venc.text);
    if (_desc.text.trim().isEmpty) { setState(() => _erro = 'Informe a descrição.'); return; }
    if (v == null) { setState(() => _erro = 'Informe o valor.'); return; }
    if (d == null) { setState(() => _erro = 'Vencimento no formato dd/mm/aaaa.'); return; }
    setState(() => _busy = true);
    try {
      await const PagamentosRepository()
          .editar(widget.p.id, vencimento: d, valorPrevistoCents: v, descricao: _desc.text, observacoes: _obs.text);
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _erro = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar lançamento'),
      content: SizedBox(
        width: 440,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: _desc, decoration: const InputDecoration(labelText: 'Descrição')),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _venc,
                keyboardType: TextInputType.number,
                inputFormatters: [dateInputFormatter],
                decoration: const InputDecoration(labelText: 'Vencimento'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _valor,
                keyboardType: TextInputType.number,
                inputFormatters: [MoneyInputFormatter()],
                decoration: const InputDecoration(labelText: 'Valor previsto (R\$)'),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextField(controller: _obs, maxLines: 2, decoration: const InputDecoration(labelText: 'Observações')),
          if (_erro != null) ...[
            const SizedBox(height: 10),
            Text(_erro!, style: const TextStyle(color: AppColors.danger)),
          ],
        ]),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Voltar')),
        FilledButton(onPressed: _busy ? null : _salvar, child: const Text('Salvar')),
      ],
    );
  }
}

/// Nova cobrança avulsa ou mensalidade lançada à mão.
class NovaCobrancaDialog extends StatefulWidget {
  const NovaCobrancaDialog({super.key, this.alunoFixo});
  final Aluno? alunoFixo;

  @override
  State<NovaCobrancaDialog> createState() => _NovaCobrancaDialogState();
}

class _NovaCobrancaDialogState extends State<NovaCobrancaDialog> {
  final _desc = TextEditingController(text: 'Mensalidade');
  final _venc = TextEditingController();
  final _valor = TextEditingController();
  final _obs = TextEditingController();
  late Aluno? _aluno = widget.alunoFixo;
  List<Aluno> _alunos = [];
  Map<String, Plano> _planos = {};
  bool _busy = false;
  String? _erro;

  @override
  void initState() {
    super.initState();
    Future.wait([
      const AlunosRepository().search(''),
      const PlanosRepository().list(),
    ]).then((r) {
      if (!mounted) return;
      setState(() {
        _alunos = (r[0] as List<Aluno>).where((a) => a.status != AlunoStatus.inativo).toList();
        _planos = {for (final p in r[1] as List<Plano>) p.id!: p};
        if (_aluno != null) _preencher(_aluno!);
      });
    });
  }

  void _preencher(Aluno a) {
    final valor = a.valorPlanoCents ?? _planos[a.planoId]?.valorCents;
    if (valor != null) _valor.text = formatMoneyPlain(valor);
    final hoje = DateTime.now();
    final dia = a.diaVencimento ?? hoje.day;
    final ultimo = DateTime(hoje.year, hoje.month + 1, 0).day;
    _venc.text = formatDate(DateTime(hoje.year, hoje.month, dia > ultimo ? ultimo : dia));
  }

  @override
  void dispose() {
    for (final c in [_desc, _venc, _valor, _obs]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _salvar() async {
    final v = parseMoney(_valor.text);
    final d = parseBrDate(_venc.text);
    if (_aluno == null) { setState(() => _erro = 'Escolha o aluno.'); return; }
    if (_desc.text.trim().isEmpty) { setState(() => _erro = 'Informe a descrição.'); return; }
    if (v == null) { setState(() => _erro = 'Informe o valor.'); return; }
    if (d == null) { setState(() => _erro = 'Vencimento no formato dd/mm/aaaa.'); return; }
    setState(() => _busy = true);
    try {
      await const PagamentosRepository().criar(
        alunoId: _aluno!.id!,
        planoId: _aluno!.planoId,
        descricao: _desc.text,
        vencimento: d,
        valorCents: v,
        observacoes: _obs.text,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) setState(() => _erro = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nova cobrança'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (widget.alunoFixo == null)
              DropdownButtonFormField<String>(
                initialValue: _aluno?.id,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Aluno'),
                items: [for (final a in _alunos) DropdownMenuItem(value: a.id, child: Text(a.nome))],
                onChanged: (id) => setState(() {
                  _aluno = _alunos.firstWhere((a) => a.id == id);
                  _preencher(_aluno!);
                }),
              )
            else
              Align(
                alignment: Alignment.centerLeft,
                child: Text(widget.alunoFixo!.nome, style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: _desc,
              decoration: const InputDecoration(labelText: 'Descrição', hintText: 'Mensalidade, aula avulsa, matrícula…'),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _venc,
                  keyboardType: TextInputType.number,
                  inputFormatters: [dateInputFormatter],
                  decoration: const InputDecoration(labelText: 'Vencimento'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: _valor,
                  keyboardType: TextInputType.number,
                  inputFormatters: [MoneyInputFormatter()],
                  decoration: const InputDecoration(labelText: 'Valor (R\$)'),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextField(controller: _obs, maxLines: 2, decoration: const InputDecoration(labelText: 'Observações')),
            if (_erro != null) ...[
              const SizedBox(height: 10),
              Text(_erro!, style: const TextStyle(color: AppColors.danger)),
            ],
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Voltar')),
        FilledButton(onPressed: _busy ? null : _salvar, child: const Text('Lançar cobrança')),
      ],
    );
  }
}
