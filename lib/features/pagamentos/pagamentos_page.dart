import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/formatters.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';
import '../shell/home_shell.dart';
import 'pagamento_widgets.dart';

class PagamentosPage extends StatefulWidget {
  const PagamentosPage({super.key});

  @override
  State<PagamentosPage> createState() => _PagamentosPageState();
}

class _PagamentosPageState extends State<PagamentosPage> {
  DateTime _mes = DateTime(DateTime.now().year, DateTime.now().month);
  PagStatus? _status;
  String? _planoId;
  final _busca = TextEditingController();
  List<Pagamento>? _lista;
  List<Plano> _planos = [];
  Object? _erro;
  bool _gerando = false;

  @override
  void initState() {
    super.initState();
    _load();
    const PlanosRepository().list().then((p) {
      if (mounted) setState(() => _planos = p);
    });
  }

  @override
  void dispose() {
    _busca.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _lista = null);
    try {
      final l = await const PagamentosRepository().list(mes: _mes);
      if (mounted) setState(() {
        _lista = l;
        _erro = null;
      });
    } catch (e) {
      if (mounted) setState(() => _erro = e);
    }
  }

  void _mudarMes(int delta) {
    setState(() => _mes = DateTime(_mes.year, _mes.month + delta));
    _load();
  }

  Future<void> _gerar() async {
    final nomeMes = DateFormat("MMMM 'de' yyyy", 'pt_BR').format(_mes);
    final ok = await confirmDialog(context,
        title: 'Gerar mensalidades',
        message: 'Lançar as mensalidades de $nomeMes para todos os alunos ativos com plano?\n\n'
            'Quem já tem a mensalidade do mês não é lançado de novo. Planos semestrais só geram no mês de cobrança.',
        confirmLabel: 'Gerar');
    if (!ok) return;
    setState(() => _gerando = true);
    try {
      final n = await const PagamentosRepository().gerarMensalidades(_mes);
      if (mounted) showSnack(context, n == 0 ? 'Nenhuma mensalidade nova para lançar.' : '$n mensalidades lançadas.');
      _load();
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _gerando = false);
    }
  }

  Future<void> _nova() async {
    final ok = await showDialog<bool>(context: context, builder: (_) => const NovaCobrancaDialog());
    if (ok == true) {
      if (mounted) showSnack(context, 'Cobrança lançada.');
      _load();
    }
  }

  List<Pagamento> get _filtrados {
    final q = _busca.text.trim().toLowerCase();
    return (_lista ?? const <Pagamento>[]).where((p) {
      if (_status != null && p.status != _status) return false;
      if (_planoId != null && p.planoId != _planoId) return false;
      if (q.isNotEmpty && !p.alunoNome.toLowerCase().contains(q)) return false;
      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ShellNav.of(context).profile.isAdmin;
    final todos = _lista ?? const <Pagamento>[];
    final validos = todos.where((p) => !p.cancelado);
    final previsto = validos.fold<int>(0, (s, p) => s + p.valorPrevistoCents);
    final recebido = validos.where((p) => p.status == PagStatus.pago).fold<int>(0, (s, p) => s + (p.valorPagoCents ?? 0));
    final aberto = validos.where((p) => p.aberto).fold<int>(0, (s, p) => s + p.valorPrevistoCents);
    final atrasado = validos.where((p) => p.status == PagStatus.atrasado).fold<int>(0, (s, p) => s + p.valorPrevistoCents);
    final nomeMes = DateFormat("MMMM 'de' yyyy", 'pt_BR').format(_mes);
    final lista = _filtrados;

    return ListView(padding: const EdgeInsets.fromLTRB(24, 28, 24, 40), children: [
      ContentWidth(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PageHeader(title: 'Pagamentos', overline: 'Financeiro', actions: [
            OutlinedButton.icon(onPressed: _nova, icon: const Icon(Icons.add), label: const Text('Nova cobrança')),
            FilledButton.icon(
              onPressed: _gerando ? null : _gerar,
              icon: const Icon(Icons.playlist_add_check),
              label: const Text('Gerar mensalidades do mês'),
            ),
          ]),
          Row(children: [
            IconButton.outlined(tooltip: 'Mês anterior', onPressed: () => _mudarMes(-1), icon: const Icon(Icons.chevron_left)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(nomeMes[0].toUpperCase() + nomeMes.substring(1),
                  textAlign: TextAlign.center, style: heading(20)),
            ),
            const SizedBox(width: 8),
            IconButton.outlined(tooltip: 'Próximo mês', onPressed: () => _mudarMes(1), icon: const Icon(Icons.chevron_right)),
          ]),
          const SizedBox(height: 16),
          ResponsiveGrid(minItemWidth: 190, children: [
            StatTile(label: 'Previsto no mês', value: formatMoney(previsto), icon: Icons.event_note_outlined),
            StatTile(label: 'Recebido', value: formatMoney(recebido), icon: Icons.check_circle_outline, color: AppColors.success),
            StatTile(label: 'Em aberto', value: formatMoney(aberto), icon: Icons.hourglass_empty, color: AppColors.warning),
            StatTile(label: 'Atrasado', value: formatMoney(atrasado), icon: Icons.error_outline, color: AppColors.danger),
          ]),
          const SizedBox(height: 16),
          Wrap(spacing: 10, runSpacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
            SizedBox(
              width: 260,
              child: TextField(
                controller: _busca,
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(hintText: 'Filtrar por aluno', prefixIcon: Icon(Icons.search), isDense: true),
              ),
            ),
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String?>(
                initialValue: _planoId,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Plano', isDense: true),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('Todos os planos')),
                  for (final p in _planos) DropdownMenuItem<String?>(value: p.id, child: Text(p.nome)),
                ],
                onChanged: (v) => setState(() => _planoId = v),
              ),
            ),
            for (final s in <PagStatus?>[null, PagStatus.pendente, PagStatus.atrasado, PagStatus.pago, PagStatus.cancelado])
              ChoiceChip(
                label: Text(s == null ? 'Todos' : (s == PagStatus.pago ? 'Pagos' : '${s.label}s')),
                selected: _status == s,
                onSelected: (_) => setState(() => _status = s),
              ),
          ]),
          const SizedBox(height: 14),
          if (_erro != null)
            ErrorView(error: _erro!, onRetry: _load)
          else if (_lista == null)
            const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator()))
          else if (lista.isEmpty)
            SectionCard(
              child: EmptyState(
                icon: Icons.receipt_long_outlined,
                message: todos.isEmpty
                    ? 'Nenhum lançamento em $nomeMes. Use “Gerar mensalidades do mês” para lançar as cobranças dos alunos ativos.'
                    : 'Nenhum lançamento com esses filtros.',
              ),
            )
          else
            SectionCard(
              padding: EdgeInsets.zero,
              child: Column(children: [
                for (var i = 0; i < lista.length; i++) ...[
                  if (i > 0) const Divider(height: 1),
                  PagamentoTile(p: lista[i], onChanged: _load, isAdmin: isAdmin),
                ],
              ]),
            ),
          if (lista.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text('${lista.length} lançamentos · toque em um para registrar, editar ou cancelar',
                  style: const TextStyle(color: AppColors.muted, fontSize: 13)),
            ),
          const SizedBox(height: 4),
          Text('Vencimentos considerados até ${formatDate(DateTime.now())}.',
              style: const TextStyle(color: AppColors.muted, fontSize: 12)),
        ]),
      ),
    ]);
  }
}
