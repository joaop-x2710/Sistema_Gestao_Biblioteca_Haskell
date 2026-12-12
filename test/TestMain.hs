module Main where

import Data.Either (isLeft, isRight)
import App
import Domain
import GHC.IO.Encoding (setLocaleEncoding, utf8)
import Model
import Operations
import Parsing
import SampleData
import Stats
import Storage
import System.IO (hSetEncoding, stderr, stdout)

main :: IO ()
main = do
  configureEncoding
  putStrLn "Testes das Fases 1 e 2 - Sistema de Gestão de Biblioteca e Empréstimos"
  testLookupFunctions
  testAvailability
  testLoanStatusAndFines
  testBorrowEligibility
  testReferenceValidation
  testCheckBorrow
  testBorrowBook
  testReturnBook
  testValidateLoans
  testStats
  testEdgeCases
  testParsing
  testStorage
  testApp
  putStrLn "Todos os testes passaram."

configureEncoding :: IO ()
configureEncoding = do
  setLocaleEncoding utf8
  hSetEncoding stdout utf8
  hSetEncoding stderr utf8

testLookupFunctions :: IO ()
testLookupFunctions = do
  assertEqual "pesquisa de livro existente"
    (Just "Programming in Haskell")
    (fmap bookTitle (findBook 102 sampleBooks))
  assertEqual "pesquisa de livro inexistente"
    Nothing
    (findBook 999 sampleBooks)
  assertEqual "categorias únicas"
    ["Programação", "Algoritmos", "Engenharia de Software"]
    (allCategories sampleBooks)

testAvailability :: IO ()
testAvailability = do
  case (findBook 101 sampleBooks, findBook 102 sampleBooks) of
    (Just b101, Just b102) -> do
      assertEqual "exemplares disponíveis do livro 101" 1 (availableCopies b101 sampleLoans)
      assertEqual "exemplares disponíveis do livro 102 (esgotado)" 0 (availableCopies b102 sampleLoans)
      assertEqual "livro 102 indisponível" False (isBookAvailable b102 sampleLoans)
    _ -> error "Livros de teste em falta"

testLoanStatusAndFines :: IO ()
testLoanStatusAndFines = do
  let loanOnTime  = Loan 1 101 1 20 35 Nothing
  let loanOverdue = Loan 2 102 3 18 25 Nothing
  let loanLateRet = Loan 4 104 1 1 15 (Just 19)
  assertEqual "estado ativo dentro do prazo" ActiveOnTime (loanStatus referenceDay loanOnTime)
  assertEqual "estado ativo em atraso (5 dias)" (ActiveOverdue 5) (loanStatus referenceDay loanOverdue)
  assertEqual "estado devolvido com atraso (4 dias)" (ReturnedLate 4) (loanStatus referenceDay loanLateRet)
  assertEqual "coima de utente externo (5 dias * 1.00)" 5.0 (calculateLoanFine referenceDay ExternalUser loanOverdue)
  assertEqual "coima de estudante (4 dias * 0.50)" 2.0 (calculateLoanFine referenceDay StudentUser loanLateRet)

testBorrowEligibility :: IO ()
testBorrowEligibility = do
  case (findBook 101 sampleBooks, findBook 102 sampleBooks, findUser 1 sampleUsers, findUser 3 sampleUsers) of
    (Just b101, Just b102, Just ana, Just carla) -> do
      assertEqual "Ana pode requisitar livro disponível"
        True
        (canUserBorrow referenceDay ana b101 sampleLoans)
      assertEqual "Ana não pode requisitar livro sem exemplares"
        False
        (canUserBorrow referenceDay ana b102 sampleLoans)
      assertEqual "Carla não pode requisitar por ter empréstimo ativo em atraso"
        False
        (canUserBorrow referenceDay carla b101 sampleLoans)
    _ -> error "Dados de teste em falta"

testReferenceValidation :: IO ()
testReferenceValidation = do
  assertEqual "dados válidos sem erros de referência"
    []
    (validateLoans sampleBooks sampleUsers sampleLoans)
  assertEqual "deteção de 2 referências inválidas"
    2
    (length (validateLoans sampleBooks sampleUsers sampleInvalidLoans))
  assertEqual "findBy devolve o primeiro que satisfaz" (Just 3) (findBy (> 2) [1, 3, 5 :: Int])
  assertEqual "findBy sem resultado" Nothing (findBy (> 9) [1, 3, 5 :: Int])

