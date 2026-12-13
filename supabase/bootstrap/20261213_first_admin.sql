-- AS SEM FILTRO — cadastro inicial da administradora
-- Execute SOMENTE depois que o usuário amigasemfiltro@gmail.com existir em Authentication > Users.
-- Este script não cria senha nem envia convite; apenas vincula a conta já criada ao perfil admin.

do $$
declare
  v_user_id uuid;
begin
  select id into v_user_id
  from auth.users
  where lower(email) = lower('amigasemfiltro@gmail.com')
  limit 1;

  if v_user_id is null then
    raise exception 'A conta amigasemfiltro@gmail.com ainda não existe em Supabase Authentication > Users. Crie/convide a conta primeiro e execute novamente.';
  end if;

  insert into public.members (id, display_name, role)
  values (v_user_id, 'Luciana', 'admin')
  on conflict (id) do update
    set display_name = excluded.display_name,
        role = 'admin';
end;
$$;
