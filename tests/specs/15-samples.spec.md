# The sample editor
@weight 2

tracker/sample's edits of a sound, and F3 as Schism Tracker's sample
list has it: a sample's settings, its sound edited on the Alt keys and
written back as a WAV file.

## the sound

### each edit answers the frames it should

```tracker
(def pcm (first (Bytes of-hex "0010ff7f0080fe00")))
(def fr (fn (_ s n) (List map (fn (_ i) (sample-frame s i)) (List range 0 n))))
(write (list (fr pcm 4)
  (fr (sample-reverse pcm 4) 4)
  (fr (sample-invert pcm 4) 4)
  (fr (sample-amplify pcm 4 0 4 50) 4)
  (fr (sample-silence pcm 4 1 3) 4)
  (fr (sample-fade pcm 4 0 4 #t) 4)
  (sample-mean pcm 4) (sample-peak pcm 4)
  (fr (sample-normalise (first (Bytes of-hex "00100020")) 2) 2)
  ((fn (_ c) (list (fr (first c) 2) (List ref 1 c))) (sample-cut pcm 4 1 3))
  ((fn (_ c) (list (fr (first c) 8) (List ref 1 c))) (sample-resample pcm 4 8 #t))
  ((fn (_ c) (fr (first c) 8)) (sample-resample pcm 4 8 #f))
  (sample-peaks pcm 4 2)
  (fr pcm 4)))
```
---
    ((4096 32767 -32768 254) (254 -32768 32767 4096) (-4096 -32767 32767 -254) (2048 16383 -16384 127) (4096 0 0 254) (0 8191 -16384 190) 1087 32768 (16383 32767) ((4096 254) 2) ((4096 18431 32767 -1 -32768 -16257 254 254) 8) (4096 4096 32767 32767 -32768 -32768 254 254) ((4096 . 32767) (-32768 . 254)) (4096 32767 -32768 254))

### a long sound's edits compiled write what pure x writes

