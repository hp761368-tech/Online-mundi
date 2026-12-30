-- ONLINE MANDI: Supabase schema
-- Run in Supabase SQL Editor. Enable Phone auth + SMS provider in Authentication settings.
create extension if not exists pgcrypto;

create type public.user_role as enum ('farmer','staff','admin');
create type public.request_status as enum (
  'Pending','Accepted','Visit Scheduled','Team On The Way',
  'Inspection Completed','Price Discussion','Deal Confirmed','Completed','Cancelled'
);

create table public.farmers (
  id uuid primary key references auth.users(id) on delete cascade,
  name text not null,
  phone text not null unique,
  state text not null,
  district text not null,
  village text not null,
  language text not null default 'hi',
  role public.user_role not null default 'farmer',
  created_at timestamptz not null default now()
);

create table public.seasons (
  id text primary key check (id in ('Kharif','Rabi','Zaid')),
  name_hi text not null,
  name_en text not null,
  start_month int not null check(start_month between 1 and 12),
  end_month int not null check(end_month between 1 and 12)
);

create table public.crops (
  id text primary key,
  name_hi text not null,
  name_en text not null,
  season_id text references public.seasons(id),
  image_url text,
  active boolean not null default true,
  created_at timestamptz not null default now()
);

create table public.crop_recommendations (
  id uuid primary key default gen_random_uuid(),
  crop_id text not null references public.crops(id) on delete cascade,
  state text,
  district text,
  priority int not null default 100,
  active boolean not null default true,
  valid_from date,
  valid_until date
);

