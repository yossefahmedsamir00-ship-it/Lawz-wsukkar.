-- Loza & Sokkar / Supabase setup v3
-- Run in Supabase SQL Editor for this project. Replace OWNER_EMAIL_HERE before running.
create extension if not exists pgcrypto;

create table if not exists public.products (
 id uuid primary key default gen_random_uuid(),
 name text not null, category text not null, description text default '',
 price numeric(10,2) not null check(price>=0), stock integer not null default 0 check(stock>=0),
 threshold integer not null default 3 check(threshold>=0), emoji text default '✨',
 image_url text, active boolean not null default true,
 created_at timestamptz not null default now(), updated_at timestamptz not null default now()
);
alter table public.products add column if not exists threshold integer not null default 3;
alter table public.products add column if not exists emoji text default '✨';
alter table public.products add column if not exists description text default '';

create table if not exists public.orders (
 id uuid primary key default gen_random_uuid(), idempotency_key uuid unique, customer_name text not null, phone text not null,
 city text not null, address text not null, notes text, payment_method text,
 status text not null default 'new', total numeric(10,2) not null check(total>=0),
 payment_receipt_path text, payment_status text not null default 'pending',
 items jsonb not null default '[]'::jsonb, created_at timestamptz not null default now()
);
alter table public.orders add column if not exists idempotency_key uuid;
create unique index if not exists orders_idempotency_key_idx on public.orders(idempotency_key) where idempotency_key is not null;
create table if not exists public.messages (
 id uuid primary key default gen_random_uuid(), customer_name text, phone text, email text,
 body text not null, reply text, status text not null default 'new',
 order_id uuid references public.orders(id) on delete set null,
 created_at timestamptz not null default now(), replied_at timestamptz
);
create table if not exists public.payment_methods (
 id uuid primary key default gen_random_uuid(), name text not null, details text,
 method_type text not null default 'manual' check (method_type in ('manual','cash_on_delivery','bank_transfer','wallet','payment_link','other')),
 account_name text, account_identifier text, payment_url text, instructions text,
 sort_order integer not null default 0, requires_receipt boolean not null default false, icon_url text,
 enabled boolean not null default false
);
create table if not exists public.store_settings (
 id boolean primary key default true check(id), store_name text not null default 'Loza & Sokkar',
 settings jsonb not null default '{}'::jsonb
);
create table if not exists public.storefront_settings (
 id boolean primary key default true check (id),
 store_name text not null default 'Loza & Sokkar',
 whatsapp text, instagram text, facebook text, tiktok text,
 updated_at timestamptz not null default now()
);
create table if not exists public.expenses (
 id uuid primary key default gen_random_uuid(),
 title text not null check (length(trim(title)) between 2 and 150),
 amount numeric(10,2) not null check (amount > 0),
 expense_date date not null default current_date,
 notes text not null default '',
 created_at timestamptz not null default now()
);

alter table public.products enable row level security;
alter table public.orders enable row level security;
alter table public.messages enable row level security;
alter table public.payment_methods enable row level security;
alter table public.store_settings enable row level security;
alter table public.storefront_settings enable row level security;
alter table public.expenses enable row level security;

-- Re-runnable policies.
drop policy if exists "public read active products" on public.products;
drop policy if exists "owner manage products" on public.products;
drop policy if exists "customer submit orders" on public.orders;
drop policy if exists "owner manage orders" on public.orders;
drop policy if exists "customer submit messages" on public.messages;
drop policy if exists "owner manage messages" on public.messages;
drop policy if exists "public read enabled payments" on public.payment_methods;
drop policy if exists "owner manage payments" on public.payment_methods;
drop policy if exists "public read store settings" on public.store_settings;
drop policy if exists "public read storefront settings" on public.storefront_settings;
drop policy if exists "owner manage storefront settings" on public.storefront_settings;
drop policy if exists "owner manage expenses" on public.expenses;
drop policy if exists "owner manage settings" on public.store_settings;

-- Public catalog: read-only, active records only.
create policy "public read active products" on public.products for select to anon, authenticated using (active=true);
create policy "public read enabled payments" on public.payment_methods for select to anon, authenticated using (enabled=true);

-- Customer forms may INSERT only; they cannot read other customers' records.
create policy "customer submit orders" on public.orders for insert to anon, authenticated with check (
 length(trim(customer_name)) between 2 and 100
 and length(trim(phone)) between 7 and 30
 and length(trim(city)) between 2 and 100
 and length(trim(address)) between 5 and 500
 and length(coalesce(notes,'')) <= 1000
 and length(coalesce(payment_method,'')) between 2 and 100
 and jsonb_typeof(items)='array'
 and jsonb_array_length(items) between 1 and 30
 and status='new' and total>=0
);
create policy "customer submit messages" on public.messages for insert to anon, authenticated with check (
 length(trim(body)) between 2 and 2000
 and length(coalesce(customer_name,'')) <= 100
 and length(coalesce(phone,'')) between 7 and 30
 and status='new' and reply is null
);

