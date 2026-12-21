(ns install-theme
  (:require [clojure.string :as str]
            ["node:child_process" :as child-process]
            ["node:fs" :as fs]
            ["node:os" :as os]
            ["node:path" :as path]))

(def blur-extension {:uuid "blur-my-shell@aunetx" :name "Blur my Shell"})
(def dash-extension {:uuid "dash-to-panel@jderose9.github.com" :name "Dash to Panel"})
(def schema "org.gnome.shell.extensions.blur-my-shell")
(def dash-schema "org.gnome.shell.extensions.dash-to-panel")
(def css (.join path (.dirname path (.realpathSync fs *file*)) "gtk.css"))

(def font-revision "ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9")
(def nine-weights [0 40 50 80 100 180 200 205 210])
(def roboto-families
  [{:name "Roboto" :ubuntu "fonts-roboto" :cachyos "ttf-roboto"
    :weights nine-weights :license "ofl/roboto/OFL.txt"
    :files [{:name "Roboto-VF.ttf" :source "ofl/roboto/Roboto[wdth,wght].ttf" :slants [0]}
            {:name "Roboto-Italic-VF.ttf" :source "ofl/roboto/Roboto-Italic[wdth,wght].ttf" :slants [100]}]}
   {:name "Roboto Condensed" :ubuntu "fonts-roboto" :cachyos "ttf-roboto"
    :weights nine-weights :license "ofl/robotocondensed/OFL.txt"
    :files [{:name "RobotoCondensed-VF.ttf" :source "ofl/robotocondensed/RobotoCondensed[wght].ttf" :slants [0]}
            {:name "RobotoCondensed-Italic-VF.ttf" :source "ofl/robotocondensed/RobotoCondensed-Italic[wght].ttf" :slants [100]}]}
   {:name "Roboto Mono" :ubuntu "fonts-roboto-mono" :cachyos "ttf-roboto-mono"
    :weights [0 40 50 80 100 180 200] :license "ofl/robotomono/OFL.txt"
    :files [{:name "RobotoMono-VF.ttf" :source "ofl/robotomono/RobotoMono[wght].ttf" :slants [0]}
            {:name "RobotoMono-Italic-VF.ttf" :source "ofl/robotomono/RobotoMono-Italic[wght].ttf" :slants [100]}]}
   {:name "Roboto Slab" :ubuntu "fonts-roboto-slab" :cachyos "ttf-roboto-slab"
    :weights nine-weights :license "apache/robotoslab/LICENSE.txt"
    :files [{:name "RobotoSlab-VF.ttf" :source "apache/robotoslab/RobotoSlab[wght].ttf" :slants [0]}]}
   {:name "Roboto Serif" :ubuntu "fonts-roboto-serif" :cachyos "ttf-roboto-serif"
    :weights nine-weights :license "ofl/robotoserif/OFL.txt"
    :files [{:name "RobotoSerif-VF.ttf" :source "ofl/robotoserif/RobotoSerif[GRAD,opsz,wdth,wght].ttf" :slants [0]}
            {:name "RobotoSerif-Italic-VF.ttf" :source "ofl/robotoserif/RobotoSerif-Italic[GRAD,opsz,wdth,wght].ttf" :slants [100]}]}
   {:name "Roboto Flex" :ubuntu "fonts-roboto-flex" :cachyos "ttf-roboto-flex"
    :weights (conj nine-weights 215) :license "ofl/robotoflex/OFL.txt"
    :files [{:name "RobotoFlex-VF.ttf" :source "ofl/robotoflex/RobotoFlex[GRAD,opsz,slnt,wdth,wght].ttf" :slants [0 100]}]}])

