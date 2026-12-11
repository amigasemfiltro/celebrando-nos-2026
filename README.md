# Celebrando Nós — Sorteio das Sacolinhas 2026

Página web do sorteio das sacolinhas.

## Publicação
O arquivo principal é `index.html`. O workflow em `.github/workflows/pages.yml` publica o site no GitHub Pages quando o Pages estiver configurado para usar GitHub Actions.

## Configuração antes do sorteio oficial
O código recebido ainda está com dez categorias de exemplo (Categoria 1 a Categoria 10) e sem credenciais do Supabase. No estado atual, funciona em modo de teste, guardando os sorteios apenas no navegador utilizado. Isso não sincroniza participantes entre aparelhos e não garante um sorteio único compartilhado.

Para um sorteio oficial entre várias pessoas, é necessário definir os nomes e sugestões reais das dez categorias e configurar o projeto Supabase com a função `sortear_categoria` e as políticas adequadas de acesso.
