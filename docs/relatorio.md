# Relatório final: Sistema de Gestão de Biblioteca e Empréstimos

Programação Funcional, UTAD 2026/2027. Grupo: João Peixoto (nº 2025168395) e Ana Afonso (nº 2025166425).

## 1. Projeto

As bibliotecas precisam de controlar quantos exemplares de cada obra estão disponíveis, aplicar regras de empréstimo diferentes para cada tipo de leitor, apurar atrasos e coimas, e saber como o acervo é usado. O objetivo foi construir em Haskell uma aplicação de terminal que faça esta gestão, com o núcleo de regras escrito em funções puras e a interação com o exterior (terminal e ficheiros) isolada numa camada fina.

## 2. Requisitos

- Consultar o catálogo, os utentes e os empréstimos, com disponibilidade, estado e coima.
- Pesquisar livros por título ou autor.
- Requisitar um livro, respeitando exemplares disponíveis, limite do perfil e atrasos.
- Devolver um livro no dia atual da simulação.
- Registar novos livros e utentes.
- Calcular estatísticas: empréstimos por categoria e por perfil, coimas, rankings, utentes com atrasos, duração média.
- Ler e gravar os dados em CSV, com validação segura dos ficheiros.
- Mostrar ou exportar um relatório completo.

## 3. Modelo

Os identificadores e os dias são sinónimos de `Int` (`BookId`, `UserId`, `LoanId`, `Days`) para que as assinaturas digam o que cada número representa.

- `UserType = StudentUser | TeacherUser | ExternalUser`: o perfil é um tipo soma, e as regras (`maxLoansForType`, `loanDurationForType`, `dailyFineRate`) são definidas por pattern matching. Acrescentar um perfil obriga o compilador a apontar todas as regras em falta (com `-Wall`).
- `Book`, `User`, `Loan` são registos. Em `Loan`, o dia de devolução é `Maybe Days`: `Nothing` significa empréstimo ativo. Não existe um campo booleano "devolvido" que possa contradizer a data.
- `LoanStatus = ActiveOnTime | ActiveOverdue Days | ReturnedOnTime | ReturnedLate Days`: o estado é calculado a partir do dia atual, nunca guardado, e o construtor transporta os dias de atraso quando eles existem.
- `LoanError` enumera todos os motivos pelos quais uma operação falha (livro ou utente inexistente, sem exemplares, limite atingido, atrasos, empréstimo inexistente ou já devolvido, data inválida).
- `ParseError { errorLine, errorReason }` descreve um erro de leitura de ficheiro.
- `Library` (livros, utentes, empréstimos) e `AppState` (biblioteca e dia atual) representam o estado da aplicação.

## 4. Arquitetura

```text
ficheiros CSV -> Parsing -> Storage -> App (comandos) -> Main (terminal)
                              |            |
                     Domain, Operations, Stats, Report (núcleo puro)
```

| Módulo | Responsabilidade |
| --- | --- |
| `Model` | Tipos do domínio |
| `Domain` | Regras por perfil, atrasos, coimas, pesquisa e contagens |
| `Operations` | Requisição, devolução e validação de referências |
| `Stats` | Estatísticas e rankings |
| `Report` | Formatação em texto |
| `Parsing` | CSV para tipos |
| `Storage` | Serialização pura e leitura/escrita da pasta de dados |
| `App` | Interpretação e execução de comandos |
| `Main` | Ciclo do menu, impressão, gravação e exportação |

Só `Main` e duas funções de `Storage` (`loadLibrary`, `saveLibrary`) fazem IO. Tudo o resto é puro e por isso testável sem terminal nem disco. Exemplo: `runCommand :: Command -> AppState -> (AppState, [String])` recebe o comando e o estado e devolve o novo estado e o texto a mostrar; o `Main` limita-se a ler a linha, imprimir o texto e gravar quando a biblioteca mudou.

## 5. Programação funcional

- **Recursão**: as pesquisas e contagens do `Domain` são recursivas, algumas com acumulador (`activeLoansCountForBook`, `totalFinesForUser`). Na Fase 3 a pesquisa foi generalizada numa função recursiva de ordem superior, `findBy :: (a -> Bool) -> [a] -> Maybe a`, de onde saem `findBook`, `findUser` e a procura de empréstimos:

  ```haskell
  findBook targetId = findBy ((== targetId) . bookId)
  ```

- **Funções de ordem superior e composição**: `Stats` usa pipelines de `map`, `filter`, `foldr` e `sortBy (comparing (Down . snd))`; `nextLoanId = (+ 1) . foldr (max . loanId) 0`; `renderTable` recebe a função que transforma cada registo em campos e serve para os três ficheiros.
- **Either como mónada**: `checkBorrow` encadeia as verificações em notação `do`; a primeira falha interrompe a cadeia com o `LoanError` correspondente. O parsing de cada linha (`parseBook`, `parseUser`, `parseLoan`) segue o mesmo padrão, e `traverse` aplica-o a todas as linhas, parando no primeiro erro.
- **Reutilização**: os comandos `novo-livro` e `novo-utente` validam os campos chamando as mesmas funções `parseBook` e `parseUser` usadas para ler os ficheiros, por isso as regras de validação existem num só lugar.
- **Imutabilidade**: `borrowBook` e `returnBook` devolvem uma nova lista de empréstimos; o estado da aplicação é passado de iteração em iteração do ciclo do menu.

