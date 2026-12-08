-- Enforce forward-only order status transitions and immutable terminal states.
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
