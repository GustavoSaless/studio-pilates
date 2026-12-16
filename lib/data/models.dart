import '../core/formatters.dart';
import '../core/money.dart';

DateTime? _date(Object? v) => v == null ? null : DateTime.parse(v as String);

enum StaffRole {
  admin('admin', 'Administrador'),
  instrutor('instrutor', 'Instrutor'),
  recepcao('recepcao', 'Recepção');

  const StaffRole(this.db, this.label);
  final String db;
  final String label;

  static StaffRole? fromDb(Object? v) {
    for (final r in values) {
      if (r.db == v) return r;
    }
    return null;
  }
}

class StaffProfile {
  const StaffProfile({required this.id, required this.displayName, this.email, this.role, required this.active});
  final String id;
  final String displayName;
  final String? email;
  final StaffRole? role;
  final bool active;

  bool get isAdmin => active && role == StaffRole.admin;
  bool get isOffice => active && (role == StaffRole.admin || role == StaffRole.recepcao);
  bool get hasAccess => active && role != null;

  factory StaffProfile.fromMap(Map<String, dynamic> m) => StaffProfile(
        id: m['id'] as String,
        displayName: (m['display_name'] ?? '') as String,
        email: m['email'] as String?,
        role: StaffRole.fromDb(m['role']),
        active: (m['active'] ?? false) as bool,
      );
}

enum PlanoTipo {
  mensal('mensal', 'Mensal'),
  semestral('semestral', 'Semestral'),
  familiar('familiar', 'Familiar'),
  outro('outro', 'Personalizado');

  const PlanoTipo(this.db, this.label);
  final String db;
  final String label;

  static PlanoTipo fromDb(Object? v) => values.firstWhere((t) => t.db == v, orElse: () => PlanoTipo.outro);
}

class Plano {
  const Plano({
    this.id,
    required this.nome,
    required this.tipo,
    required this.valorCents,
    required this.periodicidadeMeses,
    required this.aulasPorSemana,
    this.descricao,
    this.ativo = true,
  });
  final String? id;
  final String nome;
  final PlanoTipo tipo;
  final int valorCents;
  final int periodicidadeMeses;
  final int aulasPorSemana;
  final String? descricao;
  final bool ativo;

  String get resumo {
    final per = periodicidadeMeses == 1 ? 'por mês' : 'a cada $periodicidadeMeses meses';
    return '${formatMoney(valorCents)} $per · ${aulasPorSemana}x por semana';
  }

  factory Plano.fromMap(Map<String, dynamic> m) => Plano(
        id: m['id'] as String,
        nome: m['nome'] as String,
        tipo: PlanoTipo.fromDb(m['tipo']),
        valorCents: centsFromDb(m['valor']),
        periodicidadeMeses: (m['periodicidade_meses'] as num).toInt(),
        aulasPorSemana: (m['aulas_por_semana'] as num).toInt(),
        descricao: m['descricao'] as String?,
        ativo: (m['ativo'] ?? true) as bool,
      );

  Map<String, dynamic> toMap() => {
        'nome': nome.trim(),
        'tipo': tipo.db,
        'valor': centsToDb(valorCents),
        'periodicidade_meses': periodicidadeMeses,
        'aulas_por_semana': aulasPorSemana,
        'descricao': nullIfBlank(descricao),
        'ativo': ativo,
      };
}

enum AlunoStatus {
  ativo('ativo', 'Ativo'),
  pausado('pausado', 'Pausado'),
  inativo('inativo', 'Inativo');

  const AlunoStatus(this.db, this.label);
  final String db;
  final String label;

  static AlunoStatus fromDb(Object? v) => values.firstWhere((s) => s.db == v, orElse: () => AlunoStatus.ativo);
}

class Aluno {
  const Aluno({
    this.id,
    required this.nome,
    this.nascimento,
    this.cpf,
    this.telefone,
    this.whatsapp,
    this.email,
    this.endereco,
    this.emergenciaNome,
    this.emergenciaTel,
    this.profissao,
    this.saude,
    this.objetivos,
    required this.dataInicio,
    this.planoId,
    this.valorPlanoCents,
    this.diaVencimento,
    this.diasHorarios,
    this.observacoes,
    this.status = AlunoStatus.ativo,
    this.createdAt,
    this.updatedAt,
  });

  final String? id;
  final String nome;
  final DateTime? nascimento;
  final String? cpf;
  final String? telefone;
  final String? whatsapp;
  final String? email;
  final String? endereco;
  final String? emergenciaNome;
  final String? emergenciaTel;
  final String? profissao;
  final String? saude;
  final String? objetivos;
  final DateTime dataInicio;
  final String? planoId;
  final int? valorPlanoCents;
  final int? diaVencimento;
  final String? diasHorarios;
  final String? observacoes;
  final AlunoStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  int? get idade => ageFrom(nascimento);
  String? get contato => (whatsapp ?? telefone);

