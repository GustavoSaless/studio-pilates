-- =====================================================================
-- Studio de Pilates — Fase 1
-- Equipe com perfis (administrador, instrutor, recepção), alunos,
-- planos, pagamentos, linha do tempo do aluno e auditoria.
--
-- Regras gerais:
--   * Só a equipe ativa (profiles.active e com perfil definido) acessa dados.
--   * O primeiro usuário criado vira administrador; os demais entram sem
--     perfil e o administrador define o perfil em Configurações > Usuários.
--   * Instrutor vê alunos (cadastro e saúde), mas não vê o financeiro.
--   * Recepção cadastra alunos e cuida de pagamentos.
--   * Excluir aluno ou pagamento: só administrador. Tudo fica na auditoria.
-- =====================================================================

create extension if not exists unaccent with schema extensions;
create extension if not exists pg_trgm  with schema extensions;

create or replace function public.f_unaccent(text)
returns text language sql immutable parallel safe strict
set search_path = ''
as $$ select extensions.unaccent('extensions.unaccent'::regdictionary, $1) $$;

-- ---------------------------------------------------------------------
-- EQUIPE
-- ---------------------------------------------------------------------
create type public.staff_role as enum ('admin', 'instrutor', 'recepcao');

create table public.profiles (
  id           uuid primary key references auth.users(id) on delete cascade,
  display_name text not null check (length(trim(display_name)) > 0),
  email        text,
  role         public.staff_role,
  active       boolean not null default true,
  created_at   timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer
set search_path = ''
as $$
declare
  v_first boolean;
begin
  select not exists (select 1 from public.profiles where role = 'admin') into v_first;
  insert into public.profiles (id, display_name, email, role)
  values (
    new.id,
    coalesce(nullif(trim(new.raw_user_meta_data->>'display_name'), ''), split_part(new.email, '@', 1)),
    new.email,
    case when v_first then 'admin'::public.staff_role else null end
  )
  on conflict (id) do nothing;
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

create or replace function public.my_role()
returns public.staff_role language sql stable security definer
set search_path = ''
as $$ select role from public.profiles where id = auth.uid() and active $$;

create or replace function public.is_staff()
returns boolean language sql stable security definer
set search_path = ''
as $$ select public.my_role() is not null $$;

create or replace function public.is_admin()
returns boolean language sql stable security definer
set search_path = ''
as $$ select public.my_role() = 'admin' $$;

-- administrador ou recepção (cadastro e financeiro)
create or replace function public.is_office()
returns boolean language sql stable security definer
set search_path = ''
as $$ select public.my_role() in ('admin', 'recepcao') $$;

create or replace function public.current_staff_name()
returns text language sql stable security definer
set search_path = ''
as $$ select display_name from public.profiles where id = auth.uid() $$;

-- Ninguém muda o próprio perfil; só o administrador muda perfis, e
-- nunca deixa o estúdio sem administrador ativo.
create or replace function public.profiles_guard()
returns trigger language plpgsql
set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' and auth.uid() is not null then
    if (new.role is distinct from old.role or new.active is distinct from old.active) then
      if not public.is_admin() then
        raise exception 'Só o administrador muda perfis de acesso' using errcode = '42501';
      end if;
      if new.id = auth.uid() then
        raise exception 'Você não pode mudar o seu próprio perfil' using errcode = 'P0001';
      end if;
    end if;
    if new.id <> old.id or new.email is distinct from old.email then
      raise exception 'Campo não pode ser alterado' using errcode = 'P0001';
    end if;
  end if;
  return new;
end $$;

create trigger profiles_guard before update on public.profiles
  for each row execute function public.profiles_guard();

-- ---------------------------------------------------------------------
-- PLANOS
-- ---------------------------------------------------------------------
create table public.planos (
  id                 uuid primary key default gen_random_uuid(),
  nome               text not null check (length(trim(nome)) >= 2),
  tipo               text not null default 'mensal' check (tipo in ('mensal', 'semestral', 'familiar', 'outro')),
  valor              numeric(10,2) not null check (valor >= 0),
  periodicidade_meses int not null default 1 check (periodicidade_meses between 1 and 12),
  aulas_por_semana   int not null default 2 check (aulas_por_semana between 1 and 7),
  descricao          text,
  ativo              boolean not null default true,
  created_at         timestamptz not null default now()
);
create unique index planos_nome_unq on public.planos (lower(public.f_unaccent(nome)));

-- ---------------------------------------------------------------------
-- ALUNOS
-- ---------------------------------------------------------------------
create type public.aluno_status as enum ('ativo', 'pausado', 'inativo');

create table public.alunos (
  id              uuid primary key default gen_random_uuid(),
  nome            text not null check (length(trim(nome)) >= 3),
  nascimento      date check (nascimento is null or nascimento between '1900-01-01' and current_date),
  cpf             text unique check (cpf is null or cpf ~ '^\d{11}$'),
  telefone        text check (telefone is null or telefone ~ '^\d{10,11}$'),
  whatsapp        text check (whatsapp is null or whatsapp ~ '^\d{10,11}$'),
  email           text check (email is null or email ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$'),
  endereco        text,
  emergencia_nome text,
  emergencia_tel  text check (emergencia_tel is null or emergencia_tel ~ '^\d{10,11}$'),
  profissao       text,
  saude           text,          -- queixas, cirurgias, restrições, liberação médica
  objetivos       text,
  data_inicio     date not null default current_date,
  plano_id        uuid references public.planos(id) on delete restrict,
  valor_plano     numeric(10,2) check (valor_plano is null or valor_plano >= 0),
  dia_vencimento  int check (dia_vencimento is null or dia_vencimento between 1 and 31),
  dias_horarios   text,          -- ex.: "ter e qui 08:00" (a agenda da fase 2 formaliza)
  observacoes     text,
  status          public.aluno_status not null default 'ativo',
  created_at      timestamptz not null default now(),
  created_by      uuid default auth.uid(),
  updated_at      timestamptz not null default now(),
  busca           text generated always as (lower(public.f_unaccent(nome))) stored
);
create index alunos_busca_trgm on public.alunos using gin (busca extensions.gin_trgm_ops);
create index alunos_telefone_idx on public.alunos (telefone);
create index alunos_whatsapp_idx on public.alunos (whatsapp);
create index alunos_status_idx on public.alunos (status);

create or replace function public.touch_updated_at()
returns trigger language plpgsql set search_path = ''
as $$ begin new.updated_at := now(); return new; end $$;

create trigger alunos_touch before update on public.alunos
  for each row execute function public.touch_updated_at();

-- ---------------------------------------------------------------------
-- LINHA DO TEMPO DO ALUNO
-- ---------------------------------------------------------------------
create table public.aluno_eventos (
  id          bigint generated always as identity primary key,
  aluno_id    uuid not null references public.alunos(id) on delete cascade,
  ocorrido_em timestamptz not null default now(),
  tipo        text not null,
  titulo      text not null,
  descricao   text,
  autor_id    uuid,
  autor_nome  text
);
create index aluno_eventos_idx on public.aluno_eventos (aluno_id, ocorrido_em desc);

create or replace function public.add_evento(p_aluno uuid, p_tipo text, p_titulo text, p_desc text)
returns void language sql security definer set search_path = ''
as $$
  insert into public.aluno_eventos (aluno_id, tipo, titulo, descricao, autor_id, autor_nome)
  values (p_aluno, p_tipo, p_titulo, p_desc, auth.uid(), public.current_staff_name());
$$;
revoke execute on function public.add_evento(uuid, text, text, text) from public, anon, authenticated;

create or replace function public.alunos_eventos_trg()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'INSERT' then
    perform public.add_evento(new.id, 'cadastro', 'Aluno cadastrado', null);
  elsif new.status is distinct from old.status then
    perform public.add_evento(new.id, 'status', 'Status alterado para ' || new.status::text, null);
  elsif new.plano_id is distinct from old.plano_id or new.valor_plano is distinct from old.valor_plano then
    perform public.add_evento(new.id, 'plano', 'Plano ou valor alterado',
      coalesce((select nome from public.planos where id = new.plano_id), 'Sem plano') ||
      coalesce(' · ' || public.fmt_brl(new.valor_plano), ''));
  else
    perform public.add_evento(new.id, 'cadastro', 'Cadastro atualizado', null);
  end if;
  return new;
end $$;

-- ---------------------------------------------------------------------
-- PAGAMENTOS
-- ---------------------------------------------------------------------
create type public.forma_pagamento as enum
  ('pix', 'dinheiro', 'cartao_credito', 'cartao_debito', 'transferencia', 'boleto', 'outro');

create table public.pagamentos (
  id             uuid primary key default gen_random_uuid(),
  aluno_id       uuid not null references public.alunos(id) on delete restrict,
  plano_id       uuid references public.planos(id) on delete set null,
  descricao      text not null default 'Mensalidade',
  referencia     date not null,                    -- 1º dia do mês de referência
  vencimento     date not null,
  valor_previsto numeric(10,2) not null check (valor_previsto >= 0),
  valor_pago     numeric(10,2) check (valor_pago is null or valor_pago >= 0),
  pago_em        date,
  forma          public.forma_pagamento,
  cancelado      boolean not null default false,
  cancel_motivo  text,
  observacoes    text,
  created_at     timestamptz not null default now(),
  created_by     uuid default auth.uid(),
  updated_at     timestamptz not null default now(),
  check (referencia = date_trunc('month', referencia)::date),
  check ((pago_em is null) = (valor_pago is null)),
  check (not cancelado or (cancel_motivo is not null and length(trim(cancel_motivo)) >= 3))
);
create unique index pagamentos_mensalidade_unq on public.pagamentos (aluno_id, referencia)
  where not cancelado and descricao = 'Mensalidade';
create index pagamentos_venc_idx on public.pagamentos (vencimento);
create index pagamentos_aluno_idx on public.pagamentos (aluno_id, vencimento desc);

create trigger pagamentos_touch before update on public.pagamentos
  for each row execute function public.touch_updated_at();

create or replace function public.fmt_brl(v numeric)
returns text language sql immutable set search_path = ''
as $$
  select 'R$ ' || replace(replace(replace(to_char(v, 'FM999G999G990D00'), ',', '#'), '.', ','), '#', '.')
$$;

create or replace function public.pagamentos_eventos_trg()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  if tg_op = 'UPDATE' then
    if new.pago_em is not null and old.pago_em is null then
      perform public.add_evento(new.aluno_id, 'pagamento', 'Pagamento recebido',
        public.fmt_brl(new.valor_pago) || ' · ' || new.descricao || ' de ' || to_char(new.referencia, 'MM/YYYY'));
    elsif new.cancelado and not old.cancelado then
      perform public.add_evento(new.aluno_id, 'pagamento', 'Cobrança cancelada', new.cancel_motivo);
    end if;
  elsif new.pago_em is not null then
    perform public.add_evento(new.aluno_id, 'pagamento', 'Pagamento recebido',
      public.fmt_brl(new.valor_pago) || ' · ' || new.descricao);
  end if;
  return new;
end $$;

create trigger alunos_eventos after insert or update on public.alunos
  for each row execute function public.alunos_eventos_trg();
create trigger pagamentos_eventos after insert or update on public.pagamentos
  for each row execute function public.pagamentos_eventos_trg();

-- Status calculado: pago | pendente | atrasado | cancelado
create view public.pagamentos_v with (security_invoker = true) as
select p.*,
       a.nome as aluno_nome,
       pl.nome as plano_nome,
       case
         when p.cancelado then 'cancelado'
         when p.pago_em is not null then 'pago'
         when p.vencimento < (now() at time zone 'America/Sao_Paulo')::date then 'atrasado'
         else 'pendente'
       end as status,
       (p.vencimento - (now() at time zone 'America/Sao_Paulo')::date) as dias_para_vencer
from public.pagamentos p
join public.alunos a on a.id = p.aluno_id
left join public.planos pl on pl.id = p.plano_id;

-- Gera as mensalidades de um mês para os alunos ativos com plano.
-- Planos semestrais (ou de N meses) só geram no mês de cobrança.
create or replace function public.gerar_mensalidades(p_mes date)
returns int language plpgsql security invoker set search_path = ''
as $$
declare
  v_ref date := date_trunc('month', p_mes)::date;
  v_n int;
begin
  if not public.is_office() then
    raise exception 'Sem permissão' using errcode = '42501';
  end if;
  insert into public.pagamentos (aluno_id, plano_id, descricao, referencia, vencimento, valor_previsto)
  select a.id, a.plano_id, 'Mensalidade', v_ref,
         v_ref + (least(coalesce(a.dia_vencimento, extract(day from a.data_inicio)::int),
                        extract(day from (v_ref + interval '1 month - 1 day'))::int)::int - 1),
         coalesce(a.valor_plano, pl.valor)
  from public.alunos a
  join public.planos pl on pl.id = a.plano_id
  where a.status = 'ativo'
    and v_ref >= date_trunc('month', a.data_inicio)::date
    and ((extract(year from v_ref) - extract(year from a.data_inicio)) * 12
         + extract(month from v_ref) - extract(month from a.data_inicio))::int % pl.periodicidade_meses = 0
    and not exists (select 1 from public.pagamentos p
                    where p.aluno_id = a.id and p.referencia = v_ref
                      and not p.cancelado and p.descricao = 'Mensalidade');
  get diagnostics v_n = row_count;
  return v_n;
end $$;

-- ---------------------------------------------------------------------
-- AUDITORIA (só leitura para o administrador; imutável)
-- ---------------------------------------------------------------------
create table public.audit_log (
  id              bigint generated always as identity primary key,
  table_name      text not null,
  row_id          text not null,
  action          text not null,
  changed_at      timestamptz not null default now(),
  changed_by      uuid,
  changed_by_name text,
  old_data        jsonb,
  new_data        jsonb
);
create index audit_log_row_idx on public.audit_log (table_name, row_id, changed_at desc);

create or replace function public.audit_trg()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
  insert into public.audit_log (table_name, row_id, action, changed_by, changed_by_name, old_data, new_data)
  values (tg_table_name,
          coalesce((case when tg_op = 'DELETE' then old.id else new.id end)::text, '?'),
          lower(tg_op), auth.uid(), public.current_staff_name(),
          case when tg_op <> 'INSERT' then to_jsonb(old) end,
          case when tg_op <> 'DELETE' then to_jsonb(new) end);
  return coalesce(new, old);
end $$;

create trigger audit_alunos after insert or update or delete on public.alunos
  for each row execute function public.audit_trg();
create trigger audit_pagamentos after insert or update or delete on public.pagamentos
  for each row execute function public.audit_trg();
create trigger audit_planos after insert or update or delete on public.planos
  for each row execute function public.audit_trg();
create trigger audit_profiles after update on public.profiles
  for each row execute function public.audit_trg();

create or replace function public.forbid_change()
returns trigger language plpgsql set search_path = ''
as $$ begin raise exception 'Registro imutável' using errcode = '42501'; end $$;

create trigger audit_log_immutable before update or delete on public.audit_log
  for each row execute function public.forbid_change();

-- ---------------------------------------------------------------------
-- DASHBOARD E BUSCA
-- ---------------------------------------------------------------------
create or replace function public.dashboard()
returns jsonb language plpgsql stable security invoker set search_path = ''
as $$
declare
  v_hoje date := (now() at time zone 'America/Sao_Paulo')::date;
  v_mes  date := date_trunc('month', v_hoje)::date;
  r jsonb;
begin
  if not public.is_staff() then
    raise exception 'Sem permissão' using errcode = '42501';
  end if;

  r := jsonb_build_object(
    'total',    (select count(*) from public.alunos),
    'ativos',   (select count(*) from public.alunos where status = 'ativo'),
    'pausados', (select count(*) from public.alunos where status = 'pausado'),
    'inativos', (select count(*) from public.alunos where status = 'inativo'),
    'aniversariantes', coalesce((
      select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'dia', extract(day from nascimento)::int,
                                          'idade', extract(year from v_hoje)::int - extract(year from nascimento)::int)
                       order by extract(day from nascimento))
      from public.alunos
      where status <> 'inativo' and nascimento is not null
        and extract(month from nascimento) = extract(month from v_hoje)), '[]'::jsonb),
    'um_ano', coalesce((
      select jsonb_agg(jsonb_build_object('id', id, 'nome', nome, 'data', aniv, 'anos', anos) order by aniv)
      from (
        select id, nome,
               (data_inicio + make_interval(years => (extract(year from age(v_hoje - 1, data_inicio))::int + 1)))::date as aniv,
               extract(year from age(v_hoje - 1, data_inicio))::int + 1 as anos
        from public.alunos where status = 'ativo'
      ) x
      where aniv between v_hoje and v_hoje + 30), '[]'::jsonb),
    'planos', coalesce((
      select jsonb_agg(jsonb_build_object('nome', coalesce(pl.nome, 'Sem plano'), 'qtd', n) order by n desc)
      from (select plano_id, count(*) n from public.alunos where status = 'ativo' group by plano_id) g
      left join public.planos pl on pl.id = g.plano_id), '[]'::jsonb)
  );

  if public.is_office() then
    r := r || jsonb_build_object(
      'recebido_mes', (select coalesce(sum(valor_pago), 0) from public.pagamentos
                       where not cancelado and pago_em >= v_mes and pago_em < v_mes + interval '1 month'),
      'a_receber_mes', (select coalesce(sum(valor_previsto), 0) from public.pagamentos
                        where not cancelado and pago_em is null and referencia = v_mes),
      'atrasados', (select count(distinct aluno_id) from public.pagamentos
                    where not cancelado and pago_em is null and vencimento < v_hoje),
      'proximos', coalesce((
        select jsonb_agg(jsonb_build_object('id', p.id, 'aluno_id', p.aluno_id, 'nome', a.nome,
                                            'vencimento', p.vencimento, 'valor', p.valor_previsto) order by p.vencimento)
        from public.pagamentos p join public.alunos a on a.id = p.aluno_id
        where not p.cancelado and p.pago_em is null and p.vencimento between v_hoje and v_hoje + 7), '[]'::jsonb),
      'atrasados_lista', coalesce((
        select jsonb_agg(jsonb_build_object('id', p.id, 'aluno_id', p.aluno_id, 'nome', a.nome,
                                            'vencimento', p.vencimento, 'valor', p.valor_previsto) order by p.vencimento)
        from public.pagamentos p join public.alunos a on a.id = p.aluno_id
        where not p.cancelado and p.pago_em is null and p.vencimento < v_hoje), '[]'::jsonb),
      'faturamento', (
        select jsonb_agg(jsonb_build_object('mes', m, 'valor', coalesce(v, 0)) order by m)
        from generate_series(v_mes - interval '5 months', v_mes, interval '1 month') as m
        left join lateral (
          select sum(valor_pago) v from public.pagamentos
          where not cancelado and pago_em >= m and pago_em < m + interval '1 month') s on true)
    );
  end if;
  return r;
