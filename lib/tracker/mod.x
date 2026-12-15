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
; 6 that one with a volume slide (see %md-vibrato), a triangle here
; where ProTracker's is a sine.
;
; Not read: tremolo (7), which swings the volume both ways where the
; tracker's /t only dips; the sample offset (9); E3 to E8, the vibrato's
; other waves among them.  A note whose volume is 0 is not faded up, a
; fade being of its gain.

(module tracker/mod)

(import x/type/vector)
(import x/sys/gc)
(import x/core/doors int/ int% int& int>> ptr-set! str->ptr str-make str-byte-ref char->int)
(import tracker/song song-note-name)
(import tracker/score score-song)
(import tracker/sample sample-write!)

(def %md-fail (fn (_ what) (Err raise (lit value) (Str8 append "x-tracker: " what) ())))

(def %md-byte (fn (_ buf i) (char->int (str-byte-ref buf i))))
(def %md-u16 (fn (_ buf i) (+ (* 256 (%md-byte buf i)) (%md-byte buf (+ i 1)))))
(def %md-min (fn (_ a b) (if (< a b) a b)))
(def %md-dist (fn (_ a b) (if (< a b) (- b a) (- a b))))
(def %md-gcd (fn (self a b) (if (= b 0) a (self b (int% a b)))))
(def %md-two (fn (_ n) (Str8 append (if (< n 10) "0" "") (Str8 str n))))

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

; TEMPO as ticks a second, (NUM . DEN): 2 x TEMPO / 5.
(def %md-tick-rate
  (fn (_ tempo)
    (def g (%md-gcd (* 2 tempo) 5))
    (pair (int/ (* 2 tempo) g) (int/ 5 g))))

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