-- Admin access is restricted to users whose app_metadata.role is set to "owner".
-- Set that claim using the SQL statement below after creating the owner's Auth user.
create policy "owner manage products" on public.products for all to authenticated
 using ((auth.jwt()->'app_metadata'->>'role')='owner')
 with check ((auth.jwt()->'app_metadata'->>'role')='owner');
create policy "owner manage orders" on public.orders for all to authenticated
 using ((auth.jwt()->'app_metadata'->>'role')='owner')
 with check ((auth.jwt()->'app_metadata'->>'role')='owner');
create policy "owner manage messages" on public.messages for all to authenticated
 using ((auth.jwt()->'app_metadata'->>'role')='owner')
 with check ((auth.jwt()->'app_metadata'->>'role')='owner');
create policy "owner manage payments" on public.payment_methods for all to authenticated
 using ((auth.jwt()->'app_metadata'->>'role')='owner')
 with check ((auth.jwt()->'app_metadata'->>'role')='owner');
create policy "owner manage settings" on public.store_settings for all to authenticated
 using ((auth.jwt()->'app_metadata'->>'role')='owner')
 with check ((auth.jwt()->'app_metadata'->>'role')='owner');
create policy "public read storefront settings" on public.storefront_settings for select to anon, authenticated using (true);
create policy "owner manage storefront settings" on public.storefront_settings for all to authenticated
 using ((select auth.jwt()->'app_metadata'->>'role')='owner')
 with check ((select auth.jwt()->'app_metadata'->>'role')='owner');
create policy "owner manage expenses" on public.expenses for all to authenticated
 using ((select auth.jwt()->'app_metadata'->>'role')='owner')
 with check ((select auth.jwt()->'app_metadata'->>'role')='owner');

-- Validate stock and calculate order totals from authoritative database prices.
-- The trigger runs only on INSERT; admin status edits use PATCH and do not decrement stock again.
create schema if not exists private;
create or replace function private.loza_validate_order_before_insert()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
 item jsonb;
 product_id_value uuid;
 quantity_value integer;
 product_row record;
 normalized_items jsonb := '[]'::jsonb;
 calculated_total numeric(10,2) := 0;
begin
 if pg_trigger_depth() < 1 then raise exception 'This function is trigger-only'; end if;
 if jsonb_typeof(new.items) <> 'array' or jsonb_array_length(new.items) < 1 or jsonb_array_length(new.items) > 30 then
  raise exception 'Invalid order items';
 end if;
 if not exists (
  select 1 from public.payment_methods
  where name = trim(coalesce(new.payment_method,'')) and enabled = true
 ) then
  raise exception 'Selected payment method is unavailable';
 end if;
 for item in select value from jsonb_array_elements(new.items)
 loop
  begin
   product_id_value := (item->>'product_id')::uuid;
   quantity_value := coalesce(nullif(item->>'quantity','')::integer, nullif(item->>'qty','')::integer, 0);
  exception when others then
   raise exception 'Invalid product or quantity in order';
  end;
  if quantity_value < 1 or quantity_value > 30 then raise exception 'Invalid product quantity'; end if;
  select id,name,price,stock into product_row
   from public.products
   where id=product_id_value and active=true
   for update;
  if not found then raise exception 'Product is unavailable'; end if;
  if product_row.stock < quantity_value then raise exception 'Insufficient stock for %',product_row.name; end if;
  update public.products set stock=stock-quantity_value,updated_at=now() where id=product_id_value;
  calculated_total := calculated_total + product_row.price * quantity_value;
  normalized_items := normalized_items || jsonb_build_array(jsonb_build_object(
   'product_id',product_row.id,'name',product_row.name,'quantity',quantity_value,'price',product_row.price
  ));
 end loop;
 new.items := normalized_items;
 new.total := calculated_total;
 return new;
end;
$$;
revoke all on function private.loza_validate_order_before_insert() from public, anon, authenticated;

-- Explicit Data API grants; RLS above remains the row-level security boundary.
grant usage on schema public to anon, authenticated;
grant select on public.products, public.payment_methods, public.storefront_settings to anon, authenticated;
grant insert on public.orders, public.messages to anon, authenticated;
grant select, insert, update, delete on public.products, public.orders, public.messages,
 public.payment_methods, public.store_settings, public.storefront_settings to authenticated;
revoke all on public.store_settings from anon, public;
revoke all on public.storefront_settings from public;
revoke insert, update, delete on public.storefront_settings from anon;
revoke all on public.expenses from anon, public;
grant select, insert, update, delete on public.expenses to authenticated;

