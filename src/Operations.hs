module Operations
  ( checkBorrow
  , borrowBook
  , returnBook
  , nextLoanId
  , validateLoans
  , validateAllLoans
  ) where

import Control.Monad (unless, when)
import Data.List (find)
import Data.Maybe (isNothing)
import Domain
import Model

checkBorrow :: Days -> UserId -> BookId -> [Book] -> [User] -> [Loan] -> Either LoanError (User, Book)
checkBorrow today uid bid books users loans = do
  user <- maybe (Left (UserNotFound uid)) Right (findUser uid users)
  book <- maybe (Left (BookNotFound bid)) Right (findBook bid books)
  unless (isBookAvailable book loans) $
    Left (NoCopiesAvailable bid)
  let limit = maxLoansForType (userType user)
  when (length (activeLoansForUser uid loans) >= limit) $
    Left (LoanLimitReached uid limit)
  when (hasOverdueLoans today uid loans) $
    Left (UserHasOverdueLoans uid)
  return (user, book)

nextLoanId :: [Loan] -> LoanId
nextLoanId = (+ 1) . foldr (max . loanId) 0

borrowBook :: Days -> UserId -> BookId -> [Book] -> [User] -> [Loan] -> Either LoanError [Loan]
borrowBook today uid bid books users loans =
  fmap newLoan (checkBorrow today uid bid books users loans)
  where
    newLoan (user, _) =
      loans ++ [Loan (nextLoanId loans) bid uid today (today + loanDurationForType (userType user)) Nothing]

returnBook :: Days -> LoanId -> [Loan] -> Either LoanError [Loan]
returnBook today lid loans =
  case find ((== lid) . loanId) loans of
    Nothing -> Left (LoanNotFound lid)
    Just loan
      | not (isLoanActive loan)    -> Left (LoanAlreadyReturned lid)
      | today < loanStartDay loan  -> Left (InvalidReturnDay lid today)
      | otherwise                  -> Right (map (markReturned today lid) loans)

markReturned :: Days -> LoanId -> Loan -> Loan
markReturned today lid loan
  | loanId loan == lid = loan { loanReturnDay = Just today }
  | otherwise          = loan

validateLoans :: [Book] -> [User] -> [Loan] -> [LoanError]
validateLoans books users = concatMap check
  where
    check loan =
      [BookNotFound (loanBookId loan) | isNothing (findBook (loanBookId loan) books)]
        ++ [UserNotFound (loanUserId loan) | isNothing (findUser (loanUserId loan) users)]

validateAllLoans :: [Book] -> [User] -> [Loan] -> Either [LoanError] [Loan]
validateAllLoans books users loans =
  case validateLoans books users loans of
    []   -> Right loans
    errs -> Left errs
