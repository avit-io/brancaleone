;;; logo.el --- Brancaleone's logo  -*- lexical-binding: t; -*-

;; The logo, stippled like bottega's and Intonaco's.  A dented shield in chiaroscuro, standing on
;; the tiled floor in perspective, and on it the charge that is the name: a branca di leone, the
;; paw of a lion with its claws.  Beside it a lance that is not straight, with its pennant.
;;
;;   emacs --batch -Q -l tools/logo.el > logo.svg             the image, black on white
;;   emacs --batch -Q -l tools/logo.el page > logo-page.svg   Ocra's ink, no background
;;   rsvg-convert logo.svg -o logo.png                        a raster preview
;;
;; Deterministic: the same seed, the same dots.  The generator is Racket's (MRG32k3a), started
;; where Racket's (random-seed 1966) leaves it, as for the other logos.

;;; Code:

;;;; The generator

(defun logo--generator (racket-state)
  "A generator from RACKET-STATE, the vector of `pseudo-random-generator->vector'."
  (let ((v racket-state))
    ;; Racket lists the newest first: x12 x11 x10 x22 x21 x20
    (vector (aref v 2) (aref v 1) (aref v 0) (aref v 5) (aref v 4) (aref v 3))))

(defun logo--random (s)
  "The next number of S in (0, 1), as Racket's (random) gives it."
  (let ((p1 (mod (- (* 1403580 (aref s 1)) (* 810728 (aref s 0))) 4294967087))
        (p2 (mod (- (* 527612 (aref s 5)) (* 1370589 (aref s 3))) 4294944443)))
    (aset s 0 (aref s 1)) (aset s 1 (aref s 2)) (aset s 2 p1)
    (aset s 3 (aref s 4)) (aset s 4 (aref s 5)) (aset s 5 p2)
    (* (float (1+ (if (> p1 p2) (- p1 p2) (+ (- p1 p2) 4294967087)))) (/ 1.0 4294967088))))

(defun logo--sqr (x) (* x x))

(defconst logo-side 400)

;;;; The shield
;; A heater: straight sides down to the waist, then two curves that meet in a point.

(defconst logo-cx 180) (defconst logo-top 70) (defconst logo-waist 170) (defconst logo-tip 300)
(defconst logo-half 95)

(defun logo--half (y)
  "Half the width of the shield at height Y, or nil above and below it."
  (cond ((< y logo-top) nil)
        ((< y logo-waist) logo-half)
        ((< y logo-tip)
         (* logo-half (- 1 (logo--sqr (/ (- y logo-waist) (float (- logo-tip logo-waist)))))))))

(defun logo--dent (x y cx cy r)
  "What a dent of radius R at CX, CY adds at X, Y.
Light on the side that faces the light, dark on the other."
  (if (< (+ (logo--sqr (- x cx)) (logo--sqr (- y cy))) (logo--sqr r))
      (* 0.3 (/ (+ (- x cx) (- y cy)) (* 1.4 r)))
    0))

;;;; The branca: the pad, four toes each with its claw, and the leg, torn off below