create index if not exists products_active_idx on public.products(active);
create index if not exists products_created_at_idx on public.products(created_at desc);
create index if not exists orders_created_at_idx on public.orders(created_at desc);
create index if not exists messages_created_at_idx on public.messages(created_at desc);
create index if not exists expenses_expense_date_idx on public.expenses(expense_date desc);

-- Copy only storefront display/contact fields to the public projection.
insert into public.storefront_settings(id, store_name, whatsapp, instagram, facebook, tiktok)
select true, store_name, settings->>'whatsapp', settings->>'instagram',
       settings->>'facebook', settings->>'tiktok'
from public.store_settings where id = true
on conflict (id) do update set
 store_name=excluded.store_name, whatsapp=excluded.whatsapp,
 instagram=excluded.instagram, facebook=excluded.facebook,
 tiktok=excluded.tiktok, updated_at=now();

-- Mark exactly one existing Supabase Auth user as the owner:
-- update auth.users
-- set raw_app_meta_data = coalesce(raw_app_meta_data,'{}'::jsonb) || '{"role":"owner"}'::jsonb
-- where email = 'OWNER_EMAIL_HERE';

-- Product image bucket. Public users can view images; only owner can upload/change/delete.
insert into storage.buckets (id,name,public)
values ('loza-products','loza-products',true)
on conflict (id) do update set public=true;
drop policy if exists "public view Loza product images" on storage.objects;
drop policy if exists "owner upload Loza product images" on storage.objects;
drop policy if exists "owner update Loza product images" on storage.objects;
drop policy if exists "owner delete Loza product images" on storage.objects;
create policy "public view Loza product images" on storage.objects for select to anon,authenticated
 using (bucket_id='loza-products');
create policy "owner upload Loza product images" on storage.objects for insert to authenticated
 with check (bucket_id='loza-products' and (auth.jwt()->'app_metadata'->>'role')='owner');
create policy "owner update Loza product images" on storage.objects for update to authenticated
 using (bucket_id='loza-products' and (auth.jwt()->'app_metadata'->>'role')='owner')
 with check (bucket_id='loza-products' and (auth.jwt()->'app_metadata'->>'role')='owner');
create policy "owner delete Loza product images" on storage.objects for delete to authenticated
 using (bucket_id='loza-products' and (auth.jwt()->'app_metadata'->>'role')='owner');

-- Least-privilege Data API grants. RLS remains the row-level authorization boundary.
revoke all privileges on table public.products, public.orders, public.messages,
 public.payment_methods, public.store_settings, public.storefront_settings, public.expenses
 from anon, authenticated, public;
grant select on table public.products, public.payment_methods, public.storefront_settings to anon;
grant insert on table public.orders, public.messages to anon;
grant select, insert, update, delete on table public.products, public.orders, public.messages,
 public.payment_methods, public.store_settings, public.storefront_settings, public.expenses to authenticated;
grant usage on schema public to anon, authenticated;


-- Restore reserved stock once when an order is cancelled before shipment.
create or replace function private.loza_restore_stock_on_order_cancel()
returns trigger
language plpgsql
security definer
set search_path = pg_catalog, public
as $$
declare
  item jsonb;
  product_id_value uuid;
  quantity_value integer;
begin
  if old.status = new.status then
    return new;
  end if;

  if old.status = 'cancelled' then
    raise exception 'Cancelled orders are final and cannot be reopened';
  elsif old.status = 'delivered' then
    raise exception 'Delivered orders are final and cannot be changed';
  elsif old.status = 'shipped' and new.status <> 'delivered' then
    raise exception 'Shipped orders can only move to delivered';
  elsif old.status = 'preparing' and new.status not in ('shipped', 'cancelled') then
    raise exception 'Preparing orders can only be shipped or cancelled';
  elsif old.status = 'new' and new.status not in ('preparing', 'cancelled') then
    raise exception 'New orders can only move to preparing or cancelled';
  elsif old.status not in ('new', 'preparing', 'shipped', 'delivered', 'cancelled') then
    raise exception 'Unsupported order status transition';
  end if;

  if new.status = 'cancelled' then
    for item in
      select value from jsonb_array_elements(coalesce(old.items, '[]'::jsonb))
    loop
      product_id_value := (item->>'product_id')::uuid;
      quantity_value := coalesce(nullif(item->>'quantity','')::integer,
                                 nullif(item->>'qty','')::integer, 0);
      if quantity_value > 0 then
        update public.products
        set stock = stock + quantity_value, updated_at = now()
        where id = product_id_value;
      end if;
    end loop;
  end if;

  return new;
end;
$$;

revoke all on function private.loza_restore_stock_on_order_cancel() from public, anon, authenticated;
drop trigger if exists loza_restore_stock_on_order_cancel_trigger on public.orders;
create trigger loza_restore_stock_on_order_cancel_trigger
before update of status on public.orders
for each row execute function private.loza_restore_stock_on_order_cancel();
