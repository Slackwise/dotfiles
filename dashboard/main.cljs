(ns dashboard.main
  (:require [dashboard.core :as core]
            [clojure.string :as str]
            [reagent.core :as r]
            ["ink" :refer [render Box Text useInput]]
            ["node:path" :as path]
            ["node:readline" :as readline]))

(def root (.resolve path (.dirname path *file*) ".."))
(def input (.-stdin js/process))
(def output (.-stdout js/process))
(def state (r/atom {:index 0 :view :scripts :scroll 0 :busy false :message "" :expanded #{}
                    :rows (or (.-rows output) 24)
                    :columns (or (.-columns output) 80)}))
(def instance (atom nil))

(defn write! [text] (.write output text))
(defn page-size []
  (max 1 (- (:rows @state) (if (< (:columns @state) 90) 19 12))))
(defn visible-rows [] (core/tree-rows (:entries @state) (:expanded @state)))
(defn selected-row [] (nth (visible-rows) (:index @state) nil))
(defn selected [] (:entry (selected-row)))
(defn latest [id] (last (filter #(= id (:id %)) (:history @state))))

(defn refresh! []
  (let [previous (selected-row)
        runtime (core/runtimes)
        entries (core/discover root runtime)
        rows (core/tree-rows entries (:expanded @state))
        index (or (first (keep-indexed
                          #(when (and (= (:kind previous) (:kind %2))
                                      (= (:path previous) (:path %2))) %1)
                          rows))
                  0)]
    (swap! state assoc :runtime runtime :entries entries
           :statuses (into {} (map #(vector (:id %) (core/status root runtime %)) entries))
           :history (core/read-history (core/state-dir))
           :index index)))

(def status-colors
  {:installed "green" :missing "yellow" :unknown "gray" :error "red"})

(defn label [text color]
  [:> Text {:color color :wrap "truncate-end"} (core/safe-text (str text))])

(defn scripts-view [{:keys [entries expanded index statuses runtime columns] :as data}]
  (let [rows (core/tree-rows entries expanded)
        selected (nth rows index nil)
        entry (:entry selected)
        probe (get statuses (:id entry))
        spec (when entry (core/command root runtime entry []))
        start (max 0 (- index (dec (page-size))))
        wide? (>= columns 90)]
    [:> Box {:flexDirection (if wide? "row" "column") :flexGrow 1}
     [:> Box {:borderStyle "round" :borderColor "cyan" :paddingX 1
              :flexDirection "column" :width (if wide? "55%" "100%")}
      [:> Text {:bold true :color "cyan"} "Scripts by folder"]
      (for [[offset item] (map-indexed vector (take (page-size) (drop start rows)))
            :let [active? (= (+ start offset) index)
                  entry (:entry item)
                  status (:state (get statuses (:id entry)))
                  run (last (filter #(= (:id entry) (:id %)) (:history data)))]]
        ^{:key (:path item)}
        [:> Box
         [:> Text {:color (if active? "cyan" "gray") :bold active?}
          (str (if active? "> " "  ") (apply str (repeat (* 2 (:depth item)) " ")))]
         (if (= :folder (:kind item))
           [:> Text {:bold active? :color "blue" :wrap "truncate-end"}
            (str (if (:expanded? item) "[-] " "[+] ") (:name item) "/ (" (:count item) ")")]
           [:> Box
            [:> Text {:color (get status-colors status "gray")} (str "[" (name status) "] ")]
            [:> Text {:bold active? :wrap "truncate-end"}
             (str (:title entry) (when run (str " | " (:result run))))]])])]
     [:> Box {:borderStyle "round" :borderColor "blue" :paddingX 1
              :flexDirection "column" :flexGrow 1 :width (when-not wide? "100%")}
      [:> Text {:bold true :color "blue"} "Details"]
      (if (= :folder (:kind selected))
        [:> Box {:flexDirection "column"}
         [label (str (:path selected) "/") "white"]
         [label (str (:count selected) " matching scripts") "gray"]
         [label "Enter/Right: expand; Left: collapse or parent." "cyan"]]
        [:> Box {:flexDirection "column"}
         [label (or (:title entry) "No scripts found") "white"]
         [label (or (:id entry) "") "gray"]
         [label (or (:detail probe) "") (get status-colors (:state probe) "gray")]
         [label (or (:blocked spec) "Ready; execution requires confirmation.")
          (if (:blocked spec) "red" "cyan")]
         (when-let [run (latest (:id entry))]
           [label (str "Last run: " (:result run) " | " (:started run)) "white"])])]]))

(defn records-view [{:keys [view scroll history output-lines output-file]}]
  (let [lines (if (= view :history)
                (mapv #(str (:started %) " | " (:id %) " | " (:result %))
                      (reverse history))
                output-lines)]
    [:> Box {:borderStyle "round" :borderColor "cyan" :paddingX 1
             :flexDirection "column" :flexGrow 1}
     [:> Text {:bold true :color "cyan"} (if (= view :history) "Run history" "Saved output")]
     (for [[i line] (map-indexed vector (take (page-size) (drop scroll lines)))]
       ^{:key (str i)}
       [label line "white"])
     [label (str "Line " (if (seq lines) (inc scroll) 0) "/" (count lines)) "gray"]
     [label (or output-file (core/state-dir)) "gray"]]))

(declare key! mount!)

(defn keyboard [_]
  (useInput (fn [text key] (key! text key)))
  nil)

(defn app []
  (let [{:keys [view message runtime] :as data} @state]
    [:> Box {:flexDirection "column" :width "100%"}
     [:> keyboard]
     [:> Box {:borderStyle "round" :borderColor "magenta" :paddingX 1}
      [:> Text {:bold true :color "magenta"} "DOTFILES DASHBOARD"]
      [:> Text {:color "gray" :wrap "truncate-end"} (str "  " (core/platform-label runtime) " | " root)]]
     (if (= view :scripts) [scripts-view data] [records-view data])
     [:> Box {:borderStyle "round" :borderColor "magenta" :paddingX 1 :flexDirection "column"}
      [:> Text {:color "cyan" :wrap "truncate-end"}
       (if (= view :scripts)
         "Up/Down: select | Enter: open/run | Left/Right: tree | o: output | h: history | r: refresh | q: quit"
         "Up/Down: scroll | PgUp/PgDn: page | Enter: open history | Esc/q: back")]
      [label (or (not-empty message) (:distro-error runtime) "Ready.")
       (if (or (str/starts-with? message "ERROR:")
               (and (empty? message) (:distro-error runtime))) "red" "gray")]]]))

(defn mount! []
  (reset! instance (render (r/as-element [app]) #js {:exitOnCtrlC false})))

(defn unmount! []
  (when-let [current @instance]
    (.unmount current)
    (reset! instance nil)))

(defn question! [prompt]
  (js/Promise.
   (fn [resolve]
     (let [rl (.createInterface readline #js {:input input :output output})]
       (.question rl prompt (fn [answer] (.close rl) (resolve answer)))))))

(defn show-output! [run]
  (if run
    (swap! state assoc :view :output :scroll 0 :output-file (:log run)
           :output-lines (vec (str/split-lines (core/log-tail (:log run)))))
    (swap! state assoc :message "No recorded output for this script.")))

(defn run-selected! []
  (let [entry (selected)
        spec (when entry (core/command root (:runtime @state) entry []))]
    (if (or (nil? entry) (:blocked spec))
      (swap! state assoc :busy false :message (or (:blocked spec) "No script selected."))
      (do
        (swap! state assoc :busy true)
        (unmount!)
        (.ref input)
        (write! (str "\n" (:id entry) "\n"
                     "Working directory: " (:cwd spec) "\n"
                     "Output and arguments are saved locally and may contain secrets.\n"
                     "Scripts may install, overwrite, delete, publish, or request elevation.\n"))
        (-> (question! "Arguments as a JSON string array (blank = []): ")
            (.then (fn [text]
                     (let [args (core/parse-args text)
                           command (core/command root (:runtime @state) entry args)]
                       (when (:blocked command)
                         (throw (js/Error. (:blocked command))))
                       (write! (str "\nCommand: " (:exe command) " " (pr-str (:args command)) "\n"))
                       (-> (question! "Type RUN to execute, anything else cancels: ")
                           (.then (fn [answer]
                                    (when (= answer "RUN")
                                      (core/run-script! command (core/state-dir) entry args
                                                        (fn [destination chunk] (.write destination chunk))))))))))
            (.then (fn [record]
                     (when record
                       (let [history (conj (:history @state) record)]
                         (core/save-history! (core/state-dir) history)
                         (swap! state assoc :history history))
                       (write! (str "\n" (:result record) "\nLog: " (:log record) "\n")))
                     (-> (question! "Press Enter to return to the dashboard.")
                         (.then (fn [_] record)))))
            (.then (fn [record]
                     (refresh!)
                     (swap! state assoc :busy false
                            :message (if record "Finished. Use o to review the last output."
                                         "Cancelled. No script was run."))
                     (mount!)))
            (.catch (fn [error]
                      (swap! state assoc :busy false :message (str "ERROR: " (.-message error)))
                      (mount!))))))))

(defn quit! []
  (unmount!)
  (js/process.exit 0))

(defn toggle-folder! [row]
  (swap! state update :expanded
         #(if (contains? % (:path row)) (disj % (:path row)) (conj % (:path row)))))

(defn tree-left! []
  (let [row (selected-row)
        path (:path row)]
    (if (and (= :folder (:kind row)) (:expanded? row))
      (toggle-folder! row)
      (when-let [end (and path (str/last-index-of path "/"))]
        (let [parent (subs path 0 end)
              index (first (keep-indexed #(when (and (= :folder (:kind %2))
                                                     (= parent (:path %2))) %1)
                                         (visible-rows)))]
          (when (some? index) (swap! state assoc :index index)))))))

(defn key! [text key]
  (when-not (:busy @state)
    (try
      (let [scripts? (= :scripts (:view @state))]
        (cond
          (and (.-ctrl key) (= text "c")) (quit!)
          (and scripts? (= text "q")) (quit!)
          (and (not scripts?) (or (.-escape key) (= text "q")))
          (swap! state assoc :view :scripts :scroll 0 :output-file nil)
          (and scripts? (.-return key) (= :folder (:kind (selected-row))))
          (toggle-folder! (selected-row))
          (and scripts? (.-rightArrow key) (= :folder (:kind (selected-row)))
               (not (:expanded? (selected-row))))
          (toggle-folder! (selected-row))
          (and scripts? (.-leftArrow key)) (tree-left!)
          (and scripts? (.-return key))
          (do
            (swap! state assoc :busy true)
            (js/setImmediate
             #(try (run-selected!)
                   (catch :default error
                     (swap! state assoc :busy false :message (str "ERROR: " (.-message error)))))))
          (and scripts? (= text "r"))
          (do (refresh!) (swap! state assoc :message (or (:distro-error (:runtime @state))
                                                         "Local status refreshed.")))
          (and scripts? (= text "o")) (show-output! (latest (:id (selected))))
          (and (= :history (:view @state)) (.-return key))
          (show-output! (nth (vec (reverse (:history @state))) (:scroll @state) nil))
          (and scripts? (= text "h")) (swap! state assoc :view :history :scroll 0 :output-file nil)
          (or (.-upArrow key) (= text "k") (.-pageUp key))
          (swap! state update (if scripts? :index :scroll)
                 #(max 0 (- % (if (.-pageUp key) (page-size) 1))))
          (or (.-downArrow key) (= text "j") (.-pageDown key))
          (swap! state update (if scripts? :index :scroll)
                 #(min (max 0 (dec (count (if scripts? (visible-rows)
                                              (if (= :history (:view @state)) (:history @state)
                                                  (:output-lines @state))))))
                       (+ % (if (.-pageDown key) (page-size) 1))))))
      (catch :default error
        (swap! state assoc :message (str "ERROR: " (.-message error)))))))

(defn -main [& args]
  (cond
    (= args ["--help"])
    (println "Usage: nbb --classpath . dashboard/main.cljs\nAdd --status for read-only local status without a TTY.")
    (= args ["--status"])
    (do
      (refresh!)
      (when-let [error (:distro-error (:runtime @state))]
        (js/console.error error))
      (doseq [entry (:entries @state)]
        (let [probe (get (:statuses @state) (:id entry))
              spec (core/command root (:runtime @state) entry [])]
          (println (str (:id entry) "\t" (name (:state probe)) "\t"
                        (:detail probe)
                        (when (:blocked spec) (str "\t" (:blocked spec)))
                        (when-let [run (latest (:id entry))] (str "\tlast run: " (:result run))))))))
    (seq args) (throw (js/Error. "Unknown arguments. Use --help."))
    (not (and (.-isTTY input) (.-isTTY output)))
    (throw (js/Error. "The dashboard requires an interactive terminal. Use --status for read-only output."))
    :else
    (do
      (refresh!)
      (.on output "resize" #(swap! state assoc :rows (or (.-rows output) 24)
                                  :columns (or (.-columns output) 80)))
      (mount!))))

(try
  (apply -main *command-line-args*)
  (catch :default error
    (js/console.error (str "Dashboard error: " (.-message error)))
    (set! (.-exitCode js/process) 1)))
