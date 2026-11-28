-- Loza & Sokkar initial Supabase schema sketch (review and apply in Supabase SQL editor)
create table if not exists public.products (
 id uuid primary key default gen_random_uuid(),
 name text not null,
 category text not null,
 price numeric(10,2) not null check(price >= 0),
 stock integer not null default 0 check(stock >= 0),
 low_stock_threshold integer not null default 3 check(low_stock_threshold >= 0),
 sku text unique,
 active boolean not null default true,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create table if not exists public.orders (
 id uuid primary key default gen_random_uuid(),
 customer_name text not null,
 phone text not null,
 address text not null,
 notes text,
 status text not null default 'new',
 total numeric(10,2) not null check(total >= 0),
 created_at timestamptz not null default now()
);
create table if not exists public.order_items (
 id uuid primary key default gen_random_uuid(),
 order_id uuid not null references public.orders(id) on delete cascade,
 product_id uuid references public.products(id),
 product_name text not null,
 unit_price numeric(10,2) not null check(unit_price >= 0),
 quantity integer not null check(quantity > 0)
);
create table if not exists public.stock_movements (
 id uuid primary key default gen_random_uuid(),
 product_id uuid not null references public.products(id),
 movement_type text not null check(movement_type in ('restock','sale','adjustment','reservation','release')),
 quantity integer not null,
 note text,
 created_at timestamptz not null default now()
);
create table if not exists public.notifications (
 id uuid primary key default gen_random_uuid(),
 title text not null,
 body text not null,
 kind text not null,
 read_at timestamptz,
 created_at timestamptz not null default now()
);
-- Enable RLS before production and define owner-only policies.
-- Do not expose service-role keys in browser code.
