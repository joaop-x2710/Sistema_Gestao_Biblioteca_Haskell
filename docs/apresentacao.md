# Guião da apresentação e defesa

Duração sugerida: 10 a 15 minutos de apresentação, seguidos das perguntas do júri.

## 1. Problema e objetivos (1 min)

- Biblioteca com três perfis de leitor e regras diferentes (limite, prazo, coima).
- Objetivo: gerir catálogo, utentes e empréstimos com o núcleo em funções puras e o IO isolado.

## 2. Arquitetura e modelação (3 min)

- Diagrama de camadas: CSV, `Parsing`, `Storage`, `App`, `Main`, com `Domain`, `Operations`, `Stats` e `Report` como núcleo puro.
- Tipos a mostrar: `UserType` (regras por pattern matching), `Loan` com `loanReturnDay :: Maybe Days`, `LoanStatus` com os dias de atraso no construtor, `LoanError`, `ParseError`.
- Onde há IO: só em `Main` e em `loadLibrary`/`saveLibrary`.

## 3. Demonstração (4 a 5 min)

Antes de começar, copiar `data/` para uma pasta de demonstração para não alterar os dados originais:

```bash
cp -r data demo
cabal run library-manager -- demo
```

Sequência:

```text
livros
utentes
dia 30
emprestimos                         (empréstimo 2 em atraso, coima de 5.00 EUR)
requisitar 3 101                    (erro: utente com atrasos)
requisitar 1 102                    (erro: sem exemplares)
requisitar 1 101                    (sucesso)
devolver 2
devolver 2                          (erro: já devolvido)
novo-livro SICP|Abelson|Programação|1
novo-livro A;B|C|D|1                (erro: ';' não permitido)
pesquisar haskell
estatisticas
relatorio demo/relatorio.txt
sair
```

Depois, mostrar `demo/emprestimos.csv` gravado e provocar um erro de ficheiro: editar uma linha (por exemplo, `exemplares` = `dois`) e arrancar de novo para mostrar a mensagem com o ficheiro e a linha.

Terminar com `cabal test --test-show-details=direct`.

## 4. Programação funcional no código (3 min)

Exemplos a abrir no editor:

- `Domain.findBy` e `findBook` (recursão e função de ordem superior).
- `Operations.checkBorrow` (`Either` em notação `do`).
- `Stats.topBooks` (pipeline com `map`, `sortBy`, `take`).
- `Parsing.parseTable` (`traverse` sobre as linhas, erro com número da linha).
- `App.runCommand` (estado entra e sai, sem IO).

## 5. Perguntas prováveis do júri

- **Porquê `Maybe Days` e não um booleano "devolvido"?** Não existe estado contraditório: a data existe se e só se o livro foi devolvido.
- **Porquê `Either LoanError` e não `Maybe`?** O utilizador precisa de saber o motivo da recusa; o tipo enumera todos os motivos e o compilador verifica que a formatação os cobre.
- **Porque é que `runCommand` é pura?** Pode ser testada sem terminal; o `Main` só lê, imprime e grava.
- **Como garantem que o que se grava volta igual?** Teste de ida e volta: `parseLibrary (render x) == Right x`, também em disco.
- **O que acontece se um ficheiro estiver corrompido?** `Left` com ficheiro, linha e motivo; a aplicação não arranca com dados inválidos.
- **O que mudariam?** `Data.Map` para pesquisas por id, acumular todos os erros de parsing, editar e remover registos.
