# Studio Pilates — sistema de gestão

Site (Flutter Web + Supabase) para administrar o estúdio: alunos, planos, pagamentos, agenda, frequência, evolução e documentos.

## Fases
- **Fase 1 (pronta):** login com perfis (administrador, instrutor, recepção), dashboard com indicadores e gráficos, central de notificações, cadastro completo de alunos com busca por nome/telefone e ficha com abas, planos (mensal, semestral, familiar, personalizado), mensalidades geradas por mês, registro de pagamento (valor, data, forma), cancelamento com motivo, filtros por mês/plano/situação, histórico e auditoria.
- **Fase 2:** agenda diária/semanal/mensal com capacidade por horário, presença/falta/falta justificada/aula cancelada, reposições.
- **Fase 3:** ficha de evolução com comparação, anexos e exames (foto/PDF), relatórios em PDF e Excel, pesquisa global, datas importantes.

## Projeto
- Supabase: `vzozdqvuuzqfhgkldire` (sa-east-1). Migração em `supabase/migrations/`.
- Site publicado pelo GitHub Pages (workflow `publicar-site.yml`).
- `manter-banco-ativo.yml` chama o banco a cada 3 dias para o plano grátis não pausar.

## Acesso
- O **primeiro login criado vira administrador**. Os outros entram sem perfil e o administrador libera em Configurações > Usuários.
- Logins são criados no painel do Supabase (Authentication > Users > Add user, com senha e "Auto Confirm").
- Nunca coloque a chave `service_role` no app ou nos workflows.

## Segurança e LGPD
- RLS em todas as tabelas; o instrutor não vê dados financeiros; anônimos não acessam nada.
- Exclusão de aluno e de lançamentos só pelo administrador, com confirmação. Toda alteração vai para `audit_log` (imutável).
