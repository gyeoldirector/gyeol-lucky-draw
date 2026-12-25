-- GYEOL CLINIC Lucky Draw: run this entire script in Supabase SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.lucky_draw_admins (
  user_id uuid primary key references auth.users(id) on delete cascade
);
create table if not exists public.lucky_draw_prizes (
  id bigint generated always as identity primary key,
  prize_name text not null unique,
  total integer not null check (total >= 0),
  remaining integer not null check (remaining >= 0 and remaining <= total)
);
create table if not exists public.lucky_draw_customers (
  id uuid primary key default gen_random_uuid(),
  customer_name text not null,
  phone text not null unique,
  consent boolean not null check (consent = true),
  consented_at timestamptz not null default now(),
  created_at timestamptz not null default now()
);
create table if not exists public.lucky_draw_entries (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null unique references public.lucky_draw_customers(id),
  prize_id bigint not null references public.lucky_draw_prizes(id),
  created_at timestamptz not null default now()
);

insert into public.lucky_draw_prizes(prize_name,total,remaining) values
('Sylfirm X 1 ครั้ง',1,1),
('Vitaran 1 CC',3,3),
('Skin Tox',3,3),
('ทรีทเมนต์ผิว 9 ขั้นตอน',5,5),
('ทรีทเมนต์ผิว 4 ขั้นตอน',10,10),
('ดริปผิว',8,8),
('เลเซอร์ขน',10,10),
('มาสก์บำรุงผิวหน้า',10,10)
on conflict(prize_name) do update set total=excluded.total, remaining=least(public.lucky_draw_prizes.remaining,excluded.total);

alter table public.lucky_draw_admins enable row level security;
alter table public.lucky_draw_prizes enable row level security;
alter table public.lucky_draw_customers enable row level security;
alter table public.lucky_draw_entries enable row level security;
-- No direct table access to anon/authenticated. Access is only through controlled functions.
revoke all on public.lucky_draw_admins, public.lucky_draw_prizes, public.lucky_draw_customers, public.lucky_draw_entries from anon, authenticated;

create or replace function public.public_prize_status()
returns jsonb language sql security definer set search_path=public as $$
 select jsonb_build_object(
  'total',coalesce(sum(total),0),
  'remaining',coalesce(sum(remaining),0),
  'prizes',coalesce(jsonb_agg(jsonb_build_object('name',prize_name,'total',total,'remaining',remaining) order by id),'[]'::jsonb)
 ) from public.lucky_draw_prizes;
$$;

create or replace function public.register_lucky_draw_customer(p_name text,p_phone text,p_consent boolean)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_id uuid;
begin
 if p_consent is distinct from true then raise exception 'Consent is required'; end if;
 if length(trim(coalesce(p_name,''))) not between 2 and 100 then raise exception 'Invalid name'; end if;
 if length(regexp_replace(coalesce(p_phone,''),'[^0-9]','','g')) not between 9 and 12 then raise exception 'Invalid phone'; end if;
 insert into public.lucky_draw_customers(customer_name,phone,consent)
 values(trim(p_name),regexp_replace(p_phone,'[^0-9+]','','g'),true)
 returning id into v_id;
 return jsonb_build_object('participant_id',v_id);
exception when unique_violation then raise exception 'duplicate phone registration'; end;
$$;

create or replace function public.draw_lucky_prize(p_participant_id uuid)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_prize public.lucky_draw_prizes%rowtype; v_customer uuid;
begin
 perform pg_advisory_xact_lock(hashtext('gyeol-lucky-draw-global'));
 select id into v_customer from public.lucky_draw_customers where id=p_participant_id;
 if v_customer is null then raise exception 'Invalid registration'; end if;
 if exists(select 1 from public.lucky_draw_entries where customer_id=v_customer) then raise exception 'Already drawn'; end if;
 select * into v_prize from public.lucky_draw_prizes where remaining>0 order by random() limit 1 for update;
 if v_prize.id is null then raise exception 'No prizes remaining'; end if;
 update public.lucky_draw_prizes set remaining=remaining-1 where id=v_prize.id;
 insert into public.lucky_draw_entries(customer_id,prize_id) values(v_customer,v_prize.id);
 return jsonb_build_object('prize_name',v_prize.prize_name);
end;
$$;

create or replace function public.admin_lucky_draw_entries()
returns table(created_at timestamptz,customer_name text,phone text,prize_name text)
language plpgsql security definer set search_path=public as $$
begin
 if not exists(select 1 from public.lucky_draw_admins where user_id=auth.uid()) then raise exception 'Not authorized'; end if;
 return query select e.created_at,c.customer_name,c.phone,p.prize_name
 from public.lucky_draw_entries e join public.lucky_draw_customers c on c.id=e.customer_id
 join public.lucky_draw_prizes p on p.id=e.prize_id order by e.created_at desc;
end;
$$;

grant execute on function public.public_prize_status() to anon,authenticated;
grant execute on function public.register_lucky_draw_customer(text,text,boolean) to anon,authenticated;
grant execute on function public.draw_lucky_prize(uuid) to anon,authenticated;
grant execute on function public.admin_lucky_draw_entries() to authenticated;

-- After creating the first admin user in Supabase Authentication, add their UUID:
-- insert into public.lucky_draw_admins(user_id) values ('PASTE_AUTH_USER_UUID_HERE');
