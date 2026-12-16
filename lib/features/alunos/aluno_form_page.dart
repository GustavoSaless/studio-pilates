import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/formatters.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/ui.dart';
import '../../data/models.dart';
import '../../data/repositories.dart';

/// Cadastro e edição do aluno. Retorna o id salvo.
class AlunoFormPage extends StatefulWidget {
  const AlunoFormPage({super.key, this.aluno});
  final Aluno? aluno;

  @override
  State<AlunoFormPage> createState() => _AlunoFormPageState();
}

class _AlunoFormPageState extends State<AlunoFormPage> {
  final _form = GlobalKey<FormState>();
  late final Aluno? a = widget.aluno;

  late final _nome = TextEditingController(text: a?.nome);
  late final _nasc = TextEditingController(text: a?.nascimento == null ? '' : formatDate(a!.nascimento));
  late final _cpf = TextEditingController(text: formatCpf(a?.cpf));
  late final _profissao = TextEditingController(text: a?.profissao);
  late final _tel = TextEditingController(text: formatPhone(a?.telefone));
  late final _whats = TextEditingController(text: formatPhone(a?.whatsapp));
  late final _email = TextEditingController(text: a?.email);
  late final _end = TextEditingController(text: a?.endereco);
  late final _emNome = TextEditingController(text: a?.emergenciaNome);
  late final _emTel = TextEditingController(text: formatPhone(a?.emergenciaTel));
  late final _saude = TextEditingController(text: a?.saude);
  late final _objetivos = TextEditingController(text: a?.objetivos);
  late final _inicio = TextEditingController(text: formatDate(a?.dataInicio ?? DateTime.now()));
  late final _valor = TextEditingController(
      text: a?.valorPlanoCents == null ? '' : formatMoneyPlain(a!.valorPlanoCents!));
  late final _diaVenc = TextEditingController(text: a?.diaVencimento?.toString() ?? '');
  late final _horarios = TextEditingController(text: a?.diasHorarios);
  late final _obs = TextEditingController(text: a?.observacoes);
  late String? _planoId = a?.planoId;
  late AlunoStatus _status = a?.status ?? AlunoStatus.ativo;
  List<Plano> _planos = [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    const PlanosRepository().list().then((p) {
      if (mounted) setState(() => _planos = p.where((x) => x.ativo || x.id == _planoId).toList());
    });
  }

  @override
  void dispose() {
    for (final c in [_nome, _nasc, _cpf, _profissao, _tel, _whats, _email, _end, _emNome, _emTel, _saude, _objetivos,
      _inicio, _valor, _diaVenc, _horarios, _obs]) {
      c.dispose();
    }
    super.dispose();
  }

  String? _dataOpcional(String? v) {
    if (v == null || v.trim().isEmpty) return null;
    final d = parseBrDate(v);
    if (d == null) return 'Use dd/mm/aaaa';
    if (d.isAfter(DateTime.now())) return 'Data no futuro';
    return null;
  }

  String? _foneOpcional(String? v) {
    final d = digitsOnly(v);
    if (d.isEmpty) return null;
    return (d.length == 10 || d.length == 11) ? null : 'Telefone com DDD';
  }

