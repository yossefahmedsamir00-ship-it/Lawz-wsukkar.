-- Loza & Sokkar schema draft for Supabase. Review and deploy only after owner approval.
create extension if not exists pgcrypto;
create table if not exists public.products (
 id uuid primary key default gen_random_uuid(), name text not null, category text not null,
 description text default '', price numeric(10,2) not null check(price>=0), stock integer not null default 0 check(stock>=0),
 image_url text, active boolean not null default true, created_at timestamptz not null default now(), updated_at timestamptz not null default now());
create table if not exists public.orders (
 id uuid primary key default gen_random_uuid(), customer_name text not null, phone text not null,
 city text not null, address text not null, notes text, payment_method text, status text not null default 'new',
 total numeric(10,2) not null check(total>=0), items jsonb not null default '[]'::jsonb,
 created_at timestamptz not null default now());
create table if not exists public.messages (
 id uuid primary key default gen_random_uuid(), customer_name text, phone text, email text,
 body text not null, reply text, status text not null default 'new',
 order_id uuid references public.orders(id) on delete set null, created_at timestamptz not null default now(), replied_at timestamptz);
create table if not exists public.payment_methods (
 id uuid primary key default gen_random_uuid(), name text not null, details text, enabled boolean not null default false);
create table if not exists public.store_settings (
 id boolean primary key default true check(id), store_name text not null default 'Loza & Sokkar', settings jsonb not null default '{}'::jsonb);
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.messages enable row level security;
alter table public.payment_methods enable row level security;
alter table public.store_settings enable row level security;
-- Public storefront can read active products and enabled payment methods only.
create policy "public read active products" on public.products for select using (active=true);
create policy "public read enabled payments" on public.payment_methods for select using (enabled=true);
-- Customers can submit orders/messages, but cannot read customer records.
create policy "customer submit orders" on public.orders for insert with check (
 length(trim(customer_name)) between 2 and 100 and length(trim(phone)) between 7 and 30 and
 length(trim(city)) between 2 and 100 and length(trim(address)) between 5 and 500 and
 length(coalesce(notes,'')) <= 1000 and jsonb_typeof(items)='array' and jsonb_array_length(items) between 1 and 30 and
 status='new' and total>=0);
create policy "customer submit messages" on public.messages for insert with check (
 length(trim(body)) between 2 and 2000 and length(coalesce(customer_name,'')) <= 100 and
 length(coalesce(phone,'')) between 7 and 30 and status='new' and reply is null);
-- Owner-only policies must be configured using the actual owner's Supabase auth UID before deployment.
-- Replace OWNER_UID_HERE and execute these policies after creating the owner account.
-- create policy "owner manage products" on public.products for all to authenticated using (auth.uid() = 'OWNER_UID_HERE'::uuid) with check (auth.uid() = 'OWNER_UID_HERE'::uuid);
-- create policy "owner manage orders" on public.orders for all to authenticated using (auth.uid() = 'OWNER_UID_HERE'::uuid) with check (auth.uid() = 'OWNER_UID_HERE'::uuid);
-- create policy "owner manage messages" on public.messages for all to authenticated using (auth.uid() = 'OWNER_UID_HERE'::uuid) with check (auth.uid() = 'OWNER_UID_HERE'::uuid);
-- create policy "owner manage payments" on public.payment_methods for all to authenticated using (auth.uid() = 'OWNER_UID_HERE'::uuid) with check (auth.uid() = 'OWNER_UID_HERE'::uuid);
-- create policy "owner manage settings" on public.store_settings for all to authenticated using (auth.uid() = 'OWNER_UID_HERE'::uuid) with check (auth.uid() = 'OWNER_UID_HERE'::uuid);

-- Indexes for admin order/message inboxes and storefront catalog.
create index if not exists products_active_idx on public.products(active);
create index if not exists orders_created_at_idx on public.orders(created_at desc);
create index if not exists messages_created_at_idx on public.messages(created_at desc);
