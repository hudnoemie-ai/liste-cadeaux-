-- À coller en une seule fois dans Supabase > SQL Editor > Run

-- ========== TABLES ==========
create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null default 'Moi'
);

create table public.families (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  code text not null unique,
  owner uuid not null references auth.users(id),
  created_at timestamptz default now()
);

create table public.family_members (
  family_id uuid references public.families(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete cascade,
  primary key (family_id, user_id)
);

create table public.lists (
  id uuid primary key default gen_random_uuid(),
  owner uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  family_id uuid references public.families(id) on delete set null,
  title text not null,
  visibility text not null default 'private' check (visibility in ('private','family','restricted')),
  created_at timestamptz default now()
);

create table public.list_shares (
  list_id uuid references public.lists(id) on delete cascade,
  user_id uuid references public.profiles(id) on delete cascade,
  primary key (list_id, user_id)
);

create table public.items (
  id uuid primary key default gen_random_uuid(),
  list_id uuid not null references public.lists(id) on delete cascade,
  title text not null,
  url text,
  image_url text,
  price numeric(10,2),
  favorite boolean not null default false,
  created_at timestamptz default now()
);

create table public.reservations (
  item_id uuid primary key references public.items(id) on delete cascade,
  user_id uuid not null default auth.uid() references public.profiles(id) on delete cascade,
  created_at timestamptz default now()
);

-- ========== FONCTIONS D'AIDE (security definer = évite les boucles de droits) ==========
create or replace function public.is_family_member(fid uuid) returns boolean
language sql security definer set search_path = public stable as $$
  select exists (select 1 from family_members where family_id = fid and user_id = auth.uid());
$$;

create or replace function public.is_list_owner(lid uuid) returns boolean
language sql security definer set search_path = public stable as $$
  select exists (select 1 from lists where id = lid and owner = auth.uid());
$$;

create or replace function public.can_view_list(lid uuid) returns boolean
language sql security definer set search_path = public stable as $$
  select exists (
    select 1 from lists l where l.id = lid and (
      l.owner = auth.uid()
      or (l.visibility = 'family' and l.family_id is not null and is_family_member(l.family_id))
      or (l.visibility = 'restricted' and exists (
            select 1 from list_shares s where s.list_id = l.id and s.user_id = auth.uid()))
    )
  );
$$;

create or replace function public.item_list(iid uuid) returns uuid
language sql security definer set search_path = public stable as $$
  select list_id from items where id = iid;
$$;

create or replace function public.shares_family_with(uid uuid) returns boolean
language sql security definer set search_path = public stable as $$
  select exists (
    select 1 from family_members a join family_members b on a.family_id = b.family_id
    where a.user_id = auth.uid() and b.user_id = uid
  );
$$;

create or replace function public.member_of_list_family(lid uuid, uid uuid) returns boolean
language sql security definer set search_path = public stable as $$
  select exists (
    select 1 from lists l join family_members fm on fm.family_id = l.family_id
    where l.id = lid and fm.user_id = uid
  );
$$;

-- ========== CRÉER / REJOINDRE UN GROUPE ==========
create or replace function public.create_family(fam_name text) returns uuid
language plpgsql security definer set search_path = public as $$
declare fid uuid; c text;
begin
  if auth.uid() is null then raise exception 'Non connecté'; end if;
  loop
    c := upper(substr(md5(random()::text || clock_timestamp()::text), 1, 6));
    exit when not exists (select 1 from families where code = c);
  end loop;
  insert into families(name, code, owner) values (fam_name, c, auth.uid()) returning id into fid;
  insert into family_members(family_id, user_id) values (fid, auth.uid());
  return fid;
end $$;

create or replace function public.join_family(fam_code text) returns uuid
language plpgsql security definer set search_path = public as $$
declare fid uuid;
begin
  if auth.uid() is null then raise exception 'Non connecté'; end if;
  select id into fid from families where code = upper(trim(fam_code));
  if fid is null then raise exception 'Code inconnu'; end if;
  insert into family_members(family_id, user_id) values (fid, auth.uid()) on conflict do nothing;
  return fid;
end $$;

-- ========== PROFIL AUTOMATIQUE À L'INSCRIPTION ==========
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into profiles(id, name)
  values (new.id, coalesce(nullif(new.raw_user_meta_data->>'name', ''), split_part(new.email, '@', 1)));
  return new;
end $$;

create trigger on_auth_user_created after insert on auth.users
for each row execute function public.handle_new_user();

-- ========== DROITS (RLS) ==========
alter table public.profiles enable row level security;
alter table public.families enable row level security;
alter table public.family_members enable row level security;
alter table public.lists enable row level security;
alter table public.list_shares enable row level security;
alter table public.items enable row level security;
alter table public.reservations enable row level security;

-- Profils : le sien + ceux des gens de ses groupes
create policy profiles_select on public.profiles for select to authenticated
  using (id = auth.uid() or shares_family_with(id));
create policy profiles_update on public.profiles for update to authenticated
  using (id = auth.uid()) with check (id = auth.uid());

-- Groupes : visibles par leurs membres (création / adhésion via les fonctions ci-dessus)
create policy families_select on public.families for select to authenticated
  using (is_family_member(id));

create policy members_select on public.family_members for select to authenticated
  using (is_family_member(family_id));
create policy members_leave on public.family_members for delete to authenticated
  using (user_id = auth.uid());

-- Listes
create policy lists_select on public.lists for select to authenticated
  using (can_view_list(id));
create policy lists_insert on public.lists for insert to authenticated
  with check (owner = auth.uid() and (family_id is null or is_family_member(family_id)));
create policy lists_update on public.lists for update to authenticated
  using (owner = auth.uid())
  with check (owner = auth.uid() and (family_id is null or is_family_member(family_id)));
create policy lists_delete on public.lists for delete to authenticated
  using (owner = auth.uid());

-- Partage restreint : seul le propriétaire gère, et uniquement des membres du groupe de la liste
create policy shares_select on public.list_shares for select to authenticated
  using (is_list_owner(list_id) or user_id = auth.uid());
create policy shares_insert on public.list_shares for insert to authenticated
  with check (is_list_owner(list_id) and member_of_list_family(list_id, user_id));
create policy shares_delete on public.list_shares for delete to authenticated
  using (is_list_owner(list_id));

-- Cadeaux : vus par ceux qui voient la liste, modifiés par le propriétaire seul
create policy items_select on public.items for select to authenticated
  using (can_view_list(list_id));
create policy items_insert on public.items for insert to authenticated
  with check (is_list_owner(list_id));
create policy items_update on public.items for update to authenticated
  using (is_list_owner(list_id)) with check (is_list_owner(list_id));
create policy items_delete on public.items for delete to authenticated
  using (is_list_owner(list_id));

-- Réservations : JAMAIS visibles par le propriétaire de la liste (surprise garantie)
create policy res_select on public.reservations for select to authenticated
  using (can_view_list(item_list(item_id)) and not is_list_owner(item_list(item_id)));
create policy res_insert on public.reservations for insert to authenticated
  with check (user_id = auth.uid()
              and can_view_list(item_list(item_id))
              and not is_list_owner(item_list(item_id)));
create policy res_delete on public.reservations for delete to authenticated
  using (user_id = auth.uid());

-- ========== TEMPS RÉEL ==========
alter publication supabase_realtime add table public.lists, public.items, public.reservations, public.list_shares, public.family_members;