testCheckBorrow :: IO ()
testCheckBorrow = do
  let check uid bid = fmap (\(u, b) -> (userId u, bookId b)) (checkBorrow referenceDay uid bid sampleBooks sampleUsers sampleLoans)
  assertEqual "checkBorrow válido devolve utente e livro" (Right (1, 101)) (check 1 101)
  assertEqual "checkBorrow utente inexistente" (Left (UserNotFound 99)) (check 99 101)
  assertEqual "checkBorrow livro inexistente" (Left (BookNotFound 999)) (check 1 999)
  assertEqual "checkBorrow livro esgotado" (Left (NoCopiesAvailable 102)) (check 1 102)
  assertEqual "checkBorrow utente com atraso" (Left (UserHasOverdueLoans 3)) (check 3 101)
  assertEqual "checkBorrow coerente com canUserBorrow"
    True
    (and [ isRight (checkBorrow referenceDay (userId u) (bookId b) sampleBooks sampleUsers sampleLoans)
             == canUserBorrow referenceDay u b sampleLoans
         | u <- sampleUsers, b <- sampleBooks ])

testBorrowBook :: IO ()
testBorrowBook = do
  assertEqual "borrowBook cria empréstimo com prazo do perfil"
    (Right (Loan 6 101 1 30 45 Nothing))
    (fmap last (borrowBook referenceDay 1 101 sampleBooks sampleUsers sampleLoans))
  assertEqual "borrowBook mantém os empréstimos existentes"
    (Right (length sampleLoans + 1))
    (fmap length (borrowBook referenceDay 1 101 sampleBooks sampleUsers sampleLoans))
  assertEqual "borrowBook propaga erro"
    (Left (NoCopiesAvailable 102))
    (borrowBook referenceDay 1 102 sampleBooks sampleUsers sampleLoans)
  assertEqual "nextLoanId com lista vazia" 1 (nextLoanId [])
  assertEqual "nextLoanId com dados de exemplo" 6 (nextLoanId sampleLoans)

testReturnBook :: IO ()
testReturnBook = do
  assertEqual "returnBook regista o dia de devolução"
    (Right [Nothing, Just 30, Just 18, Just 19, Nothing])
    (fmap (map loanReturnDay) (returnBook referenceDay 2 sampleLoans))
  assertEqual "returnBook empréstimo inexistente" (Left (LoanNotFound 42)) (returnBook referenceDay 42 sampleLoans)
  assertEqual "returnBook empréstimo já devolvido" (Left (LoanAlreadyReturned 3)) (returnBook referenceDay 3 sampleLoans)
  assertEqual "returnBook antes do início" (Left (InvalidReturnDay 1 10)) (returnBook 10 1 sampleLoans)
  assertEqual "returnBook no próprio dia de início é válido"
    True
    (isRight (returnBook 20 1 sampleLoans))

testValidateLoans :: IO ()
testValidateLoans = do
  assertEqual "validateAllLoans com dados válidos" (Right sampleLoans) (validateAllLoans sampleBooks sampleUsers sampleLoans)
  assertEqual "validateAllLoans devolve todos os erros"
    (Left [BookNotFound 999, UserNotFound 888])
    (validateAllLoans sampleBooks sampleUsers sampleInvalidLoans)

testStats :: IO ()
testStats = do
  assertEqual "empréstimos por categoria"
    [("Programação", 2), ("Algoritmos", 2), ("Engenharia de Software", 1)]
    (loansByCategory sampleBooks sampleLoans)
  assertEqual "empréstimos por tipo de utente"
    [(StudentUser, 2), (TeacherUser, 2), (ExternalUser, 1)]
    (loansByUserType sampleUsers sampleLoans)
  assertEqual "coimas por tipo de utente"
    [(StudentUser, 2.0), (TeacherUser, 0.0), (ExternalUser, 5.0)]
    (finesByUserType referenceDay sampleUsers sampleLoans)
  assertEqual "total de coimas" 7.0 (totalFines referenceDay sampleUsers sampleLoans)
  assertEqual "top 2 livros (desempate por identificador)"
    [(103, 2), (101, 1)]
    (map (\(b, n) -> (bookId b, n)) (topBooks 2 sampleBooks sampleLoans))
  assertEqual "top 0 livros" [] (map (bookId . fst) (topBooks 0 sampleBooks sampleLoans))
  assertEqual "utentes com mais coimas (ignora quem não tem coimas)"
    [(3, 5.0), (1, 2.0)]
    (map (\(u, v) -> (userId u, v)) (topFinedUsers 5 referenceDay sampleUsers sampleLoans))
  assertEqual "utentes com atrasos"
    ["Carla Mendes", "Ana Silva"]
    (map userName (usersWithOverdue referenceDay sampleUsers sampleLoans))
  assertEqual "duração média dos empréstimos devolvidos" (Just 17.5) (averageLoanDuration sampleLoans)
  assertEqual "duração média sem devoluções" Nothing (averageLoanDuration (filter isLoanActive sampleLoans))
  assertEqual "duração média de lista vazia" Nothing (averageLoanDuration [])
  assertEqual "estatísticas sem dados" [] (loansByCategory [] [])

