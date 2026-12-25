-- BuildWise AI production schema. Run this entire file in Supabase SQL Editor.
-- Uses Supabase Auth for password hashing/session issuance and Postgres RLS for tenant isolation.

create extension if not exists pgcrypto;

create table if not exists public.companies (
  id text primary key,
  name text not null check (char_length(name) between 1 and 120),
  owner_name text not null check (char_length(owner_name) between 1 and 100),
  email text not null,
  phone text not null check (char_length(phone) between 1 and 30),
  created_at timestamptz not null default now()
);

create table if not exists public.company_members (
  company_id text not null references public.companies(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'owner' check (role in ('owner','manager','client','staff')),
  created_at timestamptz not null default now(),
  primary key (company_id, user_id),
  unique (user_id)
);

create table if not exists public.workspace_data (
  company_id text primary key references public.companies(id) on delete cascade,
  payload jsonb not null default '{"projects":[],"workers":[],"materials":[],"tasks":[],"wageRecords":[],"problems":[]}'::jsonb,
  updated_at timestamptz not null default now()
);

create table if not exists public.stored_files (
  id uuid primary key default gen_random_uuid(),
  company_id text not null references public.companies(id) on delete cascade,
  storage_path text not null unique,
  name text not null,
  content_type text not null,
  size_bytes bigint not null check (size_bytes between 1 and 20971520),
  project_id text not null,
  project_name text not null,
  status text not null default 'pending' check (status in ('pending','ready')),
  uploaded_at timestamptz not null default now()
);
create index if not exists stored_files_company_uploaded_idx on public.stored_files(company_id, uploaded_at desc);

-- SECURITY DEFINER helper avoids recursive RLS evaluation on company_members.
create or replace function public.is_buildwise_member(p_company_id text)
returns boolean
language sql stable security definer
set search_path = public, auth
as $$
  select exists (
    select 1 from public.company_members cm
    where cm.company_id = p_company_id and cm.user_id = auth.uid()
  );
$$;
revoke all on function public.is_buildwise_member(text) from public;
grant execute on function public.is_buildwise_member(text) to authenticated;

-- A company and its first owner are created automatically when Supabase Auth creates a user.
create or replace function public.buildwise_handle_new_user()
returns trigger
language plpgsql security definer
set search_path = public, auth
as $$
declare
  v_company_id text;
  v_company text;
  v_owner text;
  v_phone text;
begin
  v_company := nullif(trim(coalesce(new.raw_user_meta_data->>'company','')), '');
  v_owner := nullif(trim(coalesce(new.raw_user_meta_data->>'owner','')), '');
  v_phone := nullif(trim(coalesce(new.raw_user_meta_data->>'phone','')), '');
  if v_company is null or v_owner is null or v_phone is null then
    raise exception 'Company registration details are required';
  end if;
  if char_length(v_company) > 120 or char_length(v_owner) > 100 or char_length(v_phone) > 30 then
    raise exception 'Company registration details exceed allowed length';
  end if;
  v_company_id := 'BW-' || upper(substr(replace(gen_random_uuid()::text, '-', ''), 1, 18));
  insert into public.companies(id, name, owner_name, email, phone)
    values (v_company_id, v_company, v_owner, lower(new.email), v_phone);
  insert into public.company_members(company_id, user_id, role)
    values (v_company_id, new.id, 'owner');
  insert into public.workspace_data(company_id) values (v_company_id);
  return new;
end;
$$;

drop trigger if exists buildwise_auth_user_created on auth.users;
revoke all on function public.buildwise_handle_new_user() from public;
create trigger buildwise_auth_user_created
  after insert on auth.users
  for each row execute procedure public.buildwise_handle_new_user();

alter table public.companies enable row level security;
alter table public.company_members enable row level security;
alter table public.workspace_data enable row level security;
alter table public.stored_files enable row level security;
-- Client access is granted per project by the company. Client users must also
-- have a company_members row with role='client'.
create table if not exists public.client_project_access (
  company_id text not null references public.companies(id) on delete cascade,
  client_user_id uuid not null references auth.users(id) on delete cascade,
  project_id text not null,
  created_at timestamptz not null default now(),
  primary key (company_id, client_user_id, project_id)
);
alter table public.client_project_access enable row level security;
drop policy if exists "clients read own project grants" on public.client_project_access;
create policy "clients read own project grants" on public.client_project_access
  for select to authenticated using (client_user_id = auth.uid() and public.is_buildwise_member(company_id));
revoke all on public.client_project_access from anon, public;
grant select on public.client_project_access to authenticated;


-- Members can only read their own company profile and membership.
drop policy if exists "members read own company" on public.companies;
create policy "members read own company" on public.companies
  for select to authenticated using (public.is_buildwise_member(id));
drop policy if exists "users read own membership" on public.company_members;
create policy "users read own membership" on public.company_members
  for select to authenticated using (user_id = auth.uid());

-- All workspace rows are scoped by membership in Postgres, not by trusting a browser-supplied ID.
drop policy if exists "members read workspace" on public.workspace_data;
create policy "members read workspace" on public.workspace_data
  for select to authenticated using (public.is_buildwise_member(company_id));
drop policy if exists "members insert workspace" on public.workspace_data;
create policy "members insert workspace" on public.workspace_data
  for insert to authenticated with check (public.is_buildwise_member(company_id));
drop policy if exists "members update workspace" on public.workspace_data;
create policy "members update workspace" on public.workspace_data
  for update to authenticated using (public.is_buildwise_member(company_id)) with check (public.is_buildwise_member(company_id));

drop policy if exists "members read stored file rows" on public.stored_files;
create policy "members read stored file rows" on public.stored_files
  for select to authenticated using (public.is_buildwise_member(company_id));
drop policy if exists "members add stored file rows" on public.stored_files;
create policy "members add stored file rows" on public.stored_files
  for insert to authenticated with check (public.is_buildwise_member(company_id));
drop policy if exists "members update stored file rows" on public.stored_files;
create policy "members update stored file rows" on public.stored_files
  for update to authenticated using (public.is_buildwise_member(company_id)) with check (public.is_buildwise_member(company_id));
drop policy if exists "members delete stored file rows" on public.stored_files;
create policy "members delete stored file rows" on public.stored_files
  for delete to authenticated using (public.is_buildwise_member(company_id));

-- Private file bucket. Objects are stored under <companyID>/<fileUUID>/<filename>.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'buildwise-private', 'buildwise-private', false, 20971520,
  array['image/png','image/jpeg','image/gif','image/webp','application/pdf','application/msword',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.ms-excel',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet','text/plain']
)
on conflict (id) do update set public = false, file_size_limit = 20971520;

