import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/formatters.dart';
import '../core/money.dart';
import 'models.dart';

SupabaseClient get _db => Supabase.instance.client;

class AuthRepository {
  const AuthRepository();

  Future<void> signIn(String email, String password) async {
    await _db.auth.signInWithPassword(email: email.trim(), password: password);
  }

  Future<void> signOut() => _db.auth.signOut();

  Future<StaffProfile?> currentProfile() async {
    final user = _db.auth.currentUser;
    if (user == null) return null;
    final row = await _db.from('profiles').select().eq('id', user.id).maybeSingle();
    return row == null ? null : StaffProfile.fromMap(row);
  }

  Future<void> updateDisplayName(String name) async {
    final user = _db.auth.currentUser;
    if (user == null) return;
    await _db.from('profiles').update({'display_name': name.trim()}).eq('id', user.id);
  }

  Future<void> changePassword(String newPassword) async {
    await _db.auth.updateUser(UserAttributes(password: newPassword));
  }
}

class UsuariosRepository {
  const UsuariosRepository();

  Future<List<StaffProfile>> list() async {
    final rows = await _db.from('profiles').select().order('created_at');
    return rows.map(StaffProfile.fromMap).toList();
  }

  Future<void> update(String id, {StaffRole? role, bool clearRole = false, bool? active}) async {
    final data = <String, dynamic>{};
    if (role != null || clearRole) data['role'] = role?.db;
    if (active != null) data['active'] = active;
    await _db.from('profiles').update(data).eq('id', id);
  }
}

class PlanosRepository {
  const PlanosRepository();

  Future<List<Plano>> list({bool somenteAtivos = false}) async {
    var q = _db.from('planos').select();
    if (somenteAtivos) q = q.eq('ativo', true);
    final rows = await q.order('nome');
    return rows.map(Plano.fromMap).toList();
  }

  Future<void> save(Plano p) async {
    if (p.id == null) {
      await _db.from('planos').insert(p.toMap());
    } else {
      await _db.from('planos').update(p.toMap()).eq('id', p.id!);
    }
  }
}

class AlunosRepository {
  const AlunosRepository();

  Future<List<Aluno>> search(String q, {AlunoStatus? status}) async {
    final rows = await _db.rpc('buscar_alunos', params: {'p_q': q.trim()});
    var list = (rows as List).map((r) => Aluno.fromMap(r as Map<String, dynamic>)).toList();
    if (status != null) list = list.where((a) => a.status == status).toList();
    return list;
  }

  Future<Aluno> get(String id) async {
    final row = await _db.from('alunos').select().eq('id', id).single();
    return Aluno.fromMap(row);
  }

  Future<String> save(Aluno a) async {
    if (a.id == null) {
      final row = await _db.from('alunos').insert(a.toMap()).select('id').single();
      return row['id'] as String;
    }
    await _db.from('alunos').update(a.toMap()).eq('id', a.id!);
    return a.id!;
  }

  Future<void> delete(String id) async {
    final rows = await _db.from('alunos').delete().eq('id', id).select('id');
    if (rows.isEmpty) {
      throw PostgrestException(message: 'Você não tem permissão para esta ação.', code: '42501');
    }
  }

  Future<List<AlunoEvento>> eventos(String alunoId) async {
    final rows = await _db
        .from('aluno_eventos')
        .select()
        .eq('aluno_id', alunoId)
        .order('ocorrido_em', ascending: false)
        .limit(200);
    return rows.map(AlunoEvento.fromMap).toList();
  }
}

class PagamentosRepository {
  const PagamentosRepository();

  Future<List<Pagamento>> list({DateTime? mes, String? alunoId}) async {
    var q = _db.from('pagamentos_v').select();
    if (mes != null) q = q.eq('referencia', isoDate(DateTime(mes.year, mes.month)));
    if (alunoId != null) q = q.eq('aluno_id', alunoId);
    final rows = await q.order('vencimento', ascending: alunoId == null).limit(1000);
    return rows.map(Pagamento.fromMap).toList();
  }

  Future<int> gerarMensalidades(DateTime mes) async {
    final n = await _db.rpc('gerar_mensalidades', params: {'p_mes': isoDate(DateTime(mes.year, mes.month))});
    return (n as num).toInt();
  }

  Future<void> criar({
    required String alunoId,
    String? planoId,
    required String descricao,
    required DateTime vencimento,
    required int valorCents,
    String? observacoes,
  }) async {
    await _db.from('pagamentos').insert({
      'aluno_id': alunoId,
      'plano_id': planoId,
      'descricao': descricao.trim(),
      'referencia': isoDate(DateTime(vencimento.year, vencimento.month)),
      'vencimento': isoDate(vencimento),
      'valor_previsto': centsToDb(valorCents),
      'observacoes': nullIfBlank(observacoes),
    });
  }

  Future<void> registrarPagamento(String id,
      {required int valorPagoCents, required DateTime pagoEm, required FormaPagamento forma, String? observacoes}) async {
    await _db.from('pagamentos').update({
      'valor_pago': centsToDb(valorPagoCents),
      'pago_em': isoDate(pagoEm),
      'forma': forma.db,
      'observacoes': nullIfBlank(observacoes),
    }).eq('id', id);
  }

  Future<void> editar(String id,
      {required DateTime vencimento, required int valorPrevistoCents, required String descricao, String? observacoes}) async {
    await _db.from('pagamentos').update({
      'vencimento': isoDate(vencimento),
      'referencia': isoDate(DateTime(vencimento.year, vencimento.month)),
      'valor_previsto': centsToDb(valorPrevistoCents),
      'descricao': descricao.trim(),
      'observacoes': nullIfBlank(observacoes),
    }).eq('id', id);
  }

  Future<void> desfazerPagamento(String id) async {
    await _db.from('pagamentos').update({'valor_pago': null, 'pago_em': null, 'forma': null}).eq('id', id);
  }

  Future<void> cancelar(String id, String motivo) async {
    await _db.from('pagamentos').update({'cancelado': true, 'cancel_motivo': motivo.trim()}).eq('id', id);
  }

  Future<void> excluir(String id) async {
    final rows = await _db.from('pagamentos').delete().eq('id', id).select('id');
    if (rows.isEmpty) {
      throw PostgrestException(message: 'Você não tem permissão para esta ação.', code: '42501');
    }
  }
}

class DashboardRepository {
  const DashboardRepository();

  Future<DashboardData> load() async {
    final r = await _db.rpc('dashboard');
    return DashboardData.fromMap(r as Map<String, dynamic>);
  }
}
