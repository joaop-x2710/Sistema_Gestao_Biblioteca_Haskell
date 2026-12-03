module Main where

import Data.List (intercalate)
import Domain
import GHC.IO.Encoding (setLocaleEncoding, utf8)
import Model
import Operations
import Report
import SampleData
import Stats
import System.IO (hSetEncoding, stderr, stdout)

main :: IO ()
main = do
  configureEncoding
  putStrLn "========================================================================"
  putStrLn "  SISTEMA DE GESTÃO DE BIBLIOTECA E EMPRÉSTIMOS (Fase 2 - Demonstração)"
  putStrLn $ "  Dia de referência: " ++ show referenceDay
  putStrLn "========================================================================"

  section "1. CATÁLOGO DE LIVROS E DISPONIBILIDADE"
  mapM_ (putStrLn . formatBookLine sampleLoans) sampleBooks
  putStrLn $ "Categorias registadas: " ++ intercalate ", " (allCategories sampleBooks)

  section "2. UTENTES REGISTADOS E RESUMO DE EMPRÉSTIMOS / COIMAS"
  mapM_ (putStrLn . formatUserLine referenceDay sampleLoans) sampleUsers

  section "3. RESUMO DOS EMPRÉSTIMOS"
  mapM_ (putStrLn . formatSummaryLine) (buildAllSummaries referenceDay sampleBooks sampleUsers sampleLoans)

  section "4. VERIFICAÇÃO DE ELEGIBILIDADE PARA NOVO EMPRÉSTIMO (Livro 101)"
  case findBook 101 sampleBooks of
    Nothing -> putStrLn "Livro 101 não encontrado."
    Just book ->
      mapM_ (putStrLn . formatEligibility referenceDay book sampleLoans) sampleUsers

  section "5. VALIDAÇÃO DE REFERÊNCIAS (dados inválidos)"
  mapM_ putStrLn (validateLoanReferences sampleBooks sampleUsers sampleInvalidLoans)
  mapM_ (putStrLn . ("  tipado: " ++) . formatError) (validateLoans sampleBooks sampleUsers sampleInvalidLoans)

  section "6. REQUISIÇÕES (Either LoanError)"
  mapM_ (putStrLn . describeBorrow) borrowRequests

  section "7. DEVOLUÇÕES (Either LoanError)"
  mapM_ (putStrLn . describeReturn) returnRequests

  section "8. ESTATÍSTICAS"
  putStrLn "Empréstimos por categoria:"
  mapM_ (putStrLn . ("  " ++) . formatCount id) (loansByCategory sampleBooks sampleLoans)
  putStrLn "Empréstimos por tipo de utente:"
  mapM_ (putStrLn . ("  " ++) . formatCount formatUserType) (loansByUserType sampleUsers sampleLoans)
  putStrLn "Coimas por tipo de utente:"
  mapM_ (putStrLn . ("  " ++) . formatMoney formatUserType) (finesByUserType referenceDay sampleUsers sampleLoans)
  putStrLn $ "Total de coimas: " ++ formatCurrency (totalFines referenceDay sampleUsers sampleLoans)
  putStrLn "Livros mais requisitados (top 3):"
  mapM_ (putStrLn . ("  " ++) . formatCount bookTitle) (topBooks 3 sampleBooks sampleLoans)
  putStrLn "Utentes com mais coimas (top 3):"
  mapM_ (putStrLn . ("  " ++) . formatMoney userName) (topFinedUsers 3 referenceDay sampleUsers sampleLoans)
  putStrLn $ "Utentes com atrasos: " ++ intercalate ", " (map userName (usersWithOverdue referenceDay sampleUsers sampleLoans))
  putStrLn $ "Duração média dos empréstimos devolvidos: "
    ++ maybe "sem empréstimos devolvidos" (\d -> show d ++ " dias") (averageLoanDuration sampleLoans)

  section "9. CASOS LIMITE (conjunto edge*)"
  mapM_ (putStrLn . formatBookLine edgeLoans) edgeBooks
  mapM_ (putStrLn . formatUserLine referenceDay edgeLoans) edgeUsers
  mapM_ (putStrLn . describeEdgeBorrow) edgeRequests
  putStrLn $ "Duração média sem devoluções: "
    ++ maybe "sem empréstimos devolvidos" (\d -> show d ++ " dias") (averageLoanDuration (filter isLoanActive edgeLoans))
  where
    section title = putStrLn ("\n" ++ title) >> putStrLn (replicate 72 '-')

    borrowRequests :: [(UserId, BookId)]
    borrowRequests = [(1, 101), (3, 101), (1, 102), (99, 101), (1, 999)]

    returnRequests :: [(LoanId, Days)]
    returnRequests = [(2, referenceDay), (3, referenceDay), (42, referenceDay), (1, 10)]

    edgeRequests :: [(UserId, BookId)]
    edgeRequests = [(10, 202), (11, 201), (11, 203), (12, 202), (13, 202)]

    describeBorrow (uid, bid) =
      "Utente " ++ show uid ++ " requisita livro " ++ show bid ++ " -> "
        ++ either (("ERRO: " ++) . formatError) (\ls -> "OK: empréstimo " ++ show (loanId (last ls)) ++ " criado")
             (borrowBook referenceDay uid bid sampleBooks sampleUsers sampleLoans)

    describeReturn (lid, day) =
      "Devolução do empréstimo " ++ show lid ++ " no dia " ++ show day ++ " -> "
        ++ formatOutcome "devolvido" (returnBook day lid sampleLoans)

    describeEdgeBorrow (uid, bid) =
      "Utente " ++ show uid ++ " requisita livro " ++ show bid ++ " -> "
        ++ formatOutcome "pode requisitar" (checkBorrow referenceDay uid bid edgeBooks edgeUsers edgeLoans)

configureEncoding :: IO ()
configureEncoding = do
  setLocaleEncoding utf8
  hSetEncoding stdout utf8
  hSetEncoding stderr utf8
