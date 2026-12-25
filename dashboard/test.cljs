(ns dashboard.test
  (:require [dashboard.core :as core]
            [clojure.string :as str]
            [cljs.test :refer [deftest is testing run-tests]]
            ["node:child_process" :as cp]
            ["node:fs" :as fs]
            ["node:os" :as os]
            ["node:path" :as path]))

(def test-dir (.dirname path *file*))

(defn fixture []
  (.mkdtempSync fs (.join path (.tmpdir os) "dotfiles-dashboard-test-")))

(defn put! [dir relative content]
  (let [file (.join path dir relative)]
    (.mkdirSync fs (.dirname path file) #js {:recursive true})
    (.writeFileSync fs file content)
    file))

(deftest discovery
  (let [dir (fixture)]
    (try
      (put! dir "git/git-config.sh" "")
      (put! dir "linux/guix/wsl/build.ps1" "")
      (put! dir "custom/my task.cljs" "")
      (put! dir "local-repo/.git/config" "")
      (put! dir "local-repo/new-tool.pl" "")
      (put! dir "tmux/Rakefile" "")
      (put! dir "node_modules/example/install.sh" "")
      (put! dir "tests/test.sh" "")
      (put! dir ".git/hook.sh" "")
      (put! dir "powershell/Modules/library.ps1" "")
      (let [entries (core/discover dir {:platform "win32"})]
        (is (= ["git/git-config.sh" "linux/guix/wsl/build.ps1"
                "custom/my task.cljs" "local-repo/new-tool.pl" "tmux/Rakefile"] (mapv :id entries)))
        (is (= "Configure Git" (:title (first entries)))))
      (finally (.rmSync fs dir #js {:recursive true :force true})))))

(deftest distribution-detection
  (let [dir (fixture)
        etc (.join path dir "etc-release")
        fallback (.join path dir "usr-release")]
    (try
      (is (= {:platform "win32"} (core/platform-info "win32" [etc fallback])))
      (is (re-find #"no os-release" (:distro-error (core/platform-info "linux" [etc fallback]))))
      (put! dir "usr-release" "NAME=Example\nID=gentoo\n")
      (is (= {:platform "linux" :distro "gentoo"}
             (core/platform-info "linux" [etc fallback])))
      (put! dir "etc-release" "ID=old\nNAME=\"Ubuntu\"\nID=\"ubuntu\"\nID_LIKE=debian\n")
      (is (= {:platform "linux" :distro "ubuntu"}
             (core/platform-info "linux" [etc fallback])))
      (put! dir "etc-release" "ID='cachyos'\n")
      (is (= "cachyos" (:distro (core/platform-info "linux" [etc fallback]))))
      (put! dir "etc-release" "NAME=Invalid\nID=Ubuntu\n")
      (is (re-find #"invalid or missing ID" (:distro-error (core/platform-info "linux" [etc fallback]))))
      (is (re-find #"Could not read" (:distro-error (core/platform-info "linux" [dir fallback]))))
      (finally (.rmSync fs dir #js {:recursive true :force true})))))

(deftest platform-filtering
  (let [dir (fixture)
        ids ["bootstrap.sh" "linux/shared.sh" "linux/ubuntu/setup.sh"
             "linux/gentoo/fontconfig_infinality.sh" "linux/gnome/install-theme.cljs"
             "linux/gnome/other.sh" "linux/guix/configure.sh"
             "linux/guix/wsl/import-wsl.ps1" "linux/guix/wsl/build.ps1"
             "linux/guix/wsl/bootstrap-builder.sh"
             "linux/guix/wsl/wsl-boot.sh" "linux/arch/setup.sh"]
        visible (fn [platform] (set (map :id (core/discover dir platform))))]
    (try
      (doseq [id ids] (put! dir id ""))
      (is (= #{"bootstrap.sh" "linux/guix/wsl/import-wsl.ps1" "linux/guix/wsl/build.ps1"}
             (visible {:platform "win32"})))
      (is (= #{"bootstrap.sh"} (visible {:platform "darwin"})))
      (is (= #{"bootstrap.sh" "linux/shared.sh" "linux/ubuntu/setup.sh"
               "linux/gnome/install-theme.cljs" "linux/gnome/other.sh"}
             (visible {:platform "linux" :distro "ubuntu"})))
      (is (= #{"bootstrap.sh" "linux/shared.sh"
               "linux/gnome/install-theme.cljs" "linux/gnome/other.sh"}
             (visible {:platform "linux" :distro "cachyos"})))
      (is (= #{"bootstrap.sh" "linux/shared.sh" "linux/gentoo/fontconfig_infinality.sh"
               "linux/gnome/other.sh"}
             (visible {:platform "linux" :distro "gentoo"})))
      (is (= #{"bootstrap.sh" "linux/shared.sh" "linux/guix/configure.sh"
               "linux/gnome/other.sh"}
             (visible {:platform "linux" :distro "guix"})))
      (is (= #{"bootstrap.sh" "linux/shared.sh" "linux/arch/setup.sh"
               "linux/gnome/other.sh"}
             (visible {:platform "linux" :distro "arch"})))
      (is (= #{"bootstrap.sh" "linux/shared.sh" "linux/gnome/other.sh"}
             (visible {:platform "linux" :distro "pop"})))
      (is (= #{"bootstrap.sh" "linux/shared.sh" "linux/gnome/other.sh"}
             (visible {:platform "linux" :distro nil})))
      (finally (.rmSync fs dir #js {:recursive true :force true})))))

(deftest folder-tree
  (let [entries [{:id "git/git-config.sh" :title "Git"}
                 {:id "linux/guix/wsl/build.ps1" :title "Build"}
                 {:id "linux/guix/wsl/install.ps1" :title "Install"}
                 {:id "bootstrap.sh" :title "Bootstrap"}]
        rows #(core/tree-rows entries %)]
    (is (= [[:script "bootstrap.sh" 0] [:folder "git" 0] [:folder "linux" 0]]
           (mapv (juxt :kind :path :depth) (rows #{}))))
    (is (= [[:script "bootstrap.sh" 0] [:folder "git" 0]
            [:folder "linux" 0] [:folder "linux/guix" 1]
            [:folder "linux/guix/wsl" 2] [:script "linux/guix/wsl/build.ps1" 3]
            [:script "linux/guix/wsl/install.ps1" 3]]
           (mapv (juxt :kind :path :depth) (rows #{"linux" "linux/guix" "linux/guix/wsl"}))))
    (is (= 2 (:count (last (rows #{})))))
    (is (= "Build" (:title (:entry (nth (rows #{"linux" "linux/guix" "linux/guix/wsl"}) 5)))))
    (is (= [] (core/tree-rows [] #{})))))

(deftest command-construction
  (let [runtime {:platform "linux" :bash "/bin/bash" :powershell "/bin/pwsh"
                 :nbb "/tools/nbb/cli.js" :rake "/bin/rake"}
        root (.resolve path "a repo")]
    (testing "Paths with spaces and arguments stay separate"
      (let [spec (core/command root runtime {:id "bash/bashrc-install.sh"} ["a b" "$HOME"])]
        (is (= "/bin/bash" (:exe spec)))
        (is (= ["a b" "$HOME"] (subvec (:args spec) 1)))
        (is (= root (:cwd spec)))))
    (is (:blocked (core/command root runtime {:id "linux/guix/wsl/build.ps1"} [])))
    (is (:blocked (core/command root (assoc runtime :platform "win32")
                               {:id "linux/ubuntu/setup.sh"} [])))
    (is (:blocked (core/command root (dissoc runtime :bash)
                               {:id "bash/bashrc-install.sh"} [])))
    (is (:blocked (core/command root (assoc runtime :platform "win32" :cmd "cmd.exe")
                               {:id "sample.bat"} ["invalid\"quote"])))
    (is (= [(.-execPath js/process) ["/tools/nbb/cli.js" (.resolve path root "tool.cljs")]]
           ((juxt :exe :args) (core/command root runtime {:id "tool.cljs"} []))))
    (is (= (.join path root "tmux")
           (:cwd (core/command root runtime {:id "tmux/Rakefile"} []))))))

(deftest argument-validation
  (is (= [] (core/parse-args "")))
  (is (= ["-ImagePath" "C:\\a b\\image.tar.gz"]
         (core/parse-args "[\"-ImagePath\", \"C:\\\\a b\\\\image.tar.gz\"]")))
  (is (thrown? js/Error (core/parse-args "[12]")))
  (is (thrown? js/Error (core/parse-args "{}")))
  (is (thrown? js/Error (core/parse-args "--flag"))))

(deftest history-and-output
  (let [dir (fixture)]
    (try
      (is (= [] (core/read-history dir)))
      (let [record {:id "script.sh" :started "2026-12-24" :result "exit 7"
                    :log (.join path dir "run.log")}]
        (core/save-history! dir [record])
        (is (= [record] (core/read-history dir))))
      (put! dir "history.edn" "{broken")
      (is (thrown? js/Error (core/read-history dir)))
      (let [file (put! dir "run.log" (str (.repeat "x" 300000)
                                         "\n\u001b[31mfailed\u001b[0m\n\u001b]0;title\u0007done\n"))]
        (let [tail (core/log-tail file)]
          (is (< (count tail) 262250))
          (is (re-find #"Earlier output omitted" tail))
          (is (re-find #"failed\ndone" tail))
          (is (not (re-find #"\u001b" tail)))))
      (finally (.rmSync fs dir #js {:recursive true :force true})))))

(deftest probes-do-not-infer-from-history
  (let [dir (fixture)]
    (try
      (is (= :unknown (:state (core/status dir {} {:id "other.sh"}))))
      (is (= :unknown (:state (core/status dir {} {:probe :bash}))))
      (is (= :missing (:state (core/status dir {} {:probe :stock-image}))))
      (put! dir "guix-wsl2-x86_64.tar.gz" "")
      (is (= :installed (:state (core/status dir {} {:probe :stock-image}))))
      (is (= :error (:state (core/capture (.-execPath js/process) ["-e" "process.exit(4)"]))))
      (finally (.rmSync fs dir #js {:recursive true :force true})))))

(deftest git-probe
  (if-let [bash (:bash (core/runtimes))]
    (let [dir (fixture)
          home (.join path dir "home")
          check (fn []
                  (core/capture bash
                                ["-c" (str "export HOME=\"$(cd \"$2\" && pwd)\"; "
                                           "unset GIT_CONFIG_GLOBAL GIT_CONFIG_COUNT; "
                                           "repo=\"$(cd \"$1\" && pwd)\"; "
                                           (get core/bash-probes :git))
                                 "probe-test" (str/replace dir "\\" "/")
                                 (str/replace home "\\" "/")]))]
      (try
        (.mkdirSync fs home)
        (is (= :missing (:state (check))))
        (let [result (core/capture bash ["-c" "cd \"$1\" && pwd" "probe-test"
                                        (str/replace dir "\\" "/")])
              repo (:detail result)]
          (is (= :installed (:state result)))
          (put! home ".gitconfig" (str "[include]\npath = " repo "/git/gitconfig-extra\n"))
          (is (= :missing (:state (check))))
          (put! home ".gitconfig" (str "[include]\npath = " repo "/git/gitconfig\n"))
          (is (= :installed (:state (check)))))
        (put! home ".gitconfig" "[invalid config")
        (is (= :error (:state (check))))
        (finally (.rmSync fs dir #js {:recursive true :force true}))))
    (println "Skipping Git probe checks: Bash is unavailable.")))

(defn integration! []
  (let [dir (fixture)
        entry {:id "synthetic.js"}
        script (put! dir "synthetic.js"
                     "console.log('stdout marker'); console.error('stderr marker'); process.exit(7);")
        spec {:exe (.-execPath js/process) :args [script] :cwd dir}]
    (-> (core/run-script! spec dir entry [] (fn [_ _]))
        (.then (fn [record]
                 (assert (= "exit 7" (:result record)))
                 (assert (= 7 (:exit record)))
                 (let [log (core/log-tail (:log record))]
                   (assert (re-find #"stdout marker" log))
                   (assert (re-find #"stderr marker" log))
                   (assert (re-find #"Dashboard: exit 7" log)))
                 (core/save-history! dir [record])
                 (assert (= [record] (core/read-history dir)))
                 (core/run-script! (assoc spec :exe (.join path dir "missing-executable"))
                                   dir entry [] (fn [_ _]))))
        (.then (fn [record]
                 (assert (re-find #"^error:" (:result record)))
                 (assert (re-find #"ENOENT" (core/log-tail (:log record))))
                 (put! dir "synthetic.cljs" "(println \"nbb child marker\")")
                 (let [entry {:id "synthetic.cljs"}
                       spec (core/command dir (core/runtimes) entry [])]
                   (assert (nil? (:blocked spec)))
                   (core/run-script! spec dir entry [] (fn [_ _])))))
        (.then (fn [record]
                 (assert (= "exit 0" (:result record)))
                 (assert (re-find #"nbb child marker" (core/log-tail (:log record))))
                 (println "Process integration checks passed.")))
        (.finally #(.rmSync fs dir #js {:recursive true :force true})))))

(let [result (run-tests 'dashboard.test)]
  (if (pos? (+ (:fail result) (:error result)))
    (set! (.-exitCode js/process) 1)
    (-> (integration!)
        (.then (fn [_]
                 (doseq [file ["ui.test.cjs" "bootstrap.test.cjs"]]
                   (let [env (js/Object.assign #js {} (.-env js/process)
                                               #js {:NBB_CLI (:nbb (core/runtimes))})
                         result (.spawnSync cp (.-execPath js/process)
                                            (clj->js [(.resolve path test-dir file)])
                                            #js {:stdio "inherit" :env env :timeout 60000})]
                     (when (or (.-error result) (not= 0 (.-status result)))
                       (throw (js/Error. (str file " failed: "
                                              (if-let [error (.-error result)] (.-message error)
                                                  (.-status result))))))))))
        (.catch (fn [error]
                  (js/console.error error)
                  (set! (.-exitCode js/process) 1))))))
