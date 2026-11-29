-- Loza & Sokkar baseline schema. Apply only to the chosen ACTIVE Supabase project.
create table if not exists public.products (
 id uuid primary key default gen_random_uuid(), name text not null, description text default '', price numeric(12,2) not null check(price>=0), image_url text default '', category text default '', stock integer not null default 0, active boolean not null default true, created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
create table if not exists public.orders (
 id uuid primary key default gen_random_uuid(), customer_name text not null, phone text not null, address text not null, items jsonb not null default '[]'::jsonb, subtotal numeric(12,2) not null default 0, shipping numeric(12,2) not null default 0, total numeric(12,2) not null default 0, payment_method text not null default 'cod', status text not null default 'pending', created_at timestamptz not null default now()
);
create table if not exists public.payment_methods (
 id uuid primary key default gen_random_uuid(), name text not null, enabled boolean not null default true, instructions text default '', created_at timestamptz not null default now()
);
create table if not exists public.store_settings (
 id text primary key, value jsonb not null default '{}'::jsonb, updated_at timestamptz not null default now()
);
alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.payment_methods enable row level security;
alter table public.store_settings enable row level security;
drop policy if exists "Public read active products" on public.products;
create policy "Public read active products" on public.products for select to anon, authenticated using (active=true);
drop policy if exists "Owner manage products" on public.products;
create policy "Owner manage products" on public.products for all to authenticated using ((select auth.jwt()->'app_metadata'->>'role')='owner') with check ((select auth.jwt()->'app_metadata'->>'role')='owner');
drop policy if exists "Public submit orders" on public.orders;
create policy "Public submit orders" on public.orders for insert to anon, authenticated with check (true);
drop policy if exists "Owner manage orders" on public.orders;
create policy "Owner manage orders" on public.orders for all to authenticated using ((select auth.jwt()->'app_metadata'->>'role')='owner') with check ((select auth.jwt()->'app_metadata'->>'role')='owner');
drop policy if exists "Public read enabled payments" on public.payment_methods;
create policy "Public read enabled payments" on public.payment_methods for select to anon, authenticated using (enabled=true);
drop policy if exists "Owner manage payment methods" on public.payment_methods;
create policy "Owner manage payment methods" on public.payment_methods for all to authenticated using ((select auth.jwt()->'app_metadata'->>'role')='owner') with check ((select auth.jwt()->'app_metadata'->>'role')='owner');
drop policy if exists "Public read store settings" on public.store_settings;
create policy "Public read store settings" on public.store_settings for select to anon, authenticated using (true);
drop policy if exists "Owner manage settings" on public.store_settings;
create policy "Owner manage settings" on public.store_settings for all to authenticated using ((select auth.jwt()->'app_metadata'->>'role')='owner') with check ((select auth.jwt()->'app_metadata'->>'role')='owner');
grant select on public.products, public.payment_methods, public.store_settings to anon, authenticated;
grant insert on public.orders to anon, authenticated;
grant all on public.products, public.orders, public.payment_methods, public.store_settings to authenticated;
