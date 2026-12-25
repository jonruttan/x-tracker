; # x-tracker -- a music tracker on x-lang
;
; ## tracker/xm.x -- a FastTracker 2 module read into a song
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A module's layout is Mr.H's "The XM module format description for XM
; files version $0104"
; (https://raw.githubusercontent.com/lclevy/unmo3/master/spec/xm.txt)
; and Matti Hamalainen's "The 'Complete' XM module format specification
; v0.81"
; (https://raw.githubusercontent.com/milkytracker/MilkyTracker/master/resources/reference/xm-form.txt),
; its numbers low byte first and its offsets in bytes:
;
;   0     "Extended Module: "; 60 the header's size, from 60
;   64    the song's length in orders, 68 the channels, 70 the patterns
;         and 72 the instruments, a count each
;   74    flags: 1 the linear frequency table, else the Amiga's
;   76    the speed, 78 the BPM; 80 the orders, 256 bytes
;
; The patterns follow the header, each its header's length (a long),
; its packing, its rows (a word, 1 to 256) and its data's size (a word),
; then the data: a byte with its top bit set says which of a note, an
; instrument, a volume, an effect and its parameter follow (bits 0 to
; 4), else it is the note and the four follow.  A note is 1 (C-0) to 96,
; 97 a key off.  The instruments follow the patterns: each its size, at
; 27 its samples, and with one, at 33 the sample of each of 96 notes, at
; 129 its volume envelope's 12 points (frame, 0 to 64) each, at 225 their
; number, 227 the sustain point, 229 the loop's end, 233 the type (1 on,
; 2 sustain, 4 loop) and 239 the fadeout; then each sample's header (its
; length, loop's start and length in bytes, volume, finetune, type, pan
; and relative note) and their data, each frame the one before plus its
; delta.  A sample's type is 1 a loop forward, 2 a ping-pong, 16 16-bit.
;
; A note is played at 8363 x 2 ^ ((PERIOD' - PERIOD) / 768) hertz, the
; linear table's period 7680 - 64 x NOTE - FINETUNE / 2, NOTE its
; semitones above C-0 and the sample's relative note, and FINETUNE
; 1/128 of a semitone (Mr.H's "-128 = -1 halftone"): C-4 is 8363 hertz
; at a relative note and finetune of 0.  A sample is a WAV file beside
; the song file, NAME-NN.wav, at the rate its C-4 plays, so a period here
; is the note's alone: the linear's, or the Amiga table's at 8363,
; Scream Tracker 3's (tracker/s3m) as Hamalainen gives it, 8363 x 1712
; over the period.  A ping-pong loop is written out, the loop and then
; it backwards, a loop forward.
;
; An instrument here is a sample of an XM instrument, a channel each as
; a MOD's are.  Its volume envelope is the tracker's (env), a frame a
; tick at the song's first BPM, to its sustain point or its loop's end;
; once let go it fades over its release: the fadeout, 65536 over the
; fadeout ticks, or to the envelope's next point of 0 if sooner.  An
; envelope's loop holds at its end, as the tracker's holds its last
; point.  Of no envelope a key off cuts the note; of one that neither
; fades nor falls to 0 it holds.  A sample's pan is the instrument's.
;
; The effects are OpenMPT's Effect Reference's
; (https://wiki.openmpt.org/Manual:_Effect_Reference) where the two
; leave them to ProTracker's; a pitch's unit is 1/16 of a semitone,
; four of the linear table's, as on the Amiga's four of its periods.
;
;   0      an arpeggio (/a)
;   1, 2   the period down and up 4 x the parameter a tick but a row's
;          first; E1x and E2x once, X1x and X2x once by x
;   3, 5   the note sounding slid 4 x the parameter a tick toward the note
;   4, 6   a vibrato, its speed and depth, the depth as Scream Tracker 3's
;          H, the peak of ProTracker's table, 255, times it over 128, x 4
;   A, 5, 6  a volume slide, x up or else y down a tick but the first;
;          EAx and EBx once; the volume column's 6x to 9x the same
;   B, D   a jump to an order and a break to a row, in decimal
;   C      a volume; the volume column's 10h to 50h
;   E9, R  struck again every so many ticks (/r)
;   EC, K  a cut and a key off at a tick (/c), at the speed or past it none
;   ED, EE a delay (/d), to the speed or past it never struck; the row
;          held (/h)
;   F      under 20h the speed (/k), from it the BPM (/m); 0 none
;
; A parameter of 0 is the one before for 1, 2, 3, 4, A (5's and 6's
; with it), E1, E2, EA, EB, R, X1 and X2.
;
; Not read: the pan envelope, the instrument's vibrato, the pan (8, P,
; the volume column's C to E), tremolo (7), which swings the volume both
; ways where /t only dips; the sample offset (9); the global volume (G,
; H); the envelope's position (L); tremor (T); a retrigger's volume
; change; the pattern loop (E6); the volume column's vibrato and tone
; portamento, whose speed neither gives; and E3, E4, E5, E7 and E8.
;
; The walk of the rows into columns is tracker/rows'.

(module tracker/xm)

(import x/type/vector)
(import x/sys/gc)
(import x/core/doors int/ int% int& int>> ptr-set! str->ptr str-make str-byte-ref char->int)
(import tracker/score score-song)
(import tracker/sample sample-write!)
(import tracker/s3m s3m-notes s3m-period s3m-pc)
(import tracker/rows
  rows-speed rows-tempo rows-hold rows-arp rows-slide rows-slide-once rows-toward rows-vibrato
  rows-fade rows-fade-once rows-retrigger rows-cut rows-delay
  rows-cell rows-two rows-tick-rate rows-wave-name rows-played rows-starts rows-columns)

(def %xm-fail (fn (_ what) (Err raise (lit value) (Str8 append "x-tracker: " what) ())))

(def %xm-byte (fn (_ buf i) (char->int (str-byte-ref buf i))))
(def %xm-s8 (fn (_ buf i) ((fn (_ b) (if (< b 128) b (- b 256))) (%xm-byte buf i))))
(def %xm-u16 (fn (_ buf i) (+ (%xm-byte buf i) (* 256 (%xm-byte buf (+ i 1))))))
(def %xm-u32 (fn (_ buf i) (+ (%xm-u16 buf i) (* 65536 (%xm-u16 buf (+ i 2))))))
(def %xm-min (fn (_ a b) (if (< a b) a b)))
(def %xm-max (fn (_ a b) (if (< a b) b a)))

(def %xm-tag "Extended Module: ")
(def %xm-header-at 60)
(def %xm-orders-at 80)
(def %xm-key-off 97)
(def %xm-keys 96)
(def %xm-points 12)
(def %xm-sample-header 40)

; ProTracker's speed and tempo, FireLight's MOD Player Tutorial's, for a
; module that gives none.
(def %xm-speed 6)
(def %xm-tempo 125)

; The linear table: C-0's period, a semitone's, the notes Mr.H gives a
; sample (0 to 118), and C-4's rate.
(def %xm-top 7680)
(def %xm-semitone 64)
(def %xm-notes 119)
(def %xm-c4 8363)
(def %xm-c4-note 48)
(def %xm-fine-steps 128)
(def %xm-octave 12)

; A pitch effect's unit in the table's, and the vibrato's as tracker/s3m's H.
(def %xm-fine 4)
(def %xm-wave-peak 255)
(def %xm-wave-over 128)

; The fadeout's start, Hamalainen's FadeOutVol, and a BPM's ms a tick
; over it, 2500: 2 x BPM / 5 ticks a second.
(def %xm-fade-from 65536)
(def %xm-tick-ms 2500)

; Whether REGION's bytes are a FastTracker 2 module.  Mr.H spells it
; "Extended module: ".
(def xm-module?
  (fn (_ region)
    (def buf (first region))
    (def at (List ref 1 region))
    (if (< (List ref 2 region) (+ %xm-orders-at 256)) #f
      (List all?
        (fn (_ k)
          ((fn (_ b t) (if (= b t) #t (if (= k 9) (= b (+ t 32)) #f)))
           (%xm-byte buf (+ at k)) (char->int (str-byte-ref %xm-tag k))))
        (List range 0 (Str8 length %xm-tag))))))

; FRAMES ticks at BPM as ms, to the nearest.
(def %xm-ms (fn (_ frames bpm) (int/ (+ (* frames %xm-tick-ms) (int/ bpm 2)) bpm)))

; The rate a sample of RELATIVE note and FINETUNE plays C-4 at.
(def %xm-rate
  (fn (_ relative finetune)
    (import x/num/float float-of)
    (Float ->int
      (Float round
        (* (float-of %xm-c4)
           (Float pow (float-of 2) (Float / (float-of (+ (* %xm-fine-steps relative) finetune)) (float-of (* %xm-fine-steps %xm-octave)))))))))

; The instrument at Q's volume envelope as the tracker's, ((MS PCT) ...)
; at BPM, nil for none, and its release (MS . LETS-GO), LETS-GO #f where a
; key off leaves the note sounding.
(def %xm-envelope
  (fn (_ buf q bpm)
    (def kind (%xm-byte buf (+ q 233)))
    (def n (%xm-min %xm-points (%xm-byte buf (+ q 225))))
    (def pts (List map (fn (_ k) (list (%xm-u16 buf (+ q (+ 129 (* 4 k)))) (%xm-min 64 (%xm-u16 buf (+ q (+ 131 (* 4 k))))))) (List range 0 n)))
    (def on (if (= 1 (int& kind 1)) (< 0 n) #f))
    (def sustain (if (= 2 (int& kind 2)) (%xm-byte buf (+ q 227)) -1))
    (def loop-end (if (= 4 (int& kind 4)) (%xm-byte buf (+ q 229)) -1))
    (def last (match ((< -1 sustain) sustain) ((< -1 loop-end) loop-end) (#t (- n 1))))
    (def held (List take (+ 1 (%xm-min last (- n 1))) pts))
    (def fadeout (%xm-u16 buf (+ q 239)))
    (def from (if (null? held) 0 (first (List ref (- (List length held) 1) held))))
    (def zero (if (< -1 sustain) (List find (fn (_ p) (if (< from (first p)) (= 0 (List ref 1 p)) #f)) pts) ()))
    (def fades (if (< 0 fadeout) (%xm-ms (int/ (+ %xm-fade-from (- fadeout 1)) fadeout) bpm) ()))
    (def falls (if (null? zero) () (%xm-ms (- (first zero) from) bpm)))
    (if (not on) (pair () (pair 0 #t))
      (pair (List map (fn (_ p) (list (%xm-ms (first p) bpm) (int/ (+ (* 100 (List ref 1 p)) 32) 64))) held)
        (match ((if (null? fades) #f (not (null? falls))) (pair (%xm-min fades falls) #t))
               ((not (null? fades)) (pair fades #t))
               ((not (null? falls)) (pair falls #t))
               (#t (pair 0 #f)))))))

; The instruments from Q, COUNT of them, at BPM, and their samples, the
; file's SIZE bytes from AT: (INSTRUMENTS . SAMPLES).  INSTRUMENTS are
; (KEYS ENV RELEASE LETS-GO) each, KEYS a vector of the sample each of 96
; notes plays, from 1 in SAMPLES, 0 for none; SAMPLES (FRAMES RATE VOLUME
; LOOP-START LOOP-END WIDE DATA PING PAN INSTRUMENT) each, FRAMES 0 for
; what lies past the file's end.
(def %xm-instruments
  (fn (_ buf q count end bpm)
    ((fn (self k q ins smps)
       (if (if (< k count) (< (+ q 29) end) #f)
         ((fn (_ size n)
            (def keys (Vector make %xm-keys 0))
            (def first-at (+ 1 (List length smps)))
            (def env (if (< 0 n) (%xm-envelope buf q bpm) (pair () (pair 0 #t))))
            (def hsize (if (< 0 n) ((fn (_ h) (if (= h 0) %xm-sample-header h)) (%xm-u32 buf (+ q 29))) %xm-sample-header))
            (when (< 0 n)
              (List for-each
                (fn (_ j) ((fn (_ s) (when (< s n) (Vector set! j (+ first-at s) keys))) (%xm-byte buf (+ q (+ 33 j)))))
                (List range 0 %xm-keys)))
            (def heads (List map (fn (_ i) (+ q (+ size (* i hsize)))) (List range 0 n)))
            (def data0 (+ q (+ size (* n hsize))))
            (def read
              (List fold
                (fn (_ acc h)
                  (def at (first acc))
                  (def bytes (%xm-u32 buf h))
                  (def kind (%xm-byte buf (+ h 14)))
                  (def wide (= 16 (int& kind 16)))
                  (def w (if wide 2 1))
                  (def fits (%xm-max 0 (int/ (- end at) w)))
                  (def frames (%xm-min (int/ bytes w) fits))
                  (def start (int/ (%xm-u32 buf (+ h 4)) w))
                  (def len (int/ (%xm-u32 buf (+ h 8)) w))
                  (def looped (if (< 0 (int& kind 3)) (if (< 0 len) (not (< frames (+ start len))) #f) #f))
                  (pair (+ at bytes)
                    (List append (rest acc)
                      (list (list frames (%xm-rate (%xm-s8 buf (+ h 16)) (%xm-s8 buf (+ h 13))) (%xm-min 64 (%xm-byte buf (+ h 12)))
                                  (if looped start 0) (if looped (+ start len) 0) wide at
                                  (if looped (= 2 (int& kind 3)) #f) (%xm-byte buf (+ h 15)) k)))))
                (pair data0 ()) heads))
            (self (+ k 1) (first read)
              (pair (list keys (first env) (first (rest env)) (rest (rest env))) ins)
              (List append smps (rest read))))
          (%xm-u32 buf q) (%xm-u16 buf (+ q 27)))
         (pair (List reverse ins) smps)))
     0 q () ())))

; A channel's note that says nothing: (NOTE INSTRUMENT VOLUME EFFECT PARAMETER).
(def %xm-empty (list 0 0 0 0 0))

; The ROWS rows of the pattern whose data is at O, SIZE bytes, a vector,
; each row a list of its CHANNELS channels' notes; what lies past the
; file's END is none.
(def %xm-pattern
  (fn (_ buf o size rows channels end)
    (def out (Vector make rows ()))
    (def stop (%xm-min end (+ o size)))
    (def byte (fn (_ i) (if (< i stop) (%xm-byte buf i) 0)))
    ((fn (self r o)
       (when (< r rows)
         (def row
           ((fn (walk c o acc)
              (if (< c channels)
                ((fn (_ b)
                   (def packed (= 128 (int& b 128)))
                   (def has (fn (_ bit) (if packed (= bit (int& b bit)) #t)))
                   (def o1 (if packed (+ o 1) o))
                   (def take
                     (List fold
                       (fn (_ acc bit) (if (has bit) (pair (+ 1 (first acc)) (List append (rest acc) (list (byte (first acc))))) (pair (first acc) (List append (rest acc) (list 0)))))
                       (pair o1 ()) (list 1 2 4 8 16)))
                   (walk (+ c 1) (first take) (pair (rest take) acc)))
                 (if (< o stop) (byte o) 128))
                (pair o (List reverse acc))))
            0 o ()))
         (Vector set! r (if (< o stop) (rest row) (List repeat channels %xm-empty)) out)
         (self (+ r 1) (if (< o stop) (first row) o))))
     0 o)
    out))

; The first of NOTES with EFFECT, or nil.
(def %xm-with (fn (_ notes effect) (List find (fn (_ n) (= (List ref 3 n) effect)) notes)))

; A volume slide of INFO: X up or else Y down a tick but the first.
(def %xm-slide
  (fn (_ info)
    ((fn (_ hi lo) (if (< 0 hi) (list (pair rows-fade hi)) (if (< 0 lo) (list (pair rows-fade (- 0 lo))) ())))
     (int>> info 4) (int& info 15))))

; The cell of NOTE, (NOTE INSTRUMENT VOLUME EFFECT PARAMETER), playing
; SAMPLE from 1 (below 0 where the note names no instrument), ON its
; channel's (SAMPLE . LETS-GO) before; MEM a vector of each effect's
; parameter, the one before where the note has none; SPEED the row's
; ticks; LINEAR the table.
(def %xm-cell
  (fn (_ note sample on mem speed linear smps)
    (def key (first note))
    (def ins (List ref 1 note))
    (def vc (List ref 2 note))
    (def e (List ref 3 note))
    (def v (List ref 4 note))
    (def hi (int>> v 4))
    (def lo (int& v 15))
    (def sub (if (= e 14) hi -1))
    (def late (if (= sub 13) (not (< lo speed)) #f))
    (def m (fn (_ k) (Vector ref k mem)))
    (def j (- key 1))
    (def s (if (< sample 0) (- 0 sample) sample))
    (def period
      (match ((if late #t (if (< key 1) #t (if (< %xm-keys key) #t (= s 0)))) 0)
             (linear (- %xm-top (* %xm-semitone j)))
             ((< j s3m-notes) (s3m-period j %xm-c4))
             (#t 0)))
    (def lets-go (if (= s 0) (rest on) (List ref 3 (List ref (- s 1) smps))))
    (def op (fn (_ on kind arg) (if on (list (pair kind arg)) ())))
    (def vset (if (if (< 15 vc) (< vc 81) #f) (- vc 16) -1))
    (def vhi (int>> vc 4))
    (def vlo (int& vc 15))
    (rows-cell period (if (< 0 period) sample (if (< 0 ins) (first on) 0))
      (match (late -1)
             ((= e 12) (%xm-min 64 v))
             ((< -1 vset) vset)
             ((if (< 0 ins) (if (< key 1) (< 0 (first on)) #f) #f) (List ref 2 (List ref (- (first on) 1) smps)))
             (#t -1))
      (List append
        (op (if (= e 15) (if (< 0 v) (< v 32) #f) #f) rows-speed v)
        (op (if (= e 15) (< 31 v) #f) rows-tempo v)
        (op (if (= sub 14) (< 0 lo) #f) rows-hold lo)
        (op (if (= e 0) (< 0 v) #f) rows-arp (pair hi lo))
        (op (= e 1) rows-slide (- 0 (* %xm-fine (m 1))))
        (op (= e 2) rows-slide (* %xm-fine (m 2)))
        (op (= sub 1) rows-slide-once (- 0 (* %xm-fine (m 16))))
        (op (= sub 2) rows-slide-once (* %xm-fine (m 17)))
        (op (if (= e 33) (= hi 1) #f) rows-slide-once (- 0 (m 18)))
        (op (if (= e 33) (= hi 2) #f) rows-slide-once (m 19))
        (op (if (= e 3) #t (= e 5)) rows-toward (* %xm-fine (m 3)))
        (op (if (= e 4) #t (= e 6)) rows-vibrato
          (pair (int>> (m 4) 4) (* %xm-fine (int/ (* (int& (m 4) 15) %xm-wave-peak) %xm-wave-over))))
        (if (if (= e 10) #t (if (= e 5) #t (= e 6))) (%xm-slide (m 10)) ())
        (op (if (= vhi 6) (< 0 vlo) #f) rows-fade (- 0 vlo))
        (op (if (= vhi 7) (< 0 vlo) #f) rows-fade vlo)
        (op (= sub 10) rows-fade-once (m 20))
        (op (= sub 11) rows-fade-once (- 0 (m 21)))
        (op (if (= vhi 8) (< 0 vlo) #f) rows-fade-once (- 0 vlo))
        (op (if (= vhi 9) (< 0 vlo) #f) rows-fade-once vlo)
        (op (if (= sub 9) (< 0 lo) #f) rows-retrigger lo)
        (op (if (= e 27) (< 0 (int& (m 27) 15)) #f) rows-retrigger (int& (m 27) 15))
        (op (if lets-go (= key %xm-key-off) #f) rows-cut 0)
        (op (if lets-go (if (= e 20) (< v speed) #f) #f) rows-cut v)
        (op (if (= sub 12) (< lo speed) #f) rows-cut lo)
        (op (if (= sub 13) (if late #f (< 0 lo)) #f) rows-delay lo)))))

; The places in MEM each effect's parameter is kept: 1, 2, 3, 4, A, R
; at their own number, E1, E2, X1, X2, EA and EB at 16 to 21.
(def %xm-memory 36)

; ROWS, each its CHANNELS channels' notes, as rows of cells: INSTRUMENTS
; and SAMPLES the module's, SPEED the ticks a row at the start.
(def %xm-cells
  (fn (_ rows channels instruments smps speed linear)
    (def cur (Vector make channels 0))
    (def on (Vector make channels (pair 0 #t)))
    (def mems (Vector make channels ()))
    (List for-each (fn (_ c) (Vector set! c (Vector make %xm-memory 0) mems)) (List range 0 channels))
    (def ticks (Vector make 1 speed))
    (def done (Vector make 1 0))
    (def count (List length instruments))
    (def told (List map (fn (_ h) (list (first h) () (List ref 2 h) (List ref 3 (List ref (List ref 9 h) instruments)))) smps))
    (List map
      (fn (_ notes)
        (when (= 0 (int% (Vector ref 0 done) 64)) (Heap collect))
        (Vector set! 0 (+ 1 (Vector ref 0 done)) done)
        (List for-each (fn (_ n) (when (if (= (List ref 3 n) 15) (if (< 0 (List ref 4 n)) (< (List ref 4 n) 32) #f) #f) (Vector set! 0 (List ref 4 n) ticks))) notes)
        (List map
          (fn (_ c)
            (def n (List ref c notes))
            (def key (first n))
            (def ins (List ref 1 n))
            (def e (List ref 3 n))
            (def v (List ref 4 n))
            (def mem (Vector ref c mems))
            (def keep! (fn (_ k x) (when (< 0 x) (Vector set! k x mem))))
            (when (if (< 0 ins) (not (< count ins)) #f) (Vector set! c ins cur))
            (when (if (= e 1) #t (if (= e 2) #t (if (= e 3) #t (if (= e 4) #t (= e 27))))) (keep! e v))
            (when (if (= e 10) #t (if (= e 5) #t (= e 6))) (keep! 10 v))
            (when (= e 14)
              ((fn (_ hi lo) (match ((= hi 1) (keep! 16 lo)) ((= hi 2) (keep! 17 lo)) ((= hi 10) (keep! 20 lo)) ((= hi 11) (keep! 21 lo)) (#t ())))
               (int>> v 4) (int& v 15)))
            (when (= e 33)
              ((fn (_ hi lo) (match ((= hi 1) (keep! 18 lo)) ((= hi 2) (keep! 19 lo)) (#t ())))
               (int>> v 4) (int& v 15)))
            (def i (Vector ref c cur))
            (def mapped (if (if (< 0 i) (if (< 0 key) (not (< %xm-keys key)) #f) #f) (Vector ref (- key 1) (first (List ref (- i 1) instruments))) 0))
            (def heard (if (< 0 mapped) (< 0 (first (List ref (- mapped 1) smps))) #f))
            (def sample (if heard (if (< 0 ins) mapped (- 0 mapped)) 0))
            (def cell (%xm-cell n sample (Vector ref c on) mem (Vector ref 0 ticks) linear told))
            (when heard (Vector set! c (pair mapped (List ref 3 (List ref (- mapped 1) told))) on))
            cell)
          (List range 0 channels)))
      rows)))

; Sample H's frames as 16-bit words, the high byte last, each the one
; before plus its delta; a ping-pong's loop written out backwards after
; it.
(def %xm-pcm
  (fn (_ buf h)
    (def n (first h))
    (def wide (List ref 5 h))
    (def from (List ref 6 h))
    (def ping (List ref 7 h))
    (def start (List ref 3 h))
    (def stop (List ref 4 h))
    (def unfold (if ping (< 1 (- stop start)) #f))
    (def frames (if unfold (- (* 2 stop) (+ start 2)) n))
    (def s (str-make (* 2 (%xm-max frames n))))
    (def p (str->ptr s))
    ((fn (self k old)
       (when (< k n)
         (when (= 0 (int% k 65536)) (Heap collect))
         (def d (if wide (%xm-u16 buf (+ from (* 2 k))) (* 256 (%xm-byte buf (+ from k)))))
         (def x (int% (+ old d) 65536))
         (ptr-set! p (* 2 k) (int& x 255) 1)
         (ptr-set! p (+ (* 2 k) 1) (int>> x 8) 1)
         (self (+ k 1) x)))
     0 0)
    (when unfold
      (List for-each
        (fn (_ k)
          (def back (* 2 (- (- (* 2 stop) 2) k)))
          (ptr-set! p (* 2 k) (char->int (str-byte-ref s back)) 1)
          (ptr-set! p (+ (* 2 k) 1) (char->int (str-byte-ref s (+ back 1))) 1))
        (List range stop frames)))
    (pair s frames)))

; The song NAME the module REGION makes, and its samples, each written
; to DIR as NAME-NN.wav: (SONG WAVES), WAVES (WAVE (SAMPLE-FORM)) each.
; Raises a label 'value for what is no FastTracker 2 module, or one of
; no notes.
(def xm-song
  (fn (_ region name dir)
    (unless (xm-module? region) (%xm-fail "not a FastTracker 2 module (Extended Module)"))
    (def buf (first region))
    (def at (List ref 1 region))
    (def size (List ref 2 region))
    (def end (+ at size))
    (def orders (%xm-min 256 (%xm-u16 buf (+ at 64))))
    (def channels (%xm-u16 buf (+ at 68)))
    (def patterns (%xm-u16 buf (+ at 70)))
    (def count (%xm-u16 buf (+ at 72)))
    (def linear (= 1 (int& (%xm-u16 buf (+ at 74)) 1)))
    (def speed ((fn (_ s) (if (= s 0) %xm-speed s)) (%xm-u16 buf (+ at 76))))
    (def tempo ((fn (_ t) (if (= t 0) %xm-tempo t)) (%xm-u16 buf (+ at 78))))
    (when (if (< channels 1) #t (< 32 channels)) (%xm-fail "the module's channels are not 1 to 32"))
    (def places (List map (fn (_ k) (%xm-byte buf (+ at (+ %xm-orders-at k)))) (List range 0 orders)))
    (def len (List length places))
    (when (= len 0) (%xm-fail "the module has no orders"))
    ; Each pattern's (DATA SIZE ROWS), and where the instruments start.
    (def laid
      ((fn (self k o acc)
         (if (if (< k patterns) (< (+ o 9) end) #f)
           ((fn (_ hlen rows psize)
              (self (+ k 1) (+ o (+ hlen psize)) (pair (list (+ o hlen) psize (if (= rows 0) 64 rows)) acc)))
            (%xm-u32 buf o) (%xm-u16 buf (+ o 5)) (%xm-u16 buf (+ o 7)))
           (pair o (List reverse acc))))
       0 (+ at (+ %xm-header-at (%xm-u32 buf (+ at %xm-header-at)))) ()))
    (def laid-out (Vector from-list (rest laid)))
    (def have (Vector length laid-out))
    (def made (%xm-instruments buf (first laid) count end tempo))
    (def instruments (first made))
    (def smps (rest made))
    (when (null? smps) (%xm-fail "the module has no samples"))
    (def read (Vector make (+ 1 have) ()))
    (def pattern
      (fn (_ p)
        (def k (if (< p have) p have))
        (when (null? (Vector ref k read))
          (Vector set! k
            (if (< p have)
              ((fn (_ l) (%xm-pattern buf (first l) (List ref 1 l) (List ref 2 l) channels end)) (Vector ref p laid-out))
              (%xm-pattern buf end 0 64 channels end))
            read)
          ; A pattern of 128 rows on 20 channels leaves millions of
          ; objects read, of which it keeps thousands.
          (Heap collect))
        (Vector ref k read)))
    (def row-at
      (fn (_ pos r)
        (def notes (Vector ref r (pattern (List ref pos places))))
        (def jump (%xm-with notes 11))
        (def brk (%xm-with notes 13))
        (list notes
              (if (null? jump) -1 ((fn (_ v) (if (< v len) v 0)) (List ref 4 jump)))
              (if (null? brk) -1 (+ (* 10 (int>> (List ref 4 brk) 4)) (int& (List ref 4 brk) 15))))))
    (def played (rows-played row-at len (fn (_ pos) ((fn (_ p) (if (< p have) (List ref 2 (Vector ref p laid-out)) 64)) (List ref pos places)))))
    (def rows (%xm-cells (first played) channels instruments smps speed linear))
    (Heap collect)
    (def pc
      (if linear
        (fn (_ p s) (int/ (* 100 (- %xm-top p)) %xm-semitone))
        (fn (_ p s) (s3m-pc p %xm-c4))))
    (def columns
      (rows-columns rows (rows-starts (rest played) (List length rows)) channels
        (List map (fn (_ h) (pair (< 0 (first h)) (List ref 2 h))) smps) speed
        (if linear
          (fn (_ p) (%xm-max (- %xm-top (* %xm-semitone (- %xm-notes 1))) (%xm-min %xm-top p)))
          (fn (_ p) (if (< p 1) 1 p)))
        pc
        (fn (_ p s) (int/ (+ (pc p s) 50) 100))
        #t))
    (Heap collect)
    (def wname (rows-wave-name name "xm"))
    (def each (List length smps))
    (def heard (List fold (fn (_ acc k) (if (List includes? (int% k each) acc) acc (List append acc (list (int% k each))))) () (List map first columns)))
    (def sounding (List fold (fn (_ acc k) (if (List includes? (int/ k each) acc) acc (pair (int/ k each) acc))) () (List map first columns)))
    (def waves
      (List map
        (fn (_ i)
          (def h (List ref i smps))
          (def wave (Str8 append wname "-" (rows-two (+ i 1))))
          (def file (Str8 append wave ".wav"))
          (def pcm (%xm-pcm buf h))
          (sample-write! (first pcm) (rest pcm) (List ref 1 h) (Str8 append dir "/" file))
          (Heap collect)
          (def ping (if (List ref 7 h) (< 1 (- (List ref 4 h) (List ref 3 h))) #f))
          (list wave (list (List append (list (lit sample) file)
                             (if (< 0 (List ref 4 h)) (list (List ref 3 h) (if ping (rest pcm) (List ref 4 h))) ())))))
        heard))
    (def gain ((fn (_ g) (if (< g 1) 1 g)) (int/ 100 (List length sounding))))
    (def name-of (fn (_ k) (Str8 append "s" (rows-two (+ 1 (int% k each))) "-" (Str8 str (+ 1 (int/ k each))))))
    (def instrument
      (fn (_ k)
        (def h (List ref (int% k each) smps))
        (def ins (List ref (List ref 9 h) instruments))
        (def env (List ref 1 ins))
        (def pan (int/ (* 100 (- (List ref 8 h) 128)) 128))
        (Str8 append "(instrument " (name-of k) " (wave " wname "-" (rows-two (+ 1 (int% k each))) ")"
          (if (null? env) ""
            (Str8 append " (env " (Str8 join " " (List map (fn (_ p) (Str8 append "(" (Str8 str (first p)) " " (Str8 str (List ref 1 p)) ")")) env)) ")"))
          " (release " (Str8 str (List ref 2 ins)) ") (gain " (Str8 str gain) ")"
          (if (= pan 0) "" (Str8 append " (pan " (Str8 str pan) ")"))
          ")")))
    (def rate (rows-tick-rate tempo))
    (list
      (score-song name (Str8 append "(tick-rate " (Str8 str (first rate)) " " (Str8 str (rest rate)) ") (ticks " (Str8 str speed) ")\n  (limit 90 120)")
        (List map (fn (_ c) (instrument (first c))) columns)
        (List map (fn (_ c) (list (name-of (first c)) #f (List ref 1 c))) columns)
        (rest played))
      waves)))

(provide tracker/xm xm-module? xm-song)
