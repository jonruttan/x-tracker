# The load page
@weight 1

F9 as Schism Tracker's load page has it: the folder of the file edited,
its folders and song files listed in x-lib-tui's menu, Enter going into
a folder or opening a file as :open does.

## the folder

### the folder above, then the folders, then the song files, each by name; dot names left out

```tracker
(import x/type/path)
(def tmp ((fn (_ t) (if (null? t) "/tmp" t)) (Sys getenv "TMPDIR")))
(def d (Path norm (Path join tmp "x-tracker-spec-load")))
(List for-each (fn (_ p) (guard (e ()) (File mkdir p))) (list d (Path join d "b") (Path join d "a") (Path join d ".hidden")))
(List for-each (fn (_ n) (File write-all (Path join d n) "(song \"s\" (instrument a (wave sine)) (pattern p (a \"C4\")) (order p))\n"))
  (list "z.xon" "m.xon" "notes.txt" ".dot.xon"))
(def es (load-entries d))
(def path-of (fn (_ k) (rest (List ref 1 (List ref k es)))))
(write (list (List map (fn (_ e) (list (first e) (first (List ref 1 e)))) es)
  (equal? (path-of 0) (Path norm (Path join d "..")))
  (equal? (path-of 1) (Path join d "a"))
  (equal? (path-of 3) (Path join d "m.xon"))
  (List find (fn (_ e) (str=? (first e) "../")) (load-entries "/"))
  (list (load-dir "songs/t.xon") (load-dir "t.xon") (load-dir ()))))
```
---
    ((("../" 'up) ("a/" 'dir) ("b/" 'dir) ("m.xon" 'file) ("z.xon" 'file)) #t #t #t () ("songs" "." "."))

## the keys

### F9 and ctrl-l list the file's folder, its cursor on the file; Enter goes into a folder and back up to it, and opens a file

```tracker
(import x/type/path)
(import tui/menu Menu)
(def tmp ((fn (_ t) (if (null? t) "/tmp" t)) (Sys getenv "TMPDIR")))
(def d (Path norm (Path join tmp "x-tracker-spec-load-keys")))
(List for-each (fn (_ p) (guard (e ()) (File mkdir p))) (list d (Path join d "a") (Path join d "b")))
(File write-all (Path join d "m.xon") "(song \"em\" (instrument a (wave sine)) (pattern p (a \"C4\")) (order p))\n")
(File write-all (Path join d "z.xon") "(song \"zed\" (instrument a (wave sine)) (pattern p (a \"C4\")) (order p))\n")
(def st (edit-make (file-read (Path join d "m.xon")) (Path join d "m.xon") ()))
(def screen (Screen make 10 40))
(def f (fn (_) (Vector ref 53 st)))
(spec-keys! st (list 'f9))
(spec-draw! st screen)
(def listed (list (Str8 starts? "Load  " (Screen row-text screen 2))
                  (List map (fn (_ i) (Str8 trim-right (Screen row-text screen i))) (List range 3 9))
                  (Menu cursor (List ref 1 (f))) (edit-message st)))
(spec-keys! st (list 'up 'up 'enter))
(def in-a (list (str=? (first (f)) (Path join d "a")) (List ref 3 (f))))
(spec-keys! st (list 'enter))
(def back (list (str=? (first (f)) d) (Menu cursor (List ref 1 (f)))))
(spec-keys! st (list 'down 'down 'down 'enter))
(def opened (list (null? (f)) (song-name (edit-song st)) (str=? (Vector ref 1 st) (Path join d "z.xon"))))
(spec-keys! st (list "-" 'f9 'up 'enter))
(def warned (list (null? (f)) (edit-message st)))
(spec-keys! st (list 'enter))
(def left (list (null? (f)) (song-name (edit-song st))))
(spec-keys! st (list 'f9 'escape))
(def closed (list (null? (f)) (edit-message st)))
(spec-keys! st (list 'clear 'ctrl-n))
(def cleared (list (not (null? (f))) (Menu cursor (List ref 1 (f)))))
(write (list listed in-a back opened warned left closed cleared))
```
---
    ((#t ("../" "a/" "b/" "m.xon" "z.xon" "") 3 "up, down: pick   Enter: open the file, or go into the folder   Escape: close") (#t 1) (#t 1) (#t "zed" #t) (#f "The song has changed: :w writes it, :open again leaves it.") (#t "em") (#t "") (#t 4))

### a click opens the entry under it, below the last nothing; the wheel moves the cursor

```tracker
(import x/type/path)
(import tui/menu Menu)
(def tmp ((fn (_ t) (if (null? t) "/tmp" t)) (Sys getenv "TMPDIR")))
(def d (Path norm (Path join tmp "x-tracker-spec-load-mouse")))
(List for-each (fn (_ p) (guard (e ()) (File mkdir p))) (list d (Path join d "a")))
(File write-all (Path join d "m.xon") "(song \"em\" (instrument a (wave sine)) (pattern p (a \"C4\")) (order p))\n")
(def st (edit-make (file-read (Path join d "m.xon")) (Path join d "m.xon") ()))
(def screen (Screen make 10 40))
(def f (fn (_) (Vector ref 53 st)))
(def m (fn (_ a b r c) (list 'mouse a b r c ())))
(spec-keys! st (list 'f9))
(spec-draw! st screen)
(spec-keys! st (list (m 'wheel 'up 5 2)))
(def wheeled (Menu cursor (List ref 1 (f))))
(spec-keys! st (list (m 'press 'left 7 2)))
(def below (list (str=? (first (f)) d) (Menu cursor (List ref 1 (f)))))
(spec-keys! st (list (m 'press 'left 4 2)))
(write (list wheeled below (str=? (first (f)) (Path join d "a"))))
```
---
    (0 (#t 0) #t)
