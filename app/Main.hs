module Main where

import Control.Exception (IOException, try)
import GHC.IO.Encoding (setLocaleEncoding, utf8)
import System.Environment (getArgs)
import System.Exit (exitFailure)
import System.IO (hFlush, hPutStrLn, hSetEncoding, isEOF, stderr, stdout)
import App
import Storage

main :: IO ()
main = do
  configureEncoding
  args <- getArgs
  let dir = case args of
        (d : _) -> d
        []      -> "data"
  loaded <- loadLibrary dir
  case loaded of
    Left err -> do
      hPutStrLn stderr ("Não foi possível carregar os dados de '" ++ dir ++ "': " ++ err)
      exitFailure
    Right lib -> do
      let st = initialState lib
      putStrLn "Sistema de Gestão de Biblioteca e Empréstimos"
      putStrLn ("Dados: " ++ dir ++ " | Dia atual: " ++ show (stToday st) ++ " | ajuda para ver os comandos")
      loop dir st

-- Lê um comando, executa-o (puro), imprime o resultado e grava se os dados mudaram
loop :: FilePath -> AppState -> IO ()
loop dir st = do
  putStr "> "
  hFlush stdout
  eof <- isEOF
  if eof
    then putStrLn ""
    else do
      line <- getLine
      case parseCommand line of
        Left err -> putStrLn ("Erro: " ++ err) >> loop dir st
        Right cmd -> do
          let (st', out) = runCommand cmd st
          case cmd of
            ShowReport (Just path) -> exportReport path out
            _                      -> mapM_ putStrLn out
          saveIfChanged dir st st'
          if cmd == Quit then return () else loop dir st'

exportReport :: FilePath -> [String] -> IO ()
exportReport path out = do
  result <- try (writeFile path (unlines out))
  putStrLn $ case result of
    Left err -> "Erro ao exportar: " ++ show (err :: IOException)
    Right () -> "Relatório gravado em " ++ path

saveIfChanged :: FilePath -> AppState -> AppState -> IO ()
saveIfChanged dir old new
  | stLibrary old == stLibrary new = return ()
  | otherwise = do
      saved <- saveLibrary dir (stLibrary new)
      either (\err -> putStrLn ("Erro ao gravar: " ++ err)) return saved

configureEncoding :: IO ()
configureEncoding = do
  setLocaleEncoding utf8
  hSetEncoding stdout utf8
  hSetEncoding stderr utf8