end $$;

create or replace function public.buscar_alunos(p_q text)
returns setof public.alunos language sql stable security invoker set search_path = ''
as $$
  select * from public.alunos
  where p_q is null or length(trim(p_q)) = 0
     or busca like '%' || lower(public.f_unaccent(trim(p_q))) || '%'
     or (length(regexp_replace(p_q, '\D', '', 'g')) >= 4 and (
           telefone like '%' || regexp_replace(p_q, '\D', '', 'g') || '%'
        or whatsapp like '%' || regexp_replace(p_q, '\D', '', 'g') || '%'))
  order by nome
  limit 200
$$;

-- ---------------------------------------------------------------------
-- RLS
-- ---------------------------------------------------------------------
alter table public.profiles      enable row level security;
alter table public.planos        enable row level security;
alter table public.alunos        enable row level security;
alter table public.aluno_eventos enable row level security;
alter table public.pagamentos    enable row level security;
alter table public.audit_log     enable row level security;

create policy profiles_select on public.profiles for select to authenticated
  using (id = auth.uid() or public.is_staff());
create policy profiles_update on public.profiles for update to authenticated
  using (public.is_admin() or id = auth.uid()) with check (public.is_admin() or id = auth.uid());

create policy planos_select on public.planos for select to authenticated using (public.is_staff());
create policy planos_insert on public.planos for insert to authenticated with check (public.is_admin());
create policy planos_update on public.planos for update to authenticated using (public.is_admin()) with check (public.is_admin());

