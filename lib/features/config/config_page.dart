import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';

class ConfigPage extends StatelessWidget {
  const ConfigPage({super.key, required this.profile, required this.onProfileChanged});
  final StaffProfile profile;
  final ValueChanged<StaffProfile> onProfileChanged;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.fromLTRB(24, 28, 24, 40), children: [
      ContentWidth(
        maxWidth: 980,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const PageHeader(title: 'Configurações', overline: 'Estúdio e acesso'),
          _MinhaConta(profile: profile, onProfileChanged: onProfileChanged),
          if (profile.isAdmin) ...[
            const SizedBox(height: 16),
            const _Planos(),
            const SizedBox(height: 16),
            _Usuarios(meuId: profile.id),
          ] else ...[
            const SizedBox(height: 16),
            const _PlanosLeitura(),
          ],
        ]),
      ),
    ]);
  }
}

class _MinhaConta extends StatelessWidget {
  const _MinhaConta({required this.profile, required this.onProfileChanged});
  final StaffProfile profile;
  final ValueChanged<StaffProfile> onProfileChanged;

  Future<void> _nome(BuildContext context) async {
    final ctrl = TextEditingController(text: profile.displayName);
    final nome = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Seu nome no sistema'),
        content: SizedBox(
          width: 380,
          child: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nome', helperText: 'Aparece no histórico de alterações'),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text.trim()), child: const Text('Salvar')),
        ],
      ),
    );
    ctrl.dispose();
    if (nome == null || nome.isEmpty || !context.mounted) return;
    try {
      await const AuthRepository().updateDisplayName(nome);
      onProfileChanged(StaffProfile(
          id: profile.id, displayName: nome, email: profile.email, role: profile.role, active: profile.active));
      if (context.mounted) showSnack(context, 'Nome atualizado.');
    } catch (e) {
      if (context.mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  Future<void> _senha(BuildContext context) async {
    final a = TextEditingController();
    final b = TextEditingController();
    String? erro;
    final nova = await showDialog<String>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          title: const Text('Trocar senha'),
          content: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: a, obscureText: true, decoration: const InputDecoration(labelText: 'Nova senha')),
              const SizedBox(height: 12),
              TextField(controller: b, obscureText: true, decoration: const InputDecoration(labelText: 'Repita a nova senha')),
              if (erro != null) ...[
                const SizedBox(height: 10),
                Text(erro!, style: const TextStyle(color: AppColors.danger)),
              ],
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (a.text.length < 8) {
                  set(() => erro = 'Use pelo menos 8 caracteres.');
                  return;
                }
                if (a.text != b.text) {
                  set(() => erro = 'As senhas não conferem.');
                  return;
                }
                Navigator.pop(c, a.text);
              },
              child: const Text('Salvar'),
            ),
          ],
        ),
      ),
    );
    a.dispose();
    b.dispose();
    if (nova == null || !context.mounted) return;
    try {
      await const AuthRepository().changePassword(nova);
      if (context.mounted) showSnack(context, 'Senha alterada.');
    } catch (e) {
      if (context.mounted) showSnack(context, friendlyError(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Minha conta',
      icon: Icons.account_circle_outlined,
      child: Wrap(spacing: 24, runSpacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
        InfoField('Nome', profile.displayName),
        InfoField('E-mail', profile.email),
        InfoField('Perfil', profile.role?.label),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(onPressed: () => _nome(context), icon: const Icon(Icons.badge_outlined), label: const Text('Alterar nome')),
          OutlinedButton.icon(onPressed: () => _senha(context), icon: const Icon(Icons.key_outlined), label: const Text('Trocar senha')),
        ]),
      ]),
    );
  }
}

class _PlanosLeitura extends StatelessWidget {
  const _PlanosLeitura();

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Planos do estúdio',
      icon: Icons.card_membership_outlined,
      child: FutureBuilder<List<Plano>>(
        future: const PlanosRepository().list(somenteAtivos: true),
        builder: (context, snap) {
          if (!snap.hasData) return const LinearProgressIndicator();
          if (snap.data!.isEmpty) return const Text('Nenhum plano cadastrado.', style: TextStyle(color: AppColors.muted));
          return Column(children: [
            for (final p in snap.data!)
              ListTile(contentPadding: EdgeInsets.zero, title: Text(p.nome), subtitle: Text(p.resumo)),
          ]);
        },
      ),
    );
  }
}

class _Planos extends StatefulWidget {
  const _Planos();

