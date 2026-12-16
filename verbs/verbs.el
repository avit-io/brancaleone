#!/usr/bin/env giornata
;;; verbs.el --- The verbs of the band, for concione  -*- lexical-binding: t; -*-

;;; Commentary:
;; The band as an object of concione (https://github.com/avit-io/concione): the flake offers
;; the package `object', made by `concione.lib.object', and this is its script.  There is one,
;; review: the diff of a commit of a repository, judged by the knights.
;;
;;   concione '(brancaleone/review :at "main" :of "https://github.com/avit-io/concione"
;;                                 :rev "fix/four-bugs" :base "main")'
;;
;; It reads: the repository is cloned in a temporary directory, and the knights have no
;; tools.  It answers with one line of Lisp, what whoever asked needs to go on:
;;
;;   (:verdetto RESPINGO_CON_SDEGNO :sintesi "..." :conti (:critici 1 :gravi 4 :veniali 4)
;;    :doglianze ((:cavaliere teofilatto :gravezza CRITICO :dove "..." :difetto "..."
;;                 :rimedio "...") ...))
;;
;; the worst complaint first.  The voice of each knight stays in the edict, for those who read
;; it in the terminal.
;;
;; The words have types (`concione-type'):
;; a repository of https or ssh, and refs that do not start as an option; the verb refuses
;; anything else before it clones.  The work is done by
;; brancaleone-review-diff (verbs/review-diff), which the app finds on its path, with git and
;; the band; `claude' is the one of whoever runs it.

;;; Code:

(require 'seq)
(require 'subr-x)
(require 'concione-verb)

(defconst brancaleone-verbs-types
  '((repository :string (seq (or "https://" "ssh://" (seq "git@" (+ (any "a-zA-Z0-9.-")) ":"))
                             (+ (any "a-zA-Z0-9._/~:@-"))))
    (ref :string (seq (any "a-zA-Z0-9_") (* (any "a-zA-Z0-9_./-")))))
  "The types of the words of the verbs of the band.
A repository that git clones by https or ssh, never one of this machine; and a
branch, a tag or a commit, that does not start as an option.")

(defconst brancaleone-verbs-review
  '(:name "review" :interface "1.0" :autonomy read
    :doc "The diff that REV adds to BASE, judged by the band: (:verdetto :sintesi :conti :doglianze),
the worst complaint first.  The diff goes to claude, of whoever runs it: a dry run too."
    :asks ((of repository :doc "the repository that git clones, by https or ssh: it reads what is pushed")
           (rev ref :doc "the branch, tag or commit to judge")
           (base ref :doc "what it is judged against, as main")))
  "The interface of the verb review.")

(defun brancaleone-verbs-line (text)
  "The edict TEXT, as brancaleone --format lisp prints it, the short way.
What whoever asked needs to go on: the verdict, the summary, the counts and the
complaints, the worst first, without the voices of the knights, which stay in
the edict.  It is read, never evaluated."
  (let* ((edict (car (read-from-string text)))
         (print-escape-newlines t)
         (print-length nil)
         (print-level nil))
    (unless (and (plistp edict) (symbolp (plist-get edict :verdetto)) (plist-get edict :verdetto))
      (error "Not an edict: %s" text))
    (prin1-to-string
     (list :verdetto (plist-get edict :verdetto)
           :sintesi (plist-get edict :sintesi)
           :conti (plist-get edict :conti)
           :doglianze (seq-map (lambda (complaint)
                                 (seq-mapcat (lambda (key) (list key (plist-get complaint key)))
                                             '(:cavaliere :gravezza :dove :difetto :rimedio)))
                               (plist-get edict :doglianze))))))

(defun brancaleone-verbs--review (pairs _input)
  "The plan of review, with PAIRS: of, rev and base."
  (concione-ask (list "brancaleone-review-diff"
                      (alist-get 'of pairs) (alist-get 'rev pairs) (alist-get 'base pairs))
                (lambda (text)
                  (pcase (ignore-errors (brancaleone-verbs-line text))
                    ('nil (concione-fail (format "review: la masnada non ha risposto in Lisp: %s" text)))
                    (line (concione-give (read line)))))))

(defconst brancaleone-verbs
  `((,brancaleone-verbs-review . brancaleone-verbs--review))
  "The verbs of the band: each its interface and its function.")

(concione-verb-main brancaleone-verbs brancaleone-verbs-types)

;;; verbs.el ends here