## 6. Tratamento de erros

- `Maybe` para ausência: `findBook`, `findUser`, `averageLoanDuration` (sem devoluções não há média), dia de devolução.
- `Either LoanError` para operações de negócio que podem falhar: `checkBorrow`, `borrowBook`, `returnBook`. Os erros são valores tipados; só o `Report` os transforma em texto.
- `Either ParseError` para os ficheiros, com o número da linha. `parseLibrary` acrescenta o nome do ficheiro e, depois de ler os três, verifica se todos os empréstimos referem livros e utentes existentes (`validateLoans`).
- Erros de IO (ficheiro em falta, pasta sem permissão) são apanhados com `try` em `loadLibrary`, `saveLibrary` e na exportação, e convertidos em `Left` ou numa mensagem. A aplicação nunca termina com uma exceção: se os dados iniciais forem inválidos, mostra o motivo e sai com código de erro; durante a sessão, um comando inválido mostra o erro e o menu continua.

## 7. Testes

O executável `test/TestMain.hs` (`cabal test`) faz 103 verificações com uma função `assertEqual` própria, sem bibliotecas externas. A estratégia foi testar cada camada pura diretamente:

- regras e operações: estados, atrasos, coimas, elegibilidade, todos os `LoanError`, coerência entre `checkBorrow` e `canUserBorrow`;
- casos limite: último exemplar, zero exemplares, limite do perfil, último dia do prazo, devolução no próprio dia, listas vazias;
- parsing: ficheiro vazio, só cabeçalho, linhas vazias, `\r` do Windows, número inválido, campos a menos, tipo desconhecido, datas incoerentes, ids repetidos;
- persistência: ida e volta pura (`parse (render x) == x`), gravação e leitura numa pasta real, pasta inexistente, referências inválidas;
- menu: interpretação dos comandos e dos seus erros, comandos que alteram e que não alteram o estado, relatório.

Exemplo:

```haskell
assertEqual "número inválido indica a linha"
  (Left (ParseError 3 "exemplares inválido: 'dois'"))
  (parseBooks "cab\n1;A;B;C;1\n2;A;B;C;dois")
```

## 8. Evolução

- **Fase 1**: modelo de domínio, regras por perfil, atrasos e coimas, pesquisa e contagens recursivas, dados de demonstração.
- **Fase 2**: `LoanError` e operações com `Either`, módulo `Stats` com funções de ordem superior, `Report` separado do IO, dados de casos limite, testes automáticos.
- **Fase 3**: ficheiros CSV (`Parsing`, `Storage`), menu interativo (`App`, `Main`), exportação de relatórios. Foi também removida duplicação: a validação de referências em texto (`validateLoanReferences`) foi substituída pela versão tipada (`validateLoans`), as pesquisas passaram a usar `findBy`, e a divisão de campos passou a ser uma só função (`splitOn`) partilhada pelo CSV e pelo menu. A demonstração fixa do `Main` da Fase 2 deu lugar à aplicação interativa.

## 9. Conclusões

A aplicação cumpre os objetivos da proposta: lê e grava os dados, valida entradas externas, aplica as regras e produz estatísticas e relatórios, com o IO limitado ao `Main` e à leitura/escrita de ficheiros.

Limitações e extensões possíveis:

- As listas são percorridas linearmente; para bibliotecas grandes, `Data.Map` indexado por id seria mais eficiente.
- O dia atual é simulado e não usa o relógio do sistema.
- Não é possível editar ou apagar livros e utentes, nem renovar empréstimos.
- O formato CSV não suporta `;` dentro do texto (a aplicação recusa esse carácter).
- O parsing para no primeiro erro de cada ficheiro; poderia acumular todos.

## 10. Contribuições

| Fase | João Peixoto | Ana Afonso |
| --- | --- | --- |
| 1 | Configuração do projeto, modelo de domínio, regras por perfil, atrasos e coimas, pesquisa recursiva, dados e `Main` iniciais | Disponibilidade, elegibilidade, total de coimas, resumos, validação de referências, testes da Fase 1 |
| 2 | `LoanError`, requisição, devolução e validação com `Either`, respetivos testes | `Stats`, casos limite, `Report`, testes automáticos, README |
| 3 | `Parsing` e `Storage` (ficheiros CSV, persistência), dados em `data/`, testes de parsing e de persistência | Menu interativo (`App`, `Main`), exportação de relatórios, remoção de duplicação, testes do menu, README e relatório finais |
