# The load page
@weight 1

F9 as Schism Tracker's load page has it, and F3's Enter as its sample
loader does: the folder of the file edited, its folders and song or
sound files listed in x-lib-tui's menu, Enter going into a folder,
opening a song as :open does or loading a sound as :sample does.
F10 lists them over the name to write the song under.

## the folder

### the folder above, then the folders, then the song or sound files, each by name; dot names left out

```tracker
(import x/type/path)
(def tmp ((fn (_ t) (if (null? t) "/tmp" t)) (Sys getenv "TMPDIR")))
(def d (Path norm (Path join tmp "x-tracker-spec-load")))
(List for-each (fn (_ p) (guard (e ()) (File mkdir p))) (list d (Path join d "b") (Path join d "a") (Path join d ".hidden")))
(List for-each (fn (_ n) (File write-all (Path join d n) "(song \"s\" (instrument a (wave sine)) (pattern p (a \"C4\")) (order p))\n"))
  (list "z.xon" "m.xon" "notes.txt" ".dot.xon" "kick.WAV" "snare.flac"))
(def es (load-entries d load-songs))
(def path-of (fn (_ k) (rest (List ref 1 (List ref k es)))))
(write (list (List map (fn (_ e) (list (first e) (first (List ref 1 e)))) es)
  (equal? (path-of 0) (Path norm (Path join d "..")))
  (equal? (path-of 1) (Path join d "a"))
  (equal? (path-of 3) (Path join d "m.xon"))
  (List find (fn (_ e) (str=? (first e) "../")) (load-entries "/" load-songs))
  (List map first (load-entries d load-sounds))
  (list (load-dir "songs/t.xon") (load-dir "t.xon") (load-dir ()))))
```
---
    ((("../" 'up) ("a/" 'dir) ("b/" 'dir) ("m.xon" 'file) ("z.xon" 'file)) #t #t #t () ("../" "a/" "b/" "kick.WAV" "snare.flac") ("songs" "." "."))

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

## the samples

### Enter on F3 lists the sounds to load: a new sample named for its file, or another sound for the sample picked

```tracker
(import x/type/path)
(import tui/menu Menu)
(def tmp ((fn (_ t) (if (null? t) "/tmp" t)) (Sys getenv "TMPDIR")))
(def d (Path norm (Path join tmp "x-tracker-spec-load-sounds")))
(List for-each (fn (_ p) (guard (e ()) (File mkdir p))) (list d (Path join d "kit")))
(File write-all (Path join d "t.xon") "(song \"t\" (instrument a (wave sine)) (pattern p (a \"C4\")) (order p))\n")
(File write-all (Path join d "kit/notes.txt") "notes\n")
(sample-write! (first (Bytes of-hex "0010ff7f0080fe00")) 4 8000 (Path join d "kit/kick drum.wav"))
(def st (edit-make (file-read (Path join d "t.xon")) (Path join d "t.xon") ()))
(def screen (Screen make 10 60))
(def f (fn (_) (Vector ref 53 st)))
(def names (fn (_) (List map (fn (_ w) (symbol->str (List ref 1 w))) (file-waves (edit-doc st)))))
(spec-keys! st (list 'f3 'enter))
(spec-draw! st screen)
(def listed (list (Str8 starts? "Load a new sample  " (Screen row-text screen 2))
                  (List map (fn (_ i) (Str8 trim-right (Screen row-text screen i))) (List range 3 5))))
(spec-keys! st (list 'down 'enter 'down 'enter))
(def loaded (list (null? (f)) (names) (List ref 1 (List ref 2 (file-wave (edit-doc st) "kick-drum"))) (edit-message st)))
(spec-keys! st (list 'enter))
(spec-draw! st screen)
(def again (list (Str8 starts? "Load a sound for kick-drum  " (Screen row-text screen 2))
                 (str=? (first (f)) (Path join d "kit")) (Menu cursor (List ref 1 (f)))))
(spec-keys! st (list 'escape 'insert 'down 'enter 'down 'enter))
(write (list listed loaded again (list (null? (f)) (names) (Vector ref 38 st))))
```
---
    ((#t ("../" "kit/")) (#t ("kick-drum") "kit/kick drum.wav" "Sample kick-drum: kit/kick drum.wav. An instrument plays it with (wave kick-drum).") (#t #t 1) (#t ("kick-drum" "kick-drum-2") 1))

## the save page

### F10 lists the folder over the name to write: a file there is asked about once, the list picks the folder, and samples and undo follow the song

```tracker
(import x/type/path)
(import tui/menu Menu)
(def tmp ((fn (_ t) (if (null? t) "/tmp" t)) (Sys getenv "TMPDIR")))
(def d (Path norm (Path join tmp "x-tracker-spec-save")))
(def in (fn (_ n) (Path join d n)))
(List for-each (fn (_ p) (guard (e ()) (File mkdir p))) (list d (in "a")))
(guard (e ()) (File unlink (in "a/z.xon")))
(sample-write! (first (Bytes of-hex "0010ff7f0080fe00")) 4 8000 (in "k.wav"))
(File write-all (in "m.xon") "(wave k (sample \"k.wav\" 60))\n(song \"em\" (instrument a (wave k)) (pattern p (a \"C4\")) (order p))\n")
(File write-all (in "z.xon") "(song \"zed\" (instrument a (wave sine)) (pattern p (a \"C4\")) (order p))\n")
(def st (edit-make (file-read (in "m.xon")) (in "m.xon") ()))
(def screen (Screen make 10 80))
(def f (fn (_) (Vector ref 53 st)))
(def input (fn (_) (Vector ref 12 st)))
(def row (fn (_ i) (Str8 trim-right (Screen row-text screen i))))
(def sample (fn (_ doc) (rest (List ref 2 (file-wave doc "k")))))
(def name-in (fn (_ p) (song-name (first (file-songs (file-read p))))))
(def cleared (List map (fn (_ i) 'backspace) (List range 0 5)))
(spec-keys! st (list "-" 'f10))
(spec-draw! st screen)
(def page (list (Str8 starts? "Save  " (row 2)) (List map row (List range 3 7)) (row 9) (Menu cursor (List ref 1 (f)))))
(spec-keys! st (List append cleared (list "z" 'enter)))
(spec-draw! st screen)
(def asked (list (row 2) (row 9) (name-in (in "z.xon"))))
(spec-keys! st (list 'complete 'up 'enter))
(def folder (list (input) (str=? (first (f)) (in "a"))))
(spec-keys! st (list 'complete 'enter))
(def written (list (f) (input) (str=? (Vector ref 1 st) (in "a/z.xon")) (file-changed? (edit-doc st))
                   (sample (edit-doc st)) (sample (file-read (in "a/z.xon")))))
(spec-keys! st (list 'ctrl-z))
(def undone (list (sample (edit-doc st)) (pattern-cell (song-pattern (edit-song st) "p") 0 0)))
(spec-keys! st (list 'f10 'enter))
(def own (list (f) (file-changed? (edit-doc st))))
(spec-keys! st (List append (list 'f10) cleared (list "../m" 'enter)))
(def there (list (null? (f)) (input)))
(spec-keys! st (list 'enter))
(def back (list (f) (str=? (Vector ref 1 st) (in "m.xon")) (sample (file-read (in "m.xon")))))
(List for-each write (list page asked folder written undone own there back))
```
---
    (#t ("../" "a/" "m.xon" "z.xon") "save as: m.xon" 2)("z.xon is there already: Enter again writes over it." "save as: z" "zed")(() #t)(() () #t #f ("../k.wav" 60) ("../k.wav" 60))(("../k.wav" 60) "C4")(() #f)(#f ('save . "../m"))(() #t ("k.wav" 60))

### a click on F10's list takes a file's name, a folder's name typed lists it, a song of no file is offered its own name

```tracker
(import x/type/path)
(def tmp ((fn (_ t) (if (null? t) "/tmp" t)) (Sys getenv "TMPDIR")))
(def d (Path norm (Path join tmp "x-tracker-spec-save-mouse")))
(def in (fn (_ n) (Path join d n)))
(List for-each (fn (_ p) (guard (e ()) (File mkdir p))) (list d (in "a")))
(def text "(song \"em\" (instrument a (wave sine)) (pattern p (a \"C4\")) (order p))\n")
(List for-each (fn (_ n) (File write-all (in n) text)) (list "m.xon" "z.xon"))
(def st (edit-make (file-read (in "m.xon")) (in "m.xon") ()))
(def screen (Screen make 10 80))
(def state (fn (_) (list (Vector ref 12 st) (if (null? (Vector ref 53 st)) () (Path basename (first (Vector ref 53 st)))))))
(def click (fn (_ r) (list 'mouse 'press 'left r 2 ())))
(spec-keys! st (list 'f10))
(spec-draw! st screen)
(spec-keys! st (list (click 1)))
(def outside (state))
(spec-keys! st (list (click 6)))
(def clicked (state))
(spec-keys! st (List append (List map (fn (_ i) 'backspace) (List range 0 5)) (list 'enter)))
(spec-draw! st screen)
(def empty (Str8 trim-right (Screen row-text screen 2)))
(spec-keys! st (list "a" 'enter))
(def folder (state))
(spec-keys! st (list 'escape))
(def closed (state))
(def new (edit-make (file-parse text) () ()))
(spec-keys! new (list 'f10))
(write (list outside clicked empty folder closed (Vector ref 12 new)))
```
---
    ((('save . "m.xon") "x-tracker-spec-save-mouse") (('save . "z.xon") "x-tracker-spec-save-mouse") "Type a name to write the song under." (('save . "m.xon") "a") (() ()) ('save . "em.xon"))