-- RLS is applied to private objects. The first folder must be the member's company ID.
drop policy if exists "company members read private files" on storage.objects;
create policy "company members read private files" on storage.objects
  for select to authenticated using (
    bucket_id = 'buildwise-private' and public.is_buildwise_member((storage.foldername(name))[1])
  );
drop policy if exists "company members upload private files" on storage.objects;
create policy "company members upload private files" on storage.objects
  for insert to authenticated with check (
    bucket_id = 'buildwise-private' and public.is_buildwise_member((storage.foldername(name))[1])
  );
drop policy if exists "company members update private files" on storage.objects;
create policy "company members update private files" on storage.objects
  for update to authenticated using (
    bucket_id = 'buildwise-private' and public.is_buildwise_member((storage.foldername(name))[1])
  ) with check (
    bucket_id = 'buildwise-private' and public.is_buildwise_member((storage.foldername(name))[1])
  );
drop policy if exists "company members delete private files" on storage.objects;
create policy "company members delete private files" on storage.objects
  for delete to authenticated using (
    bucket_id = 'buildwise-private' and public.is_buildwise_member((storage.foldername(name))[1])
  );

-- Least-privilege table grants. No browser write access to company/member tables.
revoke all on public.companies, public.company_members, public.workspace_data, public.stored_files from anon, public;
grant usage on schema public to authenticated;
grant select on public.companies, public.company_members to authenticated;
grant select, insert, update on public.workspace_data to authenticated;
grant select, insert, update, delete on public.stored_files to authenticated;
