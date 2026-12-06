-- Espiralomania controlada só pelo mestre (nível 0 a 4).
-- Rode uma vez no Supabase: SQL Editor → New query → colar → Run.

alter table public.fichas
  add column if not exists espiral_mestre int not null default 0
  check (espiral_mestre between 0 and 4);

-- listar_fichas passa a devolver o nível (precisa recriar porque o retorno mudou)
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

-- Mestre muda o nível de espiralomania de uma ficha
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

revoke all on function public.listar_fichas(text) from public;
revoke all on function public.marcar_espiral(text, uuid, int) from public;
grant execute on function public.listar_fichas(text) to anon, authenticated;
grant execute on function public.marcar_espiral(text, uuid, int) to anon, authenticated;
