;;; verbs-test.el --- The verb review, without claude and without git  -*- lexical-binding: t; -*-

;;; Commentary:
;; The script of the verbs is loaded without running it, and its plan is read in a world where
;; brancaleone-review-diff answers by itself.  It needs concione and Sinopia on the load path:
;; nix flake check gives them.

;;; Code:

(require 'ert)
(require 'brancaleone)
(require 'concione-verb)

(concione-verb-load (expand-file-name "../verbs/verbs.el"
                                       (file-name-directory (or load-file-name buffer-file-name))))

(defconst brancaleone-verbs-test--edict
  (brancaleone-render-lisp
   `((teofilatto (findings . [((target . "riga 3") (severity . "VENIALE")
                               (sospetto . "Ohibò") (accusa . "a") (rimedio . "r"))]))
     (pecoro (findings . [((target . "riga 9") (severity . "PANICO")
                           (lamento . "Mamma!") (problema . "p") (richiesta . "q"))])))
   '((verdetto . "RESPINGO_CON_SDEGNO") (lignaggio . "PLEBEO") (sintesi . "Male.")
     (sentenza . "Sangue di Giuda!"))
   "<stdin>" "1966-04-07")
  "An edict, as brancaleone --format lisp prints it.")

(defun brancaleone-verbs-test--call (&rest argv)
  "What the verb review gives with ARGV: (OUT ERR CODE)."
  (concione-verb-try brancaleone-verbs-review #'brancaleone-verbs--review argv
             (list :commands `((("brancaleone-review-diff" "https://h/r" "fix" "main")
                                . (ok ,(concat brancaleone-verbs-test--edict "\n")))
                               (("brancaleone-review-diff" "https://h/r" "same" "same")
                                . (err (exit 1 "" "tra same e same non c'è nulla da giudicare\n")))
                               (("brancaleone-review-diff" "https://h/r" "odd" "main")
                                . (ok "Sangue di Giuda!\n"))))
             nil brancaleone-verbs-types))

(ert-deftest brancaleone-verbs-review-answers-the-short-way ()
  (pcase-let ((`(,out ,err ,code) (brancaleone-verbs-test--call "of=https://h/r" "rev=fix" "base=main")))
    (should (equal err ""))
    (should (= code 0))
    (should (string-suffix-p "\n" out))
    (should-not (string-search "\n" (string-remove-suffix "\n" out)))
    (should (equal (car (read-from-string out))
                   '(:verdetto RESPINGO_CON_SDEGNO :sintesi "Male."
                     :conti (:critici 1 :gravi 0 :veniali 1)
                     :doglianze ((:cavaliere pecoro :gravezza PANICO :dove "riga 9" :difetto "p" :rimedio "q")
                                 (:cavaliere teofilatto :gravezza VENIALE :dove "riga 3" :difetto "a" :rimedio "r")))))
    ;; The voices stay in the edict.
    (should-not (string-search "Mamma" out))))

(ert-deftest brancaleone-verbs-review-describes-itself-and-reads ()
  (let ((interface (car (read-from-string (car (brancaleone-verbs-test--call "describe"))))))
    (should (equal (plist-get interface :interface) "1.0"))
    (should (eq (plist-get interface :autonomy) 'read))
    (should (equal (seq-map (lambda (word) (take 2 word)) (plist-get interface :asks))
                   '((of repository) (rev ref) (base ref))))
    ;; The answer is a list: a type here, as string, and the gateway throws the edict away.
    (should-not (plist-get interface :gives))
    (should (equal (seq-map #'car (plist-get interface :types)) '(repository ref)))))

(ert-deftest brancaleone-verbs-review-asks-only-what-it-may-clone ()
  ;; A wrong call says which word, and the shape of its type.
  (pcase-let ((`(,out ,err ,code) (brancaleone-verbs-test--call "of=/home/me/secret" "rev=fix" "base=main")))
    (should (equal (list out code) '("" 2)))
    (should (string-prefix-p "review: of=/home/me/secret is not repository: " err)))
  (should (= (nth 2 (brancaleone-verbs-test--call "of=file:///etc" "rev=fix" "base=main")) 2))
  (should (= (nth 2 (brancaleone-verbs-test--call "of=ext::sh -c x" "rev=fix" "base=main")) 2))
  (should (= (nth 2 (brancaleone-verbs-test--call "of=https://h/r" "rev=--upload-pack=x" "base=main")) 2))
  (should (= (nth 2 (brancaleone-verbs-test--call "of=git@github.com:avit-io/concione.git" "rev=same" "base=same")) 1)))

(ert-deftest brancaleone-verbs-review-passes-on-what-fails ()
  (pcase-let ((`(,out ,err ,code) (brancaleone-verbs-test--call "of=https://h/r" "rev=same" "base=same")))
    (should (equal out ""))
    (should (equal err (concat "tra same e same non c'è nulla da giudicare\n"
                               "brancaleone-review-diff https://h/r same same: it exits with 1\n")))
    (should (= code 1)))
  (should (= (nth 2 (brancaleone-verbs-test--call "of=https://h/r" "rev=odd" "base=main")) 1))
  (should (= (nth 2 (brancaleone-verbs-test--call "of=https://h/r" "rev=fix")) 2)))

;;; verbs-test.el ends here
