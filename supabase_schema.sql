create extension if not exists pgcrypto;

create table if not exists public.profiles(
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text,
  role text not null default 'Участник' check(role in ('Участник','Преподаватель','Администратор')),
  team_name text,
  created_at timestamptz default now()
);
create table if not exists public.planner_items(
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  title text not null,
  done boolean default false,
  due text,
  created_at timestamptz default now()
);
create table if not exists public.user_notes(
  user_id uuid primary key references auth.users(id) on delete cascade,
  body text default '',
  updated_at timestamptz default now()
);

alter table public.profiles enable row level security;
alter table public.planner_items enable row level security;
alter table public.user_notes enable row level security;

-- Участник может только читать свой профиль. Роли меняются организатором в панели Supabase.
create policy "profile select own" on public.profiles for select using(auth.uid()=id);
create policy "planner own" on public.planner_items for all using(auth.uid()=user_id) with check(auth.uid()=user_id);
create policy "notes own" on public.user_notes for all using(auth.uid()=user_id) with check(auth.uid()=user_id);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path=public as $$
begin
  insert into public.profiles(id,display_name) values(new.id,coalesce(new.raw_user_meta_data->>'display_name',''));
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

-- В браузер разрешено помещать только anon/public key. service_role key хранится только на сервере.
