-- Initial schema for the stock and sales system (الفخامة).
-- Multi-tenant: every row belongs to a store; users only see stores they are members of.

create extension if not exists "pgcrypto";

create table if not exists public.stores (
  id          uuid primary key default gen_random_uuid(),
  name        text not null,
  currency    text not null default 'MRU',
  created_at  timestamptz not null default now()
);

create table if not exists public.memberships (
  store_id    uuid not null references public.stores(id) on delete cascade,
  user_id     uuid not null references auth.users(id) on delete cascade,
  role        text not null check (role in ('owner', 'seller')),
  primary key (store_id, user_id)
);

create table if not exists public.products (
  id          uuid primary key default gen_random_uuid(),
  store_id    uuid not null references public.stores(id) on delete cascade,
  name        text not null,
  sku         text,
  cost        numeric(12,2) not null default 0 check (cost >= 0),
  price       numeric(12,2) not null default 0 check (price >= 0),
  qty         integer not null default 0 check (qty >= 0),
  min_qty     integer not null default 5 check (min_qty >= 0),
  archived    boolean not null default false,
  created_at  timestamptz not null default now(),
  unique (store_id, sku)
);

create table if not exists public.customers (
  id          uuid primary key default gen_random_uuid(),
  store_id    uuid not null references public.stores(id) on delete cascade,
  name        text not null,
  phone       text,
  balance     numeric(12,2) not null default 0 check (balance >= 0),
  created_at  timestamptz not null default now()
);

-- Per-store invoice counter, so invoice numbers are gap-free and sequential.
create table if not exists public.invoice_counters (
  store_id    uuid primary key references public.stores(id) on delete cascade,
  last_no     integer not null default 0
);

create table if not exists public.sales (
  id           uuid primary key default gen_random_uuid(),
  store_id     uuid not null references public.stores(id) on delete cascade,
  invoice_no   integer not null,
  customer_id  uuid references public.customers(id) on delete set null,
  payment_type text not null check (payment_type in ('cash', 'credit')),
  total        numeric(12,2) not null default 0,
  cost         numeric(12,2) not null default 0,
  paid         numeric(12,2) not null default 0,
  created_by   uuid references auth.users(id),
  created_at   timestamptz not null default now(),
  unique (store_id, invoice_no)
);

create table if not exists public.sale_items (
  id          uuid primary key default gen_random_uuid(),
  sale_id     uuid not null references public.sales(id) on delete cascade,
  product_id  uuid references public.products(id) on delete set null,
  name        text not null,
  qty         integer not null check (qty > 0),
  price       numeric(12,2) not null,
  cost        numeric(12,2) not null
);

create table if not exists public.purchases (
  id          uuid primary key default gen_random_uuid(),
  store_id    uuid not null references public.stores(id) on delete cascade,
  product_id  uuid references public.products(id) on delete set null,
  qty         integer not null check (qty > 0),
  unit_cost   numeric(12,2) not null check (unit_cost >= 0),
  created_by  uuid references auth.users(id),
  created_at  timestamptz not null default now()
);

create table if not exists public.payments (
  id           uuid primary key default gen_random_uuid(),
  store_id     uuid not null references public.stores(id) on delete cascade,
  customer_id  uuid not null references public.customers(id) on delete cascade,
  amount       numeric(12,2) not null check (amount > 0),
  created_by   uuid references auth.users(id),
  created_at   timestamptz not null default now()
);

-- ---------- access control ----------

create or replace function public.is_member(sid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.memberships m
    where m.store_id = sid and m.user_id = auth.uid()
  );
$$;

create or replace function public.is_owner(sid uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.memberships m
    where m.store_id = sid and m.user_id = auth.uid() and m.role = 'owner'
  );
$$;

alter table public.stores enable row level security;
alter table public.memberships enable row level security;
alter table public.products enable row level security;
alter table public.customers enable row level security;
alter table public.invoice_counters enable row level security;
alter table public.sales enable row level security;
alter table public.sale_items enable row level security;
alter table public.purchases enable row level security;
alter table public.payments enable row level security;

-- Members can read their stores; only owners can change store settings.
create policy stores_select on public.stores for select using (public.is_member(id));
create policy stores_update on public.stores for update using (public.is_owner(id));

create policy memberships_select on public.memberships for select using (user_id = auth.uid() or public.is_owner(store_id));
create policy memberships_write on public.memberships for all using (public.is_owner(store_id)) with check (public.is_owner(store_id));