  factory Aluno.fromMap(Map<String, dynamic> m) => Aluno(
        id: m['id'] as String,
        nome: m['nome'] as String,
        nascimento: _date(m['nascimento']),
        cpf: m['cpf'] as String?,
        telefone: m['telefone'] as String?,
        whatsapp: m['whatsapp'] as String?,
        email: m['email'] as String?,
        endereco: m['endereco'] as String?,
        emergenciaNome: m['emergencia_nome'] as String?,
        emergenciaTel: m['emergencia_tel'] as String?,
        profissao: m['profissao'] as String?,
        saude: m['saude'] as String?,
        objetivos: m['objetivos'] as String?,
        dataInicio: _date(m['data_inicio']) ?? DateTime.now(),
        planoId: m['plano_id'] as String?,
        valorPlanoCents: m['valor_plano'] == null ? null : centsFromDb(m['valor_plano']),
        diaVencimento: (m['dia_vencimento'] as num?)?.toInt(),
        diasHorarios: m['dias_horarios'] as String?,
        observacoes: m['observacoes'] as String?,
        status: AlunoStatus.fromDb(m['status']),
        createdAt: _date(m['created_at']),
        updatedAt: _date(m['updated_at']),
      );

  Map<String, dynamic> toMap() => {
        'nome': nome.trim(),
        'nascimento': nascimento == null ? null : isoDate(nascimento!),
        'cpf': nullIfBlank(digitsOnly(cpf)),
        'telefone': nullIfBlank(digitsOnly(telefone)),
        'whatsapp': nullIfBlank(digitsOnly(whatsapp)),
        'email': nullIfBlank(email),
        'endereco': nullIfBlank(endereco),
        'emergencia_nome': nullIfBlank(emergenciaNome),
        'emergencia_tel': nullIfBlank(digitsOnly(emergenciaTel)),
        'profissao': nullIfBlank(profissao),
        'saude': nullIfBlank(saude),
        'objetivos': nullIfBlank(objetivos),
        'data_inicio': isoDate(dataInicio),
        'plano_id': planoId,
        'valor_plano': valorPlanoCents == null ? null : centsToDb(valorPlanoCents!),
        'dia_vencimento': diaVencimento,
        'dias_horarios': nullIfBlank(diasHorarios),
        'observacoes': nullIfBlank(observacoes),
        'status': status.db,
      };
}

enum PagStatus {
  pago('pago', 'Pago'),
  pendente('pendente', 'Pendente'),
  atrasado('atrasado', 'Atrasado'),
  cancelado('cancelado', 'Cancelado');

  const PagStatus(this.db, this.label);
  final String db;
  final String label;

  static PagStatus fromDb(Object? v) => values.firstWhere((s) => s.db == v, orElse: () => PagStatus.pendente);
}

enum FormaPagamento {
  pix('pix', 'Pix'),
  dinheiro('dinheiro', 'Dinheiro'),
  cartaoCredito('cartao_credito', 'Cartão de crédito'),
  cartaoDebito('cartao_debito', 'Cartão de débito'),
  transferencia('transferencia', 'Transferência'),
  boleto('boleto', 'Boleto'),
  outro('outro', 'Outro');

  const FormaPagamento(this.db, this.label);
  final String db;
  final String label;

  static FormaPagamento? fromDb(Object? v) {
    for (final f in values) {
      if (f.db == v) return f;
    }
    return null;
  }
}

class Pagamento {
  const Pagamento({
    required this.id,
    required this.alunoId,
    required this.alunoNome,
    this.planoId,
    this.planoNome,
    required this.descricao,
    required this.referencia,
    required this.vencimento,
    required this.valorPrevistoCents,
    this.valorPagoCents,
    this.pagoEm,
    this.forma,
    required this.cancelado,
    this.cancelMotivo,
    this.observacoes,
    required this.status,
    required this.diasParaVencer,
  });

  final String id;
  final String alunoId;
  final String alunoNome;
  final String? planoId;
  final String? planoNome;
  final String descricao;
  final DateTime referencia;
  final DateTime vencimento;
  final int valorPrevistoCents;
  final int? valorPagoCents;
  final DateTime? pagoEm;
  final FormaPagamento? forma;
  final bool cancelado;
  final String? cancelMotivo;
  final String? observacoes;
  final PagStatus status;
  final int diasParaVencer;

  bool get aberto => status == PagStatus.pendente || status == PagStatus.atrasado;
  bool get venceLogo => status == PagStatus.pendente && diasParaVencer <= 5;

  factory Pagamento.fromMap(Map<String, dynamic> m) => Pagamento(
        id: m['id'] as String,
        alunoId: m['aluno_id'] as String,
        alunoNome: (m['aluno_nome'] ?? '') as String,
        planoId: m['plano_id'] as String?,
        planoNome: m['plano_nome'] as String?,
        descricao: (m['descricao'] ?? 'Mensalidade') as String,
        referencia: DateTime.parse(m['referencia'] as String),
        vencimento: DateTime.parse(m['vencimento'] as String),
        valorPrevistoCents: centsFromDb(m['valor_previsto']),
        valorPagoCents: m['valor_pago'] == null ? null : centsFromDb(m['valor_pago']),
        pagoEm: _date(m['pago_em']),
        forma: FormaPagamento.fromDb(m['forma']),
        cancelado: (m['cancelado'] ?? false) as bool,
        cancelMotivo: m['cancel_motivo'] as String?,
        observacoes: m['observacoes'] as String?,
        status: PagStatus.fromDb(m['status']),
        diasParaVencer: (m['dias_para_vencer'] as num?)?.toInt() ?? 0,
      );
}

