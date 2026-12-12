module Parsing
  ( ParseError(..)
  , splitOn
  , splitFields
  , parseUserType
  , parseBook
  , parseUser
  , parseLoan
  , parseBooks
  , parseUsers
  , parseLoans
  ) where

import Data.Char (isSpace)
import Data.List (dropWhileEnd)
import Text.Read (readMaybe)
import Model

-- Erro de parsing: número da linha no ficheiro (contando o cabeçalho) e motivo
data ParseError = ParseError
  { errorLine   :: Int
  , errorReason :: String
  } deriving (Eq, Show)

-- Divide uma linha CSV pelo separador ';' e remove espaços e '\r' das pontas
splitFields :: String -> [String]
splitFields = splitOn ';'

-- Divide pelo separador dado e remove espaços das pontas de cada campo
splitOn :: Char -> String -> [String]
splitOn sep = map trim . go
  where
    go s = case break (== sep) s of
      (field, [])       -> [field]
      (field, _ : rest) -> field : go rest
    trim = dropWhileEnd isSpace . dropWhile isSpace

parseUserType :: String -> Maybe UserType
parseUserType "estudante" = Just StudentUser
parseUserType "docente"   = Just TeacherUser
parseUserType "externo"   = Just ExternalUser
parseUserType _           = Nothing

-- Lê um campo numérico com mensagem de erro que identifica o campo
readField :: String -> String -> Either String Int
readField name raw =
  maybe (Left (name ++ " inválido: '" ++ raw ++ "'")) Right (readMaybe raw)

nonEmpty :: String -> String -> Either String String
nonEmpty name "" = Left (name ++ " vazio")
nonEmpty _ raw   = Right raw

check :: Bool -> String -> Either String ()
check ok reason = if ok then Right () else Left reason

-- livros.csv: id;titulo;autor;categoria;exemplares
parseBook :: [String] -> Either String Book
parseBook [i, title, author, cat, copies] = do
  bid <- readField "id" i
  check (bid > 0) "id tem de ser positivo"
  t <- nonEmpty "título" title
  a <- nonEmpty "autor" author
  c <- nonEmpty "categoria" cat
  n <- readField "exemplares" copies
  check (n >= 0) "exemplares não pode ser negativo"
  return (Book bid t a c n)
parseBook fields = Left (wrongArity 5 fields)

-- utentes.csv: id;nome;tipo (estudante | docente | externo)
parseUser :: [String] -> Either String User
parseUser [i, name, uType] = do
  uid <- readField "id" i
  check (uid > 0) "id tem de ser positivo"
  n <- nonEmpty "nome" name
  t <- maybe (Left ("tipo de utente desconhecido: '" ++ uType ++ "'")) Right (parseUserType uType)
  return (User uid n t)
parseUser fields = Left (wrongArity 3 fields)

-- emprestimos.csv: id;livro;utente;inicio;prazo;devolucao (vazio = ativo)
parseLoan :: [String] -> Either String Loan
parseLoan [i, b, u, start, due, ret] = do
  lid <- readField "id" i
  check (lid > 0) "id tem de ser positivo"
  bid <- readField "livro" b
  uid <- readField "utente" u
  s <- readField "início" start
  d <- readField "prazo" due
  check (s >= 0) "início não pode ser negativo"
  check (d >= s) "prazo anterior ao início"
  r <- if null ret then Right Nothing else Just <$> readField "devolução" ret
  check (maybe True (>= s) r) "devolução anterior ao início"
  return (Loan lid bid uid s d r)
parseLoan fields = Left (wrongArity 6 fields)

wrongArity :: Int -> [String] -> String
wrongArity expected fields =
  "esperados " ++ show expected ++ " campos, encontrados " ++ show (length fields)

-- Ignora o cabeçalho e as linhas vazias; para no primeiro erro, indicando a linha.
-- Rejeita ids repetidos, porque as pesquisas assumem que cada id é único.
parseTable :: (a -> Int) -> ([String] -> Either String a) -> String -> Either ParseError [a]
parseTable key parseRow content = do
  rows <- traverse parseNumbered numbered
  checkUnique rows
  where
    numbered = filter (not . all isSpace . snd) (drop 1 (zip [1 ..] (lines content)))
    parseNumbered (n, line) =
      either (Left . ParseError n) (\x -> Right (n, x)) (parseRow (splitFields line))
    checkUnique = go []
      where
        go _ [] = Right []
        go seen ((n, x) : rest)
          | key x `elem` seen = Left (ParseError n ("id repetido: " ++ show (key x)))
          | otherwise         = (x :) <$> go (key x : seen) rest

parseBooks :: String -> Either ParseError [Book]
parseBooks = parseTable bookId parseBook

parseUsers :: String -> Either ParseError [User]
parseUsers = parseTable userId parseUser

parseLoans :: String -> Either ParseError [Loan]
parseLoans = parseTable loanId parseLoan
