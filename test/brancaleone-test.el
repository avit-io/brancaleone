;;; brancaleone-test.el --- The band without claude  -*- lexical-binding: t; -*-

;;; Commentary:
;; `brancaleone-review' takes the function that asks: here one that answers by itself,
;; following the schema it is given.  So the whole way is tried, but for the one call.

;;; Code:

(require 'ert)
(require 'brancaleone)

(defun brancaleone-test--answer (schema)
  "An answer that fits SCHEMA: the worst severity, and each field with its own name."
  (let ((properties (alist-get 'properties schema)))
    (if (assq 'findings properties)
        (let ((item (alist-get 'properties (alist-get 'items (alist-get 'findings properties)))))
          `((congedo . "")
            (findings . ,(vector (seq-map (pcase-lambda (`(,field . ,how))
                                            (cons field (if (eq field 'severity)
                                                            (aref (alist-get 'enum how) 0)
                                                          (symbol-name field))))
                                          item)))))
      '((lignaggio . "PLEBEO") (mood . "cupo") (sintesi . "s")
        (verdetto . "RESPINGO_CON_SDEGNO") (sentenza . "Sangue di Giuda!")
        (ordine_alla_masnada . "In marcia!")))))

(defun brancaleone-test--review ()
  "A review of a line of Go with the fake: (REQUESTS RESULTS . SENTENCE)."
  (let* ((asked nil)
         (review (brancaleone-review
                  "package main" "main.go"
                  (lambda (requests)
                    (setq asked (append asked requests))
                    (seq-map (lambda (request) (brancaleone-test--answer (nth 2 request)))
                             requests)))))
    (cons asked review)))

(ert-deftest brancaleone-every-knight-is-asked-then-brancaleone ()
  (pcase-let ((`(,asked ,results . ,_) (brancaleone-test--review)))
    (should (equal (seq-map #'car results) (seq-map #'car brancaleone-agents)))
    (should (= (length asked) (1+ (length brancaleone-agents))))
    ;; Every prompt carries the glossary and the heraldry, and every knight the source.
    (should (seq-every-p (lambda (request)
                           (and (string-search "GLOSSARIO" (car request))
                                (string-search "ARALDICA" (car request))
                                (string-search "main.go" (nth 1 request))))
                         asked))
    ;; Brancaleone reads all the reports.
    (should (seq-every-p (lambda (agent)
                           (string-search (upcase (symbol-name (car agent)))
                                          (nth 1 (car (last asked)))))
                         brancaleone-agents))))

(ert-deftest brancaleone-counts-by-position ()
  "The weight is counted by position, whatever name the knight gives it."
  (pcase-let ((`(,_ ,results . ,_) (brancaleone-test--review)))
    (should (equal (brancaleone--count results) '((critici . 4) (gravi . 0) (veniali . 0))))))

(ert-deftest brancaleone-renders-the-three-forms ()
  (pcase-let* ((`(,_ ,results . ,sentence) (brancaleone-test--review))
               (plain (brancaleone-render-pergamena results sentence "main.go" "1966-04-07" nil))
               (markdown (brancaleone-render-markdown results sentence "main.go" "1966-04-07")))
    (dolist (text (list plain markdown))
      (should (string-search "PLEBEO" text))
      (should (string-search "RESPINGO_CON_SDEGNO" text))
      (should (string-search "1966-04-07" text))
      (should-not (string-search "\e[" text))
      (dolist (agent brancaleone-agents)
        (should (string-search (plist-get (cdr agent) :head) text))))
    ;; No line of the scroll is wider than the scroll.
    (should (seq-every-p (lambda (line) (<= (string-width line) 70)) (split-string plain "\n")))
    (should (string-search "┌┄" plain))
    (should (string-search (alist-get (quote cinabro) brancaleone-ansi)
                           (brancaleone-render-pergamena results sentence "main.go" "d" t)))
    (should (equal (alist-get 'critici
                              (alist-get 'summary
                                         (json-parse-string
                                          (brancaleone-render-json results sentence "main.go" "d")
                                          :object-type 'alist)))
                   4))))

(ert-deftest brancaleone-the-edict-in-lisp-reads-back ()
  (pcase-let* ((`(,_ ,results . ,sentence) (brancaleone-test--review))
               (text (brancaleone-render-lisp results sentence "main.go" "1966-04-07"))
               (edict (car (read-from-string text))))
    (should-not (string-search "\n" text))
    (should (eq (plist-get edict :verdetto) 'RESPINGO_CON_SDEGNO))
    (should (eq (plist-get edict :lignaggio) 'PLEBEO))
    (should (equal (plist-get edict :conti) '(:critici 4 :gravi 0 :veniali 0)))
    (should (equal (plist-get edict :fonte) "main.go"))
    ;; Each complaint by the names of its knight: Teofilatto's issue is his accusa.
    (should (equal (car (plist-get edict :doglianze))
                   '(:cavaliere teofilatto :gravezza CRITICO :peso critici :dove "target"
                     :difetto "accusa" :rimedio "rimedio" :voce "sospetto")))
    (should (equal (seq-map (lambda (complaint) (plist-get complaint :cavaliere)) (plist-get edict :doglianze))
                   '(teofilatto zenone pecoro matelda)))))

(ert-deftest brancaleone-the-worst-complaint-comes-first ()
  (let* ((results `((teofilatto (findings . [((target . "a") (severity . "VENIALE"))]))
                    (zenone (findings . [((target . "b") (severity . "ERESIA"))]))))
         (sentence '((verdetto . "SOSPENDO_IL_GIUDIZIO") (lignaggio . "NOBILE") (sintesi . "s")))
         (edict (brancaleone-edict results sentence "x.el" "d")))
    (should (equal (seq-map (lambda (complaint) (plist-get complaint :dove)) (plist-get edict :doglianze))
                   '("b" "a")))))

(ert-deftest brancaleone-a-long-source-stays-in-the-scroll ()
  (pcase-let* ((`(,_ ,results . ,sentence) (brancaleone-test--review))
               (source (string-join (make-list 10 "lisp/intonaco-something.el") ", ")))
    (should (seq-every-p (lambda (line) (<= (string-width line) 70))
                         (split-string (brancaleone-render-pergamena results sentence source "d" nil)
                                       "\n")))))

(ert-deftest brancaleone-schemas-are-json ()
  (let ((schema (json-parse-string
                 (brancaleone--json (brancaleone--agent-schema (cdar brancaleone-agents)))
                 :object-type 'alist)))
    (should (equal (alist-get 'required schema) ["congedo" "findings"]))
    (should (equal (alist-get 'additionalProperties schema) :false))
    (should (equal (alist-get 'enum (alist-get 'severity
                                               (alist-get 'properties
                                                          (alist-get 'items
                                                                     (alist-get 'findings
                                                                                (alist-get 'properties schema))))))
                   ["CRITICO" "GRAVE" "VENIALE"]))))

(ert-deftest brancaleone-json-is-characters ()
  (should (equal (brancaleone--json '((a . "è⚜"))) "{\"a\":\"è⚜\"}")))

(ert-deftest brancaleone-options ()
  (let ((options (brancaleone--options '("a.el" "--format" "json" "b.el" "--quiet"))))
    (should (equal (plist-get options :files) '("a.el" "b.el")))
    (should (equal (plist-get options :format) "json"))
    (should (plist-get options :quiet))
    (should-not (plist-get options :output)))
  (should (plist-get (brancaleone--options '("a.el" "--help")) :help))
  (should-error (brancaleone--options '("--frmat" "json")) :type 'user-error)
  (should-error (brancaleone--options '("--format")) :type 'user-error))

(ert-deftest brancaleone-answer-reads-the-last-line ()
  (should (equal (brancaleone--answer "⚠ a warning\n{\"is_error\":false,\"structured_output\":{\"a\":1}}\n")
                 '((a . 1))))
  (should-error (brancaleone--answer "{\"is_error\":true,\"result\":\"Credit balance is too low\"}"))
  (should-error (brancaleone--answer "not json")))

(provide 'brancaleone-test)
;;; brancaleone-test.el ends here