  @override
  State<_Planos> createState() => _PlanosState();
}

class _PlanosState extends State<_Planos> {
  late Future<List<Plano>> _future = const PlanosRepository().list();

  void _reload() => setState(() => _future = const PlanosRepository().list());

  Future<void> _editar([Plano? p]) async {
    final ok = await showDialog<bool>(context: context, builder: (_) => _PlanoDialog(plano: p));
    if (ok == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Planos',
      icon: Icons.card_membership_outlined,
      trailing: FilledButton.icon(onPressed: () => _editar(), icon: const Icon(Icons.add), label: const Text('Novo plano')),
      child: FutureBuilder<List<Plano>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(error: snap.error!, onRetry: _reload);
          if (!snap.hasData) return const LinearProgressIndicator();
          final planos = snap.data!;
          if (planos.isEmpty) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Text(
                'Cadastre os planos do estúdio (por exemplo: Mensal 2x por semana, Semestral, Familiar). '
                'Eles aparecem no cadastro do aluno e geram as mensalidades.',
                style: TextStyle(color: AppColors.muted),
              ),
            );
          }
          return Column(children: [
            for (final p in planos)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Row(children: [
                  Flexible(child: Text(p.nome, style: const TextStyle(fontWeight: FontWeight.w700))),
                  const SizedBox(width: 8),
                  Pill(p.tipo.label, bg: AppColors.goldSoft, fg: AppColors.gold),
                  if (!p.ativo) ...[
                    const SizedBox(width: 6),
                    const Pill('Inativo', bg: AppColors.neutralSoft, fg: AppColors.muted),
                  ],
                ]),
                subtitle: Text([p.resumo, if (p.descricao != null) p.descricao!].join('\n')),
                trailing: IconButton(tooltip: 'Editar plano', onPressed: () => _editar(p), icon: const Icon(Icons.edit_outlined)),
              ),
          ]);
        },
      ),
    );
  }
}

class _PlanoDialog extends StatefulWidget {
  const _PlanoDialog({this.plano});
  final Plano? plano;

  @override
  State<_PlanoDialog> createState() => _PlanoDialogState();
}

class _PlanoDialogState extends State<_PlanoDialog> {
  late final _nome = TextEditingController(text: widget.plano?.nome);
  late final _valor =
      TextEditingController(text: widget.plano == null ? '' : formatMoneyPlain(widget.plano!.valorCents));
  late final _desc = TextEditingController(text: widget.plano?.descricao);
  late PlanoTipo _tipo = widget.plano?.tipo ?? PlanoTipo.mensal;
  late int _periodo = widget.plano?.periodicidadeMeses ?? 1;
  late int _aulas = widget.plano?.aulasPorSemana ?? 2;
  late bool _ativo = widget.plano?.ativo ?? true;
  bool _busy = false;
  String? _erro;

