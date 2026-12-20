(ns install-op-cli
  (:require [clojure.string :as str]
            ["node:child_process" :as child-process]
            ["node:fs" :as fs]
            ["node:os" :as os]
            ["node:path" :as path]))

(defn fail! [message]
  (throw (js/Error. message)))

(defn run! [command args options]
  (let [result (.spawnSync child-process command (clj->js args) options)]
    (when (or (.-error result) (not= 0 (.-status result)))
      (when-let [stderr (.-stderr result)]
        (when (seq stderr) (js/console.error stderr)))
      (fail! (str "Command failed: " command " " (str/join " " args)
                  (when-let [error (.-error result)] (str " (" (.-message error) ")")))))
    result))

(defn command-available? [command]
  (let [result (.spawnSync child-process command #js ["--version"] #js {:stdio "ignore"})]
    (and (nil? (.-error result)) (= 0 (.-status result)))))

(defn verify-op! []
  (run! "op" ["--version"] #js {:stdio "inherit"}))

(defn install-windows! []
  (when-not (command-available? "winget")
    (fail! "winget is required to install 1Password CLI on Windows."))
  (run! "winget" ["install" "1password-cli"
                  "--accept-source-agreements" "--accept-package-agreements"]
        #js {:stdio "inherit"})
  (if (command-available? "op")
    (verify-op!)
    (println "Installation completed. Restart your terminal, then run `op --version`.")))

(defn install-macos! []
  (when-not (command-available? "brew")
    (fail! "Homebrew is required to install 1Password CLI on macOS."))
  (run! "brew" ["install" "1password-cli"] #js {:stdio "inherit"})
  (verify-op!))

(def linux-architectures
  {"x64" "amd64"
   "arm64" "arm64"
   "arm" "arm"
   "ia32" "386"})

(defn append-path-block! [file block]
  (let [marker "# 1Password CLI"
        content (if (.existsSync fs file) (.readFileSync fs file "utf8") "")]
    (when-not (str/includes? content marker)
      (.mkdirSync fs (.dirname path file) #js {:recursive true})
      (.appendFileSync fs file
                       (str (when (and (seq content) (not (str/ends-with? content "\n"))) "\n")
                            block "\n")))))

(defn install-linux! []
  (let [architecture (get linux-architectures (.-arch js/process))
        home (or (.-HOME (.-env js/process)) (.homedir os))
        install-dir (.join path home ".local" "bin")
        temp-dir (.mkdtempSync fs (.join path (.tmpdir os) "op-cli-"))
        archive (.join path temp-dir "op.zip")]
    (try
      (when-not architecture
        (fail! (str "Unsupported Linux architecture: " (.-arch js/process))))
      (let [metadata (run! "curl"
                           ["-fsSL" "https://app-updates.agilebits.com/check/1/0/CLI2/en/2.0.0/N"]
                           #js {:encoding "utf8"})
            version (.-version (js/JSON.parse (.-stdout metadata)))]
        (when-not (and (string? version) (re-matches #"\d+\.\d+\.\d+" version))
          (fail! "Couldn't determine the latest 1Password CLI version."))
        (run! "curl"
              ["-fsSL" "-o" archive
               (str "https://cache.agilebits.com/dist/1P/op2/pkg/v" version
                    "/op_linux_" architecture "_v" version ".zip")]
              #js {:stdio "inherit"})
        (run! "unzip" ["-q" "-o" archive "-d" temp-dir] #js {:stdio "inherit"})
        (.mkdirSync fs install-dir #js {:recursive true})
        (.copyFileSync fs (.join path temp-dir "op") (.join path install-dir "op"))
        (.chmodSync fs (.join path install-dir "op") 493)
        (let [login-file (or (some #(when (.existsSync fs (.join path home %))
                                      (.join path home %))
                                   [".bash_profile" ".bash_login" ".profile"])
                             (.join path home ".profile"))]
          (doseq [file (distinct [(.join path home ".bashrc")
                                  login-file
                                  (.join path home ".zshrc")
                                  (.join path home ".zprofile")])]
            (append-path-block! file "export PATH=\"$HOME/.local/bin:$PATH\" # 1Password CLI"))
          (append-path-block! (.join path home ".config" "fish" "conf.d" "op-cli.fish")
                              "fish_add_path \"$HOME/.local/bin\" # 1Password CLI"))
        (run! (.join path install-dir "op") ["--version"] #js {:stdio "inherit"})
        (println (str "Installed 1Password CLI in " install-dir
                      ". Start a new shell to refresh PATH.")))
      (finally
        (.rmSync fs temp-dir #js {:recursive true :force true})))))

(defn usage []
  (println "Usage: nbb 1password/install-op-cli.cljs")
  (println "Installs the 1Password CLI on macOS, Windows, or Linux."))

(defn -main [& args]
  (cond
    (= args ["--help"]) (usage)
    (seq args) (fail! "Unexpected arguments. Use --help for usage.")
    (command-available? "op") (verify-op!)
    (= "win32" (.-platform js/process)) (install-windows!)
    (= "darwin" (.-platform js/process)) (install-macos!)
    (= "linux" (.-platform js/process)) (install-linux!)
    :else (fail! (str "Unsupported operating system: " (.-platform js/process)))))

(apply -main *command-line-args*)
