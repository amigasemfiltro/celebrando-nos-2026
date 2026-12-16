-- AS SEM FILTRO — Migração complementar 2
-- Adiciona financeiro dos encontros, mural colaborativo e lixeira lógica de fotos.
-- Não substitui a migração inicial. Execute somente DEPOIS dela.
-- A exclusão definitiva automática dos objetos no Storage exige rotina server-side
-- (Edge Function + agendamento); esta migração prepara a lixeira e a seleção dos itens vencidos.

begin;

-- ---------------------------------------------------------------------
-- 1. FINANCEIRO DOS ENCONTROS
-- ---------------------------------------------------------------------
create table if not exists public.event_expenses (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events(id) on delete cascade,
  description text not null check (length(btrim(description)) between 1 and 240),
  amount numeric(12,2) not null check (amount > 0),
  paid_by uuid not null references public.members(id),
  created_by uuid not null references public.members(id),
  notes text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.expense_shares (
  id uuid primary key default gen_random_uuid(),
  expense_id uuid not null references public.event_expenses(id) on delete cascade,
  member_id uuid not null references public.members(id) on delete cascade,
  amount_due numeric(12,2) not null check (amount_due >= 0),
  created_at timestamptz not null default now(),
  unique (expense_id, member_id)
);

create table if not exists public.expense_payments (
  id uuid primary key default gen_random_uuid(),
  share_id uuid not null references public.expense_shares(id) on delete cascade,
  member_id uuid not null references public.members(id) on delete cascade,
  amount_paid numeric(12,2) not null check (amount_paid > 0),
  paid_at timestamptz not null default now(),
  note text,
  created_at timestamptz not null default now()
);

create index if not exists event_expenses_event_idx on public.event_expenses(event_id);
create index if not exists expense_shares_member_idx on public.expense_shares(member_id);
create index if not exists expense_payments_share_idx on public.expense_payments(share_id);

alter table public.event_expenses enable row level security;
alter table public.expense_shares enable row level security;
alter table public.expense_payments enable row level security;

drop policy if exists "members read event expenses" on public.event_expenses;
create policy "members read event expenses" on public.event_expenses
for select to authenticated using (public.is_member());

drop policy if exists "members create own event expenses" on public.event_expenses;
create policy "members create own event expenses" on public.event_expenses
for insert to authenticated with check (
  public.is_member() and created_by = auth.uid() and (paid_by = auth.uid() or public.is_admin())
);

drop policy if exists "creators or admins update event expenses" on public.event_expenses;
create policy "creators or admins update event expenses" on public.event_expenses
for update to authenticated using (created_by = auth.uid() or public.is_admin())
with check (created_by = auth.uid() or public.is_admin());

drop policy if exists "creators or admins delete event expenses" on public.event_expenses;
create policy "creators or admins delete event expenses" on public.event_expenses
for delete to authenticated using (created_by = auth.uid() or public.is_admin());

drop policy if exists "members read expense shares" on public.expense_shares;
create policy "members read expense shares" on public.expense_shares
for select to authenticated using (public.is_member());

drop policy if exists "expense creators or admins manage shares" on public.expense_shares;
create policy "expense creators or admins manage shares" on public.expense_shares
for all to authenticated
using (exists (select 1 from public.event_expenses e where e.id = expense_id and (e.created_by = auth.uid() or public.is_admin())))
with check (exists (select 1 from public.event_expenses e where e.id = expense_id and (e.created_by = auth.uid() or public.is_admin())));

drop policy if exists "members read expense payments" on public.expense_payments;
create policy "members read expense payments" on public.expense_payments
for select to authenticated using (public.is_member());

drop policy if exists "members register own expense payments" on public.expense_payments;
create policy "members register own expense payments" on public.expense_payments
for insert to authenticated with check (
  public.is_member() and member_id = auth.uid()
  and exists (select 1 from public.expense_shares s where s.id = share_id and s.member_id = auth.uid())
);

drop policy if exists "owners or admins update expense payments" on public.expense_payments;
create policy "owners or admins update expense payments" on public.expense_payments
for update to authenticated
using (member_id = auth.uid() or public.is_admin())
with check (
  public.is_admin()
  or (
    member_id = auth.uid()
    and exists (
      select 1 from public.expense_shares s
      where s.id = share_id and s.member_id = auth.uid()
    )
  )
);

drop policy if exists "owners or admins delete expense payments" on public.expense_payments;
create policy "owners or admins delete expense payments" on public.expense_payments
for delete to authenticated using (member_id = auth.uid() or public.is_admin());

-- ---------------------------------------------------------------------
-- 2. MURAL DAS AMIGAS
-- ---------------------------------------------------------------------
create table if not exists public.mural_notes (
  id uuid primary key default gen_random_uuid(),
  created_by uuid not null references public.members(id),
  body text not null check (length(btrim(body)) between 1 and 3000),
  is_anonymous boolean not null default false,
  paper_color text not null default 'yellow' check (paper_color in ('yellow','pink','lime','orange','blue','lavender','white')),
  sticker text,
  pos_x numeric(7,2) not null default 0,
  pos_y numeric(7,2) not null default 0,
  rotation numeric(5,2) not null default 0 check (rotation between -15 and 15),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.mural_replies (
  id uuid primary key default gen_random_uuid(),
  note_id uuid not null references public.mural_notes(id) on delete cascade,
  created_by uuid not null references public.members(id),
  body text not null check (length(btrim(body)) between 1 and 1500),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.mural_reactions (
  id uuid primary key default gen_random_uuid(),
  note_id uuid not null references public.mural_notes(id) on delete cascade,
  member_id uuid not null references public.members(id) on delete cascade,
  reaction text not null check (reaction in ('heart','laugh','wow','hug','star','flower')),
  created_at timestamptz not null default now(),
  unique (note_id, member_id, reaction)
);

create index if not exists mural_notes_created_idx on public.mural_notes(created_at desc);
create index if not exists mural_replies_note_idx on public.mural_replies(note_id);

alter table public.mural_notes enable row level security;
alter table public.mural_replies enable row level security;
alter table public.mural_reactions enable row level security;

drop policy if exists "members read mural notes" on public.mural_notes;
create policy "members read mural notes" on public.mural_notes
for select to authenticated using (public.is_member());

drop policy if exists "members create own mural notes" on public.mural_notes;
create policy "members create own mural notes" on public.mural_notes
for insert to authenticated with check (public.is_member() and created_by = auth.uid());

drop policy if exists "owners or admins update mural notes" on public.mural_notes;
create policy "owners or admins update mural notes" on public.mural_notes
for update to authenticated using (created_by = auth.uid() or public.is_admin())
with check (created_by = auth.uid() or public.is_admin());

drop policy if exists "owners or admins delete mural notes" on public.mural_notes;
create policy "owners or admins delete mural notes" on public.mural_notes
for delete to authenticated using (created_by = auth.uid() or public.is_admin());

drop policy if exists "members read mural replies" on public.mural_replies;
create policy "members read mural replies" on public.mural_replies
for select to authenticated using (public.is_member());

drop policy if exists "members create own mural replies" on public.mural_replies;
create policy "members create own mural replies" on public.mural_replies
for insert to authenticated with check (public.is_member() and created_by = auth.uid());

drop policy if exists "owners or admins update mural replies" on public.mural_replies;
create policy "owners or admins update mural replies" on public.mural_replies
for update to authenticated using (created_by = auth.uid() or public.is_admin())
with check (created_by = auth.uid() or public.is_admin());

drop policy if exists "owners or admins delete mural replies" on public.mural_replies;
create policy "owners or admins delete mural replies" on public.mural_replies
for delete to authenticated using (created_by = auth.uid() or public.is_admin());

drop policy if exists "members read mural reactions" on public.mural_reactions;
create policy "members read mural reactions" on public.mural_reactions
for select to authenticated using (public.is_member());

drop policy if exists "members add own mural reactions" on public.mural_reactions;
create policy "members add own mural reactions" on public.mural_reactions
for insert to authenticated with check (public.is_member() and member_id = auth.uid());

drop policy if exists "owners or admins remove mural reactions" on public.mural_reactions;
create policy "owners or admins remove mural reactions" on public.mural_reactions
for delete to authenticated using (member_id = auth.uid() or public.is_admin());

-- Visão para a interface: recados anônimos não revelam o autor no resultado exibido.
create or replace view public.mural_notes_public
with (security_barrier = true)
as
select id,
       case when is_anonymous then null::uuid else created_by end as display_author_id,
       body, is_anonymous, paper_color, sticker, pos_x, pos_y, rotation,
       created_at, updated_at
from public.mural_notes
where public.is_member();

-- Impede leitura direta da tabela-base, que revelaria o autor de recados anônimos.
revoke select on public.mural_notes from public, anon, authenticated;
grant select on public.mural_notes_public to authenticated;

-- ---------------------------------------------------------------------
-- 3. LIXEIRA DE FOTOS (EXCLUSÃO LÓGICA)
-- ---------------------------------------------------------------------
alter table public.photos
  add column if not exists deleted_at timestamptz,
  add column if not exists deleted_by uuid references public.members(id),
  add column if not exists deletion_reason text;

create index if not exists photos_trash_idx on public.photos(deleted_at)
where deleted_at is not null;

-- Removemos políticas antigas que permitiam leitura ampla, exclusão física
-- ou atualização sem respeitar a janela de restauração.
drop policy if exists "owners or admins edit photo captions" on public.photos;
drop policy if exists "owners or admins move photos to trash" on public.photos;
drop policy if exists "owners or admins restore photos" on public.photos;
drop policy if exists "members read photos" on public.photos;
drop policy if exists "owners or admins delete photos" on public.photos;

drop policy if exists "members read active photos" on public.photos;
create policy "members read active photos" on public.photos
for select to authenticated using (public.is_member() and deleted_at is null);

drop policy if exists "owners or admins read trashed photos" on public.photos;
create policy "owners or admins read trashed photos" on public.photos
for select to authenticated using (
  public.is_member() and deleted_at is not null
  and (uploaded_by = auth.uid() or public.is_admin())
);

-- Uma única política de atualização impede que políticas permissivas antigas
-- sejam combinadas para contornar o prazo de 30 dias.
drop policy if exists "owners or admins update photos within trash window" on public.photos;
create policy "owners or admins update photos within trash window" on public.photos
for update to authenticated
using (
  (uploaded_by = auth.uid() or public.is_admin())
  and (deleted_at is null or deleted_at > now() - interval '30 days')
)
with check (
  (uploaded_by = auth.uid() or public.is_admin())
  and (deleted_at is null or deleted_at > now() - interval '30 days')
  and (deleted_by is null or deleted_by = auth.uid() or public.is_admin())
);

-- O banco define o instante da exclusão; o cliente não pode antecipar o prazo.
create or replace function public.set_photo_trash_metadata()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
begin
  if old.deleted_at is null and new.deleted_at is not null then
    new.deleted_at := now();
    new.deleted_by := auth.uid();
  elsif old.deleted_at is not null and new.deleted_at is null then
    if old.deleted_at <= now() - interval '30 days' then
      raise exception 'O prazo de restauração desta foto expirou.';
    end if;
    new.deleted_by := null;
    new.deletion_reason := null;
  elsif old.deleted_at is not null and new.deleted_at is not null then
    -- Impede que alguém altere a data para reiniciar ou prolongar os 30 dias.
    new.deleted_at := old.deleted_at;
    new.deleted_by := old.deleted_by;
    if old.deleted_at <= now() - interval '30 days' then
      raise exception 'Esta foto não pode mais ser alterada após 30 dias na lixeira.';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists photos_trash_metadata on public.photos;
create trigger photos_trash_metadata
before update on public.photos
for each row execute function public.set_photo_trash_metadata();

-- O Storage só entrega arquivos que ainda possuem registro ativo no álbum.
-- A exclusão física fica reservada à rotina administrativa server-side.
drop policy if exists "members view memory files" on storage.objects;
create policy "members view active memory files"
on storage.objects for select to authenticated
using (
  bucket_id = 'memorias'
  and public.is_member()
  and exists (
    select 1 from public.photos p
    where p.object_path = name and p.deleted_at is null
  )
);

drop policy if exists "owners or admins delete memory files" on storage.objects;

-- Esta função lista caminhos vencidos para uma rotina server-side remover os
-- objetos do bucket privado e, em seguida, os registros. Não apaga arquivos
-- diretamente do Storage nem expõe service_role ao navegador.
create or replace function public.list_expired_photo_trash()
returns table(photo_id uuid, object_path text)
language sql
security definer
set search_path = public, pg_temp
as $$
  select p.id, p.object_path
  from public.photos p
  where p.deleted_at is not null
    and p.deleted_at <= now() - interval '30 days';
$$;

revoke all on function public.list_expired_photo_trash() from public, anon, authenticated;
grant execute on function public.list_expired_photo_trash() to service_role;

commit;
