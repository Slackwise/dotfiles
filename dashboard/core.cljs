(ns dashboard.core
  (:require [clojure.string :as str]
            [cljs.reader :as reader]
            ["node:child_process" :as cp]
            ["node:fs" :as fs]
            ["node:os" :as os]
            ["node:path" :as path]
            ["node:crypto" :as crypto]))

(def curated
  [{:id "bash/bashrc-install.sh" :title "Configure Bash" :probe :bash}
   {:id "git/git-config.sh" :title "Configure Git" :probe :git}
   {:id "powershell/Install-Profile.ps1" :title "Configure PowerShell" :probe :profile}
   {:id "vim/setup-vim.sh" :title "Configure Vim / Vundle" :probe :vim}
   {:id "doomemacs/install-doom-emacs.sh" :title "Configure Doom Emacs" :probe :doom}
   {:id "fonts/symlink-user-fonts.sh" :title "Link user fonts" :probe :fonts}
   {:id "1password/install-op-cli.cljs" :title "Install 1Password CLI" :probe :op}
   {:id "linux/gnome/install-theme.cljs" :title "Configure GNOME theme"}
   {:id "linux/guix/wsl/build.ps1" :title "Build Guix WSL image" :probe :stock-image}
   {:id "linux/guix/wsl/install-wsl.ps1" :title "Install Guix WSL" :probe :wsl}
   {:id "linux/guix/wsl/import-wsl.ps1" :title "Import / configure Guix WSL" :probe :wsl-test}
   {:id "linux/guix/wsl/clean-wsl.ps1" :title "Clean Guix WSL build artifacts"}
   {:id "linux/guix/wsl/clean-extra-wsl.ps1" :title "Clean additional Guix WSL artifacts"}
   {:id "linux/guix/wsl/release-wsl.ps1" :title "Publish Guix WSL release with 1Password"}
   {:id "bootstrap.sh" :title "Bootstrap all dotfiles"}])

(def ignored-dirs
  #{".git" ".vscode" "node_modules" "dashboard" "channel" "outputs" "tests"
    "Commands" "Modules" "modules"})