  @override
  void dispose() {
    _nome.dispose();
    _valor.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _salvar() async {
    final v = parseMoney(_valor.text);
    if (_nome.text.trim().length < 2) {
      setState(() => _erro = 'Informe o nome do plano.');
      return;
    }
    if (v == null) {
      setState(() => _erro = 'Informe o valor.');
      return;
    }
    setState(() => _busy = true);
    try {
      await const PlanosRepository().save(Plano(
        id: widget.plano?.id,
        nome: _nome.text,
        tipo: _tipo,
        valorCents: v,
        periodicidadeMeses: _periodo,
        aulasPorSemana: _aulas,
        descricao: _desc.text,
        ativo: _ativo,
      ));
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
      title: Text(widget.plano == null ? 'Novo plano' : 'Editar plano'),
      content: SizedBox(
        width: 460,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            TextField(controller: _nome, decoration: const InputDecoration(labelText: 'Nome', hintText: 'Ex.: Mensal 2x por semana')),
            const SizedBox(height: 12),
            const Text('Tipo', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in PlanoTipo.values)
                ChoiceChip(
                  label: Text(t.label),
                  selected: _tipo == t,
                  onSelected: (_) => setState(() {
                    _tipo = t;
                    if (t == PlanoTipo.semestral) _periodo = 6;
                    if (t == PlanoTipo.mensal || t == PlanoTipo.familiar) _periodo = 1;
                  }),
                ),
            ]),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(
                child: TextField(
                  controller: _valor,
                  keyboardType: TextInputType.number,
                  inputFormatters: [MoneyInputFormatter()],
                  decoration: InputDecoration(labelText: _periodo == 1 ? 'Valor por mês (R\$)' : 'Valor do período (R\$)'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: _aulas,
                  decoration: const InputDecoration(labelText: 'Aulas por semana'),
                  items: [for (var i = 1; i <= 7; i++) DropdownMenuItem(value: i, child: Text('${i}x'))],
                  onChanged: (v) => setState(() => _aulas = v ?? _aulas),
                ),
              ),
            ]),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              key: ValueKey(_periodo),
              initialValue: _periodo,
              decoration: const InputDecoration(labelText: 'Frequência de pagamento'),
              items: const [
                DropdownMenuItem(value: 1, child: Text('Todo mês')),
                DropdownMenuItem(value: 2, child: Text('A cada 2 meses')),
                DropdownMenuItem(value: 3, child: Text('A cada 3 meses (trimestral)')),
                DropdownMenuItem(value: 6, child: Text('A cada 6 meses (semestral)')),
                DropdownMenuItem(value: 12, child: Text('Uma vez por ano')),
              ],
              onChanged: (v) => setState(() => _periodo = v ?? _periodo),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _desc,
              maxLines: 2,
              inputFormatters: [LengthLimitingTextInputFormatter(300)],
              decoration: const InputDecoration(labelText: 'Descrição e observações'),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _ativo,
              onChanged: (v) => setState(() => _ativo = v),
              title: const Text('Plano ativo'),
              subtitle: const Text('Planos inativos não aparecem para novos alunos'),
            ),
            if (_erro != null) Text(_erro!, style: const TextStyle(color: AppColors.danger)),
          ]),
        ),
      ),
      actions: [
        TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: _busy ? null : _salvar, child: const Text('Salvar')),
      ],
    );
  }
}

class _Usuarios extends StatefulWidget {
  const _Usuarios({required this.meuId});
  final String meuId;

  @override
  State<_Usuarios> createState() => _UsuariosState();
}

class _UsuariosState extends State<_Usuarios> {
  late Future<List<StaffProfile>> _future = const UsuariosRepository().list();

  void _reload() => setState(() => _future = const UsuariosRepository().list());

  Future<void> _mudar(StaffProfile u, {StaffRole? role, bool clear = false, bool? active}) async {
    try {
      await const UsuariosRepository().update(u.id, role: role, clearRole: clear, active: active);
      if (mounted) showSnack(context, 'Acesso de ${u.displayName} atualizado.');
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    }
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Usuários e permissões',
      icon: Icons.admin_panel_settings_outlined,
      child: FutureBuilder<List<StaffProfile>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) return ErrorView(error: snap.error!, onRetry: _reload);
          if (!snap.hasData) return const LinearProgressIndicator();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text(
              'Administrador: acesso completo. Instrutor: alunos e evolução, sem financeiro. '
              'Recepção: cadastros e pagamentos. Logins novos entram sem perfil até você liberar aqui.',
              style: TextStyle(color: AppColors.muted, fontSize: 13),
            ),
            const SizedBox(height: 8),
            for (final u in snap.data!)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Wrap(spacing: 14, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  SizedBox(
                    width: 280,
                    child: Row(children: [
                      InitialsAvatar(u.displayName, radius: 18),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(u.displayName + (u.id == widget.meuId ? ' (você)' : ''),
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          Text(u.email ?? '', style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                        ]),
                      ),
                    ]),
                  ),
                  if (u.id == widget.meuId)
                    Pill(u.role?.label ?? '', bg: AppColors.primarySoft, fg: AppColors.primary)
                  else ...[
                    SizedBox(
                      width: 200,
                      child: DropdownButtonFormField<StaffRole?>(
                        initialValue: u.role,
                        isDense: true,
                        decoration: const InputDecoration(labelText: 'Perfil', isDense: true),
                        items: [
                          const DropdownMenuItem<StaffRole?>(value: null, child: Text('Sem acesso')),
                          for (final r in StaffRole.values) DropdownMenuItem<StaffRole?>(value: r, child: Text(r.label)),
                        ],
                        onChanged: (r) => _mudar(u, role: r, clear: r == null),
                      ),
                    ),
                    Row(mainAxisSize: MainAxisSize.min, children: [
                      Switch(value: u.active, onChanged: (v) => _mudar(u, active: v)),
                      Text(u.active ? 'Ativo' : 'Bloqueado'),
                    ]),
                  ],
                ]),
              ),
          ]);
        },
      ),
    );
  }
}
