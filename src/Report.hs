module Report
  ( formatBookLine
  , formatUserLine
  , formatSummaryLine
  , formatEligibility
  , formatUserType
  , formatStatus
  , formatCurrency
  , formatError
  , formatCount
  , formatMoney
  , formatOutcome
  ) where

import Domain
import Model
import Text.Printf (printf)

formatBookLine :: [Loan] -> Book -> String
formatBookLine loans book =
  show (bookId book)
    ++ " | " ++ bookTitle book
    ++ " (" ++ bookAuthor book ++ ")"
    ++ " | Cat: " ++ bookCategory book
    ++ " | Disponíveis: " ++ show (availableCopies book loans)
    ++ "/" ++ show (bookTotalCopies book)

formatUserLine :: Days -> [Loan] -> User -> String
formatUserLine currentDay loans user =
  show (userId user)
    ++ " | " ++ userName user
    ++ " (" ++ formatUserType (userType user) ++ ")"
    ++ " | Ativos: " ++ show activeCount ++ "/" ++ show maxAllowed
    ++ " | Coimas acumuladas: " ++ formatCurrency totalFine
  where
    activeCount = length (activeLoansForUser (userId user) loans)
    maxAllowed  = maxLoansForType (userType user)
    totalFine   = totalFinesForUser currentDay user loans

formatSummaryLine :: LoanSummary -> String
formatSummaryLine summary =
  "#" ++ show (loanId (summaryLoan summary))
    ++ " | " ++ summaryBookTitle summary
    ++ " | " ++ summaryUserName summary
    ++ " | " ++ formatStatus (summaryStatus summary)
    ++ " | Coima: " ++ formatCurrency (summaryFine summary)

formatEligibility :: Days -> Book -> [Loan] -> User -> String
formatEligibility currentDay book loans user =
  userName user ++ " -> " ++ statusText
  where
    statusText
      | canUserBorrow currentDay user book loans = "PODE requisitar \"" ++ bookTitle book ++ "\""
      | otherwise                                = "IMPEDIDO de requisitar \"" ++ bookTitle book ++ "\""

formatUserType :: UserType -> String
formatUserType StudentUser  = "Estudante"
formatUserType TeacherUser  = "Docente"
formatUserType ExternalUser = "Externo"

formatStatus :: LoanStatus -> String
formatStatus ActiveOnTime        = "Ativo (dentro do prazo)"
formatStatus (ActiveOverdue d)   = "Ativo (EM ATRASO: " ++ show d ++ " dias)"
formatStatus ReturnedOnTime      = "Devolvido (a tempo)"
formatStatus (ReturnedLate d)    = "Devolvido (com atraso: " ++ show d ++ " dias)"

formatCurrency :: Double -> String
formatCurrency val = printf "%.2f EUR" val

formatError :: LoanError -> String
formatError (BookNotFound bid)       = "livro " ++ show bid ++ " não existe"
formatError (UserNotFound uid)       = "utente " ++ show uid ++ " não existe"
formatError (NoCopiesAvailable bid)  = "livro " ++ show bid ++ " sem exemplares disponíveis"
formatError (LoanLimitReached uid n) = "utente " ++ show uid ++ " atingiu o limite de " ++ show n ++ " empréstimos ativos"
formatError (UserHasOverdueLoans uid) = "utente " ++ show uid ++ " tem empréstimos em atraso"
formatError (LoanNotFound lid)       = "empréstimo " ++ show lid ++ " não existe"
formatError (LoanAlreadyReturned lid) = "empréstimo " ++ show lid ++ " já foi devolvido"
formatError (InvalidReturnDay lid d) = "empréstimo " ++ show lid ++ " não pode ser devolvido no dia " ++ show d ++ " (anterior ao início)"

formatCount :: (a -> String) -> (a, Int) -> String
formatCount label (key, n) = label key ++ ": " ++ show n

formatMoney :: (a -> String) -> (a, Double) -> String
formatMoney label (key, v) = label key ++ ": " ++ formatCurrency v

formatOutcome :: String -> Either LoanError a -> String
formatOutcome okText = either (("ERRO: " ++) . formatError) (const ("OK: " ++ okText))
