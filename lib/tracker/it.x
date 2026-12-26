; # x-tracker -- a music tracker on x-lang
;
; ## tracker/it.x -- an Impulse Tracker module read into a song
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A module's layout is Impulse Tracker's ITTECH.TXT's
; (https://raw.githubusercontent.com/lclevy/unmo3/master/spec/it.txt),
; its numbers low byte first and its offsets in bytes from the file's
; start:
;
;   0     "IMPM"; 20h the orders, 22h the instruments, 24h the samples
;         and 26h the patterns, a count each; 2Ah the version it is
;         compatible with (Cmwt), from 200h the new instruments
;   2Ch   flags: 4 instruments, else samples alone; 8 linear slides,
;         else the Amiga's; 16 the old effects; 32 G's memory E's and F's
;   32h   the speed, 33h the tempo; 40h each of 64 channels' pan (0 to
;         64, 100 surround, from 128 a channel not played) and 80h its
;         volume (0 to 64)
;   C0h   the orders, a pattern each: 254 skipped, 255 the end; then a
;         long offset for each instrument, sample and pattern
;
; An instrument: at 11h its new note action (0 cut, 1 continue, 2 note
; off, 3 note fade), 12h what a note duplicates (DCT) and 13h what
; becomes of it (DCA), 14h its fadeout (a word, of a count of 1024), 18h
; its global volume (0 to 128) and 19h its pan (128 none); at 40h the
; note and sample each of 120 notes plays; at 130h its volume envelope:
; its flags (1 on, 2 a loop, 4 a sustain loop), its points' number, the
; loop's first and last and the sustain loop's, then 25 points of a
; value (0 to 64) and a tick (a word).  One older than 200h has its
; flags and loops at 11h, its fadeout of a count of 512 at 18h, its new
; note action at 1Ah, a duplicate check at 1Bh, a note's, and its points
; at 1F8h, a tick and a value each, to a tick of 255.
;
; A sample: at 11h its global volume (0 to 64), 12h its flags (1 a
; sample, 2 16-bit, 4 stereo, 8 compressed, 16 a loop, 32 a sustain
; loop, 64 and 128 each ping-pong), 13h its volume, 2Eh how it is kept
; (1 signed, 2 the high byte first, 4 a delta each), 2Fh its pan (128
; on), then its length, loop, C5Speed, the rate C-5 plays, its sustain
; loop and its data's offset, longs, its loops' ends the frame after.
;
; A pattern: its data's length and rows (words), 4 bytes, then the
; rows.  A byte of 0 ends a row; else the channel is it less 1, its low
; six bits, and with 128 a mask follows, else the channel's last.  A
; mask's 1, 2, 4 and 8 read a note, an instrument, a volume and a
; command with its value; 16, 32, 64 and 128 take the channel's last
; of each.  A note is 0 (C-0) to 119, 254 a cut, 255 a note off and
; one between a note fade.
;
; A compressed sample is OpenMPT's Development: Formats/IT's
; (https://wiki.openmpt.org/Development:_Formats/IT, Compressed
; Samples): blocks of 32768 bytes of frames, each a word of its length
; and then its bits, the lowest first; a value of the width read the
; change from the frame before, or a change of the width, which starts
; at 9 (17 for 16-bit).  Of 1 to 6 bits the value 1 below the top bit
; is a change, the next 3 (4) bits and 1 the width, one more from the
; width before; to 8 (16) a value of the eight (sixteen) over its
; border is the new width so; of 9 (17) one with its top bit set is
; its low byte and 1.  The page leaves out the test of 1 to 6 bits'.
; With "delta" in how it is kept (Impulse Tracker 2.15's) each block's
; frames are a change each once more.  Of a stereo sample the first
; channel is read.
;
; A note is played at C5SPEED x 2 ^ ((NOTE - 60) / 12) hertz, and a
; sample is a WAV file beside the song file, NAME-NN.wav, at its
; C5Speed: C-5 is the tracker's C4.  The linear slides' period is 7680
; - 64 x NOTE, a slide's 1/64 of a semitone ("Final frequency =
; Original frequency * 2^(SlideValue/768)"); the Amiga's Scream
; Tracker 3's (tracker/s3m) on the sample's C5Speed.  A note below C-1
; plays at C-1.
;
; With instruments an instrument here is a sample one plays, a channel
; each as a MOD's are.  Its volume envelope is the tracker's (env), a
; tick a tick at the song's first tempo, to its sustain loop's end, or
; its loop's, or its last point, where an envelope with neither fades
; over its fadeout.  A note off lets go one with a sustain loop or
; none: it fades over its release, the fadeout's ticks, 1024 over the
; fadeout, or to the envelope's next point of 0 or its end if sooner;
; one that neither falls nor fades holds.  Its new note action is
; tracker/rows', a past note ringing on in a column of its own; a note
; off that leaves the note sounding makes 2 a 1, a fadeout of none 3.
; Without instruments a sample is an instrument, a note off and a cut
; let go and a new note cuts the old.
;
; An instrument's gain is a channel's share at its sample's, its
; instrument's and its channel's volumes; its pan its sample's, or its
; instrument's, or its channel's.
;
; The effects are OpenMPT's Effect Reference's
; (https://wiki.openmpt.org/Manual:_Effect_Reference), and as
; ITTECH.TXT's "Notes about effects" gives them:
;
;   A      the speed (/k)
;   B, C   a jump to an order and a break to a row, in hex
;   D      a volume slide, as tracker/s3m's; K and L with H's and G's
;   E, F   the period up and down 4 x the value a tick but a row's first;
;          from E0h once, by 4 x the low nibble (EFx, FFx) or by it (EEx,
;          FEx); the volume column's 105 to 124 as 4 x E and F
;   G      the note sounding slid 4 x the value a tick toward the note;
;          the volume column's 193 to 202 by its "SlideTable"
;   H, U   a vibrato, its speed and depth: half tracker/s3m's, "two
;          times finer", or as its under the old effects; the volume
;          column's 203 to 212 H's depth
;   J      an arpeggio (/a)
;   Q      struck again every low-nibble ticks (/r)
;   SC, SD a cut and a delay at a tick, 0 as 1 (/c, /d), a note delayed
;          to the speed or past it never struck; SE the row held (/h)
;   S7x    0 to 2 the channel's past notes cut, let go or faded, 3 to 6
;          the sounding note's new note action
;   T      from 20h the tempo (/m)
;   0-64   the volume column a volume; 65 to 104 its slides
;
; A value of 0 is the one before for D, K and L, E and F (and G with
; the flag), G, H and U, J and Q; the volume column's slides keep one.
;
; Not read: the pan envelope and pitch envelope, the instrument's
; pitch-pan and random variations, the sample's vibrato; the pan (P, X,
; S8, the volume column's 128 to 192); the channel volume (M, N), the
; global volume past the instruments' (V, W) and the mix's; tremolo (R)
; and tremor (I), whose swing the tracker's /t does not have;
; panbrello (Y); the sample offset (O, SA); the pattern loop (SB) and
; fine delay (S6); the tempo slides (T0x, T1x); a retrigger's volume
; change; S1 to S5, S77 to S7C, S9 and SF; and MIDI (Z).
;
; The walk of the rows into columns is tracker/rows'.

(module tracker/it)

(import x/type/vector)
(import x/sys/gc)
(import x/core/doors int/ int% int& int>> int<< ptr-set! str->ptr str-make str-byte-ref char->int)
(import tracker/score score-song)
(import tracker/sample sample-write!)
(import tracker/s3m s3m-period s3m-pc s3m-fade)
(import tracker/rows
  rows-speed rows-tempo rows-hold rows-arp rows-slide rows-slide-once rows-toward rows-vibrato
  rows-fade rows-fade-once rows-retrigger rows-cut rows-delay rows-voice rows-past rows-nna
  rows-cell rows-two rows-tick-rate rows-wave-name rows-played rows-starts rows-columns)

(def %it-fail (fn (_ what) (Err raise (lit value) (Str8 append "x-tracker: " what) ())))

(def %it-byte (fn (_ buf i) (char->int (str-byte-ref buf i))))
(def %it-u16 (fn (_ buf i) (+ (%it-byte buf i) (* 256 (%it-byte buf (+ i 1))))))
(def %it-u32 (fn (_ buf i) (+ (%it-u16 buf i) (* 65536 (%it-u16 buf (+ i 2))))))
(def %it-min (fn (_ a b) (if (< a b) a b)))
(def %it-max (fn (_ a b) (if (< a b) b a)))

(def %it-tag "IMPM")
(def %it-pan-at 64)
(def %it-volume-at 128)
(def %it-orders-at 192)
(def %it-channels 64)
(def %it-rows 64)
(def %it-skip 254)
(def %it-end 255)
(def %it-cut 254)
(def %it-off 255)
(def %it-keys 120)
(def %it-new-format 512)
(def %it-points 25)
(def %it-old-end 255)
(def %it-instrument-size 554)
(def %it-sample-size 80)
(def %it-pattern-head 8)

; ProTracker's speed and tempo, FireLight's MOD Player Tutorial's, for a
; module that gives none.
(def %it-speed 6)
(def %it-tempo 125)

; The linear slides: C-0's period, a semitone's, the note C5Speed is
; C-5's, the lowest note read, and a pitch effect's unit.
(def %it-top 7680)
(def %it-semitone 64)
(def %it-c5 60)
(def %it-octave 12)
(def %it-lowest 12)
(def %it-fine 4)

; The vibrato's peak and what it is over, tracker/s3m's, and its depth
; in the period's unit: half tracker/s3m's 4, as its under the old
; effects.
(def %it-wave-peak 255)
(def %it-wave-over 128)
(def %it-depth 2)
(def %it-old-depth 4)
(def %it-fine-over 4)

; The fadeout's count, the old instruments', and a tempo's ms a tick over
; it, 2500: 2 x TEMPO / 5 ticks a second.
(def %it-fade-from 1024)
(def %it-old-fade-from 512)
(def %it-tick-ms 2500)

; The volumes' tops: a sample's and a channel's, an instrument's.
(def %it-volume-top 64)
(def %it-global-top 128)

; A pan's middle and its surround.
(def %it-pan-mid 32)
(def %it-surround 100)
(def %it-pan-off 128)

; The volume column's G: "SlideTable DB 1, 4, 8, 16, 32, 64, 96, 128, 255".
(def %it-slide-table (Vector from-list (list 1 4 8 16 32 64 96 128 255)))

; A compressed block's frames, 8-bit and 16-bit.
(def %it-block-8 32768)
(def %it-block-16 16384)

; Whether REGION's bytes are an Impulse Tracker module.
(def it-module?
  (fn (_ region)
    (def buf (first region))
    (def at (List ref 1 region))
    (if (< (List ref 2 region) %it-orders-at) #f
      (List all? (fn (_ k) (= (%it-byte buf (+ at k)) (char->int (str-byte-ref %it-tag k)))) (List range 0 4)))))

; TICKS ticks at TEMPO as ms, to the nearest.
(def %it-ms (fn (_ ticks tempo) (int/ (+ (* ticks %it-tick-ms) (int/ tempo 2)) tempo)))

; The ticks a FADEOUT takes from COUNT, -1 for one of 0, which never ends.
(def %it-fade-ticks (fn (_ fadeout count) (if (< 0 fadeout) (int/ (+ count (- fadeout 1)) fadeout) -1)))

; The lesser of A and B that is no -1, -1 where both are.
(def %it-sooner (fn (_ a b) (match ((< a 0) b) ((< b 0) a) (#t (%it-min a b)))))

; --- samples -------------------------------------------------------------------

; A sample of no frames.
(def %it-no-sample (list 0 0 0 0 0 #f 0 #f -1 0 #t #f #f #f))

; The samples whose headers are at POINTERS, the file's bytes from AT to
; END: (FRAMES RATE VOLUME LOOP-START LOOP-END WIDE DATA PING PAN GLOBAL
; SIGNED PACKED DELTA BIG) each, FRAMES 0 for none, PAN -1 for none.
(def %it-samples
  (fn (_ buf at end pointers)
    (List map
      (fn (_ pointer)
        (def h (+ at pointer))
        (if (if (< pointer 1) #t (< end (+ h %it-sample-size))) %it-no-sample
          ((fn (_ flags kept dfp length rate data)
             (def wide (= 2 (int& flags 2)))
             (def packed (= 8 (int& flags 8)))
             (def w (if wide 2 1))
             (def fits (%it-max 0 (int/ (- end data) w)))
             (def frames (if (if (= 1 (int& flags 1)) (if (< 0 rate) (< data end) #f) #f) (if packed length (%it-min length fits)) 0))
             (def loop
               (fn (_ on from to)
                 ((fn (_ a b) (if (if on (if (< a b) (not (< frames b)) #f) #f) (pair a b) ()))
                  (%it-u32 buf (+ h from)) (%it-u32 buf (+ h to)))))
             (def held (loop (= 32 (int& flags 32)) 64 68))
             (def looped (if (null? held) (loop (= 16 (int& flags 16)) 52 56) held))
             (list frames rate (%it-min %it-volume-top (%it-byte buf (+ h 19)))
                   (if (null? looped) 0 (first looped)) (if (null? looped) 0 (rest looped)) wide data
                   (if (null? looped) #f (if (null? held) (= 64 (int& flags 64)) (= 128 (int& flags 128))))
                   (if (= 128 (int& dfp 128)) (%it-min %it-volume-top (int& dfp 127)) -1)
                   (%it-min %it-volume-top (%it-byte buf (+ h 17)))
                   (if packed #t (= 1 (int& kept 1))) packed (= 4 (int& kept 4)) (= 2 (int& kept 2))))
           (%it-byte buf (+ h 18)) (%it-byte buf (+ h 46)) (%it-byte buf (+ h 47))
           (%it-u32 buf (+ h 48)) (%it-u32 buf (+ h 60)) (+ at (%it-u32 buf (+ h 72))))))
      pointers)))

; The COUNT frames of the compressed block whose bits are from O to STOP,
; DEPTH 8 or 16, written from frame K by (PUT! FRAME WORD), each a
; change once, TWICE twice.
(def %it-block
  (fn (_ buf o stop k count depth twice put!)
    (def byte (fn (_ i) (if (< i stop) (%it-byte buf i) 0)))
    ; N bits from bit POS, the lowest first; 24 bits hold 17 from any bit.
    (def bits
      (fn (_ pos n)
        (def i (int>> pos 3))
        (int& (int>> (+ (byte i) (+ (int<< (byte (+ i 1)) 8) (int<< (byte (+ i 2)) 16))) (int& pos 7))
              (- (int<< 1 n) 1))))
    (def top (- (int<< 1 depth) 1))
    (def wider (if (= depth 16) 4 3))
    ; V of W bits as a signed number.
    (def signed (fn (_ v w) ((fn (_ x) (if (< x (int<< 1 (- w 1))) x (- x (int<< 1 w)))) (int& v (- (int<< 1 w) 1)))))
    ; The width of W's change to the number N, one more from W.
    (def to (fn (_ n w) (if (< n w) n (+ n 1))))
    ((fn (self i pos width once more)
       (when (< i count)
         (def v (bits pos width))
         (def next (+ pos width))
         (def change
           (match ((< width 7) (if (= v (int<< 1 (- width 1))) (to (+ 1 (bits next wider)) width) 0))
                  ((< width (+ depth 1))
                    ((fn (_ border) (if (if (< border v) (not (< (+ border depth) v)) #f) (to (- v border) width) 0))
                     (int& (- (int>> top (- (+ depth 1) width)) (int/ depth 2)) top)))
                  (#t (if (= 0 (int& v (int<< 1 depth))) 0 (+ 1 (int& v 255))))))
         (if (< 0 change)
           (self i (+ next (if (< width 7) wider 0)) change once more)
           ((fn (_ a)
              ((fn (_ b)
                 (put! (+ k i) (if (= depth 16) b (int<< b 8)))
                 (self (+ i 1) next width a b))
               (if twice (int& (+ more a) top) a)))
            (int& (+ once (signed v (%it-min width depth))) top)))))
     0 (int<< o 3) (+ depth 1) 0 0)))

; Sample H's frames as 16-bit words, the high byte last, the file's
; bytes to END: a ping-pong's loop written out backwards after it.
(def %it-pcm
  (fn (_ buf h end)
    (def n (first h))
    (def wide (List ref 5 h))
    (def from (List ref 6 h))
    (def ping (List ref 7 h))
    (def start (List ref 3 h))
    (def stop (List ref 4 h))
    (def unfold (if ping (< 1 (- stop start)) #f))
    (def frames (if unfold (- (* 2 stop) (+ start 2)) n))
    (def s (str-make (* 2 (%it-max frames n))))
    (def p (str->ptr s))
    (def put! (fn (_ k x) (ptr-set! p (* 2 k) (int& x 255) 1) (ptr-set! p (+ (* 2 k) 1) (int& (int>> x 8) 255) 1)))
    (def signed (List ref 10 h))
    (def delta (List ref 12 h))
    (def big (List ref 13 h))
    (def made
      (if (List ref 11 h)
        ((fn (self k o)
           (if (if (< k n) (< (+ o 2) end) #f)
             (do (Heap collect)
                 ((fn (_ size count)
                    (%it-block buf (+ o 2) (%it-min end (+ o (+ 2 size))) k count (if wide 16 8) delta put!)
                    (self (+ k count) (+ o (+ 2 size))))
                  (%it-u16 buf o) (%it-min (if wide %it-block-16 %it-block-8) (- n k))))
             k))
         0 from)
        ((fn (self k old)
           (if (< k n)
             (do (when (= 0 (int% k 65536)) (Heap collect))
                 ((fn (_ raw)
                    ((fn (_ x) (put! k x) (self (+ k 1) x))
                     (int& (+ (if delta old 0) (if signed raw (+ raw 32768))) 65535)))
                  (if wide
                    (if big (+ (* 256 (%it-byte buf (+ from (* 2 k)))) (%it-byte buf (+ from (+ (* 2 k) 1)))) (%it-u16 buf (+ from (* 2 k))))
                    (* 256 (%it-byte buf (+ from k))))))
             k))
         0 0)))
    (List for-each (fn (_ k) (put! k 0)) (List range made n))
    (when unfold
      (List for-each
        (fn (_ k)
          (def back (* 2 (- (- (* 2 stop) 2) k)))
          (ptr-set! p (* 2 k) (char->int (str-byte-ref s back)) 1)
          (ptr-set! p (+ (* 2 k) 1) (char->int (str-byte-ref s (+ back 1))) 1))
        (List range stop frames)))
    (pair s frames)))

; --- instruments ---------------------------------------------------------------

; The keyboard of an instrument of none: each note itself, of no sample.
(def %it-no-keys (Vector from-list (List map (fn (_ j) (pair j 0)) (List range 0 %it-keys))))

; An instrument of no samples: (KEYS NNA DCT DCA FADE ENVELOPE GLOBAL PAN).
(def %it-no-instrument (list %it-no-keys 0 0 0 -1 (list () 0 0 0 0 0) %it-global-top -1))

; The instrument at Q, the file's bytes to END, of a module compatible
; with CMWT: (KEYS NNA DCT DCA FADE ENVELOPE GLOBAL PAN), KEYS a vector
; of the (NOTE . SAMPLE) each note plays, FADE its fadeout's ticks (-1
; never), ENVELOPE (POINTS FLAGS LOOP-START LOOP-END SUSTAIN-START
; SUSTAIN-END) with POINTS ((TICK VALUE) ...), PAN -1 for none.
(def %it-instrument
  (fn (_ buf q end cmwt)
    (if (< end (+ q %it-instrument-size)) %it-no-instrument
      (do
        (def b (fn (_ i) (%it-byte buf (+ q i))))
        (def keys (Vector from-list (List map (fn (_ j) (pair (b (+ 64 (* 2 j))) (b (+ 65 (* 2 j))))) (List range 0 %it-keys))))
        (if (< cmwt %it-new-format)
          (list keys (b 26) (if (= 1 (b 27)) 1 0) 0 (%it-fade-ticks (%it-u16 buf (+ q 24)) %it-old-fade-from)
                (list ((fn (self k acc)
                         (if (if (< k %it-points) (not (= (b (+ 504 (* 2 k))) %it-old-end)) #f)
                           (self (+ k 1) (pair (list (b (+ 504 (* 2 k))) (%it-min %it-volume-top (b (+ 505 (* 2 k))))) acc))
                           (List reverse acc)))
                       0 ())
                      (b 17) (b 18) (b 19) (b 20) (b 21))
                %it-global-top -1)
          (list keys (b 17) (b 18) (b 19) (%it-fade-ticks (%it-u16 buf (+ q 20)) %it-fade-from)
                (list (List map (fn (_ k) (list (%it-u16 buf (+ q (+ 311 (* 3 k)))) (%it-min %it-volume-top (b (+ 310 (* 3 k))))))
                        (List range 0 (%it-min %it-points (b 305))))
                      (b 304) (b 306) (b 307) (b 308) (b 309))
                (%it-min %it-global-top (b 24))
                (if (< (b 25) %it-pan-off) (%it-min %it-volume-top (b 25)) -1)))))))

; Instrument INS's volume as the tracker's at TEMPO: (ENV RELEASE OFF
; FADE RINGS), ENV ((MS PCT) ...), RELEASE the ticks a note let go fades
; over, OFF those a note off's, -1 where it leaves the note sounding,
; FADE the fadeout's (-1 never), and RINGS the ticks a note never let go
; sounds, -1 for ever.
(def %it-shape
  (fn (_ ins tempo)
    (def e (List ref 5 ins))
    (def pts (first e))
    (def flags (List ref 1 e))
    (def n (List length pts))
    (def fade (List ref 4 ins))
    (def made
      (if (if (= 1 (int& flags 1)) (< 0 n) #f)
        (do
          (def at (fn (_ k) (List ref (%it-min k (- n 1)) pts)))
          (def loop (= 2 (int& flags 2)))
          (def sus (= 4 (int& flags 4)))
          (def last (at (- n 1)))
          (def held (match (sus (%it-min (List ref 5 e) (- n 1))) (loop (%it-min (List ref 3 e) (- n 1))) (#t (- n 1))))
          (def from (first (at held)))
          (def zero (List find (fn (_ p) (if (< from (first p)) (= 0 (List ref 1 p)) #f)) pts))
          (def run (- (first last) from))
          (match (sus
                   (list (List take (+ 1 held) pts)
                     (match (loop fade)
                            ((not (null? zero)) (%it-sooner (- (first zero) from) (if (< fade 0) -1 (+ run fade))))
                            ((= 0 (List ref 1 last)) run)
                            ((< -1 fade) (+ run fade))
                            (#t -1))
                     -1))
                 (loop (list (List take (+ 1 held) pts) fade -1))
                 (#t (list (List append pts (if (if (< -1 fade) (< 0 (List ref 1 last)) #f) (list (list (+ (first last) fade) 0)) ()))
                       -1
                       (match ((= 0 (List ref 1 last)) (first last)) ((< -1 fade) (+ (first last) fade)) (#t -1))))))
        (list () fade -1)))
    (def off (List ref 1 made))
    (list (List map (fn (_ p) (list (%it-ms (first p) tempo) (int/ (+ (* 100 (List ref 1 p)) 32) 64))) (first made))
          (if (< -1 off) off (if (< -1 fade) fade 0))
          off fade (List ref 2 made))))

; The ticks sample H sounds for at NOTE and TEMPO, -1 for ever, a loop's.
(def %it-rings
  (fn (_ h note tempo)
    (import x/num/float float-of)
    (if (if (< 0 (List ref 4 h)) #t (< (List ref 1 h) 1)) -1
      (Float ->int
        (Float ceil
          (Float /
            (* (float-of (* 2 (* tempo (first h))))
               (Float pow (float-of 2) (Float / (float-of (- %it-c5 note)) (float-of %it-octave))))
            (float-of (* 5 (List ref 1 h)))))))))

; --- patterns ------------------------------------------------------------------

; A channel's note that says nothing: (NOTE INSTRUMENT VOLUME COMMAND VALUE).
(def %it-empty (list -1 0 -1 0 0))

; The last of the pattern's data at O, the file's bytes to END.
(def %it-stop (fn (_ buf o end) (if (< (+ o %it-pattern-head) end) (%it-min end (+ o (+ %it-pattern-head (%it-u16 buf o)))) end)))

; The channels the pattern at O names, the highest's and 1.
(def %it-named
  (fn (_ buf o end)
    (def stop (%it-stop buf o end))
    (def byte (fn (_ i) (if (< i stop) (%it-byte buf i) 0)))
    (def masks (Vector make %it-channels 0))
    ((fn (self p most)
       (if (< p stop)
         ((fn (_ b)
            (if (= b 0) (self (+ p 1) most)
              ((fn (_ c fresh)
                 (def m (if fresh (byte (+ p 1)) (Vector ref c masks)))
                 (Vector set! c m masks)
                 (self (+ (+ p (if fresh 2 1)) (+ (int& m 1) (+ (int>> (int& m 2) 1) (+ (int>> (int& m 4) 2) (int>> (int& m 8) 2)))))
                   (%it-max most (+ c 1))))
               (int& (- b 1) 63) (= 128 (int& b 128)))))
          (byte p))
         most))
     (+ o %it-pattern-head) 0)))

; The ROWS rows of the pattern at O, the file's bytes to END, a vector,
; each row a list of its CHANNELS channels' notes.
(def %it-pattern
  (fn (_ buf o rows channels end)
    (def out (Vector make rows ()))
    (def stop (%it-stop buf o end))
    (def byte (fn (_ i) (if (< i stop) (%it-byte buf i) 0)))
    (def masks (Vector make %it-channels 0))
    (def last (Vector make %it-channels %it-empty))
    ((fn (self r p)
       (when (< r rows)
         (def row (Vector make channels %it-empty))
         (def next
           ((fn (walk p)
              (def b (byte p))
              (if (= b 0) (+ p 1)
                ((fn (_ c fresh)
                   (def m (if fresh (byte (+ p 1)) (Vector ref c masks)))
                   (Vector set! c m masks)
                   (def was (Vector ref c last))
                   (def has (fn (_ bit) (= bit (int& m bit))))
                   (def p1 (+ p (if fresh 2 1)))
                   (def p2 (+ p1 (if (has 1) 1 0)))
                   (def p3 (+ p2 (if (has 2) 1 0)))
                   (def p4 (+ p3 (if (has 4) 1 0)))
                   (def read (list (if (has 1) (byte p1) (first was)) (if (has 2) (byte p2) (List ref 1 was))
                                   (if (has 4) (byte p3) (List ref 2 was)) (if (has 8) (byte p4) (List ref 3 was))
                                   (if (has 8) (byte (+ p4 1)) (List ref 4 was))))
                   (Vector set! c read last)
                   (when (< c channels)
                     (Vector set! c
                       (list (if (if (has 1) #t (has 16)) (first read) -1) (if (if (has 2) #t (has 32)) (List ref 1 read) 0)
                             (if (if (has 4) #t (has 64)) (List ref 2 read) -1) (if (if (has 8) #t (has 128)) (List ref 3 read) 0)
                             (if (if (has 8) #t (has 128)) (List ref 4 read) 0))
                       row))
                   (walk (+ p4 (if (has 8) 2 0))))
                 (int& (- b 1) 63) (= 128 (int& b 128)))))
            p))
         (Vector set! r (Vector ->list row) out)
         (self (+ r 1) next)))
     0 (+ o %it-pattern-head))
    out))

; The first of NOTES with COMMAND, or nil.
(def %it-with (fn (_ notes command) (List find (fn (_ n) (= (List ref 3 n) command)) notes)))

; --- cells ---------------------------------------------------------------------

; The places in a channel's memory: D's, E's and F's, G's, H's, J's, Q's
; and the volume column's slides'.
(def %it-m-d 0)
(def %it-m-ef 1)
(def %it-m-g 2)
(def %it-m-h 3)
(def %it-m-j 4)
(def %it-m-q 5)
(def %it-m-vc 6)
(def %it-memory 7)

; An effect's new note action 2 or 3 on SHAPE: 1 where its note off or
; fadeout leaves the note sounding.
(def %it-nna
  (fn (_ a shape)
    (match ((= a 2) (if (< -1 (List ref 2 shape)) 2 1))
           ((= a 3) (if (< -1 (List ref 3 shape)) 3 1))
           (#t a))))

; ROWS, each its CHANNELS channels' notes, as rows of cells.  M is the
; module: (INSTRUMENTS SHAPES SAMPLES VOICES INDEX SPEED TEMPO LINEAR
; LINK OLD OFF), INSTRUMENTS nil without, VOICES each (INSTRUMENT .
; SAMPLE), INDEX a vector of the voice from 1 each is, at INSTRUMENT x
; (the samples + 1) + SAMPLE, and OFF a vector of the channels not
; played.
(def %it-cells
  (fn (_ rows channels m)
    (def instruments (first m))
    (def shapes (List ref 1 m))
    (def smps (List ref 2 m))
    (def voices (List ref 3 m))
    (def index (List ref 4 m))
    (def tempo (List ref 6 m))
    (def linear (List ref 7 m))
    (def link (List ref 8 m))
    (def deep (if (List ref 9 m) %it-old-depth %it-depth))
    (def off (List ref 10 m))
    (def with (not (null? instruments)))
    (def count (if with (List length instruments) (List length smps)))
    (def nsmp (List length smps))
    (def cur (Vector make channels 0))
    (def on (Vector make channels (pair 0 ())))
    (def mems (Vector make channels ()))
    (List for-each (fn (_ c) (Vector set! c (Vector make %it-memory 0) mems)) (List range 0 channels))
    (def ticks (Vector make 1 (List ref 5 m)))
    (def done (Vector make 1 0))
    (def volume-of (fn (_ v) (List ref 2 (List ref (- (rest (List ref (- v 1) voices)) 1) smps))))
    (List map
      (fn (_ notes)
        (when (= 0 (int% (Vector ref 0 done) %it-rows)) (Heap collect))
        (Vector set! 0 (+ 1 (Vector ref 0 done)) done)
        (List for-each (fn (_ n) (when (if (= (List ref 3 n) 1) (< 0 (List ref 4 n)) #f) (Vector set! 0 (List ref 4 n) ticks))) notes)
        (def speed (Vector ref 0 ticks))
        (List map
          (fn (_ c)
            (def n ((fn (_ n) (if (Vector ref c off) (list -1 0 -1 (List ref 3 n) (List ref 4 n)) n)) (List ref c notes)))
            (def key (first n))
            (def ins (List ref 1 n))
            (def vc (List ref 2 n))
            (def e (List ref 3 n))
            (def v (List ref 4 n))
            (def mem (Vector ref c mems))
            (def mm (fn (_ k) (Vector ref k mem)))
            (def keep! (fn (_ k x) (when (< 0 x) (Vector set! k x mem))))
            (def keep-ef! (fn (_ x) (keep! %it-m-ef x) (when link (keep! %it-m-g x))))
            (def keep-g! (fn (_ x) (keep! %it-m-g x) (when link (keep! %it-m-ef x))))
            (def vx (fn (_ from) (int% (- vc from) 10)))
            (when (if (= e 4) #t (if (= e 11) #t (= e 12))) (keep! %it-m-d v))
            (when (if (= e 5) #t (= e 6)) (keep-ef! v))
            (when (= e 7) (keep-g! v))
            (when (if (= e 8) #t (= e 21)) (keep! %it-m-h v))
            (when (= e 10) (keep! %it-m-j v))
            (when (= e 17) (keep! %it-m-q v))
            (when (if (< 64 vc) (< vc 105) #f) (keep! %it-m-vc (vx 65)))
            (when (if (< 104 vc) (< vc 125) #f) (keep-ef! (* %it-fine (vx 105))))
            (when (if (< 193 vc) (< vc 203) #f) (keep-g! (Vector ref (- vc 194) %it-slide-table)))
            (when (if (< 203 vc) (< vc 213) #f) (Vector set! %it-m-h (+ (* 16 (int>> (mm %it-m-h) 4)) (- vc 203)) mem))
            (when (if (< 0 ins) (not (< count ins)) #f) (Vector set! c ins cur))
            (def i (Vector ref c cur))
            (def mapped
              (if (if (< 0 i) (if (< -1 key) (< key %it-keys) #f) #f)
                (if with (Vector ref key (first (List ref (- i 1) instruments))) (pair key i))
                ()))
            (def s (if (null? mapped) 0 (rest mapped)))
            (def voice (if (if (< 0 s) (not (< nsmp s)) #f) (Vector ref (+ (* (if with i 0) (+ nsmp 1)) s) index) 0))
            (def h (if (< 0 voice) (List ref (- s 1) smps) ()))
            (def heard (if (null? h) #f (< 0 (first h))))
            (def shape (if (if with heard #f) (List ref (- i 1) shapes) ()))
            (def sounding (rest (Vector ref c on)))
            (def hi (int>> v 4))
            (def lo (int& v 15))
            (def sub (if (= e 19) hi -1))
            (def late (if (= sub 13) (not (< (%it-max lo 1) speed)) #f))
            (def note (if (null? mapped) 0 (%it-max %it-lowest (first mapped))))
            (def period
              (if (if late #t (not heard)) 0
                (if linear (- %it-top (* %it-semitone note)) (s3m-period (- note %it-lowest) (List ref 1 h)))))
            (def op (fn (_ on kind arg) (if on (list (pair kind arg)) ())))
            (def ef (mm %it-m-ef))
            (def hv (mm %it-m-h))
            (def vib (* deep (int/ (* (int& hv 15) %it-wave-peak) %it-wave-over)))
            (def lets (fn (_ f) (if (null? sounding) #t (< -1 (List ref f sounding)))))
            (def nna-on (if (null? shape) sounding shape))
            (def cell
              (rows-cell period (if (< 0 period) (if (< 0 ins) voice (- 0 voice)) (if (< 0 ins) (first (Vector ref c on)) 0))
                (match (late -1)
                       ((if (< -1 vc) (< vc 65) #f) vc)
                       ((if (< 0 ins) (if (< key 0) (< 0 (first (Vector ref c on))) #f) #f) (volume-of (first (Vector ref c on))))
                       (#t -1))
                (List append
                  (op (if (= e 1) (< 0 v) #f) rows-speed v)
                  (op (if (= e 20) (< 31 v) #f) rows-tempo v)
                  (op (if (= sub 14) (< 0 lo) #f) rows-hold lo)
                  (op (if (= e 10) (< 0 (mm %it-m-j)) #f) rows-arp (pair (int>> (mm %it-m-j) 4) (int& (mm %it-m-j) 15)))
                  (op (if (= e 5) (< ef 224) #f) rows-slide (* %it-fine ef))
                  (op (if (= e 6) (< ef 224) #f) rows-slide (- 0 (* %it-fine ef)))
                  (op (if (= e 5) (= (int>> ef 4) 15) #f) rows-slide-once (* %it-fine (int& ef 15)))
                  (op (if (= e 6) (= (int>> ef 4) 15) #f) rows-slide-once (- 0 (* %it-fine (int& ef 15))))
                  (op (if (= e 5) (= (int>> ef 4) 14) #f) rows-slide-once (int& ef 15))
                  (op (if (= e 6) (= (int>> ef 4) 14) #f) rows-slide-once (- 0 (int& ef 15)))
                  (op (if (< 104 vc) (< vc 115) #f) rows-slide (* %it-fine ef))
                  (op (if (< 114 vc) (< vc 125) #f) rows-slide (- 0 (* %it-fine ef)))
                  (op (if (= e 7) #t (if (= e 12) #t (if (< 192 vc) (< vc 203) #f))) rows-toward (* %it-fine (mm %it-m-g)))
                  (op (if (= e 8) #t (if (= e 11) #t (if (< 202 vc) (< vc 213) #f))) rows-vibrato (pair (int>> hv 4) vib))
                  (op (= e 21) rows-vibrato (pair (int>> hv 4) (int/ vib %it-fine-over)))
                  (if (= e 4) (s3m-fade (mm %it-m-d) #t #f) ())
                  (if (if (= e 11) #t (= e 12)) (s3m-fade (mm %it-m-d) #f #f) ())
                  (op (if (< 64 vc) (< vc 75) #f) rows-fade-once (mm %it-m-vc))
                  (op (if (< 74 vc) (< vc 85) #f) rows-fade-once (- 0 (mm %it-m-vc)))
                  (op (if (< 84 vc) (< vc 95) #f) rows-fade (mm %it-m-vc))
                  (op (if (< 94 vc) (< vc 105) #f) rows-fade (- 0 (mm %it-m-vc)))
                  (op (if (= e 17) (< 0 (int& (mm %it-m-q) 15)) #f) rows-retrigger (int& (mm %it-m-q) 15))
                  (op (= key %it-cut) rows-cut 0)
                  (op (if (= key %it-off) (lets 2) #f) rows-cut 0)
                  (op (if (< (- %it-keys 1) key) (if (< key %it-cut) (lets 3) #f) #f) rows-cut 0)
                  (op (if (= sub 12) (< (%it-max lo 1) speed) #f) rows-cut (%it-max lo 1))
                  (op (if (= sub 13) (not late) #f) rows-delay (%it-max lo 1))
                  (op (if (= sub 7) (< lo 3) #f) rows-past lo)
                  (op (if with (if (= sub 7) (if (< 2 lo) (if (< lo 7) (not (null? nna-on)) #f) #f) #f) #f) rows-nna
                    (if (null? nna-on) 0 (%it-nna (- lo 3) nna-on)))
                  (op (if (null? shape) #f (< 0 period)) rows-voice
                    (if (null? shape) ()
                      ((fn (_ ins-at)
                         (list (%it-nna (List ref 1 ins-at) shape) (List ref 2 ins-at) (List ref 3 ins-at) i key s
                               (List ref 1 shape) (%it-sooner (List ref 4 shape) (%it-rings h note tempo))))
                       (List ref (- i 1) instruments)))))))
            (when heard (Vector set! c (pair voice shape) on))
            cell)
          (List range 0 channels)))
      rows)))

; --- the song ------------------------------------------------------------------

; The song NAME the module REGION makes, and its samples, each written
; to DIR as NAME-NN.wav: (SONG WAVES), WAVES (WAVE (SAMPLE-FORM)) each.
; Raises a label 'value for what is no Impulse Tracker module, or one
; of no samples or no notes.
(def it-song
  (fn (_ region name dir)
    (unless (it-module? region) (%it-fail "not an Impulse Tracker module (IMPM)"))
    (def buf (first region))
    (def at (List ref 1 region))
    (def end (+ at (List ref 2 region)))
    (def u16 (fn (_ i) (%it-u16 buf (+ at i))))
    (def byte (fn (_ i) (%it-byte buf (+ at i))))
    (def orders (u16 32))
    (def ninst (u16 34))
    (def nsmp (u16 36))
    (def npat (u16 38))
    (def cmwt (u16 42))
    (def flags (u16 44))
    (def with (= 4 (int& flags 4)))
    (def linear (= 8 (int& flags 8)))
    (def speed ((fn (_ s) (if (= s 0) %it-speed s)) (byte 50)))
    (def tempo ((fn (_ t) (if (= t 0) %it-tempo t)) (byte 51)))
    (def ins-at (+ at (+ %it-orders-at orders)))
    (def smp-at (+ ins-at (* 4 ninst)))
    (def pat-at (+ smp-at (* 4 nsmp)))
    (when (< end (+ pat-at (* 4 npat))) (%it-fail "the module's header runs past its end"))
    (def long-at (fn (_ base k) (%it-u32 buf (+ base (* 4 k)))))
    (def pattern-at (fn (_ p) (if (< p npat) (long-at pat-at p) 0)))
    ; The orders to the end mark, and the places: those not skipped.
    (def listed
      ((fn (self k acc)
         (if (if (< k orders) (not (= (byte (+ %it-orders-at k)) %it-end)) #f)
           (self (+ k 1) (pair (byte (+ %it-orders-at k)) acc))
           (List reverse acc)))
       0 ()))
    (def places (List filter (fn (_ p) (not (= p %it-skip))) listed))
    (def len (List length places))
    (when (= len 0) (%it-fail "the module has no orders"))
    ; The place order K is, the first for one past the last.
    (def place-of
      (fn (_ k)
        (if (< k (List length listed))
          (List length (List filter (fn (_ p) (not (= p %it-skip))) (List take k listed)))
          0)))
    (def channels
      (List fold (fn (_ most p) (if (< 0 (pattern-at p)) (%it-max most (%it-named buf (+ at (pattern-at p)) end)) most))
        0 (List range 0 npat)))
    (when (= channels 0) (%it-fail "the module's patterns name no channels"))
    (def pan-of (fn (_ c) (byte (+ %it-pan-at c))))
    (def off (Vector from-list (List map (fn (_ c) (not (< (pan-of c) %it-pan-off))) (List range 0 channels))))
    (def smps (%it-samples buf at end (List map (fn (_ k) (long-at smp-at k)) (List range 0 nsmp))))
    (when (null? smps) (%it-fail "the module has no samples"))
    (def instruments
      (if with (List map (fn (_ k) ((fn (_ p) (if (< 0 p) (%it-instrument buf (+ at p) end cmwt) %it-no-instrument)) (long-at ins-at k))) (List range 0 ninst)) ()))
    (when (if with (null? instruments) #f) (%it-fail "the module has no instruments"))
    (def shapes (List map (fn (_ ins) (%it-shape ins tempo)) instruments))
    ; Each (INSTRUMENT . SAMPLE) a note plays, in the order the
    ; instruments name them, and the voice from 1 each is.
    (def index (Vector make (* (+ ninst 1) (+ nsmp 1)) 0))
    (def voices
      (List reverse
        (List fold
          (fn (_ acc v)
            ((fn (_ at)
               (if (if (< 0 (rest v)) (if (not (< nsmp (rest v))) (= 0 (Vector ref at index)) #f) #f)
                 (do (Vector set! at (+ 1 (List length acc)) index) (pair v acc))
                 acc))
             (+ (* (first v) (+ nsmp 1)) (rest v))))
          ()
          (if with
            (List flat-map
              (fn (_ k) (List map (fn (_ j) (pair (+ k 1) (rest (Vector ref j (first (List ref k instruments)))))) (List range 0 %it-keys)))
              (List range 0 ninst))
            (List map (fn (_ s) (pair 0 s)) (List range 1 (+ nsmp 1)))))))
    (when (null? voices) (%it-fail "the module's instruments play no samples"))
    (def read (Vector make (+ 1 npat) ()))
    (def rows-of (fn (_ p) ((fn (_ o) (if (if (< 0 o) (< (+ at (+ o %it-pattern-head)) end) #f) ((fn (_ r) (if (= r 0) %it-rows r)) (u16 (+ o 2))) %it-rows)) (pattern-at p))))
    (def pattern
      (fn (_ p)
        (def k (if (< p npat) p npat))
        (when (null? (Vector ref k read))
          (Vector set! k (%it-pattern buf (if (< 0 (pattern-at p)) (+ at (pattern-at p)) end) (rows-of p) channels end) read)
          ; A pattern of 200 rows on 64 channels leaves millions of
          ; objects read, of which it keeps thousands.
          (Heap collect))
        (Vector ref k read)))
    (def row-at
      (fn (_ pos r)
        (def notes (Vector ref r (pattern (List ref pos places))))
        (def jump (%it-with notes 2))
        (def brk (%it-with notes 3))
        (list notes (if (null? jump) -1 (place-of (List ref 4 jump))) (if (null? brk) -1 (List ref 4 brk)))))
    (def played (rows-played row-at len (fn (_ pos) (rows-of (List ref pos places)))))
    (def rows
      (%it-cells (first played) channels
        (list instruments shapes smps voices index speed tempo linear (= 32 (int& flags 32)) (= 16 (int& flags 16)) off)))
    (Heap collect)
    (def sample-of (fn (_ v) (List ref (- (rest (List ref (- v 1) voices)) 1) smps)))
    (def pc
      (if linear
        (fn (_ p s) (- (int/ (* 100 (- %it-top p)) %it-semitone) (* 100 %it-lowest)))
        (fn (_ p s) (s3m-pc p (List ref 1 (sample-of s))))))
    (def columns
      (rows-columns rows (rows-starts (rest played) (List length rows)) channels
        (List map (fn (_ v) ((fn (_ h) (pair (< 0 (first h)) (List ref 2 h))) (List ref (- (rest v) 1) smps))) voices) speed
        (if linear
          (fn (_ p) (%it-max (- %it-top (* %it-semitone (- %it-keys 1))) (%it-min (- %it-top (* %it-semitone %it-lowest)) p)))
          (fn (_ p) (if (< p 1) 1 p)))
        pc
        (fn (_ p s) (int/ (+ (pc p s) 50) 100))
        #t))
    (Heap collect)
    (def wname (rows-wave-name name "it"))
    (def each (List length voices))
    (def stride (* channels each))
    (def voice-of (fn (_ k) (List ref (int% k each) voices)))
    (def channel-of (fn (_ k) (int% (int/ k each) channels)))
    (def layer-of (fn (_ k) (int/ k stride)))
    (def keys (List map first columns))
    (def heard (List fold (fn (_ acc k) ((fn (_ s) (if (List includes? s acc) acc (List append acc (list s)))) (rest (voice-of k)))) () keys))
    (def sounding (List fold (fn (_ acc k) (if (List includes? (channel-of k) acc) acc (pair (channel-of k) acc))) () keys))
    (def wave-of (fn (_ s) (Str8 append wname "-" (rows-two s))))
    (def waves
      (List map
        (fn (_ s)
          (def h (List ref (- s 1) smps))
          (def file (Str8 append (wave-of s) ".wav"))
          (def pcm (%it-pcm buf h end))
          (sample-write! (first pcm) (rest pcm) (List ref 1 h) (Str8 append dir "/" file))
          (Heap collect)
          (def ping (if (List ref 7 h) (< 1 (- (List ref 4 h) (List ref 3 h))) #f))
          (list (wave-of s) (list (List append (list (lit sample) file)
                                  (if (< 0 (List ref 4 h)) (list (List ref 3 h) (if ping (rest pcm) (List ref 4 h))) ())))))
        heard))
    (def name-of
      (fn (_ k)
        (def v (voice-of k))
        (Str8 append (if with (Str8 append "i" (rows-two (first v))) "") "s" (rows-two (rest v)) "-" (Str8 str (+ 1 (channel-of k)))
          (if (< 0 (layer-of k)) (Str8 append "-" (Str8 str (layer-of k))) ""))))
    (def instrument
      (fn (_ k)
        (def v (voice-of k))
        (def h (List ref (- (rest v) 1) smps))
        (def ins (if with (List ref (- (first v) 1) instruments) %it-no-instrument))
        (def shape (if with (List ref (- (first v) 1) shapes) (list () 0 0 -1 -1)))
        (def c (channel-of k))
        (def gain
          ((fn (_ g) (if (< g 1) 1 g))
           (int/ (* 100 (* (List ref 9 h) (* (List ref 6 ins) (byte (+ %it-volume-at c)))))
                 (* %it-volume-top (* %it-global-top (* %it-volume-top (List length sounding)))))))
        (def pan
          ((fn (_ p) (int/ (* 100 (- p %it-pan-mid)) %it-pan-mid))
           (match ((< -1 (List ref 8 h)) (List ref 8 h))
                  ((< -1 (List ref 7 ins)) (List ref 7 ins))
                  ((< %it-volume-top (pan-of c)) %it-pan-mid)
                  (#t (pan-of c)))))
        (def env (first shape))
        (Str8 append "(instrument " (name-of k) " (wave " (wave-of (rest v)) ")"
          (if (null? env) ""
            (Str8 append " (env " (Str8 join " " (List map (fn (_ p) (Str8 append "(" (Str8 str (first p)) " " (Str8 str (List ref 1 p)) ")")) env)) ")"))
          " (release " (Str8 str (%it-ms (List ref 1 shape) tempo)) ") (gain " (Str8 str gain) ")"
          (if (= pan 0) "" (Str8 append " (pan " (Str8 str pan) ")"))
          ")")))
    (def rate (rows-tick-rate tempo))
    (list
      (score-song name (Str8 append "(tick-rate " (Str8 str (first rate)) " " (Str8 str (rest rate)) ") (ticks " (Str8 str speed) ")\n  (limit 90 120)")
        (List map (fn (_ c) (instrument (first c))) columns)
        (List map (fn (_ c) (list (name-of (first c)) #f (List ref 1 c))) columns)
        (rest played))
      waves)))

(provide tracker/it it-module? it-song)
