; # x-tracker -- a music tracker on x-lang
;
; ## tracker/load.x -- a folder's folders and song files, as F9 lists them
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; F9 lists a folder as Schism Tracker's load page lists one: the folder
; above it first, then its folders, then the .xon files :open reads, the
; folders and the files each in the order of their names.  A name that
; starts with a dot is left out.
;
; An entry is (LABEL VALUE), an item as tui/menu holds one: LABEL the
; name, a folder's with a slash after it, and VALUE (up . PATH) for the
; folder above, (dir . PATH) for a folder in it and (file . PATH) for a
; song file.

(module tracker/load)

(import x/sys/file)
(import x/type/path)

; The folder of PATH, the file edited: "." when there is no file.
(def load-dir (fn (_ path) (if (null? path) "." (Path dirname path))))

; NAME in DIR, with no "./" before it when DIR is ".".
(def %ld-in (fn (_ dir name) (if (str=? dir ".") name (Path join dir name))))

; The folder above DIR, or nil for the root.
(def %ld-up
  (fn (_ dir)
    (match ((str=? dir "/") ())
           ((str=? dir ".") "..")
           (#t (Path norm (Path join dir ".."))))))

(def %ld-song? (fn (_ name) ((fn (_ e) (if (null? e) #f (str=? e "xon"))) (Path ext name))))

; DIR's entries.  Raises a label 'io when DIR cannot be listed.
(def load-entries
  (fn (_ dir)
    (def names (List sort (fn (_ a b) (Str8 <? a b))
                 (List filter (fn (_ n) (not (Str8 starts? "." n))) (File list-dir dir))))
    (def kind (fn (_ n) (File type (%ld-in dir n))))
    (def up (%ld-up dir))
    (List append
      (if (null? up) () (list (list "../" (pair (lit up) up))))
      (List map (fn (_ n) (list (Str8 append n "/") (pair (lit dir) (%ld-in dir n))))
        (List filter (fn (_ n) (eq? (kind n) (lit dir))) names))
      (List map (fn (_ n) (list n (pair (lit file) (%ld-in dir n))))
        (List filter (fn (_ n) (if (%ld-song? n) (eq? (kind n) (lit file)) #f)) names)))))

(provide tracker/load load-dir load-entries)