testEdgeCases :: IO ()
testEdgeCases = do
  let check uid bid = fmap (const ()) (checkBorrow referenceDay uid bid edgeBooks edgeUsers edgeLoans)
  assertEqual "limite de empréstimos do estudante" (Left (LoanLimitReached 10 3)) (check 10 202)
  assertEqual "último exemplar emprestado" (Left (NoCopiesAvailable 201)) (check 11 201)
  assertEqual "livro com 0 exemplares" (Left (NoCopiesAvailable 203)) (check 11 203)
  assertEqual "docente sem empréstimos pode requisitar" (Right ()) (check 11 202)
  assertEqual "externo com prazo a vencer hoje pode requisitar" (Right ()) (check 12 202)
  assertEqual "estado no último dia do prazo" ActiveOnTime (loanStatus referenceDay (edgeLoans !! 3))
  assertEqual "atraso no último dia do prazo" 0 (delayDays referenceDay (edgeLoans !! 3))
  assertEqual "devolução no próprio dia" ReturnedOnTime (loanStatus referenceDay (edgeLoans !! 4))
  assertEqual "devolver no dia de início é válido" True (isRight (returnBook 25 20 edgeLoans))
  assertEqual "utente sem coimas" (Just 0.0) (fmap (\u -> totalFinesForUser referenceDay u edgeLoans) (findUser 10 edgeUsers))

testParsing :: IO ()
testParsing = do
  assertEqual "campos com espaços e \\r final" ["1", "Livro", ""] (splitFields " 1 ; Livro ;\r")
  assertEqual "livros válidos, cabeçalho e linha vazia ignorados"
    (Right [Book 1 "Haskell" "Hutton" "Programação" 2])
    (parseBooks "id;titulo;autor;categoria;exemplares\n\n1;Haskell;Hutton;Programação;2\n")
  assertEqual "ficheiro só com cabeçalho" (Right []) (parseBooks "id;titulo;autor;categoria;exemplares")
  assertEqual "ficheiro vazio" (Right []) (parseUsers "")
  assertEqual "número inválido indica a linha"
    (Left (ParseError 3 "exemplares inválido: 'dois'"))
    (parseBooks "cab\n1;A;B;C;1\n2;A;B;C;dois")
  assertEqual "exemplares negativos" (Left (ParseError 2 "exemplares não pode ser negativo")) (parseBooks "cab\n1;A;B;C;-1")
  assertEqual "campos a menos" (Left (ParseError 2 "esperados 3 campos, encontrados 2")) (parseUsers "cab\n1;Ana")
  assertEqual "tipo de utente desconhecido"
    (Left (ParseError 2 "tipo de utente desconhecido: 'aluno'"))
    (parseUsers "cab\n1;Ana;aluno")
  assertEqual "utentes dos três tipos"
    (Right [User 1 "Ana" StudentUser, User 2 "Bruno" TeacherUser, User 3 "Carla" ExternalUser])
    (parseUsers "cab\n1;Ana;estudante\n2;Bruno;docente\n3;Carla;externo")
  assertEqual "id repetido" (Left (ParseError 3 "id repetido: 1")) (parseUsers "cab\n1;Ana;estudante\n1;Rui;docente")
  assertEqual "empréstimo ativo (devolução vazia)" (Right [Loan 1 101 1 20 35 Nothing]) (parseLoans "cab\n1;101;1;20;35;")
  assertEqual "empréstimo devolvido" (Right [Loan 2 101 1 1 15 (Just 19)]) (parseLoans "cab\n2;101;1;1;15;19")
  assertEqual "prazo anterior ao início" (Left (ParseError 2 "prazo anterior ao início")) (parseLoans "cab\n1;101;1;20;10;")
  assertEqual "devolução anterior ao início" (Left (ParseError 2 "devolução anterior ao início")) (parseLoans "cab\n1;101;1;20;35;5")

