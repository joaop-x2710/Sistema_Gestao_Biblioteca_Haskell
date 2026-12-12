# Sistema de Gestão de Biblioteca e Empréstimos

Trabalho prático da unidade curricular de Programação Funcional em Haskell (UTAD 2026/2027). Versão final (Fase 3).

A aplicação gere o catálogo de livros de uma biblioteca, os seus utentes e os empréstimos. Aplica regras diferentes por perfil de leitor (estudante, docente, externo), calcula atrasos e coimas, produz estatísticas e relatórios, e guarda os dados em ficheiros CSV. Funciona no terminal através de um menu de comandos.

## Requisitos

- GHC 9.10 (testado com 9.10.3) e Cabal 3.x, instalados por exemplo com [GHCup](https://www.haskell.org/ghcup/).
- Não usa pacotes externos: só `base`, `directory` e `filepath`, que vêm com o GHC.

## Compilar e executar

Na raiz do projeto:

```bash
cabal build
cabal run library-manager
```

Por omissão os dados são lidos de `data/`. Para usar outra pasta:

```bash
cabal run library-manager -- caminho/para/pasta
```

A pasta tem de conter `livros.csv`, `utentes.csv` e `emprestimos.csv`. Se faltar um ficheiro, ou se algum tiver uma linha inválida, a aplicação mostra o ficheiro, a linha e o motivo, e termina sem alterar nada.

## Executar os testes

```bash
cabal test --test-show-details=direct
```

São 103 verificações sobre as funções puras (regras, operações, estatísticas, parsing, comandos do menu) e sobre a leitura e escrita em disco. Cobrem casos normais, casos limite e situações de erro.

## Utilização

Ao arrancar, o dia atual da simulação é o último dia registado nos empréstimos. Comandos disponíveis:

| Comando | Efeito |
| --- | --- |
| `livros` | Lista o catálogo com os exemplares disponíveis |
| `utentes` | Lista os utentes com empréstimos ativos e coimas |
| `emprestimos` | Lista os empréstimos com estado e coima |
| `pesquisar <texto>` | Procura livros por título ou autor (sem distinguir maiúsculas) |
| `requisitar <utente> <livro>` | Cria um empréstimo, se o utente puder requisitar |
| `devolver <empréstimo>` | Regista a devolução no dia atual |
| `novo-livro <título>\|<autor>\|<categoria>\|<exemplares>` | Acrescenta um livro |
| `novo-utente <nome>\|<estudante\|docente\|externo>` | Acrescenta um utente |
| `dia <n>` | Avança o dia atual (não pode recuar) |
| `estatisticas` | Estatísticas de utilização |
| `relatorio [ficheiro]` | Relatório completo no ecrã ou exportado para ficheiro |
| `ajuda` | Lista os comandos |
| `sair` | Termina |

Sempre que um comando altera os dados (requisitar, devolver, novo livro ou utente), os ficheiros CSV são gravados de imediato.

Exemplo de sessão:

```text
> dia 30
Dia atual: 30
> requisitar 3 101
Erro: utente 3 tem empréstimos em atraso
> requisitar 1 101
Empréstimo criado: livro 101 para o utente 1.
> devolver 2
Empréstimo 2 devolvido no dia 30.
> relatorio relatorio.txt
Relatório gravado em relatorio.txt
```

## Formato dos ficheiros

Texto UTF-8, uma linha de cabeçalho, campos separados por `;`. As linhas vazias são ignoradas.

```text
livros.csv       id;titulo;autor;categoria;exemplares
utentes.csv      id;nome;tipo                             (tipo: estudante, docente ou externo)
emprestimos.csv  id;livro;utente;inicio;prazo;devolucao   (devolucao vazia = empréstimo ativo)
```

Na leitura são validados: números, campos vazios, tipo de utente, exemplares não negativos, prazo e devolução não anteriores ao início, ids repetidos e empréstimos que referem livros ou utentes inexistentes. O texto escrito no menu não pode conter `;`.

## Estrutura do projeto

```text
├── app/Main.hs                 ciclo do menu: única parte com IO de terminal
├── src/
│   ├── Model.hs                tipos do domínio
│   ├── Domain.hs               regras por perfil, atrasos, coimas, pesquisa (recursão)
│   ├── Operations.hs           requisição, devolução e validação com Either LoanError
│   ├── Stats.hs                estatísticas e rankings (map, filter, folds, composição)
│   ├── Report.hs               formatação de texto
│   ├── Parsing.hs              CSV para tipos, com Either ParseError
│   ├── Storage.hs              leitura e escrita da pasta de dados
│   ├── App.hs                  comandos do menu: parsing e execução puros
│   └── SampleData.hs           dados usados pelos testes
├── test/TestMain.hs            testes
├── data/                       dados iniciais em CSV
├── docs/                       proposta, relatório e guião da apresentação
├── cabal.project
└── library-management.cabal
```

| Módulo | Responsabilidade | Tipo de código |
| --- | --- | --- |
| `Model` | Sinónimos de tipo, tipos soma (`UserType`, `LoanStatus`, `LoanError`) e registos (`User`, `Book`, `Loan`, `LoanSummary`) | Puro |
| `Domain` | Regras por perfil, atrasos, coimas, pesquisa e contagens recursivas | Puro |
| `Operations` | Requisição, devolução e validação de referências | Puro |
| `Stats` | Estatísticas e rankings | Puro |
| `Report` | Transformação de dados em texto | Puro |
| `Parsing` | Conversão de CSV para os tipos, com o número da linha nos erros | Puro |
| `Storage` | Serialização (pura) e leitura/escrita dos ficheiros (IO) | Puro + IO isolado |
| `App` | Interpretação dos comandos e execução sobre o estado | Puro |
| `Main` | Ler comandos, imprimir, gravar e exportar | IO |

## Regras do domínio

| Perfil | Empréstimos ativos | Prazo | Coima diária |
| --- | --- | --- | --- |
| Estudante | 3 | 15 dias | 0.50 EUR |
| Docente | 6 | 30 dias | 0.25 EUR |
| Externo | 2 | 7 dias | 1.00 EUR |

Um utente pode requisitar quando há exemplares disponíveis, está abaixo do limite do seu perfil e não tem empréstimos ativos em atraso. As verificações são feitas por esta ordem: utente, livro, exemplares, limite, atrasos.

## Evolução entre fases

- Fase 1: modelo de domínio, regras puras e recursão explícita.
- Fase 2: operações com `Either LoanError`, estatísticas com funções de ordem superior, formatação separada do IO, casos limite.
- Fase 3: ficheiros CSV com parsing e validação, persistência, menu interativo, exportação de relatórios, remoção de código duplicado.

## Documentação

- `docs/proposta.md`: proposta inicial.
- `docs/relatorio.md`: relatório final.
- `docs/apresentacao.md`: guião da apresentação e da demonstração.
