# Vila dos Caramujos · site das fichas

Site estático (GitHub Pages). As fichas ficam salvas no Supabase, e o mestre vê todas em `mestre.html`.

| Arquivo | O que é |
|---|---|
| `index.html` | Página inicial |
| `ficha.html` | Ficha de morador |
| `regras.html` | Regras pros jogadores |
| `mestre.html` | Mesa do mestre: todas as fichas, com senha |
| `sync.js` | Salva a ficha na nuvem automaticamente |
| `config.js` | **Tu preenche:** URL e chave anon do Supabase |
| `supabase.sql` | Banco: rodar uma vez no Supabase |

Sem o `config.js` preenchido, o site funciona igual, mas cada ficha fica salva só no navegador.

---

## 1. Supabase (uma vez)

1. Crie um projeto em supabase.com (plano grátis).
2. Vá em **SQL Editor → New query** e cole o conteúdo de `supabase.sql`.
3. **No editor**, troque `troque-esta-senha` pela senha do mestre. Não salve essa senha no arquivo do repositório, porque ele vai ficar público no GitHub.
4. Clique em **Run**. O resultado deve ser "Success. No rows returned".
5. Vá em **Project Settings → API Keys** (em alguns painéis aparece como **API** ou **Data API**). Copie a **Project URL** e a chave pública, e cole as duas no `config.js`. A chave pública pode ser a **publishable** (`sb_publishable_…`) ou a antiga **anon** (`eyJ…`); as duas funcionam.

A chave anon é pública por natureza e pode ir pro GitHub. Ninguém lê a tabela direto: tudo passa pelas funções, que conferem a chave de cada ficha ou a senha do mestre.

**Trocar a senha do mestre depois** (no SQL Editor):
```sql
update public.config
set v = extensions.crypt('nova-senha', extensions.gen_salt('bf'))
where k = 'mestre';
```

## 2. GitHub Pages

1. Crie um repositório **público** (ex.: `vila-dos-caramujos`). No plano grátis, o Pages exige repositório público.
2. Suba todos os arquivos desta pasta para a raiz do repositório. Pode ser por `git push` ou por **Add file → Upload files**.
3. Vá em **Settings → Pages → Build and deployment**: Source **Deploy from a branch**, branch `main`, pasta `/ (root)`. Salve.
4. Em 1 ou 2 minutos o site fica em `https://SEU-USUARIO.github.io/vila-dos-caramujos/`.

Pra atualizar, é só subir os arquivos de novo (ou dar commit e push).

## 3. Testar

1. Abra o site, entre em **Morador**, crie um personagem e dê um nome a ele.
2. No topo da ficha, o botão **Nuvem** deve mostrar "· salvo".
3. Abra `mestre.html`, digite a senha e confira se a ficha aparece.
4. Apague a ficha de teste pelo botão **Apagar** na mesa do mestre.

## Como os jogadores usam

- A ficha salva sozinha, 1,5 s depois de cada mudança. Ela só sobe pra nuvem depois que o personagem tiver nome.
- **Nuvem → Código desta ficha:** é o que abre a ficha em outro aparelho. O jogador guarda o código e só passa pro mestre.
- **Em outro aparelho:** abrir a ficha, tocar em **Já tenho ficha** e colar o código.
- **Ficha feita no arquivo HTML antigo:** no arquivo antigo, clicar em **Copiar backup**. No site, tocar em **Já tenho ficha** (ou em **Nuvem**), colar em "Trazer ficha do arquivo antigo" e clicar em **Trazer ficha**.
- Se a ficha for editada em dois aparelhos ao mesmo tempo, vale a última que salvou.

## Observações

- A mesa do mestre se atualiza sozinha a cada 15 segundos.
- O nível de espiralomania (0 a 4) só aparece e só muda na mesa do mestre, nos botões − e +. O jogador não vê, e a ficha dele nunca sobrescreve esse valor.
- Banco criado antes da espiralomania: rode `migracao-espiralomania.sql` uma vez no SQL Editor.
- A aba **Regras** da mesa do mestre mostra as regras dos jogadores e, em cima, as regras só do mestre. Essas ficam no banco, protegidas pela senha, porque o código do site é público. Pra criar ou mudar o texto, edite e rode `migracao-regras-mestre.sql`.
- Apagar uma ficha no mestre só tira ela do banco. O jogador ainda tem a cópia no navegador, e ela volta pro banco se ele editar de novo.
- Como a chave anon é pública, qualquer pessoa com o link consegue criar fichas novas. Se aparecer lixo, apague pelo mestre.
- No plano grátis, o Supabase pausa projetos parados por um tempo. Se a nuvem ficar "offline", reative o projeto no painel.