(def extensions #{".sh" ".ps1" ".cljs" ".clj" ".pl" ".bat" ".cmd" ".reg"})

(defn linux-distribution [files]
  (loop [[file & remaining] files]
    (if-not file
      {:distro-error "Could not detect Linux distribution: no os-release file found."}
      (let [result (try
                     {:content (.readFileSync fs file "utf8")}
                     (catch :default error
                       (if (= "ENOENT" (.-code error))
                         {:missing true}
                         {:error (.-message error)})))]
        (cond
          (:missing result) (recur remaining)
          (:error result) {:distro-error (str "Could not read " file ": " (:error result))}
          :else
          (let [line (last (filter #(str/starts-with? % "ID=")
                                   (str/split-lines (:content result))))
                match (when line (re-matches #"ID=(?:\"([a-z0-9._-]+)\"|'([a-z0-9._-]+)'|([a-z0-9._-]+))\s*"
                                            line))]
            (if match
              {:distro (or (nth match 1) (nth match 2) (nth match 3))}
              {:distro-error (str "Could not detect Linux distribution: invalid or missing ID in " file ".")})))))))

(defn platform-info [platform files]
  (merge {:platform platform}
         (when (= platform "linux") (linux-distribution files))))

(defn platform-label [{:keys [platform distro]}]
  (str platform (when (= platform "linux") (str " (" (or distro "distro unknown") ")"))))

(defn visible-on? [{:keys [platform distro]} id]
  (if-not (str/starts-with? id "linux/")
    true
    (let [[_ category] (str/split id #"/" 3)
          windows-wsl? (and (= category "guix")
                            (str/includes? id "wsl")
                            (str/ends-with? id ".ps1"))]
      (cond
        (= platform "win32") windows-wsl?
        (not= platform "linux") false
        windows-wsl? false
        (str/starts-with? id "linux/guix/wsl/") false
        (= category "gnome")
        (or (not= id "linux/gnome/install-theme.cljs")
            (contains? #{"ubuntu" "cachyos"} distro))
        (not (str/includes? (subs id 6) "/")) true
        :else (= category distro)))))

(defn discover [root platform]
  (letfn [(walk [dir]
            (mapcat
             (fn [item]
               (let [name (.-name item)
                     file (.join path dir name)]
                 (cond
                   (.isSymbolicLink item) []
                   (.isDirectory item) (if (or (str/starts-with? name ".")
                                               (ignored-dirs name))
                                         [] (walk file))
                   (and (.isFile item)
                        (or (= name "Rakefile") (extensions (.extname path name))))
                   [(str/replace (.relative path root file) "\\" "/")]
                   :else [])))
             (array-seq (.readdirSync fs dir #js {:withFileTypes true}))))]
    (let [ids (set (filter #(visible-on? platform %) (walk root)))
          known (set (map :id curated))]
      (vec (concat (filter #(ids (:id %)) curated)
                   (map #(hash-map :id % :title %)
                        (sort (remove known ids))))))))

(defn tree-rows [entries expanded]
  (letfn [(walk [items depth prefix]
            (let [groups (group-by #(nth (str/split (:id %) #"/") depth) items)
                  folder? (fn [items]
                            (> (count (str/split (:id (first items)) #"/")) (inc depth)))]
              (mapcat
               (fn [[name children]]
                 (let [path (str prefix name)]
                   (if (folder? children)
                     (let [open? (contains? expanded path)
                           row {:kind :folder :path path :name name :depth depth
                                :count (count children) :expanded? open?}]
                       (if open?
                         (cons row (walk children (inc depth) (str path "/")))
                         [row]))
                     [{:kind :script :path (:id (first children)) :depth depth
                       :entry (first children)}])))
               (sort-by (fn [[name items]]
                          [(if (folder? items) 1 0) (str/lower-case name)])
                        groups))))]
    (vec (walk entries 0 ""))))

(defn executable [name]
  (let [windows? (= "win32" (.-platform js/process))
        suffixes (if windows? ["" ".exe" ".cmd" ".bat"] [""])
        dirs (str/split (or (.-PATH (.-env js/process)) "")
                        (if windows? #";" #":"))]
    (some (fn [dir]
            (some (fn [suffix]
                    (let [file (.join path (str/replace dir #"^\"|\"$" "") (str name suffix))]
                      (try
                        (.accessSync fs file (if windows? (.-F_OK (.-constants fs))
                                                (.-X_OK (.-constants fs))))
                        (when (.isFile (.statSync fs file)) file)
                        (catch :default error
                          (if (#{"ENOENT" "ENOTDIR" "EACCES"} (.-code error))
                            nil (throw error))))))
                  suffixes))
          (remove str/blank? dirs))))

(defn runtimes []
  (let [windows? (= "win32" (.-platform js/process))
        system-dir (when windows? (.join path (or (.-SystemRoot (.-env js/process)) "C:\\Windows")
                                        "System32"))
        git-bash (when windows?
                   (some #(when (.existsSync fs %) %)
                         [(.join path (or (.-ProgramFiles (.-env js/process)) "C:\\Program Files")
                                 "Git" "bin" "bash.exe")
                          (.join path (.homedir os) "scoop" "apps" "git" "current" "bin" "bash.exe")]))
        nbb-cli (aget (.-argv js/process) 1)]
    (merge (platform-info (.-platform js/process) ["/etc/os-release" "/usr/lib/os-release"])
     {:bash (if windows? git-bash (executable "bash"))
     :powershell (or (executable "pwsh") (when windows? (executable "powershell"))
                     (when system-dir
                       (let [file (.join path system-dir "WindowsPowerShell" "v1.0" "powershell.exe")]
                         (when (.existsSync fs file) file))))
     :nbb (when (and nbb-cli (.existsSync fs nbb-cli)) nbb-cli)
     :perl (executable "perl") :rake (executable "rake")
     :cmd (when windows? (.-ComSpec (.-env js/process)))
     :reg (when windows? (or (executable "reg")
                            (let [file (.join path system-dir "reg.exe")]
                              (when (.existsSync fs file) file))))
     :op (executable "op")
     :wsl (when windows? (or (executable "wsl")
                            (let [file (.join path system-dir "wsl.exe")]
                              (when (.existsSync fs file) file))))})))

(defn command [root runtime entry args]
  (let [id (:id entry)
        file (.resolve path root id)
        ext (.extname path file)
        windows? (= "win32" (:platform runtime))
        linux? (= "linux" (:platform runtime))
        linux-only? (or (and (str/starts-with? id "linux/")
                            (not= ext ".ps1"))
                        (= id "windows/wsl-bootstrap.sh")
                        (= id "fonts/symlink-user-fonts.sh"))
        [exe prefix] (cond
                       (= ext ".sh") [(:bash runtime) [(str/replace file "\\" "/")]]
                       (= ext ".ps1") [(:powershell runtime) ["-NoLogo" "-NoProfile" "-File" file]]
                       (#{".cljs" ".clj"} ext) [(when (:nbb runtime) (.-execPath js/process))
                                                [(:nbb runtime) file]]
                       (= ext ".pl") [(:perl runtime) [file]]
                       (#{".bat" ".cmd"} ext)
                       [(:cmd runtime)
                        ["/d" "/s" "/c"
                         (str "\"\"" file "\""
                              (apply str (map #(str " \"" % "\"") args)) "\"")]]
                       (= ext ".reg") [(:reg runtime) ["import" file]]
                       (= (.basename path file) "Rakefile") [(:rake runtime) ["-f" file]]
                       :else [nil []])]
    (cond
      (and linux-only? (not linux?)) {:blocked "Requires Linux (launch the dashboard inside WSL for Linux scripts)."}
      (and (or (str/starts-with? id "windows/") (#{".bat" ".cmd" ".reg"} ext)
               (str/includes? id "wsl"))
           (not= ext ".sh") (not windows?)) {:blocked "Requires Windows."}
      (nil? exe) {:blocked (str "Missing runtime for " id ". See dashboard/README.md.")}
      (and (#{".bat" ".cmd"} ext) (some #(re-find #"[\"\r\n]" %) args))
      {:blocked "Batch arguments cannot contain double quotes or newlines."}
      (and windows? (#{".cmd" ".bat"} (.extname path exe))
           (not (#{".cmd" ".bat"} ext)))
      {:blocked "Use an executable runtime, not a Windows .cmd/.bat shim."}
      :else {:exe exe :args (if (#{".bat" ".cmd"} ext) prefix (into prefix args))
             :windows-verbatim? (boolean (#{".bat" ".cmd"} ext))
             :cwd (if (or (#{".bat" ".cmd"} ext) (= (.basename path file) "Rakefile"))
                    (.dirname path file) root)})))

(defn capture [exe args]
  (if-not exe
    {:state :unknown :detail "Probe runtime unavailable"}
    (let [result (.spawnSync cp exe (clj->js args)
                             #js {:encoding "utf8" :timeout 5000 :windowsHide true})]
      (cond
        (.-error result) {:state :error :detail (.-message (.-error result))}
        (= 0 (.-status result)) {:state :installed :detail (str/trim (.-stdout result))}
        (= 1 (.-status result)) {:state :missing :detail "Not configured / not found"}
        :else {:state :error :detail (str "Probe exited " (.-status result) ": "
                                         (str/trim (.-stderr result)))}))))

(def bash-probes
  {:bash "target=\"$repo/bash/bashrc\"; test \"$(readlink \"$HOME/.bashrc\")\" = \"$target\" && grep -Fq '[ -f $HOME/.bashrc ] && source $HOME/.bashrc' \"$HOME/.bash_profile\""
   :git "command -v git >/dev/null || exit 2; includes=\"$(git config --global --get-all include.path)\"; result=$?; if [[ $result != 0 && $result != 1 ]]; then exit 2; fi; printf '%s\\n' \"$includes\" | grep -Fxq \"$repo/git/gitconfig\""
   :vim "test -d \"$HOME/.vim/bundle/vundle/.git\" && { if [[ \"$OSTYPE\" == msys* || \"$OSTYPE\" == cygwin* ]]; then grep -Fq \"$repo/vim/vimrc\" \"$HOME/_vimrc\"; else test \"$(readlink \"$HOME/.vimrc\")\" = \"$repo/vim/vimrc\"; fi; }"
   :doom "test -d \"$HOME/src/doomemacs/.git\" && test \"$(readlink \"$HOME/.emacs.d\")\" = \"$HOME/src/doomemacs\" && test \"$(readlink \"$HOME/.doom.d\")\" = \"$repo/doomemacs\""
   :fonts "test \"$(readlink \"$HOME/.local/share/fonts/dotfiles-fonts\")\" = \"$repo/fonts\""})

(defn status [root runtime entry]
  (let [probe (:probe entry)]
    (cond
      (get bash-probes probe)
      (capture (:bash runtime)
               ["-c" (str "repo=\"$(cd \"$1\" && pwd)\" || exit 2; "
                          (get bash-probes probe))
                "dotfiles-probe" (str/replace root "\\" "/")])
      (= probe :op)
      (if-let [op (:op runtime)] (capture op ["--version"])
          {:state :missing :detail "op not on PATH (restart terminal after installation)"})
      (= probe :profile)
      (capture (:powershell runtime)
               ["-NoProfile" "-Command"
                (str "$ErrorActionPreference='Stop'; $p=Get-Item -LiteralPath $PROFILE -Force -ErrorAction SilentlyContinue; "
                     "if ($p -and $p.LinkType -eq 'SymbolicLink' -and "
                     "($p.Target -contains '" (str/replace (.join path root "powershell" "Profile.ps1") "'" "''")
                     "')) { exit 0 } else { exit 1 }")])
      (#{:personal-image :stock-image} probe)
      (let [file (.join path root (if (= probe :personal-image)
                                   "guix-slackwise-wsl2.tar.gz" "guix-wsl2-x86_64.tar.gz"))]
        {:state (if (.existsSync fs file) :installed :missing)
         :detail (str "Default image path only: " file " (not a verified installation)")})
      (#{:wsl :wsl-test} probe)
      (if-not (:wsl runtime)
        {:state :unknown :detail "WSL unavailable"}
        (let [result (.spawnSync cp (:wsl runtime) #js ["--list" "--quiet"]
                                 #js {:timeout 5000 :windowsHide true})
              name (if (= probe :wsl) "Guix" "GuixTest")]
          (if (or (.-error result) (not= 0 (.-status result)))
            {:state :error :detail (str "WSL probe failed: "
                                       (if-let [error (.-error result)] (.-message error)
                                           (.toString (.-stderr result))))}
            {:state (if (some #{name} (map str/trim (str/split-lines
                                                    (str/replace (.toString (.-stdout result) "utf16le") "\u0000" ""))))
                      :installed :missing)
             :detail (str "Default distribution " name " only; custom names are not checked")})))
      :else {:state :unknown :detail "No reliable installation probe; see recorded runs"})))

(defn state-dir []
  (or (.-DOTFILES_DASHBOARD_STATE (.-env js/process))
      (.join path (.homedir os) ".local" "state" "dotfiles-dashboard")))

(defn read-history [dir]
  (let [file (.join path dir "history.edn")]
    (if (.existsSync fs file)
      (let [value (reader/read-string (.readFileSync fs file "utf8"))]
        (when-not (and (vector? value)
                       (every? #(and (map? %) (string? (:id %)) (string? (:log %))
                                     (string? (:started %)) (string? (:result %))) value))
          (throw (js/Error. (str "Invalid dashboard history: " file))))
        value)
      [])))

(defn save-history! [dir history]
  (.mkdirSync fs dir #js {:recursive true :mode 448})
  (let [file (.join path dir "history.edn")
        temp (str file "." (.randomUUID crypto) ".tmp")]
    (.writeFileSync fs temp (pr-str history) #js {:mode 384})
    (.renameSync fs temp file)))

(defn parse-args [text]
  (let [value (js->clj (js/JSON.parse (if (str/blank? text) "[]" text)))]
    (when-not (and (vector? value) (every? string? value))
      (throw (js/Error. "Arguments must be a JSON array of strings.")))
    value))

(defn safe-text [text]
  (-> text
      (str/replace #"\u001b\][^\u0007]*(?:\u0007|\u001b\\)" "")
      (str/replace #"\u001b\[[0-?]*[ -/]*[@-~]" "")
      (str/replace #"[\u0000-\u0008\u000b-\u001f\u007f]" "")))

(defn log-tail [file]
  (let [fd (.openSync fs file "r")]
    (try
      (let [size (.-size (.fstatSync fs fd))
            length (min size 262144)
            buffer (js/Buffer.alloc length)]
        (.readSync fs fd buffer 0 length (- size length))
        (safe-text (str (when (> size length) "[Earlier output omitted; full log is on disk]\n")
                        (.toString buffer "utf8"))))
      (finally (.closeSync fs fd)))))

(defn run-script! [spec dir entry args on-output]
  (.mkdirSync fs dir #js {:recursive true :mode 448})
  (let [started (.toISOString (js/Date.))
        log (.join path dir (str (.randomUUID crypto) ".log"))
        fd (.openSync fs log "wx" 384)
        record {:id (:id entry) :started started :args args :log log}]
    (try
      (.writeSync fs fd (str (:exe spec) " " (pr-str (:args spec)) "\n\n"))
      (catch :default error
        (.closeSync fs fd)
        (throw error)))
    (js/Promise.
     (fn [resolve reject]
       (try
         (let [child (.spawn cp (:exe spec) (clj->js (:args spec))
                            (clj->js {:cwd (:cwd spec) :stdio ["inherit" "pipe" "pipe"]
                                      :windowsVerbatimArguments (:windows-verbatim? spec)}))
               error (atom nil)]
           (doseq [[stream destination] [[(.-stdout child) (.-stdout js/process)]
                                         [(.-stderr child) (.-stderr js/process)]]]
             (.on stream "data"
                  (fn [chunk]
                    (try
                      (.writeSync fs fd chunk)
                      (on-output destination chunk)
                      (catch :default e
                        (reset! error e)
                        (.kill child))))))
           (.on child "error" #(reset! error %))
           (.on child "close"
                (fn [code signal]
                  (let [result (cond @error (str "error: " (.-message @error))
                                     signal (str "signal: " signal)
                                     :else (str "exit " code))]
                    (try
                      (try
                        (.writeSync fs fd (str "\n\n[Dashboard: " result "]\n"))
                        (finally (.closeSync fs fd)))
                      (resolve (assoc record :result result :exit code :signal signal))
                      (catch :default e (reject e)))))))
         (catch :default e
           (.closeSync fs fd)
           (reject e)))))))
