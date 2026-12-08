-- Dynamic payment methods and private customer payment receipts.
alter table public.payment_methods
  add column if not exists method_type text not null default 'manual',
  add column if not exists account_name text,
  add column if not exists account_identifier text,
  add column if not exists payment_url text,
  add column if not exists instructions text,
  add column if not exists sort_order integer not null default 0,
  add column if not exists requires_receipt boolean not null default false,
  add column if not exists icon_url text;

alter table public.orders
  add column if not exists payment_receipt_path text,
  add column if not exists payment_status text not null default 'pending';

alter table public.payment_methods
  drop constraint if exists payment_methods_method_type_check;
alter table public.payment_methods
  add constraint payment_methods_method_type_check
  check (method_type in ('manual','cash_on_delivery','bank_transfer','wallet','payment_link','other'));

insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('loza-payment-receipts','loza-payment-receipts',false,5242880,array['image/jpeg','image/png','image/webp','application/pdf'])
on conflict (id) do update set public=false,file_size_limit=5242880,
  allowed_mime_types=array['image/jpeg','image/png','image/webp','application/pdf'];

drop policy if exists "customers upload payment receipts" on storage.objects;
create policy "customers upload payment receipts"
on storage.objects for insert to anon,authenticated
with check (
  bucket_id='loza-payment-receipts'
  and storage.extension(name)=any(array['jpg','jpeg','png','webp','pdf'])
  and (metadata->>'size')::bigint<=5242880
);

drop policy if exists "owner read payment receipts" on storage.objects;
create policy "owner read payment receipts"
on storage.objects for select to authenticated
using (bucket_id='loza-payment-receipts' and (select auth.jwt()->'app_metadata'->>'role')='owner');

drop policy if exists "owner delete payment receipts" on storage.objects;
create policy "owner delete payment receipts"
on storage.objects for delete to authenticated
using (bucket_id='loza-payment-receipts' and (select auth.jwt()->'app_metadata'->>'role')='owner');