(def dash-style-settings
  [["global-border-radius" "0"]
   ["appicon-margin" "8"]
   ["appicon-padding" "4"]
   ["appicon-style" "'NORMAL'"]
   ["animate-appicon-hover" "false"]
   ["animate-appicon-hover-animation-type" "'SIMPLE'"]
   ["animate-appicon-hover-animation-duration" "{'SIMPLE': uint32 160, 'RIPPLE': 130, 'PLANK': 100}"]
   ["animate-appicon-hover-animation-rotation" "{'SIMPLE': 0, 'RIPPLE': 10, 'PLANK': 0}"]
   ["animate-appicon-hover-animation-travel" "{'SIMPLE': 0.29999999999999999, 'RIPPLE': 0.40000000000000002, 'PLANK': 0.0}"]
   ["animate-appicon-hover-animation-zoom" "{'SIMPLE': 1.0, 'RIPPLE': 1.25, 'PLANK': 2.0}"]
   ["animate-appicon-hover-animation-convexity" "{'RIPPLE': 2.0, 'PLANK': 1.0, 'SIMPLE': 0.0}"]
   ["animate-appicon-hover-animation-extent" "{'RIPPLE': 4, 'PLANK': 4, 'SIMPLE': 1}"]
   ["highlight-appicon-hover" "true"]
   ["highlight-appicon-hover-background-color" "'rgba(238, 238, 236, 0.1)'"]
   ["highlight-appicon-pressed-background-color" "'rgba(238, 238, 236, 0.18)'"]
   ["highlight-appicon-hover-border-radius" "0"]
   ["dot-position" "'BOTTOM'"]
   ["dot-style-focused" "'SEGMENTED'"]
   ["dot-style-unfocused" "'SEGMENTED'"]
   ["dot-size" "3"]
   ["dot-color-dominant" "false"]
   ["dot-color-override" "false"]
   ["dot-color-unfocused-different" "false"]
   ["dot-color-1" "'#5294e2'"]
   ["dot-color-2" "'#5294e2'"]
   ["dot-color-3" "'#5294e2'"]
   ["dot-color-4" "'#5294e2'"]
   ["dot-color-unfocused-1" "'#5294e2'"]
   ["dot-color-unfocused-2" "'#5294e2'"]
   ["dot-color-unfocused-3" "'#5294e2'"]
   ["dot-color-unfocused-4" "'#5294e2'"]
   ["focus-highlight" "true"]
   ["focus-highlight-color" "'#EEEEEE'"]
   ["focus-highlight-opacity" "20"]
   ["focus-highlight-dominant" "false"]
   ["panel-side-margins" "0"]
   ["panel-top-bottom-margins" "0"]
   ["panel-side-padding" "0"]
   ["panel-top-bottom-padding" "0"]
   ["trans-use-custom-bg" "false"]
   ["trans-bg-color" "'#000'"]
   ["trans-use-custom-opacity" "true"]
   ["trans-panel-opacity" "0.0"]
   ["trans-use-dynamic-opacity" "true"]
   ["trans-dynamic-behavior" "'MAXIMIZED_WINDOWS'"]
   ["trans-dynamic-distance" "20"]
   ["trans-dynamic-anim-target" "0.80000000000000004"]
   ["trans-dynamic-anim-time" "300"]
   ["trans-use-custom-gradient" "false"]
   ["trans-gradient-top-color" "'#000'"]
   ["trans-gradient-top-opacity" "0.0"]
   ["trans-gradient-bottom-color" "'#000'"]
   ["trans-gradient-bottom-opacity" "0.20000000000000001"]
   ["trans-use-border" "false"]
   ["trans-border-use-custom-color" "false"]
   ["trans-border-custom-color" "'rgba(200,200,200,0.2)'"]
   ["trans-border-width" "1"]])

