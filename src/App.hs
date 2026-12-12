module App
  ( AppState(..)
  , Command(..)
  , initialState
  , parseCommand
  , runCommand
  , helpText
  , reportLines
  ) where

import Data.Char (isSpace, toLower)
import Data.List (intercalate, isInfixOf)
import Text.Read (readMaybe)
import Domain
import Model
import Operations
import Parsing (parseBook, parseUser, splitOn)
import Report
import Stats
import Storage (Library(..))

-- Estado da sessão: os dados da biblioteca e o dia atual da simulação
data AppState = AppState
  { stLibrary :: Library
  , stToday   :: Days
  } deriving (Eq, Show)

data Command
  = Help
  | ListBooks
  | ListUsers
  | ListLoans
  | Search String
  | Borrow UserId BookId
  | Return LoanId
  | AddBook String String String Int
  | AddUser String UserType
  | SetDay Days
  | ShowStats
  | ShowReport (Maybe FilePath)
  | Quit
  deriving (Eq, Show)

-- O dia inicial é o último dia registado nos empréstimos (início ou devolução)
initialState :: Library -> AppState
initialState lib = AppState lib (foldr max 0 (concatMap loanDays (libLoans lib)))
  where
    loanDays l = loanStartDay l : maybe [] pure (loanReturnDay l)

helpText :: [String]
helpText =
  [ "Comandos:"
  , "  livros                                   lista o catálogo"
  , "  utentes                                  lista os utentes"
  , "  emprestimos                              lista os empréstimos"
  , "  pesquisar <texto>                        procura livros por título ou autor"
  , "  requisitar <utente> <livro>              cria um empréstimo"
  , "  devolver <empréstimo>                    regista a devolução no dia atual"
  , "  novo-livro <título>|<autor>|<categoria>|<exemplares>"
  , "  novo-utente <nome>|<estudante|docente|externo>"
  , "  dia <n>                                  muda o dia atual"
  , "  estatisticas                             estatísticas de utilização"
  , "  relatorio [ficheiro]                     relatório completo no ecrã ou num ficheiro"
  , "  ajuda                                    mostra esta ajuda"
  , "  sair                                     termina o programa"
  ]

-- Converte uma linha escrita pelo utilizador num comando, ou explica o erro
parseCommand :: String -> Either String Command
parseCommand input =
  case words input of
    []                     -> Left "escreva um comando (ajuda para ver a lista)"
    ["ajuda"]              -> Right Help
    ["livros"]             -> Right ListBooks
    ["utentes"]            -> Right ListUsers
    ["emprestimos"]        -> Right ListLoans
    ["estatisticas"]       -> Right ShowStats
    ["sair"]               -> Right Quit
    ["relatorio"]          -> Right (ShowReport Nothing)
    ["relatorio", path]    -> Right (ShowReport (Just path))
    ("pesquisar" : ws@(_ : _)) -> Right (Search (unwords ws))
    ["requisitar", u, b]   -> Borrow <$> number "utente" u <*> number "livro" b
    ["devolver", l]        -> Return <$> number "empréstimo" l
    ["dia", d]             -> SetDay <$> number "dia" d
    ("novo-livro" : _)     -> argsFor "novo-livro" >>= parseNewBook
    ("novo-utente" : _)    -> argsFor "novo-utente" >>= parseNewUser
    (cmd : _)              -> Left ("comando inválido ou argumentos errados: " ++ cmd)
  where
    argsFor cmd = Right (splitOn '|' (drop (length cmd) (dropWhile isSpace input)))

number :: String -> String -> Either String Int
number name raw =
  case readMaybe raw of
    Just n | n >= 0 -> Right n
    _               -> Left (name ++ " tem de ser um número: '" ++ raw ++ "'")

-- O ';' é o separador do CSV, por isso não pode aparecer em texto gravado
noSeparator :: [String] -> Either String ()
noSeparator fields
  | any (elem ';') fields = Left "o texto não pode conter ';'"
  | otherwise             = Right ()

-- Reutiliza as validações do Parsing; o id real é atribuído em runCommand
parseNewBook :: [String] -> Either String Command
parseNewBook fields@[title, author, cat, copies] = do
  noSeparator fields
  b <- parseBook ["1", title, author, cat, copies]
  return (AddBook (bookTitle b) (bookAuthor b) (bookCategory b) (bookTotalCopies b))
parseNewBook _ = Left "uso: novo-livro <título>|<autor>|<categoria>|<exemplares>"

