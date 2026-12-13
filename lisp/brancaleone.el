;;; brancaleone.el --- A band of knights reviews your code, through headless claude  -*- lexical-binding: t; -*-

;; Version: 0.2.0
;; Package-Requires: ((emacs "30.1"))
;; URL: https://github.com/avit-io/brancaleone

;;; Commentary:
;; The runtime of the band.  Each knight is a .md file used as a system prompt; `claude -p'
;; (headless Claude Code) is called once for each knight, all together, then once for
;; Brancaleone, who reads their reports and gives the sentence.
;;
;; The shape is the usual one: data first (the knights are a table), a pure core (schemas,
;; counting, the three renderers: strings in, strings out), and the effects at the edge.
;; There are two of them: `brancaleone--ask-claude', the one place that leaves for the
;; world, and `brancaleone-main', which reads the files and prints.  The review itself,
;; `brancaleone-review', takes the function that asks as an argument: the tests give it one
;; that answers by itself.
;;
;; It runs as a script: bin/brancaleone starts `emacs --batch' on this file.

;;; Code:

(require 'seq)
(require 'subr-x)
(require 'json)

;;;; Data

(defconst brancaleone-root
  (file-name-directory (directory-file-name (file-name-directory
                                             (or load-file-name buffer-file-name))))
  "The repository: this file is in its lisp/.")

(defconst brancaleone-model "claude-haiku-5-5"
  "The model `claude' is asked for.
Five calls for a review, of little reasoning and much talk: the small one is
enough.")

(defconst brancaleone-agents
  '((teofilatto :head "⚔  TEOFILATTO DEI LEONZI" :role "custode della sicurezza"
                :domain "sicurezza" :fields (sospetto accusa rimedio)
                :severities ("CRITICO" "GRAVE" "VENIALE"))
    (zenone :head "✠  ABATE ZENONE" :role "inquisitore delle dipendenze"
            :domain "dipendenze" :fields (anatema giudizio penitenza)
            :severities ("ERESIA" "PECCATO_GRAVE" "PECCATO_VENIALE"))
    (pecoro :head "⚠  PECORO" :role "tremebondo dei test"
            :domain "test" :fields (lamento problema richiesta)
            :severities ("PANICO" "PREOCCUPAZIONE" "DUBBIO"))
    (matelda :head "⚜  MATELDA" :role "giudice dello stile"
             :domain "stile" :fields (esclamazione critica prescrizione)
             :severities ("ORRORE" "DISPIACERE" "RISERVA")))
  "The knights, each (NAME . PLIST); the prompt of NAME is agents/NAME.md.
:fields are the names the knight gives to voice, issue and fix; :severities go
from the worst to the lightest.")

(defconst brancaleone-tiers
  '((critici cinabro "✠" "🔴") (gravi ocra-bruciata "†" "🟠")
    (veniali terraverde "·" "🟢"))
  "The three weights, by position in a knight's :severities.
Each is (NAME COLOUR SYMBOL DOT).")

(defconst brancaleone-verdicts
  '(("APPROVO_CON_RISERVA" "⚖" terraverde)
    ("SOSPENDO_IL_GIUDIZIO" "⏳" ocra-bruciata)
    ("RESPINGO_CON_SDEGNO" "⚔" cinabro))
  "The verdicts of Brancaleone, each (NAME SYMBOL COLOUR).")

(defconst brancaleone-ansi
  '((ocra . "\e[1;38;2;214;184;102m")         ; #d6b866, bold: what is proclaimed
    (ocra-terra . "\e[38;2;140;107;39m")      ; #8c6b27: frames and rules
    (cinabro . "\e[38;2;238;143;120m")        ; #ee8f78
    (ocra-bruciata . "\e[38;2;224;189;106m")  ; #e0bd6a
    (terraverde . "\e[38;2;169;197;146m")     ; #a9c592
    (muted . "\e[38;2;181;165;126m")          ; #b5a57e: voices and farewells
    (apply . "\e[38;2;159;180;194m")          ; #9fb4c2: the remedy, what is to be done
    (bold . "\e[1m"))
  "The colours of the terminal: the pigments of Ocra, in true colour.