(defn log! [color label message]
  (let [output (str "\u001b[" color "m[" label "]\u001b[0m " message)]
    (if (#{"WARN" "ERROR"} label)
      (js/console.error output)
      (println output))))

(defn info! [message] (log! 36 "INFO" message))
(defn success! [message] (log! 32 "OK" message))
(defn warn! [message] (log! 33 "WARN" message))
(defn fail! [message] (throw (js/Error. message)))

(defn check-result! [command args result]
  (when (or (.-error result) (not= 0 (.-status result)))
    (when (seq (.-stderr result))
      (js/console.error (.-stderr result)))
    (fail! (str "Command failed: " command " " (str/join " " args)
                (if-let [error (.-error result)]
                  (str " (" (.-message error) ")")
                  (str " (status " (.-status result) ")")))))
  result)

(defn run! [command args]
  (check-result! command args
                 (.spawnSync child-process command (clj->js args) #js {:stdio "inherit"})))

(defn capture-result [command args]
  (.spawnSync child-process command (clj->js args) #js {:encoding "utf8" :maxBuffer 10485760}))

(defn capture! [command args]
  (str/replace (.-stdout (check-result! command args (capture-result command args))) #"\n+$" ""))

(defn stat [file]
  (.lstatSync fs file #js {:throwIfNoEntry false}))

(defn command-available? [command]
  (boolean
   (some (fn [directory]
           (let [file (.join path (if (seq directory) directory ".") command)]
             (when (stat file)
               (try
                 (.accessSync fs file (.-X_OK (.-constants fs)))
                 (.isFile (.statSync fs file #js {:throwIfNoEntry false}))
                 (catch :default error
                   (if (#{"ENOENT" "EACCES"} (.-code error))
                     false
                     (throw error)))))))
         (str/split (or (.-PATH (.-env js/process)) "") #":"))))

(defn read-file [file] (.readFileSync fs file "utf8"))
(defn read-json [file] (js->clj (js/JSON.parse (read-file file))))

(defn set-setting! [settings-schema key value]
  (when-not (= value (capture! "gsettings" ["get" settings-schema key]))
    (run! "gsettings" ["set" settings-schema key value])
    (when-not (= value (capture! "gsettings" ["get" settings-schema key]))
      (fail! (str "Setting " settings-schema " " key
                  " did not persist; check your session and dconf permissions.")))))

(def escapes
  {"\\" "\\" "'" "'" "\"" "\"" "a" "\u0007" "b" "\b"
   "f" "\f" "n" "\n" "r" "\r" "t" "\t" "v" "\u000b"})

(defn unescape-string [raw]
  (str/replace raw #"\\(u[0-9a-fA-F]{4}|U[0-9a-fA-F]{8}|[\s\S])"
               (fn [[_ escape]]
                 (cond
                   (contains? escapes escape) (get escapes escape)
                   (re-matches #"[uU][0-9a-fA-F]+" escape)
                   (js/String.fromCodePoint (js/parseInt (subs escape 1) 16))
                   :else (fail! "Unsupported escape in enabled-extensions.")))))

;; GSettings prints GVariant arrays, not JSON; never evaluate their contents.
(defn parse-extensions [text]
  (let [prefix (re-find #"^\s*(?:@as\s+)?\[\s*" text)]
    (when-not prefix (fail! "Unexpected enabled-extensions value."))
    (loop [remaining (subs text (count prefix)) extensions [] allow-empty? true]
      (if (and allow-empty? (re-matches #"\]\s*" remaining))
        extensions
        (let [[whole raw] (or (re-find #"^'((?:[^'\\]|\\.)*)'\s*" remaining)
                              (re-find #"^\"((?:[^\"\\]|\\.)*)\"\s*" remaining))]
          (when-not whole (fail! "Unexpected string in enabled-extensions."))
          (let [tail (subs remaining (count whole))
                parsed (conj extensions (unescape-string raw))]
            (if (re-matches #"\]\s*" tail)
              parsed
              (let [separator (re-find #"^,\s*" tail)]
                (when-not separator (fail! "Unexpected separator in enabled-extensions."))
                (recur (subs tail (count separator)) parsed false)))))))))

(defn format-extensions [extensions]
  (js/JSON.stringify (clj->js extensions)))

(defn has-pipeline? [pipelines pipeline]
  (let [tokens (re-seq #"'(?:[^'\\]|\\.)*'|\"(?:[^\"\\]|\\.)*\"|[{}]"
                       (str/replace pipelines #"^@a\{sa\{sv\}\}\s*" ""))]
    (loop [remaining tokens depth 0]
      (when-let [token (first remaining)]
        (cond
          (= token "{") (recur (next remaining) (inc depth))
          (= token "}") (recur (next remaining) (dec depth))
          (and (= depth 1) (#{(str "'" pipeline "'") (str "\"" pipeline "\"")} token)) true
          :else (recur (next remaining) depth))))))

(defn install-packages! [distribution]
  (let [ubuntu? (= distribution "ubuntu")
        manager-package (if ubuntu? "gnome-shell-extension-manager" "extension-manager")
        glib-package (if ubuntu? "libglib2.0-bin" "glib2")
        manager-installed? (or (command-available? "extension-manager")
                               (and (command-available? "flatpak")
                                    (some #{"com.mattjakeman.ExtensionManager"}
                                          (str/split-lines
                                           (capture! "flatpak" ["list" "--app" "--columns=application"])))))
        tools [["curl" "curl"] ["unzip" "unzip"]
               ["gnome-shell" "gnome-shell"] ["gnome-extensions" "gnome-shell"]
               ["fc-list" "fontconfig"] ["fc-scan" "fontconfig"] ["fc-cache" "fontconfig"]
               ["gsettings" glib-package] ["glib-compile-schemas" glib-package]]
        packages (vec (distinct
                       (concat (when-not manager-installed? [manager-package])
                               (keep (fn [[tool package]]
                                       (when-not (command-available? tool) package))
                                     tools))))]
    (if manager-installed?
      (success! "Extension Manager is already installed.")
      (info! (str "Extension Manager is missing; scheduling " manager-package " for installation.")))
    (when (seq packages)
      (info! (str "Installing required packages: " (str/join " " packages)
                  " (sudo may request authentication)."))
      (if ubuntu?
        (do
          (run! "sudo" ["-A" "apt-get" "update"])
          (run! "sudo" (into ["-A" "apt-get" "install" "-y"] packages)))
        (run! "sudo" (into ["-A" "pacman" "-S" "--needed" "--noconfirm"] packages)))
      (success! "Required packages installed."))))

(defn font-coverage [family output]
  (set
   (keep (fn [line]
           (let [[name weight slant] (str/split line #"\|")]
             (when (and (= name family)
                        (re-matches #"[0-9]+" (or weight ""))
                        (re-matches #"[0-9]+" (or slant "")))
               [(js/parseInt weight 10) (js/parseInt slant 10)])))
         (str/split-lines output))))

(def font-format "%{family[0]}|%{weight}|%{slant}\n")

(defn missing-font-files [{:keys [name weights files]}]
  (let [coverage (font-coverage name (capture! "fc-list" [name (str "--format=" font-format)]))]
    (filterv (fn [{:keys [slants]}]
               (some (fn [slant]
                       (some #(not (contains? coverage [% slant])) weights))
                     slants))
             files)))

(defn installed-ubuntu-package? [package]
  (let [result (capture-result "dpkg-query" ["-W" "-f=${Status}" package])]
    (when (or (.-error result) (not (#{0 1} (.-status result))))
      (check-result! "dpkg-query" ["-W" package] result))
    (= "install ok installed" (.-stdout result))))

(defn install-font-packages! [distribution]
  (let [missing (filterv #(seq (missing-font-files %)) roboto-families)]
    (when (seq missing)
      (let [ubuntu? (= distribution "ubuntu")
            catalog (set (str/split-lines
                          (if ubuntu?
                            (capture! "apt-cache" ["pkgnames" "fonts-roboto"])
                            (capture! "pacman" ["-Slq"]))))
            installed (when-not ubuntu? (set (str/split-lines (capture! "pacman" ["-Qq"]))))
            packages (->> missing
                          (map #(get % (if ubuntu? :ubuntu :cachyos)))
                          distinct
                          (filter #(contains? catalog %))
                          (remove #(if ubuntu? (installed-ubuntu-package? %) (contains? installed %)))
                          vec)]
        (when (seq packages)
          (info! (str "Installing available Roboto font packages: " (str/join " " packages)
                      " (sudo may request authentication)."))
          (if ubuntu?
            (do
              (run! "sudo" ["-A" "apt-get" "update"])
              (run! "sudo" (into ["-A" "apt-get" "install" "-y"] packages)))
            (run! "sudo" (into ["-A" "pacman" "-S" "--needed" "--noconfirm"] packages)))
          (success! "Available Roboto font packages installed."))))))

(defn google-font-url [source]
  (str "https://raw.githubusercontent.com/google/fonts/" font-revision "/"
       (str/join "/" (map js/encodeURIComponent (str/split source #"/")))))

(defn download-google-file! [temp directory source filename]
  (let [target (.join path directory filename)
        staged (.join path temp filename)]
    (if (stat target)
      target
      (do
        (run! "curl" ["--fail" "--silent" "--show-error" "--location" "--globoff"
                      "--proto" "=https" "--proto-redir" "=https"
                      (google-font-url source) "-o" staged])
        staged))))

(defn install-google-fonts! [home]
  (let [missing (keep (fn [family]
                        (let [files (missing-font-files family)]
                          (when (seq files) [family files])))
                      roboto-families)]
    (when (seq missing)
      (let [data-home (or (not-empty (.-XDG_DATA_HOME (.-env js/process)))
                          (.join path home ".local" "share"))
            directory (.join path data-home "fonts" "google-roboto")
            temp (.mkdtempSync fs (.join path (.tmpdir os) "google-roboto-"))]
        (try
          (.mkdirSync fs directory #js {:recursive true})
          (doseq [[{:keys [name weights license]} files] missing]
            (info! (str "Installing missing " name " styles from Google Fonts."))
            (let [license-name (str (str/replace name #"\s+" "-") "-LICENSE.txt")
                  license-file (download-google-file! temp directory license license-name)]
              (when-not (seq (str/trim (read-file license-file)))
                (fail! (str "The license for " name " is empty.")))
              (when-not (= license-file (.join path directory license-name))
                (.copyFileSync fs license-file (.join path directory license-name)
                               (.-COPYFILE_EXCL (.-constants fs)))))
            (doseq [{filename :name :keys [source slants]} files]
              (let [font-file (download-google-file! temp directory source filename)
                    result (capture! "fc-scan" [(str "--format=" font-format) font-file])
                    coverage (font-coverage name result)]
                (when (some (fn [slant]
                              (some #(not (contains? coverage [% slant])) weights))
                            slants)
                  (fail! (str "Downloaded font " filename " has unexpected family or style coverage.")))
                (when-not (= font-file (.join path directory filename))
                  (.copyFileSync fs font-file (.join path directory filename)
                                 (.-COPYFILE_EXCL (.-constants fs)))))))
          (run! "fc-cache" ["-f" directory])
          (finally
            (.rmSync fs temp #js {:recursive true :force true})))))))

(defn configure-fonts! [home distribution]
  (info! "Checking Roboto, Condensed, Mono, Slab, Serif, and Flex font styles.")
  (install-font-packages! distribution)
  (install-google-fonts! home)
  (doseq [{:keys [name] :as family} roboto-families]
    (when-let [files (seq (missing-font-files family))]
      (fail! (str "Fontconfig cannot find all " name " styles: "
                  (str/join ", " (map :name files)) "."))))
  (success! "All requested Roboto families and styles are available.")
  (let [current (capture! "gsettings" ["get" "org.gnome.desktop.interface" "font-name"])
        [_ raw] (or (re-matches #"'((?:[^'\\]|\\.)*)'" current)
                    (re-matches #"\"((?:[^\"\\]|\\.)*)\"" current))
        description (when raw (unescape-string raw))
        [_ size] (when description (re-find #"(?:^|\s)([0-9]+(?:\.[0-9]+)?(?:px)?)$" description))]
    (when-not size
      (fail! (str "Cannot preserve the size of the GNOME interface font: " current ".")))
    (info! (str "Setting the GNOME interface font to Roboto Condensed, retaining size " size "."))
    (set-setting! "org.gnome.desktop.interface" "font-name" (str "'Roboto Condensed " size "'"))
    (success! "GNOME interface font saved.")))

(defn download-extension! [{:keys [uuid name]} shell-version data-home]
  (info! (str "Fetching " name " for GNOME " shell-version " from extensions.gnome.org."))
  (let [temp (.mkdtempSync fs (.join path (.tmpdir os) "gnome-extension-"))
        metadata-file (.join path temp "info.json")
        archive (.join path temp "extension.zip")
        curl ["--fail" "--silent" "--show-error" "--location"
              "--proto" "=https" "--proto-redir" "=https"]]
    (try
      (run! "curl" (into curl ["--get" "--data-urlencode" (str "uuid=" uuid)
                               "--data-urlencode" (str "shell_version=" shell-version)
                               "https://extensions.gnome.org/extension-info/" "-o" metadata-file]))
      (let [metadata (read-json metadata-file)
            version-tag (get-in metadata ["shell_version_map" shell-version "pk"])]
        (when-not (= uuid (get metadata "uuid"))
          (fail! "Unexpected extension UUID in the server response."))
        (when-not (and (js/Number.isSafeInteger version-tag) (pos? version-tag))
          (fail! (str "No compatible Blur my Shell release found for GNOME " shell-version ".")))
        (run! "curl" (into curl [(str "https://extensions.gnome.org/download-extension/"
                                     uuid ".shell-extension.zip?version_tag=" version-tag)
                                "-o" archive])))
      (run! "gnome-extensions" ["install" "--force" archive])
      (success! (str name " installed."))
      (.join path data-home "gnome-shell" "extensions" uuid)
      (finally
        (.rmSync fs temp #js {:recursive true :force true})))))

(defn install-extension! [home {:keys [uuid name] :as extension}]
  (let [version-output (capture! "gnome-shell" ["--version"])
        [_ major minor] (re-find #"([0-9]+)\.([0-9]+)" version-output)]
    (when-not major
      (fail! (str "Cannot determine GNOME Shell version from: " version-output)))
    (let [shell-version (if (>= (js/parseInt major 10) 40) major (str major "." minor))
          data-home (or (not-empty (.-XDG_DATA_HOME (.-env js/process))) (.join path home ".local" "share"))
          data-dirs (str/split (or (not-empty (.-XDG_DATA_DIRS (.-env js/process)))
                                  "/usr/local/share:/usr/share") #":")
          installed (some (fn [base]
                            (let [directory (.join path base "gnome-shell" "extensions" uuid)]
                              (when (.existsSync fs (.join path directory "metadata.json"))
                                directory)))
                          (cons data-home data-dirs))
          compatible? (when installed
                        (let [metadata (read-json (.join path installed "metadata.json"))
                              versions (get metadata "shell-version")]
                          (when-not (and (map? metadata) (vector? versions) (every? string? versions))
                            (fail! "Invalid installed extension metadata."))
                          (and (= uuid (get metadata "uuid")) (some #{shell-version} versions))))]
      (if compatible?
        (do (success! (str name " is already installed for GNOME " shell-version ".")) installed)
        (do
          (when installed
            (warn! (str "Installed " name " does not match GNOME " shell-version
                        "; fetching a compatible release.")))
          (download-extension! extension shell-version data-home))))))

(defn load-schema! [extension-dir name]
  (info! (str "Loading " name "'s settings schema."))
  (let [schema-dir (.join path extension-dir "schemas")]
    (when-not (.existsSync fs schema-dir)
      (fail! (str "Extension schemas are missing from " extension-dir ".")))
    (when-not (.existsSync fs (.join path schema-dir "gschemas.compiled"))
      (run! "glib-compile-schemas" [schema-dir]))
    (aset (.-env js/process) "GSETTINGS_SCHEMA_DIR" schema-dir)))

(defn configure-blur! [extension-dir]
  (load-schema! extension-dir "Blur my Shell")
  (doseq [[child key] [["applications" "blur"] ["applications" "enable-all"]
                      ["applications" "opacity"] ["applications" "dynamic-opacity"]
                      ["applications" "corner-radius"] ["applications" "corner-when-maximized"]
                      ["applications" "rounded-corners"]
                      ["applications" "blur-menus"]
                      ["applications" "unblur-when-fullscreen"]
                      ["appfolder" "override-background"] ["appfolder" "style-dialogs"]
                      ["overview" "override-overview-component-style"] ["overview" "style-components"]
                      ["dash-to-dock" "blur"] ["dash-to-dock" "override-background"]
                      ["dash-to-dock" "static-blur"] ["dash-to-dock" "style-dash-to-dock"]
                      ["dash-to-dock" "pipeline"] ["dash-to-dock" "pipeline-light"]
                      ["dash-to-dock" "pipeline-dark"] ["dash-to-dock" "pipeline-auto-mode"]
                      ["panel" "blur"] ["panel" "contrast-panel"] ["panel" "pipeline-auto-mode"]
                      ["popup" "blur"] ["popup" "style-popup"]
                      ["applications" "pipeline"] ["applications" "pipeline-light"] ["applications" "pipeline-dark"]
                      ["applications" "pipeline-auto-mode"]
                      ["panel" "pipeline"] ["panel" "pipeline-light"] ["panel" "pipeline-dark"]
                      ["popup" "pipeline"] ["popup" "pipeline-light"] ["popup" "pipeline-dark"]
                      ["popup" "pipeline-auto-mode"] ["popup" "pipeline-dialog-backdrop"]]]
    (let [result (capture-result "gsettings" ["get" (str schema "." child) key])]
      (when (or (.-error result) (not= 0 (.-status result)))
        (when (seq (.-stderr result)) (js/console.error (.-stderr result)))
        (fail! (str "This Blur my Shell release lacks " child ":" key
                    ". Upgrade GNOME/Blur my Shell to support all requested effects.")))))
  (let [result (capture-result "gsettings" ["get" schema "pipelines"])]
    (when (or (.-error result) (not= 0 (.-status result)))
      (when (seq (.-stderr result)) (js/console.error (.-stderr result)))
      (fail! "This Blur my Shell release does not support pipelines; upgrade it to use Liquid Glass."))
    (doseq [[name pipeline] [["Default" "pipeline_default"]
                             ["Default (Light mode)" "pipeline_default_light"]
                             ["Liquid Glass" "pipeline_liquid_glass"]
                             ["Dock" "pipeline_dock"]
                             ["Dock (Light mode)" "pipeline_dock_light"]
                             ["Backdrop" "pipeline_backdrop"]]]
      (when-not (has-pipeline? (.-stdout result) pipeline)
        (fail! (str "The " name " pipeline is unavailable. Upgrade Blur my Shell or restore "
                    "the preset from a backup, then rerun this script.")))))
  (info! "Selecting Default application blur in light and dark modes.")
  (doseq [[key value] [["pipeline" "'pipeline_default'"]
                       ["pipeline-light" "'pipeline_default_light'"]
                       ["pipeline-dark" "'pipeline_default'"]
                       ["pipeline-auto-mode" "true"]]]
    (set-setting! (str schema ".applications") key value))
  (info! "Selecting Liquid Glass for the panel in light and dark modes.")
  (doseq [key ["pipeline" "pipeline-light" "pipeline-dark"]]
    (set-setting! (str schema ".panel") key "'pipeline_liquid_glass'"))
  (set-setting! (str schema ".panel") "pipeline-auto-mode" "true")
  (info! "Selecting Dock for popups in light/dark mode and Backdrop behind dialogs.")
  (doseq [[key value] [["pipeline" "'pipeline_dock'"]
                       ["pipeline-light" "'pipeline_dock_light'"]
                       ["pipeline-dark" "'pipeline_dock'"]
                       ["pipeline-dialog-backdrop" "'pipeline_backdrop'"]
                       ["pipeline-auto-mode" "true"]]]
    (set-setting! (str schema ".popup") key value))
  (info! "Enabling Applications blur for all applications (existing exclusions are preserved).")
  (set-setting! (str schema ".applications") "blur" "true")
  (set-setting! (str schema ".applications") "enable-all" "true")
  (info! "Setting window opacity to 255: content stays opaque; CSS-transparent surfaces reveal blur.")
  (set-setting! (str schema ".applications") "opacity" "255")
  (info! "Disabling dynamic opacity so the focused application's glass stays blurred.")
  (set-setting! (str schema ".applications") "dynamic-opacity" "false")
  (info! "Disabling application blur in fullscreen.")
  (set-setting! (str schema ".applications") "unblur-when-fullscreen" "true")
  (info! "Matching the blur's application corner radius to the GTK window radius (5px).")
  (set-setting! (str schema ".applications") "corner-radius" "5")
  (set-setting! (str schema ".applications") "rounded-corners" "0")
  (set-setting! (str schema ".applications") "corner-when-maximized" "false")
  (info! "Disabling panel blur and panel contrast; keeping popup and GTK menu blur enabled.")
  (set-setting! (str schema ".panel") "blur" "false")
  (set-setting! (str schema ".panel") "contrast-panel" "false")
  (set-setting! (str schema ".popup") "blur" "true")
  (set-setting! (str schema ".popup") "style-popup" "2")
  (set-setting! (str schema ".applications") "blur-menus" "true")
  (info! "Applying the saved overview and application-folder styles.")
  (doseq [[child key value] [["appfolder" "override-background" "true"]
                             ["appfolder" "style-dialogs" "0"]
                             ["overview" "override-overview-component-style" "true"]
                             ["overview" "style-components" "3"]]]
    (set-setting! (str schema "." child) key value))
  (info! "Applying the saved Dash to Dock blur and style settings.")
  (doseq [[key value] [["blur" "false"]
                       ["override-background" "true"]
                       ["static-blur" "true"]
                       ["style-dash-to-dock" "2"]
                       ["pipeline" "'pipeline_dock'"]
                       ["pipeline-dark" "'pipeline_dock'"]
                       ["pipeline-light" "'pipeline_dock_light'"]
                       ["pipeline-auto-mode" "true"]]]
    (set-setting! (str schema ".dash-to-dock") key value))
  (success! "Blur settings saved."))

(defn configure-dash! [extension-dir]
  (load-schema! extension-dir "Dash to Panel")
  (doseq [[key _] dash-style-settings]
    (let [result (capture-result "gsettings" ["get" dash-schema key])]
      (when (or (.-error result) (not= 0 (.-status result)))
        (when (seq (.-stderr result)) (js/console.error (.-stderr result)))
        (fail! (str "This Dash to Panel release lacks the Style setting " key
                    ". Upgrade GNOME/Dash to Panel to apply the saved style.")))))
  (info! "Applying the saved Dash to Panel Style settings; other preference pages are preserved.")
  (doseq [[key value] dash-style-settings]
    (set-setting! dash-schema key value))
  (success! "Dash to Panel Style settings saved."))

(defn link-css! [home]
  (info! (str "Linking GTK 3 and GTK 4 CSS to " css "."))
  (doseq [version [3 4]]
    (let [directory (.join path home ".config" (str "gtk-" version ".0"))
          target (.join path directory "gtk.css")
          existing (stat target)]
      (.mkdirSync fs directory #js {:recursive true})
      (if (and existing (.isSymbolicLink existing) (= css (.readlinkSync fs target)))
        (success! (str "GTK " version " CSS is already linked."))
        (do
          (when existing
            (when (.isDirectory existing)
              (fail! (str target " is a directory; refusing to replace it.")))
            (let [backup (loop [suffix nil]
                           (let [candidate (str target ".backup" (when suffix (str "." suffix)))]
                             (if (stat candidate) (recur (if suffix (inc suffix) 1)) candidate)))]
              (.renameSync fs target backup)
              (warn! (str "Preserved existing GTK " version " CSS as " backup "."))))
          (.symlinkSync fs css target)
          (success! (str "Linked " target ".")))))))

(defn enable-extension! [{:keys [uuid name]}]
  (info! (str "Enabling " name "."))
  (let [enabled (parse-extensions (capture! "gsettings" ["get" "org.gnome.shell" "enabled-extensions"]))
        expected (if (some #{uuid} enabled) enabled (conj enabled uuid))]
    (when-not (= enabled expected)
      (run! "gsettings" ["set" "org.gnome.shell" "enabled-extensions" (format-extensions expected)]))
    (when-not (= expected (parse-extensions (capture! "gsettings" ["get" "org.gnome.shell" "enabled-extensions"])))
      (fail! "Enabled extensions did not persist; check your session and dconf permissions.")))
  (when (= "true" (capture! "gsettings" ["get" "org.gnome.shell" "disable-user-extensions"]))
    (warn! "Re-enabling user extensions globally so Blur my Shell can run.")
    (set-setting! "org.gnome.shell" "disable-user-extensions" "false"))
  (if (some #{uuid} (str/split-lines (capture! "gnome-extensions" ["list"])))
    (do
      (run! "gnome-extensions" ["enable" uuid])
      (success! (str name " enabled in the current session.")))
    (warn! (str "GNOME has not loaded " name " yet. Log out and back in to activate it."))))

(defn -main [& args]
  (cond
    (= args ["--help"]) (println "Usage: nbb linux/gnome/install-theme.cljs\nRun from a GNOME terminal on Ubuntu or CachyOS, without sudo.")
    (seq args) (fail! "Unexpected arguments. Use --help for usage.")
    :else
    (do
      (when-not (= "linux" (.-platform js/process))
        (fail! "Supported operating systems: Ubuntu and CachyOS Linux."))
      (when (zero? (.getuid js/process))
        (fail! "Run as your desktop user, not root; package installation uses sudo."))
      (when-not (.existsSync fs css) (fail! (str "Missing " css ".")))
      (when-not (not-empty (.-DBUS_SESSION_BUS_ADDRESS (.-env js/process)))
        (fail! "Run from a terminal in your GNOME desktop session (no session D-Bus address found)."))
      (let [home (not-empty (.-HOME (.-env js/process)))
            [_ distribution] (some #(re-find #"^ID=[\"']?([a-z0-9_-]+)[\"']?$" %)
                                   (str/split-lines (read-file "/etc/os-release")))]
        (when-not home (fail! "HOME is not set."))
        (when-not (#{"ubuntu" "cachyos"} distribution)
          (fail! "Supported distributions: Ubuntu and CachyOS."))
        (info! "Checking the distribution and required tools.")
        (install-packages! distribution)
        (configure-fonts! home distribution)
        (configure-blur! (install-extension! home blur-extension))
        (configure-dash! (install-extension! home dash-extension))
        (link-css! home)
        (doseq [extension [blur-extension dash-extension]]
          (enable-extension! extension))
        (success! "Theme configuration saved. Fully quit/reopen GTK applications to load the CSS.")
        (warn! "Opening another window in an existing app process does not reload CSS. Some custom/sandboxed apps need app-specific overrides.")))))

(try
  (apply -main *command-line-args*)
  (catch :default error
    (log! 31 "ERROR" (.-message error))
    (set! (.-exitCode js/process) 1)))
