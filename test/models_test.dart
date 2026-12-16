import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:studio_pilates/core/money.dart';
import 'package:studio_pilates/data/models.dart';

void main() {
  setUpAll(() => initializeDateFormatting('pt_BR'));

  test('dinheiro em centavos ida e volta', () {
    expect(parseMoney('1.234,56'), 123456);
    expect(centsToDb(38000), '380.00');
    expect(centsFromDb('2050.00'), 205000);
  });

  test('perfil de acesso', () {
    final r = StaffProfile.fromMap({'id': 'x', 'display_name': 'Camila', 'role': 'recepcao', 'active': true});
    expect(r.isOffice, isTrue);
    expect(r.isAdmin, isFalse);
    final sem = StaffProfile.fromMap({'id': 'y', 'display_name': 'Novo', 'role': null, 'active': true});
    expect(sem.hasAccess, isFalse);
    final inst = StaffProfile.fromMap({'id': 'z', 'display_name': 'Bia', 'role': 'instrutor', 'active': true});
    expect(inst.isOffice, isFalse);
  });

  test('aluno para o banco guarda só dígitos', () {
    final a = Aluno(nome: ' Ana Souza ', cpf: '123.456.789-09', telefone: '(19) 99812-4410', dataInicio: DateTime(2026, 3, 10));
    final m = a.toMap();
    expect(m['nome'], 'Ana Souza');
    expect(m['cpf'], '12345678909');
    expect(m['telefone'], '19998124410');
    expect(m['data_inicio'], '2026-03-10');
    expect(m['email'], isNull);
  });

  test('pagamento lido da view', () {
    final p = Pagamento.fromMap({
      'id': 'p', 'aluno_id': 'a', 'aluno_nome': 'Ana', 'descricao': 'Mensalidade',
      'referencia': '2026-12-01', 'vencimento': '2026-12-10', 'valor_previsto': 380, 'valor_pago': null,
      'pago_em': null, 'forma': null, 'cancelado': false, 'status': 'atrasado', 'dias_para_vencer': -6,
    });
    expect(p.aberto, isTrue);
    expect(p.valorPrevistoCents, 38000);
    expect(p.status, PagStatus.atrasado);
  });

  test('dashboard lê avisos e faturamento', () {
    final d = DashboardData.fromMap({
      'total': 3, 'ativos': 2, 'pausados': 1, 'inativos': 0,
      'aniversariantes': [{'id': 'a', 'nome': 'Ana', 'dia': 20, 'idade': 38}],
      'um_ano': [{'id': 'a', 'nome': 'Ana', 'data': '2026-12-26', 'anos': 1}],
      'planos': [{'nome': 'Mensal', 'qtd': 2}],
      'recebido_mes': 380.0, 'a_receber_mes': 2430.0, 'atrasados': 1,
      'proximos': [], 'atrasados_lista': [],
      'faturamento': [{'mes': '2026-12-01T00:00:00', 'valor': 380}],
    });
    expect(d.temFinanceiro, isTrue);
    expect(d.umAno.first.numero, 1);
    expect(d.faturamento.single.valorCents, 38000);
  });
}