testStorage :: IO ()
testStorage = do
  let lib = Library sampleBooks sampleUsers sampleLoans
  assertEqual "ida e volta pura (render e parse)"
    (Right lib)
    (parseLibrary (renderBooks sampleBooks) (renderUsers sampleUsers) (renderLoans sampleLoans))
  assertEqual "ida e volta com casos limite"
    (Right (Library edgeBooks edgeUsers edgeLoans))
    (parseLibrary (renderBooks edgeBooks) (renderUsers edgeUsers) (renderLoans edgeLoans))
  assertEqual "referências inválidas rejeitadas ao carregar"
    (Left "emprestimos.csv: referências inválidas: livro 999 não existe; utente 888 não existe")
    (parseLibrary (renderBooks sampleBooks) (renderUsers sampleUsers) (renderLoans sampleInvalidLoans))
  assertEqual "erro de parsing indica ficheiro e linha"
    (Left "utentes.csv, linha 2: tipo de utente desconhecido: 'aluno'")
    (parseLibrary (renderBooks sampleBooks) "cab\n1;Ana;aluno" "")
  saved <- saveLibrary "dist-newstyle/test-data" lib
  assertEqual "gravar em pasta nova" (Right ()) saved
  loaded <- loadLibrary "dist-newstyle/test-data"
  assertEqual "ler o que foi gravado" (Right lib) loaded
  missing <- loadLibrary "pasta-que-nao-existe"
  assertEqual "pasta inexistente devolve Left" True (isLeft missing)

testApp :: IO ()
testApp = do
  let st = AppState (Library sampleBooks sampleUsers sampleLoans) referenceDay
      run cmd = fst (runCommand cmd st)
      out cmd = snd (runCommand cmd st)
      loansOf = libLoans . stLibrary
  assertEqual "dia inicial = último dia registado" 20 (stToday (initialState (Library sampleBooks sampleUsers sampleLoans)))
  assertEqual "comando simples" (Right ListBooks) (parseCommand "  livros ")
  assertEqual "requisitar com números" (Right (Borrow 1 101)) (parseCommand "requisitar 1 101")
  assertEqual "requisitar com texto" (Left "livro tem de ser um número: 'abc'") (parseCommand "requisitar 1 abc")
  assertEqual "comando vazio" True (isLeft (parseCommand "   "))
  assertEqual "comando desconhecido" (Left "comando inválido ou argumentos errados: voar") (parseCommand "voar")
  assertEqual "pesquisa com espaços" (Right (Search "clean arch")) (parseCommand "pesquisar clean arch")
  assertEqual "novo livro" (Right (AddBook "SICP" "Abelson" "Programação" 1)) (parseCommand "novo-livro SICP | Abelson | Programação | 1")
  assertEqual "novo livro com ';'" (Left "o texto não pode conter ';'") (parseCommand "novo-livro A;B|C|D|1")
  assertEqual "novo livro com exemplares negativos" (Left "exemplares não pode ser negativo") (parseCommand "novo-livro A|B|C|-1")
  assertEqual "novo utente com tipo errado" True (isLeft (parseCommand "novo-utente Rui|aluno"))
  assertEqual "requisição válida acrescenta empréstimo" (length sampleLoans + 1) (length (loansOf (run (Borrow 1 101))))
  assertEqual "requisição inválida não altera o estado" st (run (Borrow 3 101))
  assertEqual "requisição inválida mostra o erro" ["Erro: utente 3 tem empréstimos em atraso"] (out (Borrow 3 101))
  assertEqual "devolução marca o dia atual" (Just referenceDay) (loanReturnDay (loansOf (run (Return 2)) !! 1))
  assertEqual "dia não pode recuar" st (run (SetDay 10))
  assertEqual "novo livro recebe id seguinte" 105 (bookId (last (libBooks (stLibrary (run (AddBook "T" "A" "C" 1))))))
  assertEqual "novo utente recebe id seguinte" 5 (userId (last (libUsers (stLibrary (run (AddUser "Rui" TeacherUser))))))
  assertEqual "pesquisa sem resultados" ["Nenhum livro encontrado."] (out (Search "xyz"))
  assertEqual "pesquisa ignora maiúsculas" 2 (length (out (Search "HASKELL")))
  assertEqual "relatório no ecrã" (Right (ShowReport Nothing)) (parseCommand "relatorio")
  assertEqual "relatório para ficheiro" (Right (ShowReport (Just "rel.txt"))) (parseCommand "relatorio rel.txt")
  assertEqual "relatório tem as quatro secções" 4 (length (filter (\l -> take 3 l == "== ") (reportLines st)))
  assertEqual "relatório não altera o estado" st (run (ShowReport Nothing))

assertEqual :: (Eq a, Show a) => String -> a -> a -> IO ()
assertEqual label expected actual
  | expected == actual = putStrLn ("[OK] " ++ label)
  | otherwise = error $ "[FALHOU] " ++ label
      ++ " | esperado=" ++ show expected
      ++ " | obtido=" ++ show actual