```tracker
(def big (first (sample-resample (first (Bytes of-hex "00000040ff7f0040000000c00180ffbf")) 8 44100 #t)))
(def edits (fn (_) (list (sample-reverse big 44100) (sample-fade big 44100 0 44100 #f) (sample-centre big 44100)
                         (sample-normalise big 44100) (first (sample-resample big 44100 30000 #t)) (first (sample-resample big 44100 30000 #f)))))
(def e (Compiled named 'tracker-sample))
(def compiled (e state))
(def c (edits))
(e interpret!)
(def p (edits))
(e compile!)
(write (list compiled (List all? (fn (_ i) (equal? (List ref i c) (List ref i p))) (List range 0 6))))
```
---
    ('compiled #t)

## settings

### a sample's volume, global volume and pan are its instruments' gain and pan

```tracker
(def waves (list (lit (wave kick (sample "k.wav" (volume 32) (global 48) (pan 0)))) (lit (wave hat (sample "h.wav")))))
(def f (lit (song "t" (instrument a (wave kick) (gain 80) (pan 50)) (instrument b (wave hat)) (instrument c (wave sine)) (order p))))
(write (player-sampled f waves))
```
---
    ('song "t" ('instrument 'a ('wave 'kick) ('gain 30) ('pan -100)) ('instrument 'b ('wave 'hat)) ('instrument 'c ('wave 'sine)) ('order 'p))

## the page

### Tab walks the settings; left and right change one, Space turns a loop on and off

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-samples"))
(unless (File exists? dir) (File mkdir dir))
(sample-write! (first (sample-resample (first (Bytes of-hex "00000040ff7f0040000000c00180ffbf")) 8 2000 #t)) 2000 8000 (Str8 append dir "/s.wav"))
(def st (edit-make (file-parse "(wave kick (sample \"s.wav\"))\n(song \"t\" (instrument a (wave kick)) (pattern p (a \"C4\")) (order p))") (Str8 append dir "/t.xon") ()))
(def form (fn (_) (List ref 2 (first (file-waves (edit-doc st))))))
(spec-keys! st (list 'f3 'complete 'left 'alt-left))
(def a (form))
(spec-keys! st (list 'complete 'complete " " 'right 'complete 'complete " " 'alt-right))
(def b (form))
(spec-keys! st (list 'complete 'complete 'complete 'complete 'complete 'complete 'complete 'complete 'right 'enter))
(write (list a b (form) (rest (Vector ref 12 st))))
```
---
    (('sample "s.wav" ('volume 55)) ('sample "s.wav" 31 2000 ('volume 55) ('pan 33)) ('sample "s.wav" 31 2000 ('volume 55) ('pan 33) ('vibrato 0 0 0 'ramp)) "sound set vib-wave ramp")

### the Alt keys edit the sound, ctrl-z undoes, Alt-O writes it, :q warns first

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-samples"))
(unless (File exists? dir) (File mkdir dir))
(def path (Str8 append dir "/e.wav"))
(sample-write! (first (Bytes of-hex "0010ff7f0080fe00")) 4 8000 path)
(def st (edit-make (file-parse "(wave e (sample \"e.wav\" 1 3))\n(song \"t\" (instrument a (wave e)) (pattern p (a \"C4\")) (order p))") (Str8 append dir "/t.xon") ()))
(def heard (fn (_) (List map (fn (_ i) (sample-frame (List ref 2 (player-pcm 'e)) i)) (List range 0 (List ref 1 (player-pcm 'e))))))
(spec-keys! st (list 'f3 'alt-g))
(def a (heard))
(spec-keys! st (list 'alt-i 'ctrl-z))
(def b (heard))
(spec-keys! st (list 'alt-b))
(def c (list (heard) (List ref 2 (first (file-waves (edit-doc st))))))
(spec-keys! st (list ":q" 'enter))
(def warned (edit-message st))
(spec-keys! st (list 'alt-o))
(def d (player-wav path))
(write (list a b c warned (Str8 starts? "Written: " (edit-message st)) (player-edited) (List ref 1 d)))
```
---
    ((254 -32768 32767 4096) (254 -32768 32767 4096) ((-32768 32767 4096) ('sample "e.wav" 0 2)) "The song has changed: :w writes it, :q! leaves without." #t () 3)

### a FLAC sample is read, and Alt-O writes a WAV file beside it that the sample then names

The four frames written as a FLAC stream (lossless) read back as they
were; Alt-G reverses them, and Alt-O writes f.wav beside f.flac, which
is left a FLAC stream.  The sample's form names f.wav, its loop kept.
Where the WAV file is there already, as h.wav is beside h.flac, Alt-O
writes nothing and says so.

```tracker
(import audio/flac)
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-flac"))
(unless (File exists? dir) (File mkdir dir))
(def at (fn (_ name) (Str8 append dir "/" name)))
(List for-each (fn (_ n) (when (File exists? (at n)) (File unlink (at n)))) (list "f.wav" "h.wav"))
(def put (fn (_ name r) ((fn (_ fd) (File write fd (first r) (List ref 2 r)) (File close fd)) (File open (at name) (list 'wronly 'creat 'trunc) 420))))
(def pcm (first (Bytes of-hex "0010ff7f0080fe00")))
(put "f.flac" (Flac encode 8000 4 pcm () ()))
(put "h.flac" (Flac encode 8000 4 pcm () ()))
(sample-write! pcm 4 8000 (at "h.wav"))
(def frames (fn (_ d) (List map (fn (_ i) (sample-frame (List ref 2 d) i)) (List range 0 (List ref 1 d)))))
(def head (fn (_ name) (Str8 sub 0 4 (File read-all (at name)))))
(def read (frames (player-wav (at "f.flac"))))
(def st (edit-make (file-parse "(wave f (sample \"f.flac\" 1 3))\n(song \"t\" (instrument a (wave f)) (pattern p (a \"C4\")) (order p))") (at "t.xon") ()))
(spec-keys! st (list 'f3 'alt-g 'alt-o))
(def said (edit-message st))
(def form (List ref 2 (first (file-waves (edit-doc st)))))
(def st2 (edit-make (file-parse "(wave h (sample \"h.flac\"))\n(song \"t\" (instrument a (wave h)) (pattern p (a \"C4\")) (order p))") (at "t.xon") ()))
(spec-keys! st2 (list 'f3 'alt-g 'alt-o))
(write (list read (str=? said (Str8 append "Written: " (at "f.wav") ", 4 frames, in place of " (at "f.flac") ".")) form (frames (player-wav (at "f.wav"))) (head "f.flac") (head "f.wav")
             (Str8 ends? "is there already: Alt-P writes the sound to a file of its own." (edit-message st2))))
```
---
    ((4096 32767 -32768 254) #t ('sample "f.wav" 1 3) (254 -32768 32767 4096) "fLaC" "RIFF" #t)

### a sound's edits and the song's are one history: ctrl-z and U undo either, ctrl-y and R redo

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-samples"))
(unless (File exists? dir) (File mkdir dir))
(def path (Str8 append dir "/u.wav"))
(sample-write! (first (Bytes of-hex "0010ff7f0080fe00")) 4 8000 path)
(def st (edit-make (file-parse "(wave u (sample \"u.wav\"))\n(song \"t\" (instrument a (wave u)) (pattern p (a \". .\")) (order p))") (Str8 append dir "/t.xon") ()))
(def heard (fn (_) (List map (fn (_ i) (sample-frame (List ref 2 (player-pcm 'u)) i)) (List range 0 (List ref 1 (player-pcm 'u))))))
(def cells (fn (_) (rest (first (song-pattern (edit-song st) "p")))))
(spec-keys! st (list 'f3 'alt-g 'f2 "z"))
(def edited (list (heard) (cells)))
(spec-keys! st (list 'ctrl-z))
(def one (list (heard) (cells)))
(spec-keys! st (list 'f3 'ctrl-z))
(def two (list (heard) (edit-message st)))
(spec-keys! st (list 'ctrl-y))
(def redone (list (heard) (edit-message st)))
(spec-keys! st (list 'f2 "R"))
(def both (list (heard) (cells)))
(spec-keys! st (list "U" "U" "U"))
(write (list edited one two redone both (cells) (edit-message st)))
```
---
    (((254 -32768 32767 4096) ("C4" ".")) ((254 -32768 32767 4096) ("." ".")) ((4096 32767 -32768 254) "Undone: the sound of u.") ((254 -32768 32767 4096) "Redone: the sound of u.") ((254 -32768 32767 4096) ("C4" ".")) ("." ".") "Nothing to undo.")

### :sound edits over frames, refuses what it cannot do

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-samples"))
(unless (File exists? dir) (File mkdir dir))
(sample-write! (first (Bytes of-hex "0010ff7f0080fe00")) 4 8000 (Str8 append dir "/f.wav"))
(def st (edit-make (file-parse "(wave f (sample \"f.wav\"))\n(song \"t\" (instrument a (wave f)) (pattern p (a \"C4\")) (order p))") (Str8 append dir "/t.xon") ()))
(def say (fn (_ line) (spec-keys! st (list 'f3 line 'enter)) (edit-message st)))
(write (list (say ":sound silence 1 3") (List map (fn (_ i) (sample-frame (List ref 2 (player-pcm 'f)) i)) (List range 0 4)) (say ":q")
             (say ":sound cut-before") (say ":sound amplify 5000") (say ":sound bogus") (say ":sound mono")
             (say ":sound resample 8") (List ref 2 (first (file-waves (edit-doc st))))))
```
---
    ("Sound of f: silence, 4 frames. Alt-O writes it." (4096 0 0 254) "The sound of f is edited: Alt-O on F3 writes it, :q! leaves without." "The sample has no loop: Tab to Loop start, then Space." ":sound amplify N, N from 0 to 1000." "No edit bogus: :sound alone lists them." "A sample is one channel already: the WAV reader takes the mean of a file's channels." "Sound of f: resample, 8 frames. Alt-O writes it." ('sample "f.wav" ('speed 16000)))

### F3 draws the settings beside the list and the sound beneath

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-samples"))
(unless (File exists? dir) (File mkdir dir))
(sample-write! (first (sample-resample (first (Bytes of-hex "00000040ff7f0040000000c00180ffbf")) 8 2000 #t)) 2000 8000 (Str8 append dir "/d.wav"))
(def st (edit-make (file-parse "(wave kick (sample \"d.wav\" 100 1900 (sustain 10 20)))\n(song \"t\" (instrument a (wave kick)) (pattern p (a \"C4\")) (order p))") (Str8 append dir "/t.xon") ()))
(def screen (Screen make 31 80))
(spec-keys! st (list 'f3 'complete))
(spec-draw! st screen)
(write (List map (fn (_ i) (Str8 trim-right (Screen row-text screen i))) (List range 3 30)))
```
---
    (" Sample list                                Settings of kick" "" "  kick           d.wav                      Default volume  64" "                                            Global volume   64" "                                            Default pan     off" "                                            C-5 speed       8000 Hz" "                                            Loop start      100" "                                            Loop end        1900" "                                            Loop way        forward" "                                            Sustain start   10" "                                            Sustain end     20" "                                            Vibrato speed   0" "                                            Vibrato depth   0" "                                            Vibrato rate    0" "                                            Vibrato wave    sine" "" " Sound   2000 frames, 0.25 s at C-5   Alt-O writes it to d.wav" "              ||||||||||||||" "       ||||||||            |||||||" " |||||||                         ||||||||" "                                        |||||||" "                                              ||||||||            |||||||||||||" "                                                     ||||||||||||||" "" " }  [                                                                      ]" " Sustain loops and vibrato are kept, and not heard: the mixer has neither." "")

## ping-pong loops

### a loop unrolled is its frames forwards, then backwards without its two ends

```tracker
(def pcm (first (Bytes of-hex "000000100020003000400050")))
(def fr (fn (_ u) (list (List map (fn (_ i) (sample-frame (first u) i)) (List range 0 (List ref 1 u))) (List ref 1 u))))
(write (list (fr (sample-pingpong pcm 1 5)) (fr (sample-pingpong pcm 1 3))
  (sample-pingpong? (lit ("f.wav" 1 5 (loop pingpong)))) (sample-pingpong? (lit ("f.wav" 1 5)))))
```
---
    (((0 4096 8192 12288 16384 12288 8192) 7) ((0 4096 8192) 3) #t #f)

### a ping-pong loop is heard as the unrolled sound looped forwards, and not as its loop forwards

```tracker
(import x/core/doors str-make)
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-pingpong"))
(unless (File exists? dir) (File mkdir dir))
(sample-write! (first (Bytes of-hex "000000100020003000400050")) 6 8000 (Str8 append dir "/p.wav"))
(sample-write! (first (Bytes of-hex "0000001000200030004000300020")) 7 8000 (Str8 append dir "/u.wav"))
(def heard
  (fn (_ args out)
    (def pl (player-open () (file-waves (file-parse (Str8 append "(wave s (sample " args "))")) dir)))
    (player-render! pl (song-parse "(song \"t\" (bpm 600) (instrument a (wave s) (env (0 100) (60000 100))) (pattern p (a \"C4\")) (order p))") (Str8 append dir "/" out))
    (def fd (File open (Str8 append dir "/" out) 'rdonly))
    (File seek fd 44)
    (def buf (str-make 1600))
    (File read fd buf 1600)
    (File close fd)
    (List map (fn (_ i) (sample-frame buf i)) (List range 0 800))))
(def there-and-back (heard "\"p.wav\" 1 5 (loop pingpong)" "a.wav"))
(write (list (equal? there-and-back (heard "\"u.wav\" 1 7" "b.wav")) (equal? there-and-back (heard "\"p.wav\" 1 5" "c.wav"))))
```
---
    (#t #f)

### Space on a loop turns it on, then there and back, then off; Loop way picks either, as :sound set loop-way does

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-samples"))
(unless (File exists? dir) (File mkdir dir))
(sample-write! (first (sample-resample (first (Bytes of-hex "00000040ff7f0040000000c00180ffbf")) 8 2000 #t)) 2000 8000 (Str8 append dir "/w.wav"))
(def st (edit-make (file-parse "(wave kick (sample \"w.wav\"))\n(song \"t\" (instrument a (wave kick)) (pattern p (a \"C4\")) (order p))") (Str8 append dir "/t.xon") ()))
(def form (fn (_) (List ref 2 (first (file-waves (edit-doc st))))))
(spec-keys! st (list 'f3 'complete 'complete 'complete 'complete 'complete 'complete 'complete 'right))
(def no-loop (list (edit-message st) (form)))
(spec-keys! st (list 'shift-tab 'shift-tab " "))
(def on (form))
(spec-keys! st (list " "))
(def back (form))
(spec-keys! st (list " "))
(def off (form))
(spec-keys! st (list " " 'complete 'complete 'right))
(def picked (form))
(spec-keys! st (list 'left 'right 'enter))
(def typed (rest (Vector ref 12 st)))
(spec-keys! st (list 'escape ":sound set loop-way forward" 'enter))
(write (list no-loop on back off picked typed (form)))
```
---
    (("The sample has no loop: Tab to Loop start, then Space." ('sample "w.wav")) ('sample "w.wav" 0 2000) ('sample "w.wav" 0 2000 ('loop 'pingpong)) ('sample "w.wav") ('sample "w.wav" 0 2000 ('loop 'pingpong)) "sound set loop-way pingpong" ('sample "w.wav" 0 2000))

## the list

### a crossfade fades the loop's last frames into those before its start

```tracker
(def pcm (first (Bytes of-hex "00006400c800d4fee803e803e803e803")))
(write (List map (fn (_ i) (sample-frame (sample-crossfade pcm 8 4 8 2) i)) (List range 0 8)))
```
---
    (0 100 200 -300 1000 1000 600 -300)

### Alt-D drops a sample no instrument plays, Alt-P copies one to its own file, Alt-R gives its instruments another, Alt-V types a crossfade

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-list"))
(unless (File exists? dir) (File mkdir dir))
(sample-write! (first (Bytes of-hex "0010ff7f0080fe00")) 4 8000 (Str8 append dir "/e.wav"))
(sample-write! (first (Bytes of-hex "00100020")) 2 8000 (Str8 append dir "/f.wav"))
(when (File exists? (Str8 append dir "/e-2.wav")) (File unlink (Str8 append dir "/e-2.wav")))
(def st (edit-make (file-parse "(wave e (sample \"e.wav\" 1 3))\n(wave f (sample \"f.wav\"))\n(song \"t\" (instrument a (wave e)) (pattern p (a \"C4\")) (order p))") (Str8 append dir "/t.xon") ()))
(def names (fn (_) (List map (fn (_ w) (symbol->str (List ref 1 w))) (file-waves (edit-doc st)))))
(spec-keys! st (list 'f3 'alt-d))
(def refused (edit-message st))
(spec-keys! st (list 'alt-p))
(def copied (list (edit-message st) (names) (File exists? (Str8 append dir "/e-2.wav")) (List ref 2 (file-wave (edit-doc st) "e-2"))))
(spec-keys! st (list 'alt-r "f" 'enter))
(def replaced (list (edit-message st) (song-instrument-text (edit-song st) "a")))
(spec-keys! st (list 'alt-d))
(def dropped (list (edit-message st) (names)))
(spec-keys! st (list 'alt-down))
(def moved (names))
(spec-keys! st (list 'alt-v))
(def no-loop (edit-message st))
(spec-keys! st (list 'up 'alt-v))
(write (list refused copied replaced dropped moved no-loop (Vector ref 12 st)))
```
---
    ("e is played by a: Alt-R gives them another sample first." ("Copied e to e-2, written to e-2.wav." ("e" "f" "e-2") #t ('sample "e-2.wav" 1 3)) ("In place of e, f is played by a." "(instrument a (wave f))") ("Dropped the sample e; its file e.wav is kept." ("f" "e-2")) ("e-2" "f") "The sample has no loop: Tab to Loop start, then Space." ('command . "sound crossfade 1"))

### Alt-F9 and Alt-F10 on F3 mute and solo the instruments that play the sample

```tracker
(def pl (player-open (spec-front) ()))
(def st (edit-make (file-parse "(wave e (sample \"e.wav\"))\n(song \"t\" (instrument a (wave e)) (instrument b (wave e)) (instrument c (wave sine)) (pattern p (a \"C4\")) (order p))") () pl))
(def hushed (fn (_ solo) (List map (fn (_ i) (if solo (player-soloed? pl 'instrument i) (player-muted? pl 'instrument i))) (list "a" "b" "c"))))
(spec-keys! st (list 'f3 'alt-f9))
(def muted (list (edit-message st) (hushed #f) (player-muted? pl 'channel 0)))
(spec-keys! st (list 'alt-f9 'alt-f10))
(def soloed (list (edit-message st) (hushed #f) (hushed #t)))
(player-stop! pl)
(write (list muted soloed))
```
---
    (("Sample e muted: a, b." (#t #t #f) #f) ("Sample e soloed: a, b." (#f #f #f) (#t #t #f)))

### Alt-S trades two samples' places in the list, Alt-X their sounds

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-trade"))
(unless (File exists? dir) (File mkdir dir))
(sample-write! (first (Bytes of-hex "0010ff7f0080fe00")) 4 8000 (Str8 append dir "/e.wav"))
(sample-write! (first (Bytes of-hex "00100020")) 2 8000 (Str8 append dir "/f.wav"))
(def st (edit-make (file-parse "(wave e (sample \"e.wav\" 1 3))\n(wave f (sample \"f.wav\"))\n(song \"t\" (instrument a (wave e)) (instrument b (wave f)) (pattern p (a \"C4\")) (order p))") (Str8 append dir "/t.xon") ()))
(def names (fn (_) (List map (fn (_ w) (symbol->str (List ref 1 w))) (file-waves (edit-doc st)))))
(def sound-of (fn (_ n) (List ref 2 (file-wave (edit-doc st) n))))
(spec-keys! st (list 'f3 'alt-s "f" 'enter))
(def places (list (edit-message st) (names) (Vector ref 38 st)))
(spec-keys! st (list 'alt-x "f" 'enter))
(def sounds (list (edit-message st) (names) (sound-of "e") (sound-of "f")))
(spec-keys! st (list 'alt-x "e" 'enter))
(def itself (edit-message st))
(spec-keys! st (list 'alt-s "g" 'enter))
(write (list places sounds itself (edit-message st)))
```
---
    (("e and f have traded places; the song is heard as before." ("f" "e") 1) ("e and f have traded sounds: what played one plays the other's." ("f" "e") ('sample "f.wav") ('sample "e.wav" 1 3)) "That is e itself." "No sample g: F3 lists them.")
