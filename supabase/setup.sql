-- CyberBear 2027: anonymous classroom sessions.
-- Run once in your Supabase project's SQL Editor. Does not touch other app tables.
begin;
create schema if not exists cyberbear_private;
revoke all on schema cyberbear_private from public, anon, authenticated;
create extension if not exists pgcrypto with schema extensions;

create table if not exists cyberbear_private.lessons (
 id uuid primary key default gen_random_uuid(),
 code text not null unique check (code ~ '^[0-9]{6}$'),
 teacher_hash text not null unique,
 grade integer not null check (grade between 1 and 4),
 created timestamptz not null default now(),
 active boolean not null default true
);
create table if not exists cyberbear_private.pupils (
 id uuid primary key default gen_random_uuid(),
 lesson_id uuid not null references cyberbear_private.lessons(id) on delete cascade,
 token_hash text not null unique,
 number integer not null,
 missions integer not null default 0,
 steps integer not null default 0,
 room text not null default 'Цифровая тропа',
 ornaments integer not null default 0,
 updated timestamptz not null default now(),
 unique (lesson_id, number)
);
alter table cyberbear_private.lessons enable row level security;
alter table cyberbear_private.pupils enable row level security;
revoke all on all tables in schema cyberbear_private from public, anon, authenticated;

create or replace function cyberbear_private.hash_token(t text) returns text
language sql immutable strict set search_path = '' as $$
 select encode(extensions.digest(t,'sha256'),'hex')
$$;
create or replace function public.cb_create_lesson(p_grade integer) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare t text; c text; a uuid;
begin
 if p_grade is null or p_grade not between 1 and 4 then return jsonb_build_object('error','Выбери класс.'); end if;
 delete from cyberbear_private.lessons where created < now()-interval '12 hours';
 t := gen_random_uuid()::text || gen_random_uuid()::text;
 for i in 1..10 loop
   c := lpad((100000+floor(random()*900000))::int::text,6,'0');
   insert into cyberbear_private.lessons(code,teacher_hash,grade)
    values(c,cyberbear_private.hash_token(t),p_grade) on conflict(code) do nothing returning id into a;
   if a is not null then return jsonb_build_object('code',c,'token',t,'grade',p_grade); end if;
 end loop;
 return jsonb_build_object('error','Не удалось создать код. Попробуйте ещё раз.');
end$$;

create or replace function public.cb_join_lesson(p_code text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare l cyberbear_private.lessons%rowtype; t text; n integer;
begin
 if p_code is null or p_code !~ '^[0-9]{6}$' then return jsonb_build_object('error','Код состоит из шести цифр.'); end if;
 select * into l from cyberbear_private.lessons where code=p_code and active and created>now()-interval '12 hours' for update;
 if not found then return jsonb_build_object('error','Урок не найден или уже закончился.'); end if;
 select coalesce(max(number),0)+1 into n from cyberbear_private.pupils where lesson_id=l.id;
 if n>100 then return jsonb_build_object('error','В уроке уже 100 участников.'); end if;
 t := gen_random_uuid()::text || gen_random_uuid()::text;
 insert into cyberbear_private.pupils(lesson_id,token_hash,number) values(l.id,cyberbear_private.hash_token(t),n);
 return jsonb_build_object('token',t,'number',n,'grade',l.grade);
end$$;

create or replace function public.cb_update_progress(p_token text,p_steps integer,p_missions integer,p_room text,p_ornaments integer)
returns jsonb language plpgsql security definer set search_path = '' as $$
begin
 if p_token is null or length(p_token)<>72 then return jsonb_build_object('error','Войди по коду урока.'); end if;
 if p_steps is null or p_steps not between 0 and 37 or p_missions is null or p_missions not between 0 and 8
 or p_ornaments is null or p_ornaments not between 0 and 24 or p_room is null or p_room not in
 ('Цифровая тропа','Карта','Дом КиберМишки','Новогодняя почта','Лес алгоритмов','Мастерская игрушек','Секретное хранилище','Лаборатория ИИ','Детективное агентство','Киберёлка') then
 return jsonb_build_object('error','Некорректный прогресс.'); end if;
 update cyberbear_private.pupils p set steps=greatest(p.steps,p_steps),missions=greatest(p.missions,p_missions),
 room=p_room,ornaments=greatest(p.ornaments,p_ornaments),updated=now()
 from cyberbear_private.lessons l where p.lesson_id=l.id and l.active and l.created>now()-interval '12 hours' and p.token_hash=cyberbear_private.hash_token(p_token);
 if not found then return jsonb_build_object('error','Урок завершён.','closed',true); end if;
 return jsonb_build_object('ok',true);
end$$;

create or replace function public.cb_ranking(p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare l cyberbear_private.lessons%rowtype; players jsonb;
begin
 if p_token is null or length(p_token)<>72 then return jsonb_build_object('error','Открой пульт учителя.'); end if;
 select * into l from cyberbear_private.lessons where teacher_hash=cyberbear_private.hash_token(p_token) and created>now()-interval '12 hours';
 if not found then return jsonb_build_object('error','Сессия истекла. Создайте новый урок.'); end if;
 select coalesce(jsonb_agg(jsonb_build_object('number',number,'missions',missions,'steps',steps,'room',room,'ornaments',ornaments)
 order by missions desc,steps desc,ornaments desc,number asc),'[]'::jsonb) into players from cyberbear_private.pupils where lesson_id=l.id;
 return jsonb_build_object('active',l.active,'players',players);
end$$;

create or replace function public.cb_close_lesson(p_token text) returns jsonb
language plpgsql security definer set search_path = '' as $$
begin
 if p_token is null or length(p_token)<>72 then return jsonb_build_object('error','Открой пульт учителя.'); end if;
 update cyberbear_private.lessons set active=false where teacher_hash=cyberbear_private.hash_token(p_token) and created>now()-interval '12 hours';
 if not found then return jsonb_build_object('error','Сессия истекла.'); end if;
 return jsonb_build_object('ok',true);
end$$;

revoke all on function public.cb_create_lesson(integer) from public;
revoke all on function public.cb_join_lesson(text) from public;
revoke all on function public.cb_update_progress(text,integer,integer,text,integer) from public;
revoke all on function public.cb_ranking(text) from public;
revoke all on function public.cb_close_lesson(text) from public;
grant execute on function public.cb_create_lesson(integer) to anon,authenticated;
grant execute on function public.cb_join_lesson(text) to anon,authenticated;
grant execute on function public.cb_update_progress(text,integer,integer,text,integer) to anon,authenticated;
grant execute on function public.cb_ranking(text) to anon,authenticated;
grant execute on function public.cb_close_lesson(text) to anon,authenticated;
commit;
notify pgrst,'reload schema';
