-- AS SEM FILTRO — cadastro das cinco participantes
-- Execute SOMENTE depois de convidar as cinco pessoas em Supabase Auth > Users
-- e confirmar que todas as cinco contas aparecem em auth.users.
--
-- Este script:
--   * exige que amigasemfiltro@gmail.com já esteja como admin em public.members;
--   * exige que os cinco e-mails convidados existam em auth.users;
--   * interrompe tudo se algum desses cinco já estiver como admin;
--   * cadastra/atualiza somente os nomes e mantém as cinco como 'member';
--   * não cria usuários, não envia convites, não define senhas e não altera Luciana.
--
-- Execute pelo SQL Editor do projeto correto, usando uma sessão administrativa.
-- O bloco é transacional: se uma validação falhar, nenhum dos cinco será inserido.

begin;

do $$
declare
  v_admin_id uuid;
  v_missing_emails text;
  v_admin_conflicts text;
begin
  -- Confirma que a administradora principal já está corretamente cadastrada.
  select u.id
    into v_admin_id
  from auth.users u
  join public.members m on m.id = u.id
  where lower(u.email) = lower('amigasemfiltro@gmail.com')
    and m.role = 'admin'
  limit 1;

  if v_admin_id is null then
    raise exception
      'Cadastro interrompido: amigasemfiltro@gmail.com não foi encontrada como admin em public.members.';
  end if;

  -- Confirma que todos os cinco convites já resultaram em contas Auth.
  select string_agg(v.email, ', ' order by v.email)
    into v_missing_emails
  from (
    values
      ('mikaelymadeiro@yahoo.com'),
      ('jocelly.oliv@gmail.com'),
      ('nelsianeangelo@gmail.com'),
      ('luanaksm@icloud.com'),
      ('moniquematos@live.com')
  ) as v(email)
  left join auth.users u on lower(u.email) = v.email
  where u.id is null;

  if v_missing_emails is not null then
    raise exception
      'Cadastro interrompido. Ainda não existem contas Auth para: %. Convide essas pessoas em Authentication > Users e execute novamente depois.',
      v_missing_emails;
  end if;

  -- Nunca rebaixa nem modifica silenciosamente uma conta que já esteja como admin.
  select string_agg(v.email, ', ' order by v.email)
    into v_admin_conflicts
  from (
    values
      ('mikaelymadeiro@yahoo.com'),
      ('jocelly.oliv@gmail.com'),
      ('nelsianeangelo@gmail.com'),
      ('luanaksm@icloud.com'),
      ('moniquematos@live.com')
  ) as v(email)
  join auth.users u on lower(u.email) = v.email
  join public.members m on m.id = u.id
  where m.role = 'admin';

  if v_admin_conflicts is not null then
    raise exception
      'Cadastro interrompido por segurança. Estas contas já estão como admin: %. Revise manualmente antes de continuar.',
      v_admin_conflicts;
  end if;

  -- Insere como member. Se já existir como member, apenas corrige o nome.
  -- A cláusula WHERE impede que este script atualize uma conta admin.
  insert into public.members (id, display_name, role)
  select u.id, v.display_name, 'member'
  from (
    values
      ('mikaelymadeiro@yahoo.com', 'Mika'),
      ('jocelly.oliv@gmail.com', 'Jô'),
      ('nelsianeangelo@gmail.com', 'Nelsiane'),
      ('luanaksm@icloud.com', 'Luana'),
      ('moniquematos@live.com', 'Monique')
  ) as v(email, display_name)
  join auth.users u on lower(u.email) = v.email
  on conflict (id) do update
    set display_name = excluded.display_name
    where public.members.role = 'member';
end;
$$;

commit;

-- Conferência posterior:
-- select m.display_name, u.email, m.role
-- from public.members m
-- join auth.users u on u.id = m.id
-- where lower(u.email) in (
--   'amigasemfiltro@gmail.com',
--   'mikaelymadeiro@yahoo.com',
--   'jocelly.oliv@gmail.com',
--   'nelsianeangelo@gmail.com',
--   'luanaksm@icloud.com',
--   'moniquematos@live.com'
-- )
-- order by case when m.role = 'admin' then 0 else 1 end, m.display_name;