  Future<void> _salvar() async {
    if (!_form.currentState!.validate()) {
      showSnack(context, 'Confira os campos destacados.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final aluno = Aluno(
        id: a?.id,
        nome: _nome.text,
        nascimento: parseBrDate(_nasc.text),
        cpf: _cpf.text,
        telefone: _tel.text,
        whatsapp: _whats.text,
        email: _email.text,
        endereco: _end.text,
        emergenciaNome: _emNome.text,
        emergenciaTel: _emTel.text,
        profissao: _profissao.text,
        saude: _saude.text,
        objetivos: _objetivos.text,
        dataInicio: parseBrDate(_inicio.text) ?? DateTime.now(),
        planoId: _planoId,
        valorPlanoCents: parseMoney(_valor.text),
        diaVencimento: int.tryParse(_diaVenc.text.trim()),
        diasHorarios: _horarios.text,
        observacoes: _obs.text,
        status: _status,
      );
      final id = await const AlunosRepository().save(aluno);
      if (!mounted) return;
      showSnack(context, a == null ? 'Aluno cadastrado.' : 'Cadastro atualizado.');
      Navigator.of(context).pop(id);
    } catch (e) {
      if (mounted) showSnack(context, friendlyError(e), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _campo(TextEditingController c, String label,
      {String? hint,
      int maxLines = 1,
      TextInputType? keyboard,
      List<TextInputFormatter>? fmt,
      String? Function(String?)? validator,
      double width = 300}) {
    return SizedBox(
      width: width,
      child: TextFormField(
        controller: c,
        maxLines: maxLines,
        minLines: maxLines > 1 ? 2 : 1,
        keyboardType: keyboard,
        inputFormatters: fmt,
        validator: validator,
        decoration: InputDecoration(labelText: label, hintText: hint, alignLabelWithHint: maxLines > 1),
      ),
    );
  }

  Widget _secao(String titulo, IconData icon, List<Widget> campos) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: SectionCard(
          title: titulo,
          icon: icon,
          child: LayoutBuilder(builder: (context, c) {
            return Wrap(spacing: 14, runSpacing: 14, children: [
              for (final w in campos)
                if (w is SizedBox && w.width != null && w.width! > c.maxWidth)
                  SizedBox(width: c.maxWidth, child: w.child)
                else
                  w,
            ]);
          }),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final plano = _planos.where((p) => p.id == _planoId).firstOrNull;
    return Scaffold(
      appBar: AppBar(title: Text(a == null ? 'Novo aluno' : 'Editar cadastro', style: heading(18))),
      body: Form(
        key: _form,
        child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 100), children: [
          ContentWidth(
            maxWidth: 960,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _secao('Dados pessoais', Icons.person_outline, [
                _campo(_nome, 'Nome completo *',
                    width: 460,
                    validator: (v) => (v == null || v.trim().length < 3) ? 'Informe o nome completo' : null),
                _campo(_nasc, 'Data de nascimento',
                    hint: 'dd/mm/aaaa', keyboard: TextInputType.number, fmt: [dateInputFormatter], validator: _dataOpcional, width: 200),
                _campo(_cpf, 'CPF',
                    keyboard: TextInputType.number,
                    fmt: [cpfInputFormatter],
                    width: 220,
                    validator: (v) => digitsOnly(v).isEmpty || isValidCpf(v!) ? null : 'CPF inválido'),
                _campo(_profissao, 'Profissão', width: 260),
              ]),
              _secao('Contato', Icons.phone_outlined, [
                _campo(_tel, 'Telefone',
                    keyboard: TextInputType.phone, fmt: [PhoneInputFormatter()], validator: _foneOpcional, width: 220),
                _campo(_whats, 'WhatsApp',
                    keyboard: TextInputType.phone, fmt: [PhoneInputFormatter()], validator: _foneOpcional, width: 220),
                _campo(_email, 'E-mail',
                    keyboard: TextInputType.emailAddress,
                    width: 340,
                    validator: (v) => (v == null || v.trim().isEmpty || isValidEmail(v)) ? null : 'E-mail inválido'),
                _campo(_end, 'Endereço', hint: 'Rua, número, bairro, cidade', width: 560),
                _campo(_emNome, 'Contato de emergência (nome)', width: 300),
                _campo(_emTel, 'Telefone de emergência',
                    keyboard: TextInputType.phone, fmt: [PhoneInputFormatter()], validator: _foneOpcional, width: 220),
              ]),
              _secao('Saúde e objetivos', Icons.favorite_border, [
                _campo(_saude, 'Saúde e restrições',
                    hint: 'Queixas, dores, cirurgias, lesões, gestação, liberação médica…', maxLines: 4, width: 900),
                _campo(_objetivos, 'Objetivos do aluno', maxLines: 2, width: 900),
              ]),
              _secao('Plano e horários', Icons.card_membership_outlined, [
                SizedBox(
                  width: 320,
                  child: DropdownButtonFormField<String?>(
                    initialValue: _planoId,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Plano contratado'),
                    items: [
                      const DropdownMenuItem<String?>(value: null, child: Text('Sem plano')),
                      for (final p in _planos) DropdownMenuItem<String?>(value: p.id, child: Text(p.nome)),
                    ],
                    onChanged: (v) => setState(() {
                      _planoId = v;
                      final p = _planos.where((x) => x.id == v).firstOrNull;
                      if (p != null && _valor.text.isEmpty) _valor.text = formatMoneyPlain(p.valorCents);
                    }),
                  ),
                ),
                _campo(_valor, 'Valor do aluno (R\$)',
                    hint: plano == null ? null : 'Padrão: ${formatMoneyPlain(plano.valorCents)}',
                    keyboard: TextInputType.number,
                    fmt: [MoneyInputFormatter()],
                    width: 200),
                _campo(_diaVenc, 'Dia do vencimento',
                    hint: '1 a 31',
                    keyboard: TextInputType.number,
                    fmt: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                    width: 170,
                    validator: (v) {
                      if (v == null || v.isEmpty) return null;
                      final n = int.tryParse(v);
                      return (n == null || n < 1 || n > 31) ? '1 a 31' : null;
                    }),
                _campo(_inicio, 'Data de início *',
                    hint: 'dd/mm/aaaa',
                    keyboard: TextInputType.number,
                    fmt: [dateInputFormatter],
                    width: 190,
                    validator: (v) => parseBrDate(v) == null ? 'Use dd/mm/aaaa' : null),
                _campo(_horarios, 'Dias e horários das aulas', hint: 'Ex.: terça e quinta, 08:00', width: 420),
                if (plano != null)
                  SizedBox(
                    width: 900,
                    child: Text(plano.resumo, style: const TextStyle(color: AppColors.muted, fontSize: 13)),
                  ),
              ]),
              _secao('Observações e situação', Icons.notes_outlined, [
                _campo(_obs, 'Observações gerais', maxLines: 3, width: 900),
                SizedBox(
                  width: 900,
                  child: Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    const Text('Status:', style: TextStyle(fontWeight: FontWeight.w600)),
                    for (final s in AlunoStatus.values)
                      ChoiceChip(label: Text(s.label), selected: _status == s, onSelected: (_) => setState(() => _status = s)),
                  ]),
                ),
              ]),
            ]),
          ),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: AppColors.line))),
          child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            OutlinedButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
            const SizedBox(width: 10),
            FilledButton.icon(
              onPressed: _saving ? null : _salvar,
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.check),
              label: Text(a == null ? 'Cadastrar' : 'Salvar alterações'),
            ),
          ]),
        ),
      ),
    );
  }
}
