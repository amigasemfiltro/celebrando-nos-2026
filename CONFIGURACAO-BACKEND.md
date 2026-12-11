# Configuração do backend — Celebrando Nós

Esta pasta prepara o banco e as regras de privacidade para agenda, confirmações, enquetes e álbum de fotos.

## Situação atual

O site continua publicado como página estática no GitHub Pages. A migração abaixo **não ativa login, upload nem sincronização sozinha**. Ela precisa ser executada em um projeto Supabase/Lovable Cloud e a interface precisa receber a configuração desse projeto.

## O que a migração cria

- Lista de participantes autorizadas, vinculada às contas de autenticação.
- Papéis `admin` e `member`.
- Agenda de encontros e confirmações individuais.
- Enquetes, opções e um voto por participante.
- Registro de fotos com data da memória e legenda.
- Bucket privado `memorias`, com leitura restrita às participantes autenticadas.
- Políticas RLS para impedir acesso anônimo e limitar exclusão de fotos à autora ou administradora.

## Instalação

1. Abra o projeto de backend criado no Lovable Cloud ou Supabase.
2. Abra o SQL Editor.
3. Execute o conteúdo de `supabase/migrations/20261211000000_initial_schema.sql`.
4. Em Authentication, configure o método de entrada e convide somente os e-mails das amigas autorizadas.
5. Depois que cada amiga aceitar o convite e criar a conta, uma administradora deve inserir seu registro em `public.members`, usando o UUID da conta e o nome de exibição.
6. Insira a primeira administradora com papel `admin`. As demais devem usar `member`.

Exemplo para inserir uma participante (substitua os valores no SQL Editor; nunca compartilhe senhas ou chaves):
```sql
insert into public.members (id, display_name, role)
values ('UUID_DA_CONTA_AUTH', 'Nome da amiga', 'member');
```

## Caminho dos arquivos

O upload deve gravar no bucket privado `memorias` usando um caminho iniciado pelo UUID da pessoa, por exemplo:
`UUID_DA_CONTA/UUID_DA_FOTO.jpg`.

A tabela `photos.object_path` guarda esse caminho. Para exibir ou baixar fotos, a aplicação deve solicitar URLs assinadas temporárias depois de confirmar a sessão autenticada.

## Segurança

- Nunca use a chave `service_role` no navegador.
- A chave pública/anon só pode ser usada com as políticas RLS ativas.
- Não torne o bucket `memorias` público.
- Não habilite cadastro aberto. Prefira convites enviados pela administradora.
- O site não deve armazenar fotos privadas em `localStorage` nem embutir fotos pessoais no HTML.

## Próxima integração na interface

Após conectar o projeto, configurar somente URL e chave pública no ambiente de build e implementar autenticação, calendário, enquetes, upload múltiplo e URLs assinadas. Não publicar credenciais privadas no GitHub.
