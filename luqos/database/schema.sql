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

alter table public.organizations enable row level security;
alter table public.memberships enable row level security;
alter table public.leads enable row level security;
alter table public.customers enable row level security;
alter table public.tasks enable row level security;

create policy "members can view their organizations" on public.organizations
for select using (public.is_org_member(id));

create policy "members can view memberships in their organizations" on public.memberships
for select using (public.is_org_member(organization_id));

create policy "members can manage leads in their organizations" on public.leads
for all using (public.is_org_member(organization_id))
with check (public.is_org_member(organization_id));

create policy "members can manage customers in their organizations" on public.customers
for all using (public.is_org_member(organization_id))
with check (public.is_org_member(organization_id));

create policy "members can manage tasks in their organizations" on public.tasks
for all using (public.is_org_member(organization_id))
with check (public.is_org_member(organization_id));

grant execute on function public.is_org_member(uuid) to authenticated;