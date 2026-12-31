create extension if not exists pgcrypto;

create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  created_at timestamptz not null default now()
);

create table public.memberships (
  organization_id uuid not null references public.organizations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'member' check (role in ('owner', 'admin', 'member')),
  created_at timestamptz not null default now(),
  primary key (organization_id, user_id)
);

create table public.leads (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  contact_name text not null,
  company_name text,
  email text,
  phone text,
  service text not null,
  estimated_value numeric(12,2) not null default 0 check (estimated_value >= 0),
  currency char(3) not null default 'EUR',
  status text not null default 'new' check (status in ('new', 'quoted', 'won', 'lost')),
  notes text,
  follow_up_at timestamptz,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index leads_org_created_idx on public.leads (organization_id, created_at desc);
create index leads_org_status_idx on public.leads (organization_id, status);

create table public.customers (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  name text not null,
  email text,
  phone text,
  notes text,
  created_at timestamptz not null default now()
);

create table public.tasks (
  id uuid primary key default gen_random_uuid(),
  organization_id uuid not null references public.organizations(id) on delete cascade,
  lead_id uuid references public.leads(id) on delete set null,
  title text not null,
  due_at timestamptz,
  completed_at timestamptz,
  created_at timestamptz not null default now()
);

create table public.billing_subscriptions (
  user_id uuid primary key references auth.users(id) on delete cascade,
  app_user_id text not null,
  product_id text,
  entitlement_ids text[] not null default '{}',
  is_active boolean not null default false,
  expires_at timestamptz,
  last_event_type text not null default 'UNKNOWN',
  updated_at timestamptz not null default now()
);

create or replace function public.is_org_member(target_org uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.memberships
    where organization_id = target_org and user_id = auth.uid()
  );
$$;

create or replace function public.create_workspace_for_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  new_org uuid;
  workspace_name text;
begin
  workspace_name := coalesce(nullif(new.raw_user_meta_data->>'workspace_name', ''), 'My workspace');
  insert into public.organizations(name) values (workspace_name) returning id into new_org;
  insert into public.memberships(organization_id, user_id, role) values (new_org, new.id, 'owner');
  return new;
end;
$$;

drop trigger if exists on_auth_user_created_workspace on auth.users;
create trigger on_auth_user_created_workspace after insert on auth.users
for each row execute procedure public.create_workspace_for_new_user();

create or replace function public.current_user_org_id()
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select organization_id from public.memberships where user_id = auth.uid() order by created_at limit 1;
$$;

create or replace function public.is_org_member(target_org uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.memberships where organization_id = target_org and user_id = auth.uid());
$$;

alter table public.organizations enable row level security;
alter table public.memberships enable row level security;
alter table public.leads enable row level security;
alter table public.customers enable row level security;
alter table public.tasks enable row level security;
alter table public.billing_subscriptions enable row level security;

create policy "members can view their organizations" on public.organizations for select using (public.is_org_member(id));
create policy "members can view memberships in their organizations" on public.memberships for select using (public.is_org_member(organization_id));
create policy "members can manage leads in their organizations" on public.leads for all using (public.is_org_member(organization_id)) with check (public.is_org_member(organization_id));
create policy "members can manage customers in their organizations" on public.customers for all using (public.is_org_member(organization_id)) with check (public.is_org_member(organization_id));
create policy "members can manage tasks in their organizations" on public.tasks for all using (public.is_org_member(organization_id)) with check (public.is_org_member(organization_id));
create policy "users can read their own subscription" on public.billing_subscriptions for select using (user_id = auth.uid());

create policy "users create own leads in workspace" on public.leads for insert to authenticated with check (organization_id = public.current_user_org_id());
create policy "users update own workspace leads" on public.leads for update to authenticated using (organization_id = public.current_user_org_id()) with check (organization_id = public.current_user_org_id());

grant execute on function public.is_org_member(uuid) to authenticated;
grant execute on function public.current_user_org_id() to authenticated;