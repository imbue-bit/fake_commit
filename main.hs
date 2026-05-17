import System.Process
import System.Environment (getEnvironment, getArgs)
import System.Exit (ExitCode(..), exitFailure)
import System.CPUTime (getCPUTime)
import Text.Printf (printf)

dbg :: String -> String -> IO ()
dbg moduleName msg = putStrLn $ printf "[dbg:%-4s] %s" moduleName msg

exitToCode :: ExitCode -> Int
exitToCode ExitSuccess = 0
exitToCode (ExitFailure n) = n

data InjectMode = ModePayload | ModeKeep deriving (Show, Eq)

parseArgs :: [String] -> IO InjectMode
parseArgs ["payload"] = return ModePayload
parseArgs ["keep"]    = return ModeKeep
parseArgs _ = do
    dbg "sys"  "err:   missing or invalid runlevel parameter."
    dbg "sys"  "use:   runghc epoch_injector.hs <payload | keep>"
    dbg "info" "opt:   payload -> injects raw data blob (epoch_blob.dat)"
    dbg "info" "opt:   keep    -> injects stealth phantom file (.gitkeep)"
    exitFailure

main :: IO ()
main = do
    t0 <- getCPUTime
    dbg "sys" "init: temporal injection daemon started."

    args <- getArgs
    mode <- parseArgs args

    let (targetFile, payload, commitMsg) = case mode of
            ModePayload -> 
                ( "epoch_blob.dat"
                , "kernel.time.override=1970-01-01t00:00:00z\nsys.arch=unix\n"
                , "core: inject epoch anchor at genesis"
                )
            ModeKeep -> 
                ( ".gitkeep"
                , ""
                , "chore: track directory via 1970 phantom keep"
                )

    let payloadSize = length payload
        checksum = sum (map fromEnum payload) 

    dbg "cfg" $ printf "mode:  %s selected." (show mode)

    dbg "fs"  $ printf "alloc: writing payload -> %s" targetFile
    writeFile targetFile payload
    dbg "fs"  $ printf "stat:  bytes=%d chksum=0x%04x inode=untracked" payloadSize checksum

    dbg "git" "stage: syncing modified chunk to index."
    let addProc = (proc "git" ["add", targetFile]) { std_out = CreatePipe, std_err = CreatePipe }
    (_, _, _, hAdd) <- createProcess addProc
    rcAdd <- waitForProcess hAdd
    dbg "proc" $ printf "exit:  git_add return_code=0x%02x" (exitToCode rcAdd)

    dbg "env" "mut:   injecting forged epoch signatures."
    dbg "env" "val:   git_author_date -> 1970-01-01t12:00:00"
    dbg "env" "val:   git_committer_date -> 1970-01-01t12:00:00"
    
    baseEnv <- getEnvironment
    let spoofedDate = "1970-01-01T12:00:00"
        mutatedEnv = [ ("GIT_AUTHOR_DATE", spoofedDate)
                     , ("GIT_COMMITTER_DATE", spoofedDate)
                     ] ++ baseEnv

    let commitProc = (proc "git" ["commit", "-m", commitMsg]) 
                     { env = Just mutatedEnv
                     , std_out = CreatePipe 
                     , std_err = CreatePipe 
                     }
                     
    dbg "proc" "spawn: executing git_commit with mutated env."
    (_, _, _, hCommit) <- createProcess commitProc
    rcCommit <- waitForProcess hCommit

    t1 <- getCPUTime
    let latencyMs = (t1 - t0) `div` 1000000000

    case rcCommit of
        ExitSuccess -> do
            dbg "proc" $ printf "exit:  git_commit return_code=0x00 latency=%dms" latencyMs
            dbg "sys"  "audit: temporal shift verified."
            dbg "net"  "tx:    awaiting manual uplink instruction."
            dbg "cmd"  "> git push origin main"
        ExitFailure code -> do
            dbg "proc" $ printf "err:   fatal exception in git_commit status=0x%02x" code
            dbg "sys"  "halt:  injection aborted."
