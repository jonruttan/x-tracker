; # x-tracker -- a music tracker on x-lang
;
; ## tracker/s3m.x -- a Scream Tracker 3 module read into a song
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A module's layout is Scream Tracker 3's own, as its TECH.DOC gives it
; ("Scream Tracker 3.01 BETA File Formats And Mixing Info";
; https://raw.githubusercontent.com/lclevy/unmo3/master/spec/s3m.txt),
; its numbers low byte first and its offsets in bytes:
;
;   20h   the orders, 22h the instruments and 24h the patterns, a count
;   26h   flags: 64 is "st3.00 volumeslides"; 28h the tracker's version
;   2Ah   1 for signed samples, 2 for unsigned
;   2Ch   "SCRM"
;   30h   the global volume, 31h the initial speed, 32h the tempo
;   40h   32 channels' settings: under 16 a sample channel, 16 to 31
;         AdLib, 255 unused
;   60h   the orders, a pattern each: 254 "is just a marker that is
;         skipped", 255 the end; then each instrument's and each
;         pattern's parapointer, a file offset over 16
;
; An instrument's header, 80 bytes: its type (1 a sample), at 0Dh its
; data's parapointer in three bytes (the first the high one), at 10h
; its length, 14h its loop's start and 18h its end, "one byte AFTER
; the end", 1Ch its volume (0-64), 1Eh its packing (0 none), 1Fh its
; flags (1 a loop, 4 16-bit) and 20h its C2Spd, "the frequency in herz
; for the note C4", of which "ST3 only uses lower 16 bits".
;
; A pattern is a length then 64 rows of packed notes.  A byte of 0 ends
; the row; else its low five bits are the channel, 32 says a note and an
; instrument follow, 64 a volume and 128 a command and its info.  A
; note's high nibble is its octave and its low its note; 255 is none
; and 254 a key off, which "with samples stops smp" (/c0).
;
; The effects, their ticks and their memories are FireLight's S3M Player
; Tutorial's (Brett Paterson, "Last updated 20/11/95";
; https://modland.scenesat.com/pub/documents/format_documentation/FireLight%20S3M%20Player%20Tutorial.txt),
; which TECH.DOC leaves to the manual.  A period is 8363 x the
; tutorial's table of nine octaves over the sample's C2Spd, a quarter of
; an Amiga's, and C-4 the tracker's C4: a sample is a WAV file beside
; the song file, NAME-NN.wav, at its C2Spd.  The speed is the ticks a
; row (A, /k) and the tempo ticks 2 x TEMPO / 5 times a second (T from
; 20h, /m), as a MOD's does.
;
;   B, C   a jump to an order and a break to a row, in decimal
;   D      a volume slide: Dx0 up and D0y down a tick but the row's
;          first, or every tick under the flag or version 3.00; DxF and
;          DFy once.  D00 is the one before, K's and L's with it.
;   E, F   the period up and down 4 x the info a tick but the first;
;          from E0h once, by 4 x the low nibble (EFx, FFx) or by it
;          (EEx, FEx).  00 is the one before, G's with it.
;   G      the note sounding slid 4 x the info a tick toward the note
;   H, U   a vibrato, its speed and depth: the peak of ProTracker's
;          table, 255, times the depth over 128, times 4 for H
;   J      an arpeggio (/a)
;   K, L   the vibrato or the tone portamento on, with a volume slide
;   Q      struck again every low-nibble ticks (/r)
;   SC, SD a cut and a delay at a tick (/c, /d), a note delayed to the
;          speed or past it never struck; SE the row held (/h)
;
; Not read: AdLib instruments; packed samples; a sample's second
; channel; the pan (S8, the settings' sides, the pan table); the global
; volume past the header's (V); tremolo (R), which swings the volume
; both ways where the tracker's /t only dips; tremor (I), whose ticks
; the tutorial and the manual give differently; a retrigger's volume
; change; the sample offset (O); the pattern loop (SB); S1 to S4; and
; the "amiga limits" flag, a slide here stopping only at the table's
; ends.
;
; The walk of the rows into columns is tracker/rows': this file reads
; the notes and says what each means, a cell of that module's.

(module tracker/s3m)

(import x/type/vector)
(import x/sys/gc)
(import x/core/doors int/ int% int& int>> ptr-set! str->ptr str-make str-byte-ref char->int)
(import tracker/score score-song)
(import tracker/sample sample-write!)
(import tracker/rows
  rows-speed rows-tempo rows-hold rows-arp rows-slide rows-slide-once rows-toward rows-vibrato
  rows-fade rows-fade-all rows-fade-once rows-retrigger rows-cut rows-delay
  rows-cell rows-two rows-tick-rate rows-wave-name rows-played rows-starts rows-columns)

(def %s3-fail (fn (_ what) (Err raise (lit value) (Str8 append "x-tracker: " what) ())))

(def %s3-byte (fn (_ buf i) (char->int (str-byte-ref buf i))))
(def %s3-u16 (fn (_ buf i) (+ (%s3-byte buf i) (* 256 (%s3-byte buf (+ i 1))))))
(def %s3-u32 (fn (_ buf i) (+ (%s3-u16 buf i) (* 65536 (%s3-u16 buf (+ i 2))))))
(def %s3-min (fn (_ a b) (if (< a b) a b)))
(def %s3-clamp (fn (_ lo hi x) (if (< x lo) lo (if (< hi x) hi x))))

(def %s3-tag "SCRM")
(def %s3-tag-at 44)
(def %s3-settings-at 64)
(def %s3-settings 32)
(def %s3-orders-at 96)
(def %s3-rows 64)
(def %s3-marker 254)
(def %s3-end 255)
(def %s3-no-note 255)
(def %s3-key-off 254)

; The tutorial's speed and tempo for a song that names neither.
(def %s3-speed 6)
(def %s3-tempo 125)

; The tutorial's periods, C-0 to B-8, and the rate its C-4 is a sample's
; C2Spd at.
(def %s3-periods
  (list 27392 25856 24384 23040 21696 20480 19328 18240 17216 16256 15360 14496
        13696 12928 12192 11520 10848 10240 9664 9120 8608 8128 7680 7248
        6848 6464 6096 5760 5424 5120 4832 4560 4304 4064 3840 3624
        3424 3232 3048 2880 2712 2560 2416 2280 2152 2032 1920 1812
        1712 1616 1524 1440 1356 1280 1208 1140 1076 1016 960 906
        856 808 762 720 678 640 604 570 538 508 480 453
        428 404 381 360 339 320 302 285 269 254 240 226
        214 202 190 180 170 160 151 143 135 127 120 113
        107 101 95 90 85 80 75 71 67 63 60 56))
(def %s3-notes (List length %s3-periods))
(def %s3-table (Vector from-list %s3-periods))
(def %s3-c2 8363)

; The vibrato's sine table's peak, what the tutorial divides the depth
; times its value by, and what it multiplies H's by, a period being four
; of an Amiga's.
(def %s3-wave-peak 255)
(def %s3-wave-over 128)
(def %s3-fine 4)

; The version whose volume slides run on every tick, as the flag's do.
(def %s3-fast-version 0x1300)
(def %s3-fast-flag 64)

; Whether REGION's bytes are a Scream Tracker 3 module.
(def s3m-module?
  (fn (_ region)
    (def buf (first region))
    (def at (List ref 1 region))
    (if (< (List ref 2 region) %s3-orders-at) #f
      (List all? (fn (_ k) (= (%s3-byte buf (+ at (+ %s3-tag-at k))) (char->int (str-byte-ref %s3-tag k)))) (List range 0 4)))))

; The period of note J, semitones above C-0, on a sample of C2SPD.
(def %s3-period (fn (_ j c2spd) (int/ (* %s3-c2 (Vector ref j %s3-table)) c2spd)))

; Period P's pitch on a sample of C2SPD in cents above C-0: the semitone
; of the table it is in, and how far between that one's period and the
; next.
(def %s3-pc
  (fn (_ p c2spd)
    (def n (int/ (+ (* p c2spd) (int/ %s3-c2 2)) %s3-c2))
    ; The first note whose next has a period below N, the last but one
    ; for none: the table falls, so halve to it.
    (def k
      ((fn (self a b)
         (if (= a b) a
           ((fn (_ m) (if (< (Vector ref (+ m 1) %s3-table) n) (self a m) (self (+ m 1) b)))
            (int/ (+ a b) 2))))
       0 (- %s3-notes 2)))
    (def hi (Vector ref k %s3-table))
    (def lo (Vector ref (+ k 1) %s3-table))
    (+ (* 100 k) (int/ (+ (* 200 (- hi (%s3-clamp lo hi n))) (- hi lo)) (* 2 (- hi lo))))))

; The instruments' samples, (FRAMES C2SPD VOLUME LOOP-START LOOP-END
; WIDE DATA) each: WIDE for 16-bit frames, DATA the first's offset.
; FRAMES is 0 for what is not read or lies past the file's SIZE bytes.
(def %s3-samples
  (fn (_ buf at size pointers)
    (List map
      (fn (_ pointer)
        (def h (+ at (* 16 pointer)))
        (if (< (+ at size) (+ h 80)) (list 0 0 0 0 0 #f 0)
          ((fn (_ kind frames packed flags c2spd data)
             (def wide (= 4 (int& flags 4)))
             (def fits (int/ (- (+ at size) data) (if wide 2 1)))
             (def n (if (if (= kind 1) (if (= packed 0) (if (< 0 c2spd) (< data (+ at size)) #f) #f) #f) (%s3-min frames fits) 0))
             (def end (%s3-u32 buf (+ h 24)))
             (def start (%s3-u32 buf (+ h 20)))
             (def looped (if (= 1 (int& flags 1)) (if (< start end) (not (< n end)) #f) #f))
             (list n c2spd (%s3-min 64 (%s3-byte buf (+ h 28))) (if looped start 0) (if looped end 0) wide data))
           (%s3-byte buf h) (%s3-u32 buf (+ h 16)) (%s3-byte buf (+ h 30)) (%s3-byte buf (+ h 31)) (%s3-u16 buf (+ h 32))
           (+ at (* 16 (+ (* 65536 (%s3-byte buf (+ h 13))) (%s3-u16 buf (+ h 14))))))))
      pointers)))

; A channel's note that says nothing: (NOTE INSTRUMENT VOLUME COMMAND INFO).
(def %s3-empty (list %s3-no-note 0 255 0 0))

; The 64 rows of the pattern at parapointer POINTER, a vector, each row
; a list of its CHANNELS channels' notes; MAP is each of the file's 32
; channels' place among them, -1 for one not read.  A pattern of no
; pointer, or what lies past the file's END, is empty.
(def %s3-pattern
  (fn (_ buf at end pointer map channels)
    (def rows (Vector make %s3-rows ()))
    (def byte (fn (_ o) (if (< o end) (%s3-byte buf o) 0)))
    ((fn (self r o)
       (when (< r %s3-rows)
         (def row (Vector make channels %s3-empty))
         (def next
           ((fn (walk o)
              (def what (byte o))
              (if (= what 0) (+ o 1)
                ((fn (_ noted voiced told)
                   (def o1 (+ o 1))
                   (def o2 (+ o1 (if noted 2 0)))
                   (def o3 (+ o2 (if voiced 1 0)))
                   (def c (Vector ref (int& what 31) map))
                   (when (< -1 c)
                     (Vector set! c
                       (list (if noted (byte o1) %s3-no-note) (if noted (byte (+ o1 1)) 0) (if voiced (byte o2) 255)
                             (if told (byte o3) 0) (if told (byte (+ o3 1)) 0))
                       row))
                   (walk (+ o3 (if told 2 0))))
                 (= 32 (int& what 32)) (= 64 (int& what 64)) (= 128 (int& what 128)))))
            o))
         (Vector set! r (Vector ->list row) rows)
         (self (+ r 1) next)))
     0 (if (= pointer 0) end (+ at (+ 2 (* 16 pointer)))))
    rows))

; The first of NOTES with COMMAND, or nil.
(def %s3-with (fn (_ notes command) (List find (fn (_ n) (= (List ref 3 n) command)) notes)))

; The effects of a volume slide INFO: ONCE whether its fine slides are
; read, K and L having none; ALL whether a slide runs on a row's first
; tick too.
(def %s3-fade
  (fn (_ info once all)
    (def hi (int>> info 4))
    (def lo (int& info 15))
    (def fine (if (= lo 15) hi (if (= hi 15) (- 0 lo) 0)))
    (def slide (if (= lo 0) hi (if (= hi 0) (- 0 lo) 0)))
    (List append
      (if (= slide 0) () (list (pair (if all rows-fade-all rows-fade) slide)))
      (if (if once (not (= fine 0)) #f) (list (pair rows-fade-once fine)) ()))))

; The cell of NOTE, (NOTE INSTRUMENT VOLUME COMMAND INFO), on SAMPLE,
; its channel's, nil for none: FADE, PORTA and WAVE the volume slide's,
; the portamento's and the vibrato's info, each the one before where
; the note has none; SPEED the row's ticks; ALL whether a volume slide
; runs on a row's first tick too.
(def %s3-cell
  (fn (_ note sample fade porta wave speed all)
    (def pitch (first note))
    (def ins (List ref 1 note))
    (def vol (List ref 2 note))
    (def e (List ref 3 note))
    (def v (List ref 4 note))
    (def hi (int>> v 4))
    (def lo (int& v 15))
    (def sub (if (= e 19) hi -1))
    (def late (if (= sub 13) (not (< lo speed)) #f))
    (def j (+ (* 12 (int>> pitch 4)) (int& pitch 15)))
    (def period
      (if (if late #t (if (null? sample) #t (if (< pitch %s3-key-off) (if (< (int& pitch 15) 12) (not (< j %s3-notes)) #t) #t))) 0
        (%s3-period j (List ref 1 sample))))
    (def op (fn (_ on kind arg) (if on (list (pair kind arg)) ())))
    (rows-cell period ins
      (match (late -1)
             ((< vol 65) vol)
             ((if (< 0 ins) (if (= pitch %s3-no-note) (not (null? sample)) #f) #f) (List ref 2 sample))
             (#t -1))
      (List append
        (op (if (= e 1) (< 0 v) #f) rows-speed v)
        (op (if (= e 20) (< 31 v) #f) rows-tempo v)
        (op (if (= sub 14) (< 0 lo) #f) rows-hold lo)
        (op (if (= e 10) (< 0 v) #f) rows-arp (pair hi lo))
        (op (if (= e 5) (< porta 224) #f) rows-slide (* %s3-fine porta))
        (op (if (= e 6) (< porta 224) #f) rows-slide (- 0 (* %s3-fine porta)))
        (op (if (= e 5) (= (int>> porta 4) 15) #f) rows-slide-once (* %s3-fine (int& porta 15)))
        (op (if (= e 6) (= (int>> porta 4) 15) #f) rows-slide-once (- 0 (* %s3-fine (int& porta 15))))
        (op (if (= e 5) (= (int>> porta 4) 14) #f) rows-slide-once (int& porta 15))
        (op (if (= e 6) (= (int>> porta 4) 14) #f) rows-slide-once (- 0 (int& porta 15)))
        (op (if (= e 7) #t (= e 12)) rows-toward (* %s3-fine porta))
        (op (if (= e 8) #t (= e 11)) rows-vibrato
          (pair (int>> wave 4) (* %s3-fine (int/ (* (int& wave 15) %s3-wave-peak) %s3-wave-over))))
        (op (= e 21) rows-vibrato (pair (int>> wave 4) (int/ (* (int& wave 15) %s3-wave-peak) %s3-wave-over)))
        (if (= e 4) (%s3-fade fade #t all) ())
        (if (if (= e 11) #t (= e 12)) (%s3-fade fade #f #f) ())
        (op (if (= e 17) (< 0 lo) #f) rows-retrigger lo)
        (op (if (= pitch %s3-key-off) #t #f) rows-cut 0)
        (op (if (= sub 12) (< 0 lo) #f) rows-cut lo)
        (op (if (= sub 13) (if late #f (< 0 lo)) #f) rows-delay lo)))))

; ROWS, each its CHANNELS channels' notes, as rows of cells: each
; channel's instrument, volume slide, portamento and vibrato the one
; before where a note names none, SPEED the ticks a row at the start.
(def %s3-cells
  (fn (_ rows channels samples speed all)
    (def cur (Vector make channels 0))
    (def fade (Vector make channels 0))
    (def porta (Vector make channels 0))
    (def wave (Vector make channels 0))
    (def ticks (Vector make 1 speed))
    (def done (Vector make 1 0))
    (List map
      (fn (_ notes)
        (when (= 0 (int% (Vector ref 0 done) %s3-rows)) (Heap collect))
        (Vector set! 0 (+ 1 (Vector ref 0 done)) done)
        (List for-each (fn (_ n) (when (if (= (List ref 3 n) 1) (< 0 (List ref 4 n)) #f) (Vector set! 0 (List ref 4 n) ticks))) notes)
        (List map
          (fn (_ c)
            (def n (List ref c notes))
            (def ins (List ref 1 n))
            (def e (List ref 3 n))
            (def v (List ref 4 n))
            (when (if (< 0 ins) (not (< (List length samples) ins)) #f) (Vector set! c ins cur))
            (when (< 0 v)
              (when (if (= e 4) #t (if (= e 11) #t (= e 12))) (Vector set! c v fade))
              (when (if (= e 5) #t (if (= e 6) #t (= e 7))) (Vector set! c v porta))
              (when (if (= e 8) #t (= e 21)) (Vector set! c v wave)))
            (%s3-cell n ((fn (_ h) (if (if (null? h) #t (= 0 (first h))) () h))
                         (if (< 0 (Vector ref c cur)) (List ref (- (Vector ref c cur) 1) samples) ()))
              (Vector ref c fade) (Vector ref c porta) (Vector ref c wave) (Vector ref 0 ticks) all))
          (List range 0 channels)))
      rows)))

; Sample H's frames as 16-bit words, the high byte last: an 8-bit frame
; the high byte, SIGNED as the file has them or else unsigned.
(def %s3-pcm
  (fn (_ buf h signed)
    (def n (first h))
    (def wide (List ref 5 h))
    (def from (List ref 6 h))
    (def s (str-make (* 2 n)))
    (def p (str->ptr s))
    (def high (fn (_ b) (if signed b (int% (+ b 128) 256))))
    ((fn (self k)
       (when (< k n)
         (when (= 0 (int% k 65536)) (Heap collect))
         (ptr-set! p (* 2 k) (if wide (%s3-byte buf (+ from (* 2 k))) 0) 1)
         (ptr-set! p (+ (* 2 k) 1) (high (%s3-byte buf (+ from (if wide (+ (* 2 k) 1) k)))) 1)
         (self (+ k 1))))
     0)
    s))

; The song NAME the module REGION makes, and its samples, each written
; to DIR as NAME-NN.wav: (SONG WAVES), WAVES (WAVE (SAMPLE-FORM)) each.
; Raises a label 'value for what is no Scream Tracker 3 module, or one
; of no sample channels or no notes.
(def s3m-song
  (fn (_ region name dir)
    (unless (s3m-module? region) (%s3-fail "not a Scream Tracker 3 module (SCRM)"))
    (def buf (first region))
    (def at (List ref 1 region))
    (def size (List ref 2 region))
    (def end (+ at size))
    (def orders (%s3-u16 buf (+ at 32)))
    (def instruments (%s3-u16 buf (+ at 34)))
    (def patterns (%s3-u16 buf (+ at 36)))
    (def pointers-at (+ at (+ %s3-orders-at orders)))
    (when (< end (+ pointers-at (* 2 (+ instruments patterns)))) (%s3-fail "the module's header runs past its end"))
    (def all (if (= %s3-fast-flag (int& (%s3-u16 buf (+ at 38)) %s3-fast-flag)) #t (= (%s3-u16 buf (+ at 40)) %s3-fast-version)))
    (def signed (= 1 (%s3-u16 buf (+ at 42))))
    (def volume (%s3-min 64 (%s3-byte buf (+ at 48))))
    (def speed ((fn (_ s) (if (= s 0) %s3-speed s)) (%s3-byte buf (+ at 49))))
    (def tempo ((fn (_ t) (if (= t 0) %s3-tempo t)) (%s3-byte buf (+ at 50))))
    ; Each of the file's channels' place among the sample channels.
    (def map (Vector make %s3-settings -1))
    (def channels
      (List fold (fn (_ n k) (if (< (%s3-byte buf (+ at (+ %s3-settings-at k))) 16) (do (Vector set! k n map) (+ n 1)) n))
        0 (List range 0 %s3-settings)))
    (when (= channels 0) (%s3-fail "the module has no sample channels"))
    ; The orders to the end mark, and the places: those that are no marker.
    (def listed
      ((fn (self k acc)
         (if (if (< k orders) (not (= (%s3-byte buf (+ at (+ %s3-orders-at k))) %s3-end)) #f)
           (self (+ k 1) (pair (%s3-byte buf (+ at (+ %s3-orders-at k))) acc))
           (List reverse acc)))
       0 ()))
    (def places (List filter (fn (_ p) (not (= p %s3-marker))) listed))
    (def len (List length places))
    ; The place order K is, the first for one past the last.
    (def place-of
      (fn (_ k)
        (if (< k (List length listed))
          (List length (List filter (fn (_ p) (not (= p %s3-marker))) (List take k listed)))
          0)))
    (def samples
      (%s3-samples buf at size (List map (fn (_ k) (%s3-u16 buf (+ pointers-at (* 2 k)))) (List range 0 instruments))))
    (def read (Vector make (+ 1 patterns) ()))
    (def pattern
      (fn (_ p)
        (def k (if (< p patterns) p patterns))
        (when (null? (Vector ref k read))
          (Vector set! k
            (%s3-pattern buf at end (if (< p patterns) (%s3-u16 buf (+ pointers-at (* 2 (+ instruments p)))) 0) map channels)
            read))
        (Vector ref k read)))
    (def row-at
      (fn (_ pos r)
        (def notes (Vector ref r (pattern (List ref pos places))))
        (def jump (%s3-with notes 2))
        (def brk (%s3-with notes 3))
        (list notes
              (if (null? jump) -1 (place-of (List ref 4 jump)))
              (if (null? brk) -1
                ((fn (_ v) (if (< v %s3-rows) v 0)) (+ (* 10 (int>> (List ref 4 brk) 4)) (int& (List ref 4 brk) 15)))))))
    (def played (rows-played row-at len (fn (_ pos) %s3-rows)))
    (def rows (%s3-cells (first played) channels samples speed all))
    (Heap collect)
    (def c2spd (fn (_ s) (List ref 1 (List ref (- s 1) samples))))
    (def columns
      (rows-columns rows (rows-starts (rest played) (List length rows)) channels
        (List map (fn (_ h) (pair (< 0 (first h)) (List ref 2 h))) samples) speed
        (fn (_ p) (if (< p 1) 1 p))
        (fn (_ p s) (%s3-pc p (c2spd s)))
        (fn (_ p s) (int/ (+ (%s3-pc p (c2spd s)) 50) 100))
        #t))
    (Heap collect)
    (def wname (rows-wave-name name "s3m"))
    (def each (List length samples))
    (def heard (List fold (fn (_ acc k) (if (List includes? (int% k each) acc) acc (List append acc (list (int% k each))))) () (List map first columns)))
    (def sounding (List fold (fn (_ acc k) (if (List includes? (int/ k each) acc) acc (pair (int/ k each) acc))) () (List map first columns)))
    (def waves
      (List map
        (fn (_ i)
          (def h (List ref i samples))
          (def wave (Str8 append wname "-" (rows-two (+ i 1))))
          (def file (Str8 append wave ".wav"))
          (sample-write! (%s3-pcm buf h signed) (first h) (List ref 1 h) (Str8 append dir "/" file))
          (Heap collect)
          (list wave (list (List append (list (lit sample) file) (if (< 0 (List ref 4 h)) (list (List ref 3 h) (List ref 4 h)) ())))))
        heard))
    ; A channel's share of the whole, at the header's global volume.
    (def gain ((fn (_ g) (if (< g 1) 1 g)) (int/ (* 100 volume) (* 64 (List length sounding)))))
    (def name-of (fn (_ k) (Str8 append "s" (rows-two (+ 1 (int% k each))) "-" (Str8 str (+ 1 (int/ k each))))))
    (def instrument
      (fn (_ k)
        (Str8 append "(instrument " (name-of k) " (wave " wname "-" (rows-two (+ 1 (int% k each))) ") (release 0) (gain " (Str8 str gain) "))")))
    (def rate (rows-tick-rate tempo))
    (list
      (score-song name (Str8 append "(tick-rate " (Str8 str (first rate)) " " (Str8 str (rest rate)) ") (ticks " (Str8 str speed) ")\n  (limit 90 120)")
        (List map (fn (_ c) (instrument (first c))) columns)
        (List map (fn (_ c) (list (name-of (first c)) #f (List ref 1 c))) columns)
        (rest played))
      waves)))

; The table's notes, its period of note J above C-0 on a sample of
; C2SPD, and period P's pitch in cents above C-0 on one: an XM's Amiga
; periods are these at 8363.  The effects of a volume slide: an IT's D
; is an S3M's.
(def s3m-notes %s3-notes)
(def s3m-period %s3-period)
(def s3m-pc %s3-pc)
(def s3m-fade %s3-fade)

(provide tracker/s3m s3m-module? s3m-song s3m-notes s3m-period s3m-pc s3m-fade)