create policy alunos_select on public.alunos for select to authenticated using (public.is_staff());
create policy alunos_insert on public.alunos for insert to authenticated with check (public.is_office());
create policy alunos_update on public.alunos for update to authenticated using (public.is_office()) with check (public.is_office());
create policy alunos_delete on public.alunos for delete to authenticated using (public.is_admin());

create policy eventos_select on public.aluno_eventos for select to authenticated
  using (public.is_office() or (public.is_staff() and tipo <> 'pagamento'));

create policy pag_select on public.pagamentos for select to authenticated using (public.is_office());
create policy pag_insert on public.pagamentos for insert to authenticated with check (public.is_office());
create policy pag_update on public.pagamentos for update to authenticated using (public.is_office()) with check (public.is_office());
create policy pag_delete on public.pagamentos for delete to authenticated using (public.is_admin());

create policy audit_select on public.audit_log for select to authenticated using (public.is_admin());

-- Grants: anon não acessa nada
revoke all on all tables in schema public from anon;
revoke execute on all functions in schema public from public, anon;
grant execute on function public.my_role(), public.is_staff(), public.is_admin(), public.is_office(),
  public.current_staff_name(), public.dashboard(), public.buscar_alunos(text),
  public.gerar_mensalidades(date), public.fmt_brl(numeric), public.f_unaccent(text) to authenticated;

-- Mantém o projeto acordado (GitHub Actions chama a cada 3 dias)
create or replace function public.keepalive() returns timestamptz language sql stable set search_path = '' as $$ select now() $$;
grant execute on function public.keepalive() to anon, authenticated;

-- Funções de trigger não ficam expostas na API
revoke execute on function public.alunos_eventos_trg(), public.audit_trg(), public.handle_new_user(),
  public.pagamentos_eventos_trg(), public.profiles_guard(), public.touch_updated_at(), public.forbid_change(),
  public.add_evento(uuid, text, text, text) from public, anon, authenticated;
