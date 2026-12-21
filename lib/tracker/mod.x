; # x-tracker -- a music tracker on x-lang
;
; ## tracker/mod.x -- a four-channel module read into a song
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A module's layout is ProTracker 2.3A's, as mod-spec.txt gives it
; (https://eblong.com/zarf/blorb/mod-spec.txt), its offsets in bytes:
;
;   0     the song's name, 20 bytes
;   20    31 samples' headers of 30 bytes: a name of 22, its length in
;         words, its finetune (a signed nibble), its volume (0-64), its
;         repeat point and repeat length in words
;   950   the song's length, 1 to 128 places; 952 each place's pattern
;   1080  "M.K." (M!K!, FLT4 or 4CHN): four channels
;   1084  the patterns, 64 rows of four notes of 4 bytes, as many as the
;         highest pattern a place names; the samples after them in turn
;
; A note is a sample (the upper nibbles of its first and third bytes), a
; period (12 bits from its first two) and an effect and its parameter
; (the third byte's lower nibble, the fourth).
;
; The order is played as the module plays it, through its jumps (B), its
; breaks (D, the row in decimal) and its delays (EE, a hold, /h), until
; a place would play again from a row it played from.  Each place is a
; pattern of the rows it played, written once however often it comes
; back; a note held over its end, which the tracker ends there and a
; module plays on, is struck again at the next, at the pitch and volume
; its slides have brought it to.  A period is the note of the spec's
; table nearest it, C-1 to B-3, C-2 the tracker's C4 (as Impulse Tracker's
; C-5 is).  A channel is an instrument for each sample it plays, a note
; of another sample cutting the one before (/c0).
;
; Each sample is a WAV file beside the song file, NAME-NN.wav, at the
; rate that sounds C-2, period 428: the PAL clock, 7093789.2 Hz, over
; twice the period (the spec's rate).  Its words are 8-bit two's
; complement, as the Amiga's audio plays them (Amiga Hardware Reference
; Manual, "Audio Hardware"), each the high byte of a 16-bit word.  A
; finetune is eighths of a semitone (the spec's 2^(finetune/12/8)), its
; instruments' detune, 12.5 cents a step, to the nearest cent.  Its
; repeat is its loop when it is longer than one word, the word a sample
; that does not repeat repeats (the spec: a sample starts with two
; zeros, for the repeat).
;
; Effects: F under 32 sets the ticks a row (/k), from 32 the tempo
; (/m).  The spec's CIA timer counts 1773447 / TEMPO of a 709378.92 Hz
; clock a tick, and 709378.92 / 1773447 is 50 / 125, so TEMPO ticks
; 2 x TEMPO / 5 times a second, 125 its 50 Hz VBlank.  C sets a note's
; volume, its gain; 0 is an arpeggio (/a).
;
; The slides are the spec's: 1 and 2 add to the period and take from it
; (it "Adds to the period"), no higher than B-3 (113) nor lower than
; C-1 (856); 3 slides the note sounding toward its own note by as much
; a tick, 300 on at the speed before; E1 and E2 slide once.  A is a
; volume slide by its upper nibble a tick, or else down by its lower;
; EA and EB slide once; 5 and 6 slide the volume as A does, 5 the tone
; portamento on with it.  E9 retriggers the note every so many ticks
; (/r), EC cuts it at its tick (/c) and ED delays it to its tick (/d),
; each a tick count in the spec.
;
; Which ticks, and the vibrato, are FireLight's MOD Player Tutorial's
; (Brett Paterson, FMODDOC.TXT, updated 16/6/95;
; https://resources.openmpt.org/resources/FMODDOC.txt): 1, 2, 3 and A
; do nothing on a row's first tick ("Tick 0 Do nothing"), so a row
; slides its ticks less one; 4 is a vibrato (/v), 400 the one before and
; 6 that one with a volume slide (see tracker/rows), a triangle here
; where ProTracker's is a sine.
;
; Not read: tremolo (7), which swings the volume both ways where the
; tracker's /t only dips; the sample offset (9); E3 to E8, the vibrato's
; other waves among them.  A note whose volume is 0 is not faded up, a
; fade being of its gain.

;
; The walk of the rows into columns is tracker/rows': this file reads
; the notes and says what each means, a cell of that module's.

(module tracker/mod)

(import x/type/vector)
(import x/sys/gc)
(import x/core/doors int/ int% int& int>> ptr-set! str->ptr str-make str-byte-ref char->int)
(import tracker/score score-song)
(import tracker/sample sample-write!)
(import tracker/rows
  rows-speed rows-tempo rows-hold rows-arp rows-slide rows-slide-once rows-toward rows-vibrato
  rows-fade rows-fade-once rows-retrigger rows-cut rows-delay
  rows-cell rows-two rows-tick-rate rows-wave-name rows-played rows-starts rows-columns)

(def %md-fail (fn (_ what) (Err raise (lit value) (Str8 append "x-tracker: " what) ())))

(def %md-byte (fn (_ buf i) (char->int (str-byte-ref buf i))))
(def %md-u16 (fn (_ buf i) (+ (* 256 (%md-byte buf i)) (%md-byte buf (+ i 1)))))
(def %md-min (fn (_ a b) (if (< a b) a b)))
(def %md-dist (fn (_ a b) (if (< a b) (- b a) (- a b))))

(def %md-tags (list "M.K." "M!K!" "FLT4" "4CHN"))
(def %md-channels 4)
(def %md-rows 64)
(def %md-note-bytes 4)
(def %md-row-bytes (* %md-channels %md-note-bytes))
(def %md-pattern-bytes (* %md-rows %md-row-bytes))

; The spec's periods, C-1 to B-3, at finetune 0.
(def %md-periods
  (list 856 808 762 720 678 640 604 570 538 508 480 453
        428 404 381 360 339 320 302 285 269 254 240 226
        214 202 190 180 170 160 151 143 135 127 120 113))
; C-2, the table's second octave, is C4: C-1 is C3.
(def %md-c1 (* 12 3))

; The PAL clock in tenths of a hertz, and the period that sounds C-2.
(def %md-clock10 70937892)
(def %md-c2 (List ref 12 %md-periods))
; The frames a second that sound C-2: the clock over twice its period.
(def %md-rate (int/ (+ %md-clock10 (* 10 %md-c2)) (* 20 %md-c2)))

; The spec's tempo and speed for a song that sets neither: tempo 125 is
; its 50 Hz VBlank, and speed 6 its "normal song".
(def %md-tempo 125)
(def %md-speed 6)

; FINETUNE, eighths of a semitone, in cents: 12.5 a step, a half away
; from 0.
(def %md-cents
  (fn (_ ft)
    ((fn (_ c) (if (< ft 0) (- 0 c) c)) (int/ (+ (* (%md-dist ft 0) 25) 1) 2))))

; Whether REGION's bytes are a four-channel module.
(def mod-module?
  (fn (_ region)
    (def buf (first region))
    (def at (List ref 1 region))
    (if (< (List ref 2 region) 1084) #f
      (List any? (fn (_ t) (List all? (fn (_ k) (= (%md-byte buf (+ at (+ 1080 k))) (char->int (str-byte-ref t k)))) (List range 0 4)))
        %md-tags))))

; The semitone of the note nearest PERIOD, C0 0.
(def %md-semi
  (fn (_ period)
    (+ %md-c1
       (first (List fold (fn (_ best k) ((fn (_ d) (if (< d (rest best)) (pair k d) best)) (%md-dist period (List ref k %md-periods))))
                (pair 0 period) (List range 0 (List length %md-periods)))))))

; The 31 samples' headers, (BYTES FINETUNE VOLUME REPEAT REPEAT-BYTES)
; each, FINETUNE -8 to 7 and VOLUME at most 64.
(def %md-samples
  (fn (_ buf at)
    (List map
      (fn (_ i)
        (def h (+ at (+ 20 (* 30 i))))
        (def ft (int& (%md-byte buf (+ h 24)) 15))
        (list (* 2 (%md-u16 buf (+ h 22))) (if (< ft 8) ft (- ft 16)) (%md-min 64 (%md-byte buf (+ h 25)))
              (* 2 (%md-u16 buf (+ h 26))) (* 2 (%md-u16 buf (+ h 28)))))
      (List range 0 31))))

; The note of channel C in row R of pattern P: (PERIOD SAMPLE EFFECT PARAMETER).
(def %md-note
  (fn (_ buf at p r c)
    (def o (+ at (+ 1084 (+ (* p %md-pattern-bytes) (+ (* r %md-row-bytes) (* c %md-note-bytes))))))
    (def b0 (%md-byte buf o))
    (def b2 (%md-byte buf (+ o 2)))
    (list (+ (* 256 (int& b0 15)) (%md-byte buf (+ o 1))) (+ (int& b0 240) (int>> b2 4)) (int& b2 15) (%md-byte buf (+ o 3)))))

; The effect E of NOTES, the first note that has it, or nil.
(def %md-with (fn (_ notes e) (List find (fn (_ n) (= (List ref 2 n) e)) notes)))

; Row R of the pattern at place POS of PLACES: (NOTES JUMP BREAK), the
; place a B jumps to and the row a D breaks to, in decimal, its first
; row for one past the pattern's, each -1 for none.
(def %md-row
  (fn (_ buf at places pos r)
    (def notes (List map (fn (_ c) (%md-note buf at (List ref pos places) r c)) (List range 0 %md-channels)))
    (def jump (%md-with notes 11))
    (def brk (%md-with notes 13))
    (list notes
          (if (null? jump) -1 (List ref 3 jump))
          (if (null? brk) -1
            ((fn (_ v) (if (< v %md-rows) v 0)) (+ (* 10 (int>> (List ref 3 brk) 4)) (int& (List ref 3 brk) 15)))))))

; The spec's highest and lowest periods: a slide goes no further.
(def %md-top (List ref 0 %md-periods))
(def %md-bottom (List ref 35 %md-periods))
(def %md-clamp (fn (_ lo hi x) (if (< x lo) lo (if (< hi x) hi x))))

; PERIOD's pitch in cents above C-1: the semitone of the spec's table it
; is in, and how far between that one's period and the next.
(def %md-pc
  (fn (_ p)
    ((fn (self k)
       (def hi (List ref k %md-periods))
       (def lo (List ref (+ k 1) %md-periods))
       (if (if (< lo p) #t (= k 34))
         (+ (* 100 k) (int/ (+ (* 200 (- hi (%md-clamp lo hi p))) (- hi lo)) (* 2 (- hi lo))))
         (self (+ k 1))))
     0)))

; The vibrato's sine table's peak, and what the tutorial divides the
; depth times its value by for the periods it moves.
(def %md-wave-peak 255)
(def %md-wave-over 128)

; The cell of note N, (PERIOD SAMPLE EFFECT PARAMETER), GLIDE the tone
; portamento's periods a tick and WAVE the vibrato's parameter, each
; the one before where the note has none: 1 and 2 slide the period up
; and down by the parameter a tick, 3 and 5 toward the note, E1 and E2
; once by theirs; 4 and 6 are the vibrato; A, 5 and 6 slide the volume
; up by their upper nibble a tick, else down by their lower, EA and EB
; once by theirs; C is the volume.
(def %md-cell
  (fn (_ n glide wave)
    (def e (List ref 2 n))
    (def v (List ref 3 n))
    (def hi (int>> v 4))
    (def lo (int& v 15))
    (def sub (if (= e 14) hi -1))
    (def op (fn (_ on kind arg) (if on (list (pair kind arg)) ())))
    (rows-cell (first n) (List ref 1 n) (if (= e 12) (%md-min 64 v) -1)
      (List append
        (op (if (= e 15) (if (< 0 v) (< v 32) #f) #f) rows-speed v)
        (op (if (= e 15) (not (< v 32)) #f) rows-tempo v)
        (op (if (= sub 14) (< 0 lo) #f) rows-hold lo)
        (op (if (= e 0) (< 0 v) #f) rows-arp (pair hi lo))
        (op (= e 1) rows-slide (- 0 v))
        (op (= e 2) rows-slide v)
        (op (if (= e 3) #t (= e 5)) rows-toward glide)
        (op (= sub 1) rows-slide-once (- 0 lo))
        (op (= sub 2) rows-slide-once lo)
        (op (if (= e 4) #t (= e 6)) rows-vibrato (pair (int>> wave 4) (int/ (* (int& wave 15) %md-wave-peak) %md-wave-over)))
        (op (if (= e 10) #t (if (= e 5) #t (= e 6))) rows-fade (if (< 0 hi) hi (- 0 lo)))
        (op (= sub 10) rows-fade-once lo)
        (op (= sub 11) rows-fade-once (- 0 lo))
        (op (if (= sub 9) (< 0 lo) #f) rows-retrigger lo)
        (op (= sub 12) rows-cut lo)
        (op (= sub 13) rows-delay lo)))))

; ROWS, each its channels' notes, as rows of cells, each channel's tone
; portamento and vibrato the one before where a note names none.
(def %md-cells
  (fn (_ rows)
    (def glide (Vector make %md-channels 0))
    (def wave (Vector make %md-channels 0))
    (List map
      (fn (_ notes)
        (List map
          (fn (_ c)
            (def n (List ref c notes))
            (def e (List ref 2 n))
            (def v (List ref 3 n))
            (when (if (= e 3) (< 0 v) #f) (Vector set! c v glide))
            (when (if (= e 4) (< 0 v) #f) (Vector set! c v wave))
            (%md-cell n (Vector ref c glide) (Vector ref c wave)))
          (List range 0 %md-channels)))
      rows)))

; Sample bytes FROM to FROM + N of BUF as 16-bit words, each byte the
; high one.
(def %md-pcm
  (fn (_ buf from n)
    (def s (str-make (* 2 n)))
    (def p (str->ptr s))
    ((fn (self k)
       (when (< k n)
         (when (= 0 (int% k 65536)) (Heap collect))
         (ptr-set! p (* 2 k) 0 1)
         (ptr-set! p (+ (* 2 k) 1) (%md-byte buf (+ from k)) 1)
         (self (+ k 1))))
     0)
    s))

; The song NAME the module REGION makes, and its samples, each written
; to DIR as NAME-NN.wav: (SONG WAVES), WAVES (WAVE (SAMPLE-FORM)) each.
; Raises a label 'value for a module of other than four channels or of
; no notes.
(def mod-song
  (fn (_ region name dir)
    (unless (mod-module? region) (%md-fail "not a module of four channels (M.K., M!K!, FLT4 or 4CHN)"))
    (def buf (first region))
    (def at (List ref 1 region))
    (def size (List ref 2 region))
    (def samples (%md-samples buf at))
    (def len (%md-min 128 (%md-byte buf (+ at 950))))
    (def places (List map (fn (_ k) (%md-byte buf (+ at (+ 952 k)))) (List range 0 128)))
    (def patterns (+ 1 (List fold (fn (_ m p) (if (< m p) p m)) 0 places)))
    (when (< size (+ 1084 (* patterns %md-pattern-bytes))) (%md-fail "the module's patterns run past its end"))
    (def played (rows-played (fn (_ pos r) (%md-row buf at places pos r)) len (fn (_ pos) %md-rows)))
    (def rows (%md-cells (first played)))
    (def columns
      (rows-columns rows (rows-starts (rest played) (List length rows)) %md-channels
        (List map (fn (_ h) (pair (< 2 (first h)) (List ref 2 h))) samples) %md-speed
        (fn (_ p) (%md-clamp %md-bottom %md-top p)) (fn (_ p s) (%md-pc p)) (fn (_ p s) (%md-semi p)) #f))
    (Heap collect)
    (def wname (rows-wave-name name "mod"))
    ; Each sample's first byte, after the patterns and the samples before it.
    (def starts
      (rest (List fold (fn (_ acc h) (pair (+ (first acc) (first h)) (List append (rest acc) (list (first acc)))))
              (pair (+ at (+ 1084 (* patterns %md-pattern-bytes))) ()) samples)))
    (def heard (List fold (fn (_ acc k) (if (List includes? (int% k 31) acc) acc (List append acc (list (int% k 31))))) () (List map first columns)))
    (def waves
      (List map
        (fn (_ i)
          (def h (List ref i samples))
          (def wave (Str8 append wname "-" (rows-two (+ i 1))))
          (def file (Str8 append wave ".wav"))
          (def n (%md-min (first h) (- (+ at size) (List ref i starts))))
          (sample-write! (%md-pcm buf (List ref i starts) n) n %md-rate (Str8 append dir "/" file))
          (Heap collect)
          (def loop (if (if (< 2 (List ref 4 h)) (not (< n (+ (List ref 3 h) (List ref 4 h)))) #f)
                      (list (List ref 3 h) (+ (List ref 3 h) (List ref 4 h))) ()))
          (list wave (list (List append (list (lit sample) file) loop))))
        heard))
    (def instrument
      (fn (_ k)
        (def i (int% k 31))
        (def ft (List ref 1 (List ref i samples)))
        (Str8 append "(instrument s" (rows-two (+ i 1)) "-" (Str8 str (+ 1 (int/ k 31))) " (wave " wname "-" (rows-two (+ i 1)) ")"
          (if (= ft 0) "" (Str8 append " (detune " (Str8 str (%md-cents ft)) ")"))
          " (release 0) (gain " (Str8 str (int/ 100 %md-channels)) "))")))
    (def name-of (fn (_ k) (Str8 append "s" (rows-two (+ 1 (int% k 31))) "-" (Str8 str (+ 1 (int/ k 31))))))
    (def rate (rows-tick-rate %md-tempo))
    (list
      (score-song name (Str8 append "(tick-rate " (Str8 str (first rate)) " " (Str8 str (rest rate)) ") (ticks " (Str8 str %md-speed) ")\n  (limit 90 120)")
        (List map (fn (_ c) (instrument (first c))) columns)
        (List map (fn (_ c) (list (name-of (first c)) #f (List ref 1 c))) columns)
        (rest played))
      waves)))

(provide tracker/mod mod-module? mod-song)