; The rows the module plays, each its channels' notes, from place 0 of
; PLACES, the first LEN of them, until a place would be played again
; from a row it was played from: (ROWS . SIZES), SIZES the rows played
; at each place in turn.
(def %md-played
  (fn (_ buf at places len)
    (def seen (Vector make (* 128 %md-rows) #f))
    ((fn (self pos row acc sizes)
       (if (if (< pos len) (not (Vector ref (+ (* pos %md-rows) row) seen)) #f)
         (do (Vector set! (+ (* pos %md-rows) row) #t seen)
             ((fn (walk r acc)
                (def notes (List map (fn (_ c) (%md-note buf at (List ref pos places) r c)) (List range 0 %md-channels)))
                (def jump (%md-with notes 11))
                (def brk (%md-with notes 13))
                (def more (pair notes acc))
                (def sized (pair (+ 1 (- r row)) sizes))
                (match ((if (null? jump) (not (null? brk)) #t)
                         (self (if (null? jump) (+ pos 1) (List ref 3 jump))
                               (if (null? brk) 0
                                 ((fn (_ v) (if (< v %md-rows) v 0)) (+ (* 10 (int>> (List ref 3 brk) 4)) (int& (List ref 3 brk) 15))))
                               more sized))
                       ((< r (- %md-rows 1)) (walk (+ r 1) more))
                       (#t (self (+ pos 1) 0 more sized))))
              row acc))
         (pair (List reverse acc) (List reverse sizes))))
     0 0 () ())))

; The time effects of NOTES, a row's: /k for F under 32, /m from 32,
; /h for EE.
(def %md-time
  (fn (_ notes)
    (Str8 join ""
      (List map
        (fn (_ n)
          (def e (List ref 2 n))
          (def v (List ref 3 n))
          (match ((if (= e 15) (< 0 v) #f)
                   (if (< v 32) (Str8 append "/k" (Str8 str v))
                     ((fn (_ r) (Str8 append "/m" (Str8 str (first r)) "," (Str8 str (rest r)))) (%md-tick-rate v))))
                 ((if (= e 14) (if (= (int>> v 4) 14) (< 0 (int& v 15)) #f) #f) (Str8 append "/h" (Str8 str (int& v 15))))
                 (#t "")))
        notes))))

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

; VOLUME, 0 to 64, as a gain in percent, to the nearest.
(def %md-gain (fn (_ vol) (int/ (+ (* vol 100) 32) 64)))
(def %md-gain-text (fn (_ vol) (if (= vol 64) "" (Str8 append ":" (Str8 str (%md-gain vol))))))

; The period after TICKS ticks, a row's but its first, of note N's
; effect from P, TO the tone portamento's goal and SPEED its periods a
; tick: 1 and 2 slide it up and down by the parameter a tick, 3 and 5
; toward TO, E1 and E2 once by theirs.
(def %md-pitch
  (fn (_ n p to speed ticks)
    (def e (List ref 2 n))
    (def v (List ref 3 n))
    (def sub (int>> v 4))
    (def lo (int& v 15))
    (match ((= e 1) (%md-clamp %md-bottom %md-top (- p (* v ticks))))
           ((= e 2) (%md-clamp %md-bottom %md-top (+ p (* v ticks))))
           ((if (if (= e 3) #t (= e 5)) (< 0 to) #f)
             (if (< p to) (%md-min to (+ p (* speed ticks))) (- p (%md-min (- p to) (* speed ticks)))))
           ((if (= e 14) (= sub 1) #f) (%md-clamp %md-bottom %md-top (- p lo)))
           ((if (= e 14) (= sub 2) #f) (%md-clamp %md-bottom %md-top (+ p lo)))
           (#t p))))

; The volume after TICKS ticks, a row's but its first, of note N's
; effect from VOL: A, 5 and 6 up by their upper nibble a tick, else down
; by their lower; EA and EB once by theirs; C, on a row it strikes no
; note, set.
(def %md-volume
  (fn (_ n vol ticks struck)
    (def e (List ref 2 n))
    (def v (List ref 3 n))
    (def hi (int>> v 4))
    (def lo (int& v 15))
    (match ((if (= e 10) #t (if (= e 5) #t (= e 6)))
             (%md-clamp 0 64 (if (< 0 hi) (+ vol (* hi ticks)) (- vol (* lo ticks)))))
           ((if (= e 14) (= hi 10) #f) (%md-clamp 0 64 (+ vol lo)))
           ((if (= e 14) (= hi 11) #f) (%md-clamp 0 64 (- vol lo)))
           ((if (= e 12) (not struck) #f) (%md-min 64 v))
           (#t vol))))

; The tutorial's vibrato: a channel steps its speed through the 64
; places of a wave each tick but a row's first, the wave ProTracker's
; sine table of 32, its peak 255, added to the period then taken from
; it, and the period moves by the depth times the table's value over
; 128.
(def %md-wave-places 64)
(def %md-wave-peak 255)
(def %md-wave-over 128)

; The vibrato of PARAMETER, its speed and depth, at period P in a row of
; TICKS ticks, (CENTS CYCLE), nil for none: the cents either way its
; peak moves P, below 0 as the period rises first, a cycle every so
; many ticks, to the nearest.
(def %md-vibrato
  (fn (_ parameter p ticks)
    (def x (int>> parameter 4))
    (def d (int/ (* (int& parameter 15) %md-wave-peak) %md-wave-over))
    (def cents (int/ (+ (- (%md-pc (- p d)) (%md-pc (+ p d))) 1) 2))
    (if (if (= x 0) #t (if (< ticks 2) #t (= cents 0))) ()
      ((fn (_ step) (list (- 0 cents) (if (< step 1) 1 step)))
       (int/ (+ (* 2 (* %md-wave-places ticks)) (* x (- ticks 1))) (* 2 (* x (- ticks 1))))))))

; A /v of CENTS either way every CYCLE ticks; of 0 cents it ends one.
(def %md-vibrato-text (fn (_ cents cycle) (Str8 append "/v" (Str8 str cents) "," (Str8 str cycle))))

; The columns of ROWS: (KEY CELLS) each in the order first heard, KEY
; channel x 31 + the sample's index, CELLS a vector of every row's cell.
; SAMPLES are the headers; a sample of no more than its one word is not
; heard.  STARTS marks the rows a place starts at, where a note held
; into it is struck again at its pitch and volume then.
;
; A channel's period and volume move a row at a time, each row's move
; reached by the row's end: its pitch a slide (/s) of the cents between
; the periods, its volume a fade (/f) of the gain it reaches over the
; gain the note has then.  A tone portamento (3, 5) slides the note
; sounding toward its note, struck no more.
(def %md-columns
  (fn (_ rows samples starts)
    (def total (List length rows))
    (def cols (Vector make (* %md-channels 31) ()))
    (def made (Vector make 1 ()))
    (def col
      (fn (_ k)
        (when (null? (Vector ref k cols))
          (Vector set! k (Vector make total ".") cols)
          (Vector set! 0 (pair k (Vector ref 0 made)) made))
        (Vector ref k cols)))
    (def put! (fn (_ k i s) ((fn (_ v) (Vector set! i (Str8 append (Vector ref i v) s) v)) (col k))))
    (def chans (fn (_ x) (Vector make %md-channels x)))
    (def cur (chans 0))
    (def on (chans -1))
    (def arp (chans #f))
    (def cut (chans #f))
    (def per (chans 0))
    (def goal (chans 0))
    (def glide (chans 0))
    (def vol (chans 64))
    (def heard (chans 10000))
    (def base (chans 0))
    (def bent (chans 0))
    (def slid (chans #f))
    (def faded (chans #f))
    (def wave (chans 0))
    (def shaken (chans ""))
    (def cycle (chans 1))
    (def speed (Vector make 1 %md-speed))
    (def times (Vector make 1 ()))
    (def at! (fn (_ v c x) (Vector set! c x v)))
    ; The note of channel C struck at row I in column K, at period P and volume V.
    (def strike!
      (fn (_ c i k p v)
        (Vector set! i (Str8 append (song-note-name (%md-semi p)) (%md-gain-text v)) (col k))
        (at! per c p) (at! vol c v) (at! heard c (* 100 (%md-gain v)))
        (at! base c (%md-pc p)) (at! bent c 0) (at! slid c #f) (at! faded c #f) (at! cut c #f) (at! shaken c "")))
    ((fn (self i rs)
       (unless (null? rs)
         (when (= 0 (int% i 256)) (Heap collect))
         (def notes (first rs))
         (List for-each (fn (_ n) (when (if (= (List ref 2 n) 15) (if (< 0 (List ref 3 n)) (< (List ref 3 n) 32) #f) #f) (Vector set! 0 (List ref 3 n) speed))) notes)
         (def ticks (Vector ref 0 speed))
         (List for-each
           (fn (_ c)
             (def n (List ref c notes))
             (def e (List ref 2 n))
             (def v (List ref 3 n))
             (def sub (if (= e 14) (int>> v 4) -1))
             (def s (List ref 1 n))
             (when (< 0 s) (Vector set! c s cur))
             (def s1 (Vector ref c cur))
             (def h (if (< 0 s1) (List ref (- s1 1) samples) ()))
             (def k (if (null? h) -1 (+ (* c 31) (- s1 1))))
             (def toward (if (if (= e 3) #t (= e 5)) (if (< -1 (Vector ref c on)) (= k (Vector ref c on)) #f) #f))
             (when (if toward (< 0 (first n)) #f) (at! goal c (first n)))
             (when (if (= e 3) (< 0 v) #f) (at! glide c v))
             (def struck (if (< 0 (first n)) (if (null? h) #f (if (< 2 (first h)) (not toward) #f)) #f))
             (when struck
               (def was (Vector ref c on))
               (when (if (< -1 was) (not (= was k)) #f) (put! was i "/c0"))
               (Vector set! c k on)
               (Vector set! c #f arp)
               (at! goal c 0)
               (strike! c i k (first n) (if (= e 12) (%md-min 64 v) (List ref 2 h)))
               (when (= sub 13) (put! k i (Str8 append "/d" (Str8 str (int& v 15))))))
             (def k1 (Vector ref c on))
             (when (if (< -1 k1) (not (Vector ref c cut)) #f)
               (when (if struck #f (Vector ref i starts)) (strike! c i k1 (Vector ref c per) (Vector ref c vol)))
               (if (if (= e 0) (< 0 v) #f)
                 (do (put! k1 i (Str8 append "/a" (Str8 str (int>> v 4)) "," (Str8 str (int& v 15))))
                     (Vector set! c #t arp))
                 (when (Vector ref c arp)
                   (put! k1 i "/a0")
                   (Vector set! c #f arp)))
               (def p (%md-pitch n (Vector ref c per) (Vector ref c goal) (Vector ref c glide) (- ticks 1)))
               (at! per c p)
               (def bend (- (- (%md-pc p) (Vector ref c base)) (Vector ref c bent)))
               (if (= bend 0)
                 (when (Vector ref c slid) (put! k1 i "/s0") (at! slid c #f))
                 (do (put! k1 i (Str8 append "/s" (Str8 str bend)))
                     (at! bent c (+ bend (Vector ref c bent)))
                     (at! slid c #t)))
               (when (if (= e 4) (< 0 v) #f) (at! wave c v))
               (def shake (if (if (= e 4) #t (= e 6)) (%md-vibrato (Vector ref c wave) p ticks) ()))
               (def shake-text (if (null? shake) "" (%md-vibrato-text (first shake) (first (rest shake)))))
               (unless (str=? shake-text (Vector ref c shaken))
                 (put! k1 i (if (null? shake) (%md-vibrato-text 0 (Vector ref c cycle)) shake-text))
                 (unless (null? shake) (at! cycle c (first (rest shake))))
                 (at! shaken c shake-text))
               (def was-vol (Vector ref c vol))
               (def now-vol (%md-volume n was-vol (- ticks 1) struck))
               (at! vol c now-vol)
               (def was-heard (Vector ref c heard))
               (def want (int/ (+ (* now-vol 10000) 32) 64))
               (def fade (if (if (= now-vol was-vol) #t (= was-heard 0)) 100 (int/ (+ (* 100 want) (int/ was-heard 2)) was-heard)))
               (if (= fade 100)
                 (when (Vector ref c faded) (put! k1 i "/f100") (at! faded c #f))
                 (do (put! k1 i (Str8 append "/f" (Str8 str fade)))
                     (at! heard c (int/ (* was-heard fade) 100))
                     (at! faded c #t)))
               (when (if (= sub 9) (< 0 (int& v 15)) #f) (put! k1 i (Str8 append "/r" (Str8 str (int& v 15)))))
               (when (= sub 12)
                 (put! k1 i (Str8 append "/c" (Str8 str (int& v 15))))
                 (when (< (int& v 15) ticks) (at! cut c #t)))))
           (List range 0 %md-channels))
         ((fn (_ t) (unless (str=? t "") (Vector set! 0 (pair (pair i t) (Vector ref 0 times)) times))) (%md-time notes))
         (self (+ i 1) (rest rs))))
     0 rows)
    (def keys (List reverse (Vector ref 0 made)))
    (when (null? keys) (%md-fail "the module plays no notes"))
    (List for-each (fn (_ t) (put! (first keys) (first t) (rest t))) (Vector ref 0 times))
    (List map (fn (_ k) (list k (Vector ref k cols))) keys)))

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

; NAME as a wave's name: its letters lower-case and its digits, each
; other character a -.
(def %md-wave-name
  (fn (_ name)
    (def lower "abcdefghijklmnopqrstuvwxyz")
    (def text
      (Str8 join ""
        (List map
          (fn (_ k)
            (def c (char->int (str-byte-ref name k)))
            (match ((if (< 96 c) (< c 123) #f) (Str8 sub (- c 97) 1 lower))
                   ((if (< 64 c) (< c 91) #f) (Str8 sub (- c 65) 1 lower))
                   ((if (< 47 c) (< c 58) #f) (Str8 str (- c 48)))
                   (#t "-")))
          (List range 0 (Str8 length name)))))
    (if (str=? text "") "mod" text)))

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
    (def played (%md-played buf at places len))
    (def rows (first played))
    (def starts (Vector make (List length rows) #f))
    (List fold (fn (_ r n) (when (< r (Vector length starts)) (Vector set! r #t starts)) (+ r n)) 0 (rest played))
    (def columns (%md-columns rows samples starts))
    (Heap collect)
    (def wname (%md-wave-name name))
    ; Each sample's first byte, after the patterns and the samples before it.
    (def starts
      (rest (List fold (fn (_ acc h) (pair (+ (first acc) (first h)) (List append (rest acc) (list (first acc)))))
              (pair (+ at (+ 1084 (* patterns %md-pattern-bytes))) ()) samples)))
    (def heard (List fold (fn (_ acc k) (if (List includes? (int% k 31) acc) acc (List append acc (list (int% k 31))))) () (List map first columns)))
    (def waves
      (List map
        (fn (_ i)
          (def h (List ref i samples))
          (def wave (Str8 append wname "-" (%md-two (+ i 1))))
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
        (Str8 append "(instrument s" (%md-two (+ i 1)) "-" (Str8 str (+ 1 (int/ k 31))) " (wave " wname "-" (%md-two (+ i 1)) ")"
          (if (= ft 0) "" (Str8 append " (detune " (Str8 str (%md-cents ft)) ")"))
          " (release 0) (gain " (Str8 str (int/ 100 %md-channels)) "))")))
    (def name-of (fn (_ k) (Str8 append "s" (%md-two (+ 1 (int% k 31))) "-" (Str8 str (+ 1 (int/ k 31))))))
    (def rate (%md-tick-rate %md-tempo))
    (list
      (score-song name (Str8 append "(tick-rate " (Str8 str (first rate)) " " (Str8 str (rest rate)) ") (ticks " (Str8 str %md-speed) ")\n  (limit 90 120)")
        (List map (fn (_ c) (instrument (first c))) columns)
        (List map (fn (_ c) (list (name-of (first c)) #f (List ref 1 c))) columns)
        (rest played))
      waves)))

(provide tracker/mod mod-module? mod-song)
