# Celebrando Nós — Sorteio das Sacolinhas 2026

Página web do sorteio das sacolinhas.

## Publicação

O arquivo principal é `index.html`. O workflow em `.github/workflows/pages.yml` publica o site no GitHub Pages quando o Pages estiver configurado para usar GitHub Actions.

## Categorias

O sorteio usa as dez categorias e sugestões de presentes definidas em `index.html`.

## Ativar o sorteio oficial compartilhado

**O sorteio oficial permanece bloqueado até a configuração do Supabase.** Isso evita que participantes façam sorteios independentes em seus próprios aparelhos e recebam categorias repetidas.

1. Crie ou selecione um projeto no [Supabase](https://supabase.com/).
2. No painel do projeto, abra o **SQL Editor**.
3. Copie e execute todo o conteúdo de [`supabase/setup.sql`](supabase/setup.sql).
4. Em **Project Settings → API**, copie a **Project URL** e a chave pública **anon/publishable**.
5. Insira esses dois valores nas constantes `SUPABASE_URL` e `SUPABASE_KEY`, no início do bloco de configuração do `index.html`.
6. Salve e publique a alteração no GitHub.

A função `sortear_categoria` usa bloqueio transacional e restrição única no banco para que duas requisições simultâneas não recebam a mesma categoria. O mesmo nome normalizado recupera o resultado já atribuído. Quando as dez categorias forem usadas, a função informa que o sorteio acabou.

**Segurança:** use somente a chave pública anon/publishable no navegador. Nunca coloque a chave `service_role` no HTML ou em arquivos públicos.