parseNewUser :: [String] -> Either String Command
parseNewUser fields@[name, uType] = do
  noSeparator fields
  u <- parseUser ["1", name, uType]
  return (AddUser (userName u) (userType u))
parseNewUser _ = Left "uso: novo-utente <nome>|<estudante|docente|externo>"

-- Executa um comando sobre o estado: devolve o novo estado e as linhas a mostrar.
-- Função pura; o Main só imprime, grava e decide quando parar.
runCommand :: Command -> AppState -> (AppState, [String])
runCommand cmd st@(AppState lib today) =
  case cmd of
    Help      -> (st, helpText)
    Quit      -> (st, ["Até à próxima."])
    ListBooks -> (st, orEmpty "Sem livros." (map (formatBookLine loans) books))
    ListUsers -> (st, orEmpty "Sem utentes." (map (formatUserLine today loans) users))
    ListLoans -> (st, orEmpty "Sem empréstimos." (map formatSummaryLine (buildAllSummaries today books users loans)))
    Search q  -> (st, orEmpty "Nenhum livro encontrado." (map (formatBookLine loans) (filter (matches q) books)))
    SetDay d
      | d < today -> (st, ["O dia não pode recuar (dia atual: " ++ show today ++ ")."])
      | otherwise -> (st { stToday = d }, ["Dia atual: " ++ show d])
    Borrow uid bid ->
      applyLoans ("Empréstimo criado: livro " ++ show bid ++ " para o utente " ++ show uid ++ ".")
        (borrowBook today uid bid books users loans)
    Return lid ->
      applyLoans ("Empréstimo " ++ show lid ++ " devolvido no dia " ++ show today ++ ".")
        (returnBook today lid loans)
    AddBook t a c n ->
      let b = Book (nextId (map bookId books)) t a c n
      in (st { stLibrary = lib { libBooks = books ++ [b] } }, ["Livro criado: " ++ formatBookLine loans b])
    AddUser name t ->
      let u = User (nextId (map userId users)) name t
      in (st { stLibrary = lib { libUsers = users ++ [u] } }, ["Utente criado: " ++ formatUserLine today loans u])
    ShowStats -> (st, statsLines today lib)
    ShowReport _ -> (st, reportLines st)
  where
    books = libBooks lib
    users = libUsers lib
    loans = libLoans lib
    applyLoans okMsg = either (\e -> (st, ["Erro: " ++ formatError e]))
                              (\ls -> (st { stLibrary = lib { libLoans = ls } }, [okMsg]))
    matches q b = lower q `isInfixOf` lower (bookTitle b ++ " " ++ bookAuthor b)
    lower = map toLower
    orEmpty msg [] = [msg]
    orEmpty _ ls   = ls
    nextId = (+ 1) . foldr max 0

-- Relatório completo do estado atual, usado no ecrã e na exportação
reportLines :: AppState -> [String]
reportLines st@(AppState lib today) =
  ["Relatório da biblioteca (dia " ++ show today ++ ")"]
    ++ section "Livros" ListBooks
    ++ section "Utentes" ListUsers
    ++ section "Empréstimos" ListLoans
    ++ ["", "== Estatísticas"] ++ statsLines today lib
  where
    section title cmd = ["", "== " ++ title] ++ snd (runCommand cmd st)

statsLines :: Days -> Library -> [String]
statsLines today (Library books users loans) =
  ["Empréstimos por categoria:"]
    ++ indent (map (formatCount id) (loansByCategory books loans))
    ++ ["Empréstimos por tipo de utente:"]
    ++ indent (map (formatCount formatUserType) (loansByUserType users loans))
    ++ ["Coimas por tipo de utente:"]
    ++ indent (map (formatMoney formatUserType) (finesByUserType today users loans))
    ++ ["Total de coimas: " ++ formatCurrency (totalFines today users loans)]
    ++ ["Livros mais requisitados (top 3):"]
    ++ indent (map (formatCount bookTitle) (topBooks 3 books loans))
    ++ ["Utentes com mais coimas (top 3):"]
    ++ indent (map (formatMoney userName) (topFinedUsers 3 today users loans))
    ++ ["Utentes com atrasos: " ++ orNone (intercalate ", " (map userName (usersWithOverdue today users loans)))]
    ++ ["Duração média dos empréstimos devolvidos: "
        ++ maybe "sem empréstimos devolvidos" (\d -> show d ++ " dias") (averageLoanDuration loans)]
  where
    indent = map ("  " ++)
    orNone "" = "nenhum"
    orNone s  = s
