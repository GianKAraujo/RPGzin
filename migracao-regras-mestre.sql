-- Regras só do mestre (espiralomania), protegidas pela senha do mestre.
-- O texto fica no banco, e não no site, porque o código do site é público.
-- Rode no Supabase: SQL Editor → New query → colar → Run.
-- Pra mudar o texto depois, edite o trecho entre $rm$ e rode de novo.

insert into public.config (k, v) values ('regras_mestre', $rm$
<h2>Espiralomania</h2>
<p>A fascinação por espirais. É um <b>trauma</b>: o mestre anota o nível e <b>não conta pro jogador</b>, só descreve os sintomas.</p>
<table><thead><tr><th>Nível</th><th>O que acontece</th></tr></thead><tbody>
<tr><td>1 · Padrões</td><td>Começa a enxergar padrões com muito mais facilidade.</td></tr>
<tr><td>2 · Atração</td><td>Se sente atraído pela espiral e enxerga ela em todo lugar, quase naturalmente. Começa a sentir um chamado.</td></tr>
<tr><td>3 · Formas</td><td>O chamado fica mais intenso. Quer estar o mais perto possível da espiral e nada mais. Sem espirais por perto, faz as próprias, com os olhos ou até com a língua.</td></tr>
<tr><td>4 · Fim</td><td>A espiral clama por ele. Estar perto não basta: ele precisa <b>ser</b> a espiral.</td></tr>
</tbody></table>
<h3>Ganhar nível</h3>
<p>Chegou a <b>0 PD</b>: teste de trauma normal (Emoção + Disciplina, DT 7, +3 a cada teste na mesma cena). Se <b>falhar</b> e o que zerou o PD foi <b>coisa da espiral</b> (o quarto do Osmar, um caramujo, o farol…), em vez da tabela de traumas sobe <b>+1 nível</b>. Outro horror: tabela de traumas normal.</p>
<h3>Descer nível</h3>
<p>Uma vez por <b>descanso longo</b>, longe de qualquer espiral: <b>Disciplina DT 10</b>. Passou, desce 1 nível. <b>Nível 4 é permanente.</b></p>
<h3>Escapulário</h3>
<p>Ler a reza recupera <b>1d4 PD</b>, mas faz <b>Disciplina DT 7</b>. Falhou, sobe <b>+1 nível</b>. Uma vez por cena, gasta uma ação.</p>
$rm$)
on conflict (k) do update set v = excluded.v;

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

revoke all on function public.regras_mestre(text) from public;
grant execute on function public.regras_mestre(text) to anon, authenticated;