(defconst logo-toes '((140 . 158) (164 . 138) (196 . 138) (220 . 158)))

(defun logo--paw (x y)
  (or (< (+ (logo--sqr (/ (- x logo-cx) 32.0)) (logo--sqr (/ (- y 200) 24.0))) 1)
      (and (<= 212 y (+ 270 (* 5 (sin (/ x 3.5)))))
           (< (abs (- x logo-cx)) (- 22 (* 0.08 (- y 212)))))
      (let ((found nil))
        (dolist (toe logo-toes)
          (let* ((px (- x (car toe))) (py (- y (cdr toe)))
                 (dx (- (car toe) logo-cx)) (dy (- (cdr toe) 205.0))
                 (n (sqrt (+ (logo--sqr dx) (logo--sqr dy))))
                 (u (/ (+ (* px dx) (* py dy)) n))             ; away from the pad
                 (v (/ (- (* py dx) (* px dy)) n)))
            (when (or (< (+ (logo--sqr px) (logo--sqr py)) 169)
                      (and (< 12 u 32) (< (abs v) (* 4 (- 1 (/ (- u 12) 20.0))))))
              (setq found t))))
        found)))

(defun logo--shield (x y)
  (let ((half (logo--half y)) (dx (- x logo-cx)))
    (and half (< (abs dx) half)
         (let ((inner (logo--half (+ y 7))))
           (cond ((not (and inner (> y (+ logo-top 6)) (< (abs dx) (- inner 6)))) 0.9)   ; the rim
                 ((logo--paw x y) 0.95)
                 ;; the field: curved, the light from the left
                 (t (max 0.03 (+ 0.12 (* 0.5 (expt (/ (+ 1 (/ dx (float logo-half))) 2) 1.3))
                                 (logo--dent x y 128 108 11) (logo--dent x y 236 226 9)))))))))

;;;; The lance: a shaft that bends, a head, a pennant

(defconst logo-heel '(338 . 352)) (defconst logo-point '(312 . 22))
(defconst logo-axis
  (let* ((ax (- (car logo-point) (car logo-heel))) (ay (- (cdr logo-point) (cdr logo-heel))))
    (list ax ay (sqrt (+ (logo--sqr ax) (logo--sqr ay))))))

(defun logo--lance (x y)
  (let* ((ax (nth 0 logo-axis)) (ay (nth 1 logo-axis)) (n (nth 2 logo-axis))
         (px (- x (car logo-heel))) (py (- y (cdr logo-heel)))
         (u (/ (+ (* px ax) (* py ay)) n))                      ; along the shaft
         (v (- (/ (- (* py ax) (* px ay)) n)                    ; across it, to the right
               (* 4 (sin (* 2 float-pi (/ u n))))))             ; the shaft is not straight
         (head (- n 36)))
    (cond ((or (< u 0) (> u n)) nil)
          ((> u head) (let ((tt (/ (- u head) 36)))
                        (and (< (abs v) (* 9 (min 1 (* 4 tt)) (- 1 tt))) 0.9)))
          ((< (abs v) 2.6) 0.85)
          ;; the pennant: wide at the head, a point at the tail
          ((and (< (* 0.6 n) u (* 0.88 n))
                (< 0 v (* 76 (/ (- u (* 0.6 n)) (* 0.28 n)))))
           (if (< (mod v 16) 8) 0.7 0.3)))))

;;;; The floor
;; Square tiles in central perspective, as in bottega and Intonaco; far away they fade.

(defconst logo-fx 200) (defconst logo-horizon 40)
(defconst logo-eye 60) (defconst logo-tile 24) (defconst logo-half-width 4)

(defun logo--floor-tiles (x y)
  (if (<= y logo-horizon)
      0
    (let* ((distance (/ (* logo-eye 400.0) (- y logo-horizon)))
           (sideways (/ (* (- x logo-fx) distance) 400))
           (dark (= 1 (logand 1 (+ (floor (/ sideways logo-tile)) (floor (/ distance logo-tile))))))
           (fade (max 0 (min 1 (/ (- y 235) 70.0)))))
      (if (< (abs sideways) (* logo-half-width logo-tile))
          (* fade (if dark 0.5 0.02))
        0))))

(defun logo--shadow (x y)
  (let ((s (+ (logo--sqr (/ (- x 222) 112.0)) (logo--sqr (/ (- y 318) 15.0)))))
    (if (< s 1) (* 0.9 (expt (- 1 s) 0.5)) 0)))

;;;; The scene: what stands in front covers what stands behind

(defun logo--darkness (x y)
  (cond ((logo--shield x y))
        ((logo--lance x y))
        (t (max (logo--shadow x y) (logo--floor-tiles x y)))))

;;;; The dots
;; Candidates in random order, kept with probability equal to the darkness, never too close.

(defun logo--stipple (n)
  (let* ((random (logo--generator   ; the year of the film: (random-seed 1966)
                  [1191299726 892842014 1487524191 3800539617 2405804111 1420376043]))
         (cell 11)
         (cells (/ logo-side cell))
         (grid (make-vector (* (1+ cells) (1+ cells)) nil))
         (at (lambda (i j) (and (<= 0 i cells) (<= 0 j cells) (+ (* i (1+ cells)) j))))
         (dots '()))
    (dotimes (_ n)
      (let* ((x (* logo-side (logo--random random))) (y (* logo-side (logo--random random)))
             (d (logo--darkness x y))
             (i (/ (floor x) cell)) (j (/ (floor y) cell)))
        (when (and (< (logo--random random) (expt d 0.8))
                   ;; darker, closer: from 1.8 to 10.8
                   (let ((distance (+ 1.8 (* 9 (expt (- 1 d) 1.5)))) (near nil))
                     (dolist (di '(-1 0 1))
                       (dolist (dj '(-1 0 1))
                         (let ((k (funcall at (+ i di) (+ j dj))))
                           (when k
                             (dolist (p (aref grid k))
                               (when (< (+ (logo--sqr (- x (car p))) (logo--sqr (- y (cdr p))))
                                        (logo--sqr distance))
                                 (setq near t)))))))
                     (not near)))
          (let ((k (funcall at i j)))
            (aset grid k (cons (cons x y) (aref grid k))))
          (push (cons x y) dots))))
    (nreverse dots)))

(defun logo--tenth (x)
  "X to a tenth, printed as Racket prints it."
  (format "%s" (/ (fround (* 10 x)) 10)))

(defun logo-svg (dots &optional background ink)
  "DOTS as an SVG: on BACKGROUND (nil for none), in INK."
  (with-output-to-string
    (princ (format "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 %d %d\" width=\"%d\" height=\"%d\">\n"
                   logo-side logo-side logo-side logo-side))
    (when background
      (princ (format "<rect width=\"100%%\" height=\"100%%\" fill=\"%s\"/>\n" background)))
    (princ (format "<g fill=\"%s\">\n" ink))
    (dolist (p dots)
      (princ (format "<circle cx=\"%s\" cy=\"%s\" r=\"1.3\"/>\n" (logo--tenth (car p)) (logo--tenth (cdr p)))))
    (princ "</g>\n</svg>\n")))

(when noninteractive
  (mapc #'byte-compile '(logo--random logo--sqr logo--half logo--dent logo--paw logo--shield
                         logo--lance logo--floor-tiles logo--shadow logo--darkness logo--stipple))
  (let ((dots (logo--stipple 400000)))
    (princ (if (equal command-line-args-left '("page"))
               (logo-svg dots nil "#15130f")   ; the ink of light Ocra
             (logo-svg dots "#fff" "#111"))))
  (setq command-line-args-left nil))

;;; logo.el ends here
