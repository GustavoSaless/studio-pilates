-- Testes de comportamento da fase 1 (rodar localmente com o shim, nunca no Supabase de produção)
\set ON_ERROR_STOP 1
grant usage on schema public to authenticated, anon;
grant select, insert, update, delete on all tables in schema public to authenticated;

insert into auth.users(id, email) values
 ('00000000-0000-0000-0000-00000000000a', 'dona@estudio.com'),
 ('00000000-0000-0000-0000-00000000000b', 'camila@estudio.com'),
 ('00000000-0000-0000-0000-00000000000c', 'recepcao@estudio.com'),
 ('00000000-0000-0000-0000-00000000000d', 'novo@estudio.com');

select display_name, role from public.profiles order by email;

-- admin define perfis
set role authenticated;
set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000a';
update public.profiles set role = 'instrutor' where email = 'camila@estudio.com';
update public.profiles set role = 'recepcao'  where email = 'recepcao@estudio.com';
do $$ begin
  update public.profiles set role = 'recepcao' where email = 'dona@estudio.com';
  raise exception 'FALHOU: admin mudou o próprio perfil';
exception when sqlstate 'P0001' then raise notice 'ok: admin não muda o próprio perfil'; end $$;

insert into public.planos (nome, tipo, valor, periodicidade_meses, aulas_por_semana) values
 ('Mensal 2x', 'mensal', 380, 1, 2), ('Semestral 2x', 'semestral', 2050, 6, 2), ('Familiar 2x', 'familiar', 340, 1, 2);

-- recepção cadastra aluno
set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000c';
insert into public.alunos (nome, nascimento, telefone, data_inicio, plano_id, dia_vencimento)
select 'Ana Souza', '1988-12-20', '19998124410', current_date - interval '1 year' + interval '10 days', id, 10 from public.planos where nome = 'Mensal 2x';
insert into public.alunos (nome, telefone, data_inicio, plano_id, dia_vencimento)
select 'Marina Costa', '19995884120', date_trunc('month', current_date)::date, id, 1 from public.planos where nome = 'Semestral 2x';
insert into public.alunos (nome, data_inicio, plano_id) select 'José Antônio', current_date, id from public.planos where nome = 'Mensal 2x';

do $$ begin
  insert into public.planos (nome, valor) values ('Avulsa', 80);
  raise exception 'FALHOU: recepção criou plano';
exception when insufficient_privilege then raise notice 'ok: recepção não cria plano'; end $$;

select 'gerou', public.gerar_mensalidades(current_date);
select 'gerou de novo (0)', public.gerar_mensalidades(current_date);
select 'mes seguinte (semestral não gera)', public.gerar_mensalidades((current_date + interval '1 month')::date);
select aluno_nome, vencimento, valor_previsto, status from public.pagamentos_v order by aluno_nome, vencimento;

update public.pagamentos set pago_em = current_date, valor_pago = valor_previsto, forma = 'pix'
 where aluno_id = (select id from public.alunos where nome = 'Ana Souza') and referencia = date_trunc('month', current_date);
do $$ begin
  update public.pagamentos set pago_em = current_date where valor_pago is null;
  raise exception 'FALHOU: pago sem valor';
exception when check_violation then raise notice 'ok: pago exige valor'; end $$;
do $$ begin
  update public.pagamentos set cancelado = true where pago_em is null;
  raise exception 'FALHOU: cancelou sem motivo';
exception when check_violation then raise notice 'ok: cancelar exige motivo'; end $$;

select 'busca acento', nome from public.buscar_alunos('jose antonio');
select 'busca fone', nome from public.buscar_alunos('8124');

do $$ begin
  delete from public.alunos where nome = 'José Antônio';
  if found then raise exception 'FALHOU: recepção excluiu aluno'; end if;
  raise notice 'ok: recepção não exclui aluno (0 linhas)';
end $$;

-- instrutor: vê alunos, não vê financeiro, não edita
set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000b';
select 'instrutor vê alunos', count(*) from public.alunos;
select 'instrutor vê pagamentos (0)', count(*) from public.pagamentos;
select 'dashboard instrutor tem financeiro?', public.dashboard() ? 'recebido_mes';
update public.alunos set observacoes = 'x';
select 'instrutor editou? (0 linhas com x)', count(*) from public.alunos where observacoes = 'x';

-- usuário sem perfil não vê nada
set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000d';
select 'sem perfil vê alunos (0)', count(*) from public.alunos;
do $$ begin perform public.dashboard(); raise exception 'FALHOU';
exception when insufficient_privilege then raise notice 'ok: sem perfil sem dashboard'; end $$;

-- admin: dashboard completo, auditoria, exclusão
set request.jwt.claim.sub = '00000000-0000-0000-0000-00000000000a';
select 'dash', jsonb_pretty(public.dashboard() - 'faturamento');
select 'auditoria linhas', count(*) from public.audit_log;
delete from public.alunos where nome = 'José Antônio' and not exists (select 1 from public.pagamentos p where p.aluno_id = alunos.id);
do $$ begin
  delete from public.alunos where nome = 'Ana Souza';
  raise exception 'FALHOU: excluiu aluno com pagamentos';
exception when foreign_key_violation then raise notice 'ok: aluno com pagamentos não é excluído'; end $$;
select 'eventos Ana', tipo, titulo from public.aluno_eventos where aluno_id = (select id from public.alunos where nome='Ana Souza') order by id;

reset role;
set role anon;
do $$ begin perform count(*) from public.alunos; raise exception 'FALHOU anon';
exception when insufficient_privilege then raise notice 'ok: anon bloqueado'; end $$;
reset role;
