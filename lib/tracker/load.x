; # x-tracker -- a music tracker on x-lang
;
; ## tracker/load.x -- a folder's folders and files, as F9, F10 and F3 list them
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; F9 and F10 list a folder as Schism Tracker's load and save pages do,
; and F3 as its sample loader does: the folder above it first, then its
; folders, then its files of the kind wanted, the .xon files :open reads
; or the sound files :sample reads, the folders and the files each in
; the order of their names.  A name that starts with a dot is left out.
;
; An entry is (LABEL VALUE), an item as tui/menu holds one: LABEL the
; name, a folder's with a slash after it, and VALUE (up . PATH) for the
; folder above, (dir . PATH) for a folder in it and (file . PATH) for a
; file.

(module tracker/load)

(import x/sys/file)
(import x/type/path)

; The endings of the files listed: songs, and the sounds audio/sound
; reads.
(def load-songs (list "xon"))
(def load-sounds (list "wav" "aiff" "aif" "flac" "ogg" "mp3"))

; The folder of PATH, the file edited: "." when there is no file.
(def load-dir (fn (_ path) (if (null? path) "." (Path dirname path))))

; NAME in DIR, with no "./" before it when DIR is ".".
(def load-in (fn (_ dir name) (if (str=? dir ".") name (Path join dir name))))

; PATH from the root, by the directory the editor was started in; as it
; is, normal, where that is not known.
(def load-absolute
  (fn (_ path)
    (def here (Sys getenv "PWD"))
    (Path norm (if (if (Path absolute? path) #t (null? here)) path (Path join here path)))))

; PATH named from the folder DIR, or nil when it cannot be.
(def load-relative
  (fn (_ dir path) (guard (e ()) (Path relpath (load-absolute dir) (load-absolute path)))))

; The folder above DIR, or nil for the root.
(def %ld-up
  (fn (_ dir)
    (match ((str=? dir "/") ())
           ((str=? dir ".") "..")
           (#t (Path norm (Path join dir ".."))))))

; Whether NAME ends in one of ENDS, in either case.
(def %ld-ends? (fn (_ name ends) ((fn (_ e) (if (null? e) #f (List includes? (Str8 downcase e) ends))) (Path ext name))))

; DIR's entries, its files those ending in one of ENDS.  Raises a label
; 'io when DIR cannot be listed.
(def load-entries
  (fn (_ dir ends)
    (def names (List sort (fn (_ a b) (Str8 <? a b))
                 (List filter (fn (_ n) (not (Str8 starts? "." n))) (File list-dir dir))))
    (def kind (fn (_ n) (File type (load-in dir n))))
    (def up (%ld-up dir))
    (List append
      (if (null? up) () (list (list "../" (pair (lit up) up))))
      (List map (fn (_ n) (list (Str8 append n "/") (pair (lit dir) (load-in dir n))))
        (List filter (fn (_ n) (eq? (kind n) (lit dir))) names))
      (List map (fn (_ n) (list n (pair (lit file) (load-in dir n))))
        (List filter (fn (_ n) (if (%ld-ends? n ends) (eq? (kind n) (lit file)) #f)) names)))))

(provide tracker/load load-dir load-in load-entries load-songs load-sounds load-absolute load-relative)
