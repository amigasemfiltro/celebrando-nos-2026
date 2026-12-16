-- Celebrando Nós: estrutura inicial para agenda e álbum privado
-- Compatível com Supabase / Lovable Cloud (Postgres + Auth + Storage).
-- Execute no SQL Editor do projeto conectado. Não coloque chaves secretas neste arquivo.

begin;

create extension if not exists pgcrypto;

create table if not exists public.members (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  role text not null default 'member' check (role in ('admin','member')),
  created_at timestamptz not null default now()
);

create or replace function public.is_member()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.members
    where id = auth.uid()
  );
$$;

create or replace function public.is_admin()
returns boolean
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  select exists (
    select 1 from public.members
    where id = auth.uid() and role = 'admin'
  );
$$;

create table if not exists public.events (
  id uuid primary key default gen_random_uuid(),
  title text not null,
  description text,
  starts_at timestamptz not null,
  ends_at timestamptz,
  location text,
  address text,
  created_by uuid not null references public.members(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  constraint events_valid_range check (ends_at is null or ends_at >= starts_at)
);

create table if not exists public.event_participants (
  event_id uuid not null references public.events(id) on delete cascade,
  member_id uuid not null references public.members(id) on delete cascade,
  response text not null default 'pending' check (response in ('pending','yes','no','maybe')),
  note text,
  updated_at timestamptz not null default now(),
  primary key (event_id, member_id)
);

create table if not exists public.event_polls (
  id uuid primary key default gen_random_uuid(),
  event_id uuid not null references public.events(id) on delete cascade,
  question text not null,
  closes_at timestamptz,
  created_by uuid not null references public.members(id),
  created_at timestamptz not null default now()
);

create table if not exists public.poll_options (
  id uuid primary key default gen_random_uuid(),
  poll_id uuid not null references public.event_polls(id) on delete cascade,
  label text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.poll_votes (
  poll_id uuid not null references public.event_polls(id) on delete cascade,
  option_id uuid not null references public.poll_options(id) on delete cascade,
  member_id uuid not null references public.members(id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (poll_id, member_id)
);

create table if not exists public.photos (
  id uuid primary key default gen_random_uuid(),
  object_path text not null unique,
  caption text,
  memory_date date not null,
  uploaded_by uuid not null references public.members(id),
  created_at timestamptz not null default now()
);

create index if not exists events_starts_at_idx on public.events(starts_at);
create index if not exists photos_memory_date_idx on public.photos(memory_date desc);
create index if not exists photos_uploaded_by_idx on public.photos(uploaded_by);

alter table public.members enable row level security;
alter table public.events enable row level security;
alter table public.event_participants enable row level security;
alter table public.event_polls enable row level security;
alter table public.poll_options enable row level security;
alter table public.poll_votes enable row level security;
alter table public.photos enable row level security;

drop policy if exists "members can see own record or admins see all" on public.members;
create policy "members can see own record or admins see all"
on public.members for select to authenticated
using (id = auth.uid() or public.is_admin());

-- Não conceder CRUD amplo de membros via RLS: isso permitiria alterar o campo role
-- diretamente pela API. Inclusões e mudanças de função serão feitas por fluxo
-- administrativo controlado (SQL confiável ou RPC restrita).
drop policy if exists "admins manage members" on public.members;

drop policy if exists "members read events" on public.events;
create policy "members read events"
on public.events for select to authenticated using (public.is_member());

drop policy if exists "members create events" on public.events;
create policy "members create events"
on public.events for insert to authenticated
with check (public.is_member() and created_by = auth.uid());

drop policy if exists "owners or admins update events" on public.events;
create policy "owners or admins update events"
on public.events for update to authenticated
using (created_by = auth.uid() or public.is_admin())
with check (created_by = auth.uid() or public.is_admin());

drop policy if exists "owners or admins delete events" on public.events;
create policy "owners or admins delete events"
on public.events for delete to authenticated
using (created_by = auth.uid() or public.is_admin());

drop policy if exists "members read participants" on public.event_participants;
create policy "members read participants"
on public.event_participants for select to authenticated using (public.is_member());

drop policy if exists "members respond for themselves" on public.event_participants;
create policy "members respond for themselves"
on public.event_participants for insert to authenticated
with check (public.is_member() and member_id = auth.uid());

drop policy if exists "members update own response or admins manage" on public.event_participants;
create policy "members update own response or admins manage"
on public.event_participants for update to authenticated
using (member_id = auth.uid() or public.is_admin())
with check (member_id = auth.uid() or public.is_admin());

drop policy if exists "members remove own response or admins manage" on public.event_participants;
create policy "members remove own response or admins manage"
on public.event_participants for delete to authenticated
using (member_id = auth.uid() or public.is_admin());

create or replace function public.prevent_participant_identity_change()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
begin
  if new.event_id is distinct from old.event_id
     or new.member_id is distinct from old.member_id then
    raise exception 'Não é permitido alterar o evento ou o membro de uma resposta.';
  end if;
  return new;
end;
$;

drop trigger if exists event_participants_identity_guard on public.event_participants;
create trigger event_participants_identity_guard
before update on public.event_participants
for each row execute function public.prevent_participant_identity_change();

drop policy if exists "members read polls" on public.event_polls;
create policy "members read polls"
on public.event_polls for select to authenticated using (public.is_member());

drop policy if exists "members create polls" on public.event_polls;
create policy "members create polls"
on public.event_polls for insert to authenticated
with check (public.is_member() and created_by = auth.uid());

drop policy if exists "poll creators or admins manage polls" on public.event_polls;
create policy "poll creators or admins manage polls"
on public.event_polls for update to authenticated
using (created_by = auth.uid() or public.is_admin())
with check (created_by = auth.uid() or public.is_admin());

drop policy if exists "poll creators or admins delete polls" on public.event_polls;
create policy "poll creators or admins delete polls"
on public.event_polls for delete to authenticated
using (created_by = auth.uid() or public.is_admin());

drop policy if exists "members read poll options" on public.poll_options;
create policy "members read poll options"
on public.poll_options for select to authenticated using (public.is_member());

drop policy if exists "poll creators or admins add options" on public.poll_options;
create policy "poll creators or admins add options"
on public.poll_options for insert to authenticated
with check (
  public.is_member() and exists (
    select 1 from public.event_polls p
    where p.id = poll_id and (p.created_by = auth.uid() or public.is_admin())
  )
);

drop policy if exists "poll creators or admins edit options" on public.poll_options;
create policy "poll creators or admins edit options"
on public.poll_options for update to authenticated
using (exists (
  select 1 from public.event_polls p
  where p.id = poll_id and (p.created_by = auth.uid() or public.is_admin())
))
with check (exists (
  select 1 from public.event_polls p
  where p.id = poll_id and (p.created_by = auth.uid() or public.is_admin())
));

drop policy if exists "poll creators or admins delete options" on public.poll_options;
create policy "poll creators or admins delete options"
on public.poll_options for delete to authenticated
using (exists (
  select 1 from public.event_polls p
  where p.id = poll_id and (p.created_by = auth.uid() or public.is_admin())
));

drop policy if exists "members read votes" on public.poll_votes;
create policy "members read votes"
on public.poll_votes for select to authenticated using (public.is_member());

drop policy if exists "members vote once as themselves" on public.poll_votes;
create policy "members vote once as themselves"
on public.poll_votes for insert to authenticated
with check (
  public.is_member()
  and member_id = auth.uid()
  and exists (
    select 1 from public.poll_options o
    join public.event_polls p on p.id = o.poll_id
    where o.id = option_id and p.id = poll_id
      and (p.closes_at is null or p.closes_at > now())
  )
);

drop policy if exists "members read photos" on public.photos;
create policy "members read photos"
on public.photos for select to authenticated using (public.is_member());

drop policy if exists "members upload own photos" on public.photos;
create policy "members upload own photos"
on public.photos for insert to authenticated
with check (
  public.is_member()
  and uploaded_by = auth.uid()
  and object_path like auth.uid()::text || '/%'
);

drop policy if exists "owners or admins edit photo captions" on public.photos;
create policy "owners or admins edit photo captions"
on public.photos for update to authenticated
using (uploaded_by = auth.uid() or public.is_admin())
with check (uploaded_by = auth.uid() or public.is_admin());

drop policy if exists "owners or admins delete photos" on public.photos;
create policy "owners or admins delete photos"
on public.photos for delete to authenticated
using (uploaded_by = auth.uid() or public.is_admin());

create or replace function public.prevent_photo_identity_change()
returns trigger
language plpgsql
security invoker
set search_path = public, pg_temp
as $$
begin
  if new.id is distinct from old.id
     or new.object_path is distinct from old.object_path
     or new.uploaded_by is distinct from old.uploaded_by then
    raise exception 'Não é permitido alterar a identidade, o arquivo ou o autor da foto.';
  end if;
  return new;
end;
$;

drop trigger if exists photos_identity_guard on public.photos;
create trigger photos_identity_guard
before update on public.photos
for each row execute function public.prevent_photo_identity_change();

-- Bucket privado: arquivos nunca ficam públicos por URL aberta.
insert into storage.buckets (id, name, public)
values ('memorias', 'memorias', false)
on conflict (id) do update set public = false;

drop policy if exists "members view memory files" on storage.objects;
create policy "members view memory files"
on storage.objects for select to authenticated
using (bucket_id = 'memorias' and public.is_member());

drop policy if exists "members upload to own folder" on storage.objects;
create policy "members upload to own folder"
on storage.objects for insert to authenticated
with check (
  bucket_id = 'memorias'
  and public.is_member()
  and (storage.foldername(name))[1] = auth.uid()::text
);

drop policy if exists "owners or admins delete memory files" on storage.objects;
create policy "owners or admins delete memory files"
on storage.objects for delete to authenticated
using (
  bucket_id = 'memorias'
  and (
    (storage.foldername(name))[1] = auth.uid()::text
    or public.is_admin()
  )
);

commit;
