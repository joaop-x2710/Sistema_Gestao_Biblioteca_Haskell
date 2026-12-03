module Stats
  ( loansByCategory
  , loansByUserType
  , finesByUserType
  , totalFines
  , topBooks
  , topFinedUsers
  , averageLoanDuration
  , usersWithOverdue
  ) where

import Data.List (nub, sortBy)
import Data.Maybe (mapMaybe)
import Data.Ord (Down(..), comparing)
import Domain
import Model

loansByCategory :: [Book] -> [Loan] -> [(Category, Int)]
loansByCategory books loans =
  map (\cat -> (cat, length (filter (inCategory cat) loans))) (allCategories books)
  where
    inCategory cat = maybe False ((== cat) . bookCategory) . flip findBook books . loanBookId

loansByUserType :: [User] -> [Loan] -> [(UserType, Int)]
loansByUserType users loans =
  map (\t -> (t, length (filter ((== Just t) . loanUserType) loans))) [minBound .. maxBound]
  where
    loanUserType = fmap userType . flip findUser users . loanUserId

finesByUserType :: Days -> [User] -> [Loan] -> [(UserType, Double)]
finesByUserType today users loans =
  map (\t -> (t, sum (map fine (filter ((== t) . userType) users)))) [minBound .. maxBound]
  where
    fine user = totalFinesForUser today user loans

totalFines :: Days -> [User] -> [Loan] -> Double
totalFines today users loans = foldr ((+) . snd) 0 (finesByUserType today users loans)

topBooks :: Int -> [Book] -> [Loan] -> [(Book, Int)]
topBooks n books loans =
  take n
    . sortBy (comparing (Down . snd) <> comparing (bookId . fst))
    . filter ((> 0) . snd)
    $ map (\b -> (b, length (filter ((== bookId b) . loanBookId) loans))) books

topFinedUsers :: Int -> Days -> [User] -> [Loan] -> [(User, Double)]
topFinedUsers n today users loans =
  take n
    . sortBy (comparing (Down . snd) <> comparing (userId . fst))
    . filter ((> 0) . snd)
    $ map (\u -> (u, totalFinesForUser today u loans)) users

averageLoanDuration :: [Loan] -> Maybe Double
averageLoanDuration loans =
  case mapMaybe duration loans of
    []    -> Nothing
    spans -> Just (fromIntegral (sum spans) / fromIntegral (length spans))
  where
    duration loan = fmap (subtract (loanStartDay loan)) (loanReturnDay loan)

usersWithOverdue :: Days -> [User] -> [Loan] -> [User]
usersWithOverdue today users =
  mapMaybe (flip findUser users) . nub . map loanUserId . filter (isLoanOverdue today)