-- Products and customers: all members read and write; only owners delete.
create policy products_select on public.products for select using (public.is_member(store_id));
create policy products_insert on public.products for insert with check (public.is_member(store_id));
create policy products_update on public.products for update using (public.is_member(store_id));
create policy products_delete on public.products for delete using (public.is_owner(store_id));

create policy customers_select on public.customers for select using (public.is_member(store_id));
create policy customers_insert on public.customers for insert with check (public.is_member(store_id));
create policy customers_update on public.customers for update using (public.is_member(store_id));
create policy customers_delete on public.customers for delete using (public.is_owner(store_id));

-- Sales and payments: members record and read; nothing is edited or deleted by sellers.
create policy sales_select on public.sales for select using (public.is_member(store_id));
create policy sales_insert on public.sales for insert with check (public.is_member(store_id));
create policy sale_items_select on public.sale_items for select using (
  exists (select 1 from public.sales s where s.id = sale_id and public.is_member(s.store_id)));
create policy sale_items_insert on public.sale_items for insert with check (
  exists (select 1 from public.sales s where s.id = sale_id and public.is_member(s.store_id)));

create policy payments_select on public.payments for select using (public.is_member(store_id));
create policy payments_insert on public.payments for insert with check (public.is_member(store_id));

create policy purchases_select on public.purchases for select using (public.is_member(store_id));
create policy purchases_insert on public.purchases for insert with check (public.is_member(store_id));

create policy invoice_counters_all on public.invoice_counters for all using (public.is_member(store_id)) with check (public.is_member(store_id));

-- ---------- business rules in the database ----------

-- Assign the next invoice number for a store.
create or replace function public.next_invoice_no(sid uuid)
returns integer language plpgsql security definer set search_path = public as $$
declare n integer;
begin
  if not public.is_member(sid) then raise exception 'not a member of this store'; end if;
  insert into public.invoice_counters (store_id, last_no) values (sid, 1)
  on conflict (store_id) do update set last_no = public.invoice_counters.last_no + 1
  returning last_no into n;
  return n;
end $$;

-- Record a sale atomically: check stock, decrement it, and update the customer's debt.
create or replace function public.record_sale(
  sid uuid, cust uuid, pay_type text, paid_now numeric, lines jsonb
) returns uuid language plpgsql security definer set search_path = public as $$
declare
  sale_id uuid; total numeric := 0; cost numeric := 0; line jsonb; p public.products%rowtype;
  q integer; inv integer;
begin
  if not public.is_member(sid) then raise exception 'not a member of this store'; end if;
  if pay_type not in ('cash', 'credit') then raise exception 'invalid payment type'; end if;
  if jsonb_array_length(lines) = 0 then raise exception 'empty cart'; end if;

  for line in select * from jsonb_array_elements(lines) loop
    select * into p from public.products where id = (line->>'product_id')::uuid and store_id = sid for update;
    if not found then raise exception 'product not found'; end if;
    q := (line->>'qty')::integer;
    if q < 1 or q > p.qty then raise exception 'not enough stock for %', p.name; end if;
    total := total + q * p.price;
    cost := cost + q * p.cost;
  end loop;

  if pay_type = 'credit' then
    if cust is null then raise exception 'credit sale needs a customer'; end if;
    if paid_now < 0 or paid_now > total then raise exception 'invalid paid amount'; end if;
  end if;
  inv := public.next_invoice_no(sid);

  insert into public.sales (store_id, invoice_no, customer_id, payment_type, total, cost, paid, created_by)
  values (sid, inv, cust, pay_type, total, cost,
          case when pay_type = 'cash' then total else paid_now end, auth.uid())
  returning id into sale_id;

  for line in select * from jsonb_array_elements(lines) loop
    select * into p from public.products where id = (line->>'product_id')::uuid;
    q := (line->>'qty')::integer;
    insert into public.sale_items (sale_id, product_id, name, qty, price, cost)
    values (sale_id, p.id, p.name, q, p.price, p.cost);
    update public.products set qty = qty - q where id = p.id;
  end loop;

  if pay_type = 'credit' then
    update public.customers set balance = balance + (total - paid_now) where id = cust;
  end if;
  return sale_id;
end $$;

grant execute on function public.next_invoice_no(uuid) to authenticated;
grant execute on function public.record_sale(uuid, uuid, text, numeric, jsonb) to authenticated;
