-- Vila dos Caramujos · banco das fichas
-- Rode tudo no Supabase: SQL Editor → New query → colar → Run.
-- ANTES de rodar, troque a senha do mestre na linha marcada.

create extension if not exists pgcrypto with schema extensions;

-- Fichas. Ninguém lê ou escreve direto na tabela: só pelas funções abaixo.
create table if not exists public.fichas (
  id          uuid primary key,
  key_hash    text not null,
  tipo        text not null default 'local',
  data        jsonb not null,
  espiral_mestre int not null default 0 check (espiral_mestre between 0 and 4),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
alter table public.fichas enable row level security;

create table if not exists public.config (
  k text primary key,
  v text not null
);
alter table public.config enable row level security;

-- >>> TROQUE A SENHA DO MESTRE AQUI <<<
insert into public.config (k, v)
values ('mestre', extensions.crypt('troque-esta-senha', extensions.gen_salt('bf')))
on conflict (k) do update set v = excluded.v;

-- Jogador salva a própria ficha (cria na primeira vez).
create or replace function public.salvar_ficha(p_id uuid, p_key text, p_tipo text, p_data jsonb)
returns timestamptz
language plpgsql security definer set search_path = public
as $$
declare r public.fichas; t timestamptz := now();
begin
  if p_key is null or length(p_key) < 16 then raise exception 'chave inválida'; end if;
  if octet_length(p_data::text) > 2000000 then raise exception 'ficha grande demais'; end if;
  select * into r from public.fichas where id = p_id;
  if not found then
    insert into public.fichas (id, key_hash, tipo, data, updated_at)
    values (p_id, extensions.crypt(p_key, extensions.gen_salt('bf')), coalesce(p_tipo, 'local'), p_data, t);
  elsif r.key_hash = extensions.crypt(p_key, r.key_hash) then
    update public.fichas set data = p_data, tipo = coalesce(p_tipo, tipo), updated_at = t where id = p_id;
  else
    raise exception 'chave errada';
  end if;
  return t;
end $$;

-- Jogador abre a ficha em outro aparelho com o código.
create or replace function public.carregar_ficha(p_id uuid, p_key text)
returns table (tipo text, data jsonb, updated_at timestamptz)
language plpgsql security definer set search_path = public
as $$
declare r public.fichas;
begin
  select * into r from public.fichas f where f.id = p_id;
  if not found then return; end if;
  if r.key_hash <> extensions.crypt(p_key, r.key_hash) then raise exception 'chave errada'; end if;
  return query select r.tipo, r.data, r.updated_at;
end $$;

-- Mestre vê todas as fichas (com o nível de espiralomania, que só o mestre controla).
drop function if exists public.listar_fichas(text);
create function public.listar_fichas(p_senha text)
returns table (id uuid, tipo text, data jsonb, updated_at timestamptz, espiral int)
language plpgsql security definer set search_path = public
as $$
declare h text;
begin
  select v into h from public.config where k = 'mestre';
  if h is null or h <> extensions.crypt(p_senha, h) then raise exception 'senha errada'; end if;
  return query select f.id, f.tipo, f.data, f.updated_at, f.espiral_mestre from public.fichas f order by f.updated_at desc;
end $$;

-- Mestre muda o nível de espiralomania de uma ficha (0 a 4).
create or replace function public.marcar_espiral(p_senha text, p_id uuid, p_nivel int)
returns int
language plpgsql security definer set search_path = public
as $$
declare h text;
begin
  select v into h from public.config where k = 'mestre';
  if h is null or h <> extensions.crypt(p_senha, h) then raise exception 'senha errada'; end if;
  if p_nivel < 0 or p_nivel > 4 then raise exception 'nível vai de 0 a 4'; end if;
  update public.fichas set espiral_mestre = p_nivel where id = p_id;
  return p_nivel;
end $$;

-- Regras só do mestre: o texto vem de migracao-regras-mestre.sql
create or replace function public.regras_mestre(p_senha text)
returns text
language plpgsql security definer set search_path = public
as $$
declare h text; r text;
begin
  select v into h from public.config where k = 'mestre';
  if h is null or h <> extensions.crypt(p_senha, h) then raise exception 'senha errada'; end if;
  select v into r from public.config where k = 'regras_mestre';
  return coalesce(r, '');
end $$;

-- Mestre apaga uma ficha (testes, personagens mortos...).
create or replace function public.apagar_ficha(p_senha text, p_id uuid)
returns void
language plpgsql security definer set search_path = public
as $$
declare h text;
begin
  select v into h from public.config where k = 'mestre';
  if h is null or h <> extensions.crypt(p_senha, h) then raise exception 'senha errada'; end if;
  delete from public.fichas where id = p_id;
end $$;

revoke all on function public.salvar_ficha(uuid, text, text, jsonb) from public;
revoke all on function public.carregar_ficha(uuid, text) from public;
revoke all on function public.listar_fichas(text) from public;
revoke all on function public.apagar_ficha(text, uuid) from public;
revoke all on function public.marcar_espiral(text, uuid, int) from public;
revoke all on function public.regras_mestre(text) from public;
grant execute on function public.salvar_ficha(uuid, text, text, jsonb) to anon, authenticated;
grant execute on function public.carregar_ficha(uuid, text) to anon, authenticated;
grant execute on function public.listar_fichas(text) to anon, authenticated;
grant execute on function public.apagar_ficha(text, uuid) to anon, authenticated;
grant execute on function public.marcar_espiral(text, uuid, int) to anon, authenticated;
grant execute on function public.regras_mestre(text) to anon, authenticated;
