# Sistema de Gestão de Biblioteca e Empréstimos

Trabalho prático da unidade curricular de Programação Funcional em Haskell (UTAD 2026/2027).

Esta entrega corresponde à Fase 2 (Lógica funcional e transformação de dados). O projeto modela o catálogo de livros de uma biblioteca, os seus utentes e o registo de empréstimos. A Fase 1 definiu os tipos e as regras puras com recursão explícita; a Fase 2 acrescenta operações de requisição e devolução com tratamento explícito de erros (`Either`/`Maybe`), estatísticas com pipelines de funções de ordem superior e a separação entre lógica pura e formatação/IO.

## Problema e objetivos

Uma biblioteca precisa de controlar os exemplares disponíveis de cada obra, os limites de requisição por perfil de leitor (estudante, docente ou utilizador externo), os prazos de devolução e as coimas por atraso, e de produzir estatísticas de utilização.

## Estrutura do projeto

```text
Sistema_Gestao_Biblioteca_Haskell/
├── app/
│   └── Main.hs
├── src/
│   ├── Model.hs
│   ├── Domain.hs
│   ├── Operations.hs
│   ├── Stats.hs
│   ├── Report.hs
│   └── SampleData.hs
├── test/
│   └── TestMain.hs
├── docs/
│   └── proposta.md
├── cabal.project
├── library-management.cabal
└── README.md
```

| Módulo | Responsabilidade | Tipo de código |
| --- | --- | --- |
| `Model` | Sinónimos de tipo, tipos soma (`UserType`, `LoanStatus`, `LoanError`) e registos (`User`, `Book`, `Loan`, `LoanSummary`) | Puro |
| `Domain` | Regras por perfil, atrasos, coimas, pesquisa e contagens recursivas (Fase 1) | Puro |
| `Operations` | Requisição, devolução e validação de referências com `Either LoanError` | Puro |
| `Stats` | Estatísticas e rankings com `map`, `filter`, `foldr`, `sortBy` e composição | Puro |
| `Report` | Funções que transformam dados em texto (`String`) | Puro |
| `SampleData` | Dados de demonstração e dados de casos limite | Puro |
| `app/Main.hs` | Único módulo com `IO`: imprime a demonstração | IO |

## Tratamento de erros

- `findBook` e `findUser` devolvem `Maybe`.
- `checkBorrow`, `borrowBook` e `returnBook` devolvem `Either LoanError`, onde `LoanError` enumera todos os motivos de falha: `BookNotFound`, `UserNotFound`, `NoCopiesAvailable`, `LoanLimitReached`, `UserHasOverdueLoans`, `LoanNotFound`, `LoanAlreadyReturned` e `InvalidReturnDay`. Os erros são verificados por esta ordem (utente, livro, exemplares, limite, atrasos), usando a `do`-notation do `Either`.
- `validateAllLoans` acumula todos os erros de referência em `Left [LoanError]`.
- `averageLoanDuration` devolve `Nothing` quando não há empréstimos devolvidos.
- `borrowBook` e `returnBook` não alteram a lista original: devolvem uma nova lista de empréstimos.

## Funcionalidades da Fase 2

- Requisitar (`borrowBook`): cria o empréstimo com o prazo do perfil do utente.
- Devolver (`returnBook`): regista o dia de devolução com `map`.
- Estatísticas (`Stats`): empréstimos por categoria e por tipo de utente, coimas por tipo de utente, total de coimas, livros mais requisitados (`topBooks`), utentes com mais coimas (`topFinedUsers`), utentes com atrasos e duração média dos empréstimos devolvidos.
- Relatórios em texto (`Report`) separados da impressão em `Main`.

## Compilar e executar com GHC

Na raiz do projeto:

```bash
ghc -Wall -isrc app/Main.hs -o library-manager
./library-manager
```

Em Windows:

```powershell
ghc -Wall -isrc app/Main.hs -o library-manager.exe
.\library-manager.exe
```

## Executar com Cabal

```bash
cabal run library-manager
```

## Executar os testes

Com GHC:

```bash
ghc -Wall -isrc test/TestMain.hs -o tests
./tests
```

Ou com Cabal:

```bash
cabal test
```

Os testes cobrem casos normais, casos limite e situações de erro: livro esgotado, livro com zero exemplares, limite de empréstimos do perfil, empréstimo no último dia do prazo, devolução no próprio dia, empréstimo inexistente ou já devolvido, devolução antes do início, listas vazias e referências inválidas. Há também um teste que confirma que `checkBorrow` é coerente com `canUserBorrow` para todos os pares utente/livro.

## Explorar no GHCi

```bash
ghci -isrc src/Operations.hs src/Stats.hs src/SampleData.hs
```

Exemplos de expressões no GHCi:

```haskell
borrowBook referenceDay 1 101 sampleBooks sampleUsers sampleLoans
borrowBook referenceDay 3 101 sampleBooks sampleUsers sampleLoans
returnBook referenceDay 2 sampleLoans
returnBook referenceDay 3 sampleLoans
topBooks 3 sampleBooks sampleLoans
topFinedUsers 3 referenceDay sampleUsers sampleLoans
loansByCategory sampleBooks sampleLoans
averageLoanDuration sampleLoans
validateAllLoans sampleBooks sampleUsers sampleInvalidLoans
```

## Dados de teste

- `sampleBooks`, `sampleUsers`, `sampleLoans`: cenário normal (dia de referência 30).
- `sampleInvalidLoans`: empréstimos com referências para livro e utente inexistentes.
- `edgeBooks`, `edgeUsers`, `edgeLoans`: casos limite (utente no limite de empréstimos, último exemplar emprestado, livro com zero exemplares, prazo que termina no dia de referência, devolução no próprio dia do empréstimo, utente sem empréstimos).

## Regras do domínio

Cada perfil de leitor tem limites e prazos distintos:
- Estudantes (`StudentUser`): até 3 empréstimos ativos em simultâneo, prazo de 15 dias e coima diária de 0.50 EUR.
- Docentes (`TeacherUser`): até 6 empréstimos ativos em simultâneo, prazo de 30 dias e coima diária de 0.25 EUR.
- Externos (`ExternalUser`): até 2 empréstimos ativos em simultâneo, prazo de 7 dias e coima diária de 1.00 EUR.

Um empréstimo sem dia de devolução (`Nothing`) encontra-se ativo (`ActiveOnTime` ou `ActiveOverdue`). Quando tem dia de devolução (`Just d`), passa a concluído (`ReturnedOnTime` ou `ReturnedLate`).

Um leitor pode requisitar um livro quando existem exemplares disponíveis, o seu número de empréstimos ativos é inferior ao limite do seu perfil e não tem empréstimos ativos fora de prazo.

## Evolução entre fases

- Fase 1: modelo de domínio, regras puras e recursão explícita (`Model`, `Domain`, `SampleData`).
- Fase 2: `Operations`, `Stats` e `Report`, tipo `LoanError`, dados de casos limite, testes de erro e separação entre lógica pura e IO.
- Fase 3 (prevista): leitura e escrita de ficheiros CSV, parsing seguro, menu interativo e exportação de relatórios.
