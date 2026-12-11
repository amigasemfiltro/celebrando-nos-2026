-- Celebrando Nós 2026 — configuração do sorteio compartilhado
-- Execute este arquivo no SQL Editor do projeto Supabase.
-- A função serializa os sorteios e impede que uma categoria seja atribuída duas vezes.

create table if not exists public.sorteio_categorias (
  id text primary key,
  nome text not null unique,
  emoji text not null,
  sugestoes text not null
);

create table if not exists public.sorteio_participantes (
  nome_normalizado text primary key,
  nome text not null,
  categoria_id text not null unique references public.sorteio_categorias(id),
  criado_em timestamptz not null default now()
);

insert into public.sorteio_categorias (id, nome, emoji, sugestoes)
values
  ('cat1', 'Aroma', '🕯️', 'Vela aromática, home spray, sabonete perfumado'),
  ('cat2', 'Beleza', '💄', 'Gloss, máscara facial, hidratante'),
  ('cat3', 'Utilidade', '👜', 'Necessaire, organizador, copo térmico'),
  ('cat4', 'Fitness', '🏃', 'Meia esportiva, faixa elástica, toalhinha'),
  ('cat5', 'Acessórios', '💍', 'Brincos, pulseira, presilha de cabelo'),
  ('cat6', 'Decoração', '🏺', 'Vasinho, porta-joias, porta-retrato'),
  ('cat7', 'Delícias', '🍫', 'Chocolate, brownie, doces artesanais'),
  ('cat8', 'Autocuidado', '🧖', 'Máscara de dormir, escalda-pés, creme corporal'),
  ('cat9', 'Humor', '😂', 'Presentes engraçados ou personalizados'),
  ('cat10', 'Afetivo', '💌', 'Cartinha, fotografia, lembrança personalizada')
on conflict (id) do update set
  nome = excluded.nome,
  emoji = excluded.emoji,
  sugestoes = excluded.sugestoes;

alter table public.sorteio_categorias enable row level security;
alter table public.sorteio_participantes enable row level security;

revoke all on public.sorteio_categorias from anon, authenticated;
revoke all on public.sorteio_participantes from anon, authenticated;

create or replace function public.sortear_categoria(p_nome text)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  v_nome text;
  v_normalizado text;
  v_categoria_id text;
begin
  v_nome := btrim(regexp_replace(coalesce(p_nome, ''), '\s+', ' ', 'g'));
  v_normalizado := lower(v_nome);

  if v_normalizado = '' or length(v_nome) > 40 then
    return jsonb_build_object('status', 'nome_invalido');
  end if;

  -- Um único sorteio por vez: impede duas requisições simultâneas de escolher
  -- a mesma categoria livre.
  perform pg_advisory_xact_lock(20261211);

  -- Se o nome já participou, devolve sempre o mesmo resultado.
  select categoria_id into v_categoria_id
  from public.sorteio_participantes
  where nome_normalizado = v_normalizado;

  if found then
    return jsonb_build_object(
      'status', 'existente',
      'nome', (select nome from public.sorteio_participantes where nome_normalizado = v_normalizado),
      'categoria', v_categoria_id
    );
  end if;

  -- Sorteia somente entre categorias ainda não utilizadas.
  select c.id into v_categoria_id
  from public.sorteio_categorias c
  where not exists (
    select 1 from public.sorteio_participantes p
    where p.categoria_id = c.id
  )
  order by random()
  limit 1;

  if v_categoria_id is null then
    return jsonb_build_object('status', 'esgotado');
  end if;

  insert into public.sorteio_participantes (nome_normalizado, nome, categoria_id)
  values (v_normalizado, v_nome, v_categoria_id);

  return jsonb_build_object(
    'status', 'sorteado',
    'nome', v_nome,
    'categoria', v_categoria_id
  );
end;
$$;

revoke all on function public.sortear_categoria(text) from public;
grant execute on function public.sortear_categoria(text) to anon, authenticated;