ponytail: the dark theme only.  On a light ground ochre does not read, and
there is --no-color; a second table when someone asks for it.")

;;;; Schemas: `claude --json-schema' imposes them, so there is no JSON to clean by hand

(defun brancaleone--json (value)
  "VALUE as JSON text.
`json-serialize' gives the bytes of UTF-8: here they become characters again."
  (let ((json (json-serialize value)))
    (if (multibyte-string-p json) json (decode-coding-string json 'utf-8 t))))

(defun brancaleone--object (properties)
  "The schema of an object with PROPERTIES, an alist: all required, no others."
  `((type . "object")
    (properties . ,properties)
    (required . ,(vconcat (seq-map (lambda (property) (symbol-name (car property)))
                                   properties)))
    (additionalProperties . :false)))

(defun brancaleone--enum (names)
  "The schema of one of NAMES."
  `((enum . ,(vconcat names))))

(defun brancaleone--agent-schema (agent)
  "The schema of the report of AGENT, a plist of `brancaleone-agents'."
  (let ((string '((type . "string"))))
    (brancaleone--object
     `((congedo . ,string)
       (findings
        (type . "array")
        (items . ,(brancaleone--object
                   `((target . ,string)
                     (severity . ,(brancaleone--enum (plist-get agent :severities)))
                     ,@(seq-map (lambda (field) (cons field string))
                                (plist-get agent :fields))))))))))

(defconst brancaleone-sentence-schema
  (let ((string '((type . "string"))))
    (brancaleone--object
     `((lignaggio . ,(brancaleone--enum '("NOBILE" "PLEBEO")))
       (mood . ,string)
       (sintesi . ,string)
       (verdetto . ,(brancaleone--enum (seq-map #'car brancaleone-verdicts)))
       (sentenza . ,string)
       (ordine_alla_masnada . ,string))))
  "The schema of the sentence of Brancaleone.")

;;;; The review: pure but for the function that asks

(defun brancaleone--file (file)
  "The text of FILE, read as UTF-8."
  (with-temp-buffer
    (let ((coding-system-for-read 'utf-8))
      (insert-file-contents file))
    (buffer-string)))

(defun brancaleone--prompt (file)
  "The system prompt of the character in FILE, relative to the repository.
The glossary and the heraldry of languages hang from every prompt."
  (mapconcat (lambda (name) (brancaleone--file (expand-file-name name brancaleone-root)))
             (list file "GLOSSARIO.md" "ARALDICA.md")
             "\n\n---\n\n"))

(defun brancaleone-review (code source ask &optional say)
  "Have the band review CODE, which comes from SOURCE.
ASK takes a list of requests, each (SYSTEM USER SCHEMA), and gives the
answers in the same order.  SAY, if given, is called with a line of progress.
The result is (RESULTS . SENTENCE): RESULTS is an alist from the name of a
knight to its report."
  (let* ((say (or say #'ignore))
         (user (concat "Esamina questo codice (origine: " source "):\n\n```\n" code "\n```"))
         ;; The knights do not talk to each other: they are asked all together.
         (reports
          (progn
            (funcall say "⚔  Teofilatto, Zenone, Pecoro e Matelda esaminano il codice...")
            (funcall ask
                     (seq-map (pcase-lambda (`(,name . ,agent))
                                (list (brancaleone--prompt (format "agents/%s.md" name))
                                      user
                                      (brancaleone--agent-schema agent)))
                              brancaleone-agents))))
         (results (seq-mapn (lambda (agent report) (cons (car agent) report))
                            brancaleone-agents reports))
         (told (mapconcat
                (pcase-lambda (`(,name . ,report))
                  (format "RAPPORTO DI %s (%s):\n%s"
                          (upcase (symbol-name name))
                          (plist-get (alist-get name brancaleone-agents) :domain)
                          (brancaleone--json report)))
                results "\n\n")))
    (funcall say "🏰  Brancaleone delibera la sentenza...")
    (cons results
          (car (funcall ask
                        (list (list (brancaleone--prompt "orchestrator/brancaleone.md")
                                    (concat "Codice giudicato: " source "\n\n"
                                            "Hai ricevuto i rapporti della tua masnada. "
                                            "Emetti la sentenza finale.\n\n" told)
                                    brancaleone-sentence-schema)))))))

;;;; Counting

(defun brancaleone--tier (agent severity)
  "The tier of SEVERITY for AGENT, a plist: an element of `brancaleone-tiers'."
  (let ((index (seq-position (plist-get agent :severities) severity)))
    (if index (nth index brancaleone-tiers) '(nil nil "?" "?"))))

(defun brancaleone--count (results)
  "How many findings of each tier are in RESULTS: an alist from tier to number."
  (let ((tiers (seq-mapcat
                (pcase-lambda (`(,name . ,report))
                  (seq-map (lambda (finding)
                             (car (brancaleone--tier (alist-get name brancaleone-agents)
                                                     (alist-get 'severity finding))))
                           (alist-get 'findings report)))
                results)))
    (seq-map (lambda (tier) (cons (car tier) (seq-count (lambda (one) (eq one (car tier))) tiers)))
             brancaleone-tiers)))

;;;; Rendering: strings in, a string out

(defun brancaleone--wrap (text width)
  "TEXT as a list of lines no wider than WIDTH."
  (with-temp-buffer
    (insert text)
    (let ((fill-column width)
          (adaptive-fill-mode nil)
          (sentence-end-double-space nil))
      (fill-region (point-min) (point-max)))
    (split-string (string-trim (buffer-string)) "\n")))

(defun brancaleone--centre (text width)
  "TEXT in the middle of WIDTH columns."
  (let* ((space (max 0 (- width (string-width text))))
         (left (/ space 2)))
    (concat (make-string left ?\s) text (make-string (- space left) ?\s))))

(defun brancaleone--text (lines)
  "LINES, a tree of strings where nil is nothing, as one text."
  (string-join (flatten-tree lines) "\n"))

(defun brancaleone-render-pergamena (results sentence source date colour)
  "The edict for the terminal: RESULTS and SENTENCE on SOURCE, dated DATE.
With COLOUR non-nil, in the colours of the terminal."
  (let* ((width 70)
         (rule (lambda (char) (make-string width char)))
         (paint (lambda (text name)
                  (if (and colour name)
                      (concat (alist-get name brancaleone-ansi) text "\e[0m")
                    text)))
         (box (lambda (&rest lines)
                (list (funcall paint (concat "┌" (make-string (- width 2) ?┄) "┐") 'ocra-terra)
                      (seq-map (pcase-lambda (`(,text . ,name))
                                 (concat (funcall paint "┆" 'ocra-terra)
                                         (funcall paint (brancaleone--centre text (- width 2)) name)
                                         (funcall paint "┆" 'ocra-terra)))
                               lines)
                      (funcall paint (concat "└" (make-string (- width 2) ?┄) "┘") 'ocra-terra))))
         (hung (lambda (text name)
                 ;; A wrapped text hanging from └, in the colour NAME.
                 (and text
                      (seq-map-indexed
                       (lambda (line index)
                         (concat (funcall paint (if (= index 0) "    └ " "      ") 'ocra-terra)
                                 (funcall paint line name)))
                       (brancaleone--wrap text (- width 8))))))
         (paragraph (lambda (label text &optional name)
                      (and text (not (string-empty-p text))
                           (list (concat "  " label)
                                 (seq-map (lambda (line) (concat "     " (funcall paint line name)))
                                          (brancaleone--wrap text (- width 6)))
                                 ""))))
         (counts (brancaleone--count results))
         (verdict (alist-get 'verdetto sentence))
         (how (or (alist-get verdict brancaleone-verdicts nil nil #'equal) '("?" nil))))
    (brancaleone--text
     (list
      (funcall box '("") '("⚜  EDICTO DELLA MASNADA DI BRANCALEONE  ⚜" . ocra)
               '("\"Branca, branca, branca!  Leon, leon, leon!\"" . muted) '(""))
      ""
      "  📜 Codice giudicato :"
      (seq-map (lambda (line) (concat "     " (funcall paint line 'bold)))
               (brancaleone--wrap source (- width 6)))
      (concat "  📅 Anno del Signore : " date)
      (concat "  🩸 Lignaggio        : " (alist-get 'lignaggio sentence))
      (format "  ⚖  Doglianze        : %d critici · %d gravi · %d veniali"
              (alist-get 'critici counts) (alist-get 'gravi counts) (alist-get 'veniali counts))
      ""
      (seq-map
       (pcase-lambda (`(,name . ,agent))
         (pcase-let ((report (alist-get name results))
                     (`(,voice ,issue ,fix) (plist-get agent :fields)))
           (list
            (funcall paint (funcall rule ?┄) 'ocra-terra)
            (concat "  " (funcall paint (plist-get agent :head) 'ocra)
                    "  ·  " (funcall paint (plist-get agent :role) 'muted))
            (funcall paint (funcall rule ?┄) 'ocra-terra)
            ""
            (seq-map
             (lambda (finding)
               (pcase-let ((`(,_ ,tint ,symbol ,_)
                            (brancaleone--tier agent (alist-get 'severity finding))))
                 (list
                  (concat "  " (funcall paint symbol tint)
                          " " (funcall paint (alist-get 'severity finding) tint)
                          "  " (funcall paint (alist-get 'target finding) 'bold))
                  (seq-map (lambda (line) (concat "    " (funcall paint line 'muted)))
                           (brancaleone--wrap (format "\"%s\"" (alist-get voice finding))
                                              (- width 6)))
                  (funcall hung (alist-get issue finding) nil)
                  (funcall hung (concat "Rimedio: " (alist-get fix finding)) 'apply)
                  "")))
             (alist-get 'findings report))
            (let ((farewell (alist-get 'congedo report)))
              (and farewell (not (string-empty-p farewell))
                   (list (seq-map (lambda (line) (concat "  " (funcall paint line 'muted)))
                                  (brancaleone--wrap (format "\"%s\"" farewell) (- width 4)))
                         ""))))))
       brancaleone-agents)
      (funcall paint (funcall rule ?┅) 'ocra-terra)
      (concat "  " (funcall paint "🏰  SENTENZA DI BRANCALEONE DA NORCIA" 'ocra))
      (funcall paint (funcall rule ?┅) 'ocra-terra)
      ""
      (concat "  " (funcall paint (concat (nth 0 how) "  VERDETTO: " verdict) (nth 1 how)))
      ""
      (funcall paragraph "🎭 Stato d'animo:" (alist-get 'mood sentence))
      (funcall paragraph "📋 Sintesi:" (alist-get 'sintesi sentence))
      (funcall paragraph "⚖  Sentenza:" (alist-get 'sentenza sentence) 'bold)
      (funcall paragraph "⚔  Ordine alla masnada:" (alist-get 'ordine_alla_masnada sentence))
      (funcall box '("Branca, branca, branca!" . muted) '("Leon,   leon,   leon!" . muted))))))

(defun brancaleone-render-markdown (results sentence source date)
  "The edict as Markdown, for a comment.
It tells RESULTS and SENTENCE on SOURCE, dated DATE."
  (let* ((counts (brancaleone--count results))
         (verdict (alist-get 'verdetto sentence))
         (how (or (alist-get verdict brancaleone-verdicts nil nil #'equal) '("?")))
         (said (lambda (label text)
                 (and text (not (string-empty-p text)) (list (concat label text) "")))))
    (brancaleone--text
     (list
      "# 🏰 Editto della Masnada di Brancaleone" ""
      "> *\"Branca, branca, branca! Leon, leon, leon!\"*" ""
      (format "**Codice giudicato:** `%s`  " source)
      (format "**Anno del Signore:** %s  " date)
      (format "**Lignaggio:** %s  " (alist-get 'lignaggio sentence))
      (format "**Verdetto:** %s **%s**" (nth 0 how) verdict) ""
      "## 📊 Riepilogo delle doglianze" ""
      "| Severità | Conteggio |" "|----------|----------:|"
      (seq-map (pcase-lambda (`(,name ,_ ,_ ,dot))
                 (format "| %s %s | %d |" dot (capitalize (symbol-name name))
                         (alist-get name counts)))
               brancaleone-tiers)
      "" "---" ""
      (seq-map
       (pcase-lambda (`(,name . ,agent))
         (pcase-let ((report (alist-get name results))
                     (`(,voice ,issue ,fix) (plist-get agent :fields)))
           (list
            (format "## %s — %s" (plist-get agent :head) (capitalize (plist-get agent :domain)))
            ""
            (seq-map
             (lambda (finding)
               (list (format "### %s `%s` · %s"
                             (nth 2 (brancaleone--tier agent (alist-get 'severity finding)))
                             (alist-get 'severity finding) (alist-get 'target finding))
                     ""
                     (format "> *\"%s\"*" (alist-get voice finding)) ""
                     (funcall said "**Problema:** " (alist-get issue finding))
                     (funcall said "**Rimedio:** " (alist-get fix finding))))
             (alist-get 'findings report))
            (let ((farewell (alist-get 'congedo report)))
              (and farewell (not (string-empty-p farewell))
                   (list (format "*\"%s\"*" farewell) ""))))))
       brancaleone-agents)
      "---" ""
      "## 🏰 Sentenza di Brancaleone da Norcia" ""
      (funcall said "**Stato d'animo:** " (alist-get 'mood sentence))
      (funcall said "**Sintesi:** " (alist-get 'sintesi sentence))
      (funcall said "**Sentenza solenne:**\n\n> " (alist-get 'sentenza sentence))
      (funcall said "**Ordine alla masnada:**\n\n> " (alist-get 'ordine_alla_masnada sentence))
      "---" ""
      "*Branca, branca, branca! Leon, leon, leon!*"))))

(defun brancaleone-render-json (results sentence source date)
  "The edict as JSON, for a pipeline.
It tells RESULTS and SENTENCE on SOURCE, dated DATE."
  (with-temp-buffer
    (insert (brancaleone--json `((source . ,source)
                                 (date . ,date)
                                 (summary . ,(brancaleone--count results))
                                 (subagents . ,results)
                                 (sentenza . ,sentence))))
    (json-pretty-print-buffer)
    (buffer-string)))

(defun brancaleone-edict (results sentence source date)
  "The edict as a value of Lisp: what RESULTS and SENTENCE say of SOURCE, on DATE.
A plist that `read' gives back: first the verdict, the lineage, the summary
and the counts, then the complaints, the worst first, each with its knight, its
weight as the knight names it and as it is counted, where, what, the remedy and
the voice; last the sentence.  Names are symbols, what is said is strings."
  (let ((complaints
         (seq-mapcat
          (pcase-lambda (`(,name . ,report))
            (let ((agent (alist-get name brancaleone-agents)))
              (pcase-let ((`(,voice ,issue ,fix) (plist-get agent :fields)))
                (seq-map (lambda (finding)
                           (let ((severity (alist-get 'severity finding)))
                             (list :cavaliere name
                                   :gravezza (intern severity)
                                   :peso (car (brancaleone--tier agent severity))
                                   :dove (alist-get 'target finding)
                                   :difetto (alist-get issue finding)
                                   :rimedio (alist-get fix finding)
                                   :voce (alist-get voice finding))))
                         (alist-get 'findings report)))))
          results)))
    (list :verdetto (intern (alist-get 'verdetto sentence))
          :lignaggio (intern (alist-get 'lignaggio sentence))
          :sintesi (alist-get 'sintesi sentence)
          :conti (seq-mapcat (pcase-lambda (`(,tier . ,count)) (list (intern (format ":%s" tier)) count))
                             (brancaleone--count results))
          :doglianze (seq-sort-by (lambda (complaint)
                                    (or (seq-position (seq-map #'car brancaleone-tiers)
                                                      (plist-get complaint :peso))
                                        (length brancaleone-tiers)))
                                  #'< complaints)
          :sentenza (alist-get 'sentenza sentence)
          :fonte source
          :data date)))

(defun brancaleone-render-lisp (results sentence source date)
  "The edict as one line of Lisp, for whoever reads it with `read'.
See `brancaleone-edict' for RESULTS, SENTENCE, SOURCE and DATE."
  (let ((print-escape-newlines t)
        (print-length nil)
        (print-level nil))
    (prin1-to-string (brancaleone-edict results sentence source date))))

;;;; The arguments

(defconst brancaleone-usage
  "uso: brancaleone [FILE…] [--format pergamena|markdown|json|lisp] [--output FILE]
                   [--model NOME] [--no-color] [--quiet]

Code review per mano della masnada. Senza FILE si legge lo stdin."
  "What --help says.")

(defun brancaleone--options (arguments &optional options)
  "ARGUMENTS of the command line as a plist, in front of OPTIONS.
The keys are :files, :format, :output, :model, :no-color, :quiet and :help."
  (pcase arguments
    ('nil options)
    (`(,(or "--help" "-h") . ,_) (list :help t))
    (`(,(and option (or "--format" "--output" "--model")) ,value . ,rest)
     (brancaleone--options rest (append (list (intern (concat ":" (substring option 2))) value)
                                        options)))
    (`(,(and option (or "--no-color" "--quiet")) . ,rest)
     (brancaleone--options rest (append (list (intern (concat ":" (substring option 2))) t)
                                        options)))
    (`(,(and option (pred (string-prefix-p "--"))) . ,_)
     (user-error "Stendardo sconosciuto o monco: %s" option))
    (`(,file . ,rest)
     (brancaleone--options rest (append (list :files (append (plist-get options :files)
                                                             (list file)))
                                        options)))))

;;;; The effects

(defun brancaleone--claude-command (system schema model)
  "The command that asks claude, headless.
SYSTEM is the prompt, SCHEMA the one of the answer, MODEL the model.  No tools
and none of the settings of whoever runs it: claude reads, judges and is silent."
  (list "claude" "-p" "--model" model "--system-prompt" system
        "--json-schema" (brancaleone--json schema) "--output-format" "json"
        "--tools" "" "--setting-sources" "" "--strict-mcp-config"
        "--disable-slash-commands" "--no-session-persistence"))

(defun brancaleone--answer (output)
  "The structured answer in OUTPUT, what `claude -p' printed.
The last line is the result; warnings may come before it."
  (let ((envelope (condition-case nil
                      (json-parse-string (car (last (split-string output "\n" t)))
                                         :object-type 'alist :false-object nil)
                    (error (error "Claude non ha risposto in JSON: %s" output)))))
    (when (or (alist-get 'is_error envelope) (not (assq 'structured_output envelope)))
      (error "Claude ha fallito: %s" (alist-get 'result envelope)))
    (alist-get 'structured_output envelope)))

(defun brancaleone--ask-claude (model)
  "A function for `brancaleone-review' that asks claude, with MODEL.
The one place that leaves for the world: a `claude -p' for each request, all
running together, and the answers when they have all finished."
  (lambda (requests)
    (unless (executable-find "claude")
      (user-error "Manca `claude' nel PATH: serve Claude Code, già autenticato"))
    (let ((processes
           (seq-map (pcase-lambda (`(,system ,user ,schema))
                      (let ((process (make-process
                                      :name "claude"
                                      :buffer (generate-new-buffer " *claude*")
                                      :stderr (generate-new-buffer " *claude-stderr*")
                                      :command (brancaleone--claude-command system schema model)
                                      :connection-type 'pipe
                                      :coding 'utf-8
                                      ;; The default sentinel would write in the buffer, after the answer.
                                      :sentinel #'ignore
                                      :noquery t)))
                        (process-send-string process user)
                        (process-send-eof process)
                        process))
                    requests)))
      (while (seq-some #'process-live-p processes)
        (accept-process-output nil 0.1))
      (seq-map (lambda (process)
                 (brancaleone--answer (with-current-buffer (process-buffer process)
                                        (buffer-string))))
               processes))))

(defun brancaleone--run (options)
  "Read what OPTIONS say, have it reviewed, and print the edict."
  (let* ((files (plist-get options :files))
         (source (if files (string-join files ", ") "<stdin>"))
         (texts (cond (files (seq-map #'brancaleone--file files))
                      ((getenv "BRANCALEONE_STDIN_TTY")
                       (user-error "Niuna pergamena: dammi dei file, o porgimi il codice dallo stdin"))
                      (t (list (brancaleone--file "/dev/stdin")))))
         ;; Several scrolls: each with its name, so that Pecoro sees the code beside its tests.
         (code (if (cdr texts)
                   (string-join (seq-mapn (lambda (file text) (format "=== %s ===\n%s" file text))
                                          files texts)
                                "\n\n")
                 (car texts)))
         (format (or (plist-get options :format) "pergamena"))
         (output (plist-get options :output))
         (quiet (plist-get options :quiet))
         (date (format-time-string "%Y-%m-%d")))
    (when (string-blank-p code)
      (user-error "Nessun codice da giudicare"))
    (pcase-let* ((`(,results . ,sentence)
                  (brancaleone-review
                   code source
                   (brancaleone--ask-claude (or (plist-get options :model) brancaleone-model))
                   (if quiet #'ignore (lambda (line) (message "%s" line)))))
                 (edict
                  (pcase format
                    ("pergamena"
                     (brancaleone-render-pergamena
                      results sentence source date
                      (and (not output) (not (plist-get options :no-color))
                           (getenv "BRANCALEONE_STDOUT_TTY"))))
                    ("markdown" (brancaleone-render-markdown results sentence source date))
                    ("json" (brancaleone-render-json results sentence source date))
                    ("lisp" (brancaleone-render-lisp results sentence source date))
                    (_ (user-error "Foggia sconosciuta: %s (pergamena, markdown, json, lisp)" format)))))
      (if output
          (let ((coding-system-for-write 'utf-8))
            (write-region edict nil output nil 'silent)
            (unless quiet (message "📜 Verdetto salvato in %s" output)))
        (princ edict)
        (terpri)))))

(defun brancaleone-main ()
  "The entry of the script: the arguments are what is left of the command line.
Each travels behind a \"=\", put there by bin/brancaleone: Emacs would take
--help and --version for itself."
  (set-language-environment "UTF-8")
  (setq locale-coding-system 'utf-8)
  (let ((options (condition-case problem
                     (brancaleone--options
                      (seq-map (lambda (argument) (substring argument 1)) command-line-args-left))
                   (user-error (message "%s" (error-message-string problem)) (kill-emacs 2)))))
    (setq command-line-args-left nil)
    (if (plist-get options :help)
        (progn (princ brancaleone-usage) (terpri))
      (condition-case problem
          (brancaleone--run options)
        (error (message "%s" (error-message-string problem)) (kill-emacs 1))))))

(provide 'brancaleone)
;;; brancaleone.el ends here