class AlunoEvento {
  const AlunoEvento({required this.quando, required this.tipo, required this.titulo, this.descricao, this.autor});
  final DateTime quando;
  final String tipo;
  final String titulo;
  final String? descricao;
  final String? autor;

  factory AlunoEvento.fromMap(Map<String, dynamic> m) => AlunoEvento(
        quando: DateTime.parse(m['ocorrido_em'] as String),
        tipo: m['tipo'] as String,
        titulo: m['titulo'] as String,
        descricao: m['descricao'] as String?,
        autor: m['autor_nome'] as String?,
      );
}

class AvisoAluno {
  const AvisoAluno({required this.alunoId, required this.nome, this.data, this.numero, this.valorCents, this.pagamentoId});
  final String alunoId;
  final String nome;
  final DateTime? data;
  final int? numero; // idade, anos de estúdio ou dia
  final int? valorCents;
  final String? pagamentoId;
}

class SerieMes {
  const SerieMes(this.mes, this.valorCents);
  final DateTime mes;
  final int valorCents;
}

class PlanoQtd {
  const PlanoQtd(this.nome, this.qtd);
  final String nome;
  final int qtd;
}

class DashboardData {
  const DashboardData({
    required this.total,
    required this.ativos,
    required this.pausados,
    required this.inativos,
    required this.aniversariantes,
    required this.umAno,
    required this.planos,
    this.recebidoMesCents,
    this.aReceberMesCents,
    this.atrasados,
    this.proximos = const [],
    this.atrasadosLista = const [],
    this.faturamento = const [],
  });

  final int total;
  final int ativos;
  final int pausados;
  final int inativos;
  final List<AvisoAluno> aniversariantes;
  final List<AvisoAluno> umAno;
  final List<PlanoQtd> planos;
  final int? recebidoMesCents;
  final int? aReceberMesCents;
  final int? atrasados;
  final List<AvisoAluno> proximos;
  final List<AvisoAluno> atrasadosLista;
  final List<SerieMes> faturamento;

  bool get temFinanceiro => recebidoMesCents != null;

  factory DashboardData.fromMap(Map<String, dynamic> m) {
    List<Map<String, dynamic>> list(String k) =>
        ((m[k] as List?) ?? const []).cast<Map<String, dynamic>>();
    final hoje = DateTime.now();
    return DashboardData(
      total: (m['total'] as num).toInt(),
      ativos: (m['ativos'] as num).toInt(),
      pausados: (m['pausados'] as num).toInt(),
      inativos: (m['inativos'] as num).toInt(),
      aniversariantes: [
        for (final r in list('aniversariantes'))
          AvisoAluno(
            alunoId: r['id'] as String,
            nome: r['nome'] as String,
            data: DateTime(hoje.year, hoje.month, (r['dia'] as num).toInt()),
            numero: (r['idade'] as num?)?.toInt(),
          ),
      ],
      umAno: [
        for (final r in list('um_ano'))
          AvisoAluno(
            alunoId: r['id'] as String,
            nome: r['nome'] as String,
            data: DateTime.parse(r['data'] as String),
            numero: (r['anos'] as num?)?.toInt(),
          ),
      ],
      planos: [for (final r in list('planos')) PlanoQtd(r['nome'] as String, (r['qtd'] as num).toInt())],
      recebidoMesCents: m['recebido_mes'] == null ? null : centsFromDb(m['recebido_mes']),
      aReceberMesCents: m['a_receber_mes'] == null ? null : centsFromDb(m['a_receber_mes']),
      atrasados: (m['atrasados'] as num?)?.toInt(),
      proximos: [
        for (final r in list('proximos'))
          AvisoAluno(
            alunoId: r['aluno_id'] as String,
            nome: r['nome'] as String,
            data: DateTime.parse(r['vencimento'] as String),
            valorCents: centsFromDb(r['valor']),
            pagamentoId: r['id'] as String,
          ),
      ],
      atrasadosLista: [
        for (final r in list('atrasados_lista'))
          AvisoAluno(
            alunoId: r['aluno_id'] as String,
            nome: r['nome'] as String,
            data: DateTime.parse(r['vencimento'] as String),
            valorCents: centsFromDb(r['valor']),
            pagamentoId: r['id'] as String,
          ),
      ],
      faturamento: [
        for (final r in list('faturamento'))
          SerieMes(DateTime.parse(r['mes'] as String), centsFromDb(r['valor'])),
      ],
    );
  }
}
