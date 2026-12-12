module Storage
  ( Library(..)
  , booksFile
  , usersFile
  , loansFile
  , renderBooks
  , renderUsers
  , renderLoans
  , parseLibrary
  , loadLibrary
  , saveLibrary
  ) where

import Control.Exception (IOException, try)
import Data.List (intercalate)
import System.Directory (createDirectoryIfMissing)
import System.FilePath ((</>))
import System.IO (readFile')
import Model
import Operations (validateLoans)
import Parsing
import Report (formatError)

-- Estado completo da biblioteca, tal como fica guardado em disco
data Library = Library
  { libBooks :: [Book]
  , libUsers :: [User]
  , libLoans :: [Loan]
  } deriving (Eq, Show)

booksFile, usersFile, loansFile :: FilePath
booksFile = "livros.csv"
usersFile = "utentes.csv"
loansFile = "emprestimos.csv"

-- Serialização pura: o inverso de Parsing (parse . render == Right)

renderTable :: String -> (a -> [String]) -> [a] -> String
renderTable header toFields = unlines . (header :) . map (intercalate ";" . toFields)

renderBooks :: [Book] -> String
renderBooks = renderTable "id;titulo;autor;categoria;exemplares" $ \b ->
  [show (bookId b), bookTitle b, bookAuthor b, bookCategory b, show (bookTotalCopies b)]

renderUsers :: [User] -> String
renderUsers = renderTable "id;nome;tipo" $ \u ->
  [show (userId u), userName u, renderUserType (userType u)]
  where
    renderUserType StudentUser  = "estudante"
    renderUserType TeacherUser  = "docente"
    renderUserType ExternalUser = "externo"

renderLoans :: [Loan] -> String
renderLoans = renderTable "id;livro;utente;inicio;prazo;devolucao" $ \l ->
  [ show (loanId l), show (loanBookId l), show (loanUserId l)
  , show (loanStartDay l), show (loanDueDay l), maybe "" show (loanReturnDay l) ]

-- Junta o parsing dos três ficheiros e valida as referências entre eles.
-- Pura: recebe o conteúdo já lido, para poder ser testada sem disco.
parseLibrary :: String -> String -> String -> Either String Library
parseLibrary booksTxt usersTxt loansTxt = do
  books <- inFile booksFile (parseBooks booksTxt)
  users <- inFile usersFile (parseUsers usersTxt)
  loans <- inFile loansFile (parseLoans loansTxt)
  case validateLoans books users loans of
    []   -> Right (Library books users loans)
    errs -> Left (loansFile ++ ": referências inválidas: " ++ intercalate "; " (map formatError errs))
  where
    inFile name = either (\e -> Left (name ++ ", linha " ++ show (errorLine e) ++ ": " ++ errorReason e)) Right

-- IO: lê a pasta de dados. Ficheiro em falta ou ilegível vira Left, sem exceção.
loadLibrary :: FilePath -> IO (Either String Library)
loadLibrary dir = do
  contents <- try ((,,) <$> readIn booksFile <*> readIn usersFile <*> readIn loansFile)
  return $ case contents of
    Left err           -> Left (show (err :: IOException))
    Right (bs, us, ls) -> parseLibrary bs us ls
  where
    readIn = readFile' . (dir </>)

-- IO: grava os três ficheiros, criando a pasta se não existir.
saveLibrary :: FilePath -> Library -> IO (Either String ())
saveLibrary dir lib = do
  result <- try $ do
    createDirectoryIfMissing True dir
    writeFile (dir </> booksFile) (renderBooks (libBooks lib))
    writeFile (dir </> usersFile) (renderUsers (libUsers lib))
    writeFile (dir </> loansFile) (renderLoans (libLoans lib))
  return (either (\e -> Left (show (e :: IOException))) Right result)