create table public.selling_requests (
  id uuid primary key default gen_random_uuid(),
  farmer_id uuid not null references public.farmers(id),
  crop_id text references public.crops(id),
  custom_crop_name text,
  variety text,
  quantity numeric(12,2) not null check(quantity > 0),
  unit text not null check(unit in ('Quintal','Kg','Ton')),
  harvest_date date,
  state text not null,
  district text not null,
  village text not null,
  address text,
  note text,
  status public.request_status not null default 'Pending',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table public.visit_assignments (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null unique references public.selling_requests(id) on delete cascade,
  staff_id uuid references public.farmers(id),
  scheduled_at timestamptz,
  visit_notes text,
  assigned_by uuid references public.farmers(id),
  created_at timestamptz not null default now()
);

create table public.request_status_history (
  id uuid primary key default gen_random_uuid(),
  request_id uuid not null references public.selling_requests(id) on delete cascade,
  status public.request_status not null,
  note text,
  changed_by uuid references public.farmers(id),
  created_at timestamptz not null default now()
);

create table public.notifications (
  id uuid primary key default gen_random_uuid(),
  farmer_id uuid not null references public.farmers(id) on delete cascade,
  request_id uuid references public.selling_requests(id) on delete cascade,
  title text not null,
  message text not null,
  read_at timestamptz,
  created_at timestamptz not null default now()
);

create index selling_requests_farmer_idx on public.selling_requests(farmer_id, created_at desc);
create index selling_requests_status_idx on public.selling_requests(status);
create index crop_recommendations_location_idx on public.crop_recommendations(state,district,active);

-- Helper: role is read from the authenticated farmer profile.
create or replace function public.current_role()
returns public.user_role language sql stable security definer
set search_path = public
as $$ select role from public.farmers where id = auth.uid() $$;

alter table public.farmers enable row level security;
alter table public.seasons enable row level security;
alter table public.crops enable row level security;
alter table public.crop_recommendations enable row level security;
alter table public.selling_requests enable row level security;
alter table public.visit_assignments enable row level security;
alter table public.request_status_history enable row level security;
alter table public.notifications enable row level security;

-- Farmer can read/update their own profile; admins/staff can read farmer records.
create policy "farmer reads own profile" on public.farmers for select using (id=auth.uid() or public.current_role() in ('admin','staff'));
create policy "farmer updates own profile" on public.farmers for update
using (id=auth.uid() and role='farmer') with check (id=auth.uid() and role='farmer');
create policy "farmer creates own profile" on public.farmers for insert
with check (id=auth.uid() and role='farmer');

create policy "public read seasons" on public.seasons for select using (true);
create policy "public read active crops" on public.crops for select using (active=true or public.current_role()='admin');
create policy "admin manages seasons" on public.seasons for all using (public.current_role()='admin') with check (public.current_role()='admin');
create policy "admin manages crops" on public.crops for all using (public.current_role()='admin') with check (public.current_role()='admin');

create policy "read relevant recommendations" on public.crop_recommendations for select
using (active=true or public.current_role()='admin');
create policy "admin manages recommendations" on public.crop_recommendations for all
using (public.current_role()='admin') with check (public.current_role()='admin');

create policy "farmer reads own requests" on public.selling_requests for select
using (farmer_id=auth.uid() or public.current_role() in ('admin','staff'));
create policy "farmer creates own requests" on public.selling_requests for insert
with check (farmer_id=auth.uid());
create policy "farmer updates own pending requests" on public.selling_requests for update
using (farmer_id=auth.uid() and status='Pending') with check (farmer_id=auth.uid());
create policy "staff admin manage requests" on public.selling_requests for all
using (public.current_role() in ('admin','staff')) with check (public.current_role() in ('admin','staff'));

create policy "request participants read assignments" on public.visit_assignments for select
using (exists(select 1 from public.selling_requests r where r.id=request_id and (r.farmer_id=auth.uid() or public.current_role() in ('admin','staff'))));
create policy "staff admin manage assignments" on public.visit_assignments for all
using (public.current_role() in ('admin','staff')) with check (public.current_role() in ('admin','staff'));

create policy "request participants read history" on public.request_status_history for select
using (exists(select 1 from public.selling_requests r where r.id=request_id and (r.farmer_id=auth.uid() or public.current_role() in ('admin','staff'))));
create policy "staff admin write history" on public.request_status_history for insert
with check (public.current_role() in ('admin','staff'));

create policy "farmer reads own notifications" on public.notifications for select using (farmer_id=auth.uid() or public.current_role() in ('admin','staff'));
create policy "farmer marks own notifications read" on public.notifications for update using (farmer_id=auth.uid()) with check (farmer_id=auth.uid());
create policy "staff admin creates notifications" on public.notifications for insert with check (public.current_role() in ('admin','staff'));

-- Seed season + crop catalogue. Location recommendations are deliberately configurable.
insert into public.seasons(id,name_hi,name_en,start_month,end_month) values
('Kharif','खरीफ','Kharif',6,10),('Rabi','रबी','Rabi',11,3),('Zaid','जायद','Zaid',3,6)
on conflict do nothing;

insert into public.crops(id,name_hi,name_en,season_id) values
('paddy','धान','Paddy','Kharif'),('maize','मक्का','Maize','Kharif'),('soybean','सोयाबीन','Soybean','Kharif'),
('cotton','कपास','Cotton','Kharif'),('bajra','बाजरा','Pearl Millet','Kharif'),('groundnut','मूंगफली','Groundnut','Kharif'),
('wheat','गेहूं','Wheat','Rabi'),('mustard','सरसों','Mustard','Rabi'),('gram','चना','Chickpea','Rabi'),
('barley','जौ','Barley','Rabi'),('peas','मटर','Peas','Rabi'),('lentils','मसूर','Lentils','Rabi'),
('watermelon','तरबूज','Watermelon','Zaid'),('muskmelon','खरबूजा','Muskmelon','Zaid'),('cucumber','खीरा','Cucumber','Zaid'),
('bitter-gourd','करेला','Bitter Gourd','Zaid')
on conflict do nothing;

-- IMPORTANT: promote trusted staff/admin accounts manually after verifying identity:
-- update public.farmers set role='admin' where id='<AUTH_USER_UUID>';
-- Never expose the Supabase service_role key in frontend code.
