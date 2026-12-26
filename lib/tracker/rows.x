; # x-tracker -- a music tracker on x-lang
;
; ## tracker/rows.x -- a module's rows walked into a song's columns
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; What every module format's import shares.  A format (tracker/mod,
; tracker/s3m) reads its file's notes and says what each means, a cell:
;
;   (PERIOD SAMPLE VOLUME OP ...)
;
; PERIOD the note's, in the format's own units, 0 for none; SAMPLE from
; 1, 0 for none, below 0 the sample of that number the note plays where
; the module names none; VOLUME 0 to 64, -1 for none; and each OP (KIND . ARG)
; an effect, its memory ("00 is the one before") already the format's:
;
;   rows-speed N         the ticks a row, from this row (/k)
;   rows-tempo N         the tempo, 2 x N / 5 ticks a second (/m)
;   rows-hold N          the row held N rows more (/h)
;   rows-arp (X . Y)     an arpeggio of X and Y semitones (/a)
;   rows-slide D         the period moved D a tick but the row's first
;   rows-slide-once D    the period moved D
;   rows-toward D        the note sounding slid D a tick but the row's
;                        first toward the cell's note, struck no more
;   rows-vibrato (X . D) a vibrato of speed X whose peak moves the
;                        period D (/v)
;   rows-fade D          the volume moved D a tick but the row's first
;   rows-fade-all D      the volume moved D every tick
;   rows-fade-once D     the volume moved D
;   rows-retrigger N     struck again every N ticks (/r)
;   rows-cut N           let go N ticks into the row (/c)
;   rows-delay N         struck N ticks into the row (/d)
;   rows-voice (NNA DCT DCA INSTRUMENT KEY SAMPLE RELEASE RINGS)
;                        what the note struck does to the one before
;   rows-past A          the channel's past notes cut (0) or let go
;   rows-nna A           the sounding note's NNA from this row
;
; The order is played as the module plays it, through its jumps and
; breaks, until a place would play again from a row it played from.
; Each place is a pattern of the rows it played; a note held over its
; end, which the tracker ends there and a module plays on, is struck
; again at the next, at the pitch and volume its slides have brought it
; to.  A channel is an instrument for each sample it plays, a note of
; another sample cutting the one before (/c0).
;
; A note of a rows-voice says what becomes of it when the channel
; strikes the next, its NNA: 0 cut, as above; 1 it rings on, 2 and 3 it
; is let go (/c0) and rings over its release, RELEASE ticks.  A past
; note rings in its own column, a channel's past notes of a sample each
; a column more, until it is cut or its RELEASE has passed, or its
; RINGS ticks from its strike have, -1 for never.  The past notes no
; longer slide or fade with the channel; one that rings on is struck
; again where a place starts, one let go ends there.  DCT says which
; notes the one struck duplicates, 1 of its INSTRUMENT and KEY, 2 of
; its SAMPLE and 3 of its INSTRUMENT, and DCA what becomes of them, the
; sounding one's NNA in place: 0 cut and 1 or 2 let go.
;
; A channel's period and volume move a row at a time, each row's move
; reached by the row's end: its pitch a slide (/s) of the cents between
; the periods, its volume a fade (/f) of the gain it reaches over the
; gain the note has then.
;
; The vibrato is FireLight's MOD Player Tutorial's (Brett Paterson,
; FMODDOC.TXT, updated 16/6/95;
; https://resources.openmpt.org/resources/FMODDOC.txt), and his S3M
; tutorial's the same: a channel steps its speed through the 64 places
; of a wave each tick but a row's first, the wave ProTracker's sine
; table of 32, added to the period then taken from it.  It is a
; triangle here where ProTracker's is a sine.

(module tracker/rows)

(import x/type/vector)
(import x/sys/gc)
(import x/core/doors int/ int% str-byte-ref char->int)
(import tracker/song song-note-name)

(def %rw-fail (fn (_ what) (Err raise (lit value) (Str8 append "x-tracker: " what) ())))

(def rows-speed 1)
(def rows-tempo 2)
(def rows-hold 3)
(def rows-arp 4)
(def rows-slide 5)
(def rows-slide-once 6)
(def rows-toward 7)
(def rows-vibrato 8)
(def rows-fade 9)
(def rows-fade-all 10)
(def rows-fade-once 11)
(def rows-retrigger 12)
(def rows-cut 13)
(def rows-delay 14)
(def rows-voice 15)
(def rows-past 16)
(def rows-nna 17)

; The voice of a note that says none: cut by the next.
(def %rw-no-voice (list 0 0 0 0 0 0 0 -1))

; The cell of PERIOD, SAMPLE and VOLUME with the effects OPS.
(def rows-cell (fn (_ period sample volume ops) (pair period (pair sample (pair volume ops)))))

; CELL's effect KIND's argument, or nil.
(def rows-op
  (fn (_ cell kind)
    ((fn (_ o) (if (null? o) () (rest o)))
     (List find (fn (_ o) (= (first o) kind)) (rest (rest (rest cell)))))))

(def %rw-min (fn (_ a b) (if (< a b) a b)))
(def %rw-gcd (fn (self a b) (if (= b 0) a (self b (int% a b)))))
(def %rw-clamp (fn (_ lo hi x) (if (< x lo) lo (if (< hi x) hi x))))

; N in two digits.
(def rows-two (fn (_ n) (Str8 append (if (< n 10) "0" "") (Str8 str n))))

; TEMPO as ticks a second, (NUM . DEN): 2 x TEMPO / 5.
(def rows-tick-rate
  (fn (_ tempo)
    (def g (%rw-gcd (* 2 tempo) 5))
    (pair (int/ (* 2 tempo) g) (int/ 5 g))))

; NAME as a wave's name: its letters lower-case and its digits, each
; other character a -; OTHERWISE when it has none, and OTHERWISE and a
; - before one that starts with no letter, which is no name.
(def rows-wave-name
  (fn (_ name otherwise)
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
    (def first-byte (if (str=? text "") 0 (char->int (str-byte-ref text 0))))
    (match ((str=? text "") otherwise)
           ((if (< 96 first-byte) (< first-byte 123) #f) text)
           (#t (Str8 append otherwise "-" text)))))

; The rows a module of LEN places plays, from row 0 of place 0, until a
; place would be played again from a row it was played from: (ROWS .
; SIZES), SIZES the rows played at each place in turn.  (ROW-AT PLACE
; ROW) is (NOTES JUMP BREAK), the row's notes, the place it jumps to
; after and the row it breaks to, each -1 for none; (SIZE PLACE) is the
; place's rows.  A break to a row its place has not is to its first.
(def rows-played
  (fn (_ row-at len size)
    (def seen (Vector make len ()))
    (def seen? (fn (_ pos row) (Vector ref row (Vector ref pos seen))))
    ((fn (self pos row0 acc sizes)
       (def row (if (< pos len) (if (< row0 (size pos)) row0 0) 0))
       (when (if (< pos len) (null? (Vector ref pos seen)) #f) (Vector set! pos (Vector make (size pos) #f) seen))
       (if (if (< pos len) (not (seen? pos row)) #f)
         (do (Vector set! row #t (Vector ref pos seen))
             ((fn (walk r acc)
                (def at (row-at pos r))
                (def jump (List ref 1 at))
                (def brk (List ref 2 at))
                (def more (pair (first at) acc))
                (def sized (pair (+ 1 (- r row)) sizes))
                (match ((if (< jump 0) (not (< brk 0)) #t)
                         (self (if (< jump 0) (+ pos 1) jump) (if (< brk 0) 0 brk) more sized))
                       ((< r (- (size pos) 1)) (walk (+ r 1) more))
                       (#t (self (+ pos 1) 0 more sized))))
              row acc))
         (pair (List reverse acc) (List reverse sizes))))
     0 0 () ())))

; The rows SIZES' places start at, a vector of TOTAL rows, #t at each.
(def rows-starts
  (fn (_ sizes total)
    (def starts (Vector make total #f))
    (List fold (fn (_ r n) (when (< r total) (Vector set! r #t starts)) (+ r n)) 0 sizes)
    starts))

; VOLUME, 0 to 64, as a gain in percent, to the nearest.
(def %rw-gain (fn (_ vol) (int/ (+ (* vol 100) 32) 64)))
(def %rw-gain-text (fn (_ vol) (if (= vol 64) "" (Str8 append ":" (Str8 str (%rw-gain vol))))))

; The period after a row of TICKS ticks of cell N's effects from P, TO
; the tone portamento's goal, CLAMP keeping a slid period in the
; format's range.
(def %rw-pitch
  (fn (_ n p to ticks clamp)
    (def slide (rows-op n rows-slide))
    (def glide (rows-op n rows-toward))
    (def once (rows-op n rows-slide-once))
    (match ((not (null? slide)) (clamp (+ p (* slide (- ticks 1)))))
           ((if (null? glide) #f (< 0 to))
             ((fn (_ by) (if (< p to) (%rw-min to (+ p by)) (- p (%rw-min (- p to) by)))) (* glide (- ticks 1))))
           ((not (null? once)) (clamp (+ p once)))
           (#t p))))

; The volume after a row of TICKS ticks of cell N's effects from VOL: its
; own volume, on a row it strikes no note, then its slides.
(def %rw-volume
  (fn (_ n vol ticks struck)
    (def set (List ref 2 n))
    (def fade (rows-op n rows-fade))
    (def all (rows-op n rows-fade-all))
    (def once (rows-op n rows-fade-once))
    (def v0 (if (if struck #f (< -1 set)) set vol))
    (def v1 (if (null? fade) v0 (%rw-clamp 0 64 (+ v0 (* fade (- ticks 1))))))
    (def v2 (if (null? all) v1 (%rw-clamp 0 64 (+ v1 (* all ticks)))))
    (if (null? once) v2 (%rw-clamp 0 64 (+ v2 once)))))

; The places of the vibrato's wave: its table of 32 added, then taken.
(def %rw-wave-places 64)

; The vibrato of speed X whose peak moves the period D, at period P of
; sample S in a row of TICKS ticks, (CENTS CYCLE), nil for none: the
; cents either way its peak moves P, below 0 as the period rises first,
; a cycle every so many ticks, to the nearest.
(def %rw-vibrato
  (fn (_ x d p s ticks pc)
    (def cents (int/ (+ (- (pc (- p d) s) (pc (+ p d) s)) 1) 2))
    (if (if (= x 0) #t (if (< ticks 2) #t (= cents 0))) ()
      ((fn (_ step) (list (- 0 cents) (if (< step 1) 1 step)))
       (int/ (+ (* 2 (* %rw-wave-places ticks)) (* x (- ticks 1))) (* 2 (* x (- ticks 1))))))))

; A /v of CENTS either way every CYCLE ticks; of 0 cents it ends one.
(def %rw-vibrato-text (fn (_ cents cycle) (Str8 append "/v" (Str8 str cents) "," (Str8 str cycle))))

; The time effects of NOTES, a row's cells: /k, /m and /h.
(def %rw-time
  (fn (_ notes)
    (Str8 join ""
      (List map
        (fn (_ n)
          (def speed (rows-op n rows-speed))
          (def tempo (rows-op n rows-tempo))
          (def hold (rows-op n rows-hold))
          (match ((not (null? speed)) (Str8 append "/k" (Str8 str speed)))
                 ((not (null? tempo)) ((fn (_ r) (Str8 append "/m" (Str8 str (first r)) "," (Str8 str (rest r)))) (rows-tick-rate tempo)))
                 ((not (null? hold)) (Str8 append "/h" (Str8 str hold)))
                 (#t "")))
        notes))))

; The columns of ROWS, each its CHANNELS channels' cells: (KEY CELLS)
; each in the order first heard, KEY channel x the samples + the
; sample's index, CELLS a vector of every row's cell text.  SAMPLES are
; (HEARD . VOLUME) each, a sample not HEARD striking no note.  STARTS
; marks the rows a place starts at, where a note held into it is struck
; again at its pitch and volume then.  SPEED is the ticks a row at the
; start.  (CLAMP PERIOD) keeps a slid period in range, (PC PERIOD
; SAMPLE) is a period's pitch in cents and (SEMI PERIOD SAMPLE) the
; semitone of the note nearest it, C0 0.  With KEEP a note that names
; no sample and no volume is struck at its channel's volume, else at
; its sample's.  Raises a label 'value for rows that strike no note.
(def rows-columns
  (fn (_ rows starts channels samples speed0 clamp pc semi keep)
    (def total (List length rows))
    (def each (List length samples))
    ; A key is a layer x STRIDE + a channel's: a channel's past notes of
    ; a sample in the layers past the first.
    (def stride (* channels each))
    (def cols (Vector make 1 (Vector make stride ())))
    (def recs (Vector make 1 (Vector make stride ())))
    (def made (Vector make 1 ()))
    ; BOX's vector, made long enough for index K.
    (def grow!
      (fn (_ box k)
        (def v (Vector ref 0 box))
        (unless (< k (Vector length v))
          (def w (Vector make (* 2 (+ k 1)) ()))
          (List for-each (fn (_ j) (Vector set! j (Vector ref j v) w)) (List range 0 (Vector length v)))
          (Vector set! 0 w box))
        (Vector ref 0 box)))
    (def col
      (fn (_ k)
        (def v (grow! cols k))
        (when (null? (Vector ref k v))
          (Vector set! k (Vector make total ".") v)
          (Vector set! 0 (pair k (Vector ref 0 made)) made))
        (Vector ref k v)))
    (def put! (fn (_ k i s) ((fn (_ v) (Vector set! i (Str8 append (Vector ref i v) s) v)) (col k))))
    ; Column K's last note: FREE the tick the column may strike another
    ; from, -1 never; LET whether it was let go; its PERIOD, VOLUME and
    ; SAMPLE; its VOICE; and the tick it was STRUCK at.
    (def rec
      (fn (_ k)
        (def v (grow! recs k))
        (when (null? (Vector ref k v)) (Vector set! k (Vector from-list (list 0 #t 0 0 0 %rw-no-voice 0)) v))
        (Vector ref k v)))
    (def rget (fn (_ k f) (Vector ref f (rec k))))
    (def rset! (fn (_ k f x) (Vector set! f x (rec k))))
    (def free? (fn (_ k now) ((fn (_ f) (if (< f 0) #f (not (< now f)))) (rget k 0))))
    (def past (Vector make channels ()))
    ; Channel C's past notes still ringing at tick NOW.
    (def live
      (fn (_ c now)
        ((fn (_ l) (Vector set! c l past) l)
         (List filter (fn (_ q) (not (free? q now))) (Vector ref c past)))))
    ; Column Q's note let go at row I, tick NOW: cut (A 0), free at once,
    ; or else free once its release has passed.
    (def let-go!
      (fn (_ q i now a)
        (unless (rget q 1) (put! q i "/c0"))
        (unless (if (rget q 1) (not (= a 0)) #f)
          (rset! q 0 (if (= a 0) now (+ now (List ref 6 (rget q 5))))))
        (rset! q 1 #t)))
    ; Whether VOICE duplicates column Q's note by its DCT.
    (def dup?
      (fn (_ voice q)
        (def w (rget q 5))
        (def at (fn (_ f) (= (List ref f voice) (List ref f w))))
        (match ((= (List ref 1 voice) 1) (if (at 3) (at 4) #f))
               ((= (List ref 1 voice) 2) (at 5))
               ((= (List ref 1 voice) 3) (at 3))
               (#t #f))))
    (def clock (Vector make 1 0))
    (def chans (fn (_ x) (Vector make channels x)))
    (def cur (chans 0))
    (def on (chans -1))
    (def arp (chans #f))
    (def cut (chans #f))
    (def per (chans 0))
    (def goal (chans 0))
    (def vol (chans 64))
    (def heard (chans 10000))
    (def base (chans 0))
    (def bent (chans 0))
    (def slid (chans #f))
    (def faded (chans #f))
    (def shaken (chans ""))
    (def cycle (chans 1))
    (def speed (Vector make 1 speed0))
    (def times (Vector make 1 ()))
    (def at! (fn (_ v c x) (Vector set! c x v)))
    ; The note of channel C struck at row I in column K, sample S, at period P and volume V.
    (def strike!
      (fn (_ c i k s p v)
        (Vector set! i (Str8 append (song-note-name (semi p s)) (%rw-gain-text v)) (col k))
        (at! per c p) (at! vol c v) (at! heard c (* 100 (%rw-gain v)))
        (at! base c (pc p s)) (at! bent c 0) (at! slid c #f) (at! faded c #f) (at! cut c #f) (at! shaken c "")))
    ((fn (self i rs)
       (unless (null? rs)
         (when (= 0 (int% i 256)) (Heap collect))
         (def notes (first rs))
         (List for-each (fn (_ n) ((fn (_ a) (unless (null? a) (Vector set! 0 a speed))) (rows-op n rows-speed))) notes)
         (def ticks (Vector ref 0 speed))
         (List for-each
           (fn (_ c)
             (def n (List ref c notes))
             (def np (first n))
             (def named (List ref 1 n))
             (def s (if (< named 0) (- 0 named) named))
             (def nv (List ref 2 n))
             (when (< 0 s) (Vector set! c s cur))
             (def s1 (Vector ref c cur))
             (def h (if (< 0 s1) (List ref (- s1 1) samples) ()))
             (def k (if (null? h) -1 (+ (* c each) (- s1 1))))
             (def glide (rows-op n rows-toward))
             (def toward (if (null? glide) #f (if (< -1 (Vector ref c on)) (= k (int% (Vector ref c on) stride)) #f)))
             (def now (Vector ref 0 clock))
             (when (if toward (< 0 np) #f) (at! goal c np))
             (def struck (if (< 0 np) (if (null? h) #f (if (first h) (not toward) #f)) #f))
             (when struck
               (def was (Vector ref c on))
               (def voice ((fn (_ v) (if (null? v) %rw-no-voice v)) (rows-op n rows-voice)))
               (def dct (List ref 1 voice))
               (def dca (List ref 2 voice))
               (when (< 0 dct)
                 (List for-each (fn (_ q) (when (dup? voice q) (let-go! q i now (if (= dca 0) 0 1)))) (live c now)))
               ; What becomes of the note sounding: its NNA, or the DCA
               ; where the one struck duplicates it.
               (def act (if (< -1 was) (if (if (< 0 dct) (dup? voice was) #f) (if (= dca 0) 0 2) (first (rget was 5))) 0))
               (when (< -1 was)
                 (rset! was 2 (Vector ref c per))
                 (rset! was 3 (Vector ref c vol))
                 (match ((= act 0) (do (rset! was 1 #t) (rset! was 0 now)))
                        ((= act 1)
                          (do (unless (rget was 1)
                                ((fn (_ r) (rset! was 0 (if (< r 0) -1 (+ (rget was 6) r)))) (List ref 7 (rget was 5))))
                              (Vector set! c (pair was (Vector ref c past)) past)))
                        (#t (do (let-go! was i now 1) (Vector set! c (pair was (Vector ref c past)) past)))))
               (def k0 ((fn (self q) (if (free? q now) q (self (+ q stride)))) k))
               (Vector set! c (List filter (fn (_ q) (not (= q k0))) (Vector ref c past)) past)
               (when (if (= act 0) (if (< -1 was) (not (= was k0)) #f) #f) (put! was i "/c0"))
               (Vector set! c k0 on)
               (rset! k0 0 -1)
               (rset! k0 1 #f)
               (rset! k0 4 s1)
               (rset! k0 5 voice)
               (rset! k0 6 now)
               (Vector set! c #f arp)
               (at! goal c 0)
               (strike! c i k0 s1 np (if (< -1 nv) nv (if (if keep (< named 1) #f) (Vector ref c vol) (rest h))))
               ((fn (_ d) (unless (null? d) (put! k0 i (Str8 append "/d" (Str8 str d))))) (rows-op n rows-delay)))
             ((fn (_ a)
                (unless (null? a) (List for-each (fn (_ q) (unless (rget q 1) (let-go! q i now a))) (live c now))))
              (rows-op n rows-past))
             (when (Vector ref i starts)
               (List for-each
                 (fn (_ q)
                   (unless (rget q 1)
                     (Vector set! i (Str8 append (song-note-name (semi (rget q 2) (rget q 4))) (%rw-gain-text (rget q 3))) (col q))))
                 (live c now)))
             (def k1 (Vector ref c on))
             (when (if (< -1 k1) (not (Vector ref c cut)) #f)
               (def sk (+ 1 (int% k1 each)))
               (when (if struck #f (Vector ref i starts)) (strike! c i k1 sk (Vector ref c per) (Vector ref c vol)))
               ((fn (_ a)
                  (if (null? a)
                    (when (Vector ref c arp)
                      (put! k1 i "/a0")
                      (Vector set! c #f arp))
                    (do (put! k1 i (Str8 append "/a" (Str8 str (first a)) "," (Str8 str (rest a))))
                        (Vector set! c #t arp))))
                (rows-op n rows-arp))
               (def p (%rw-pitch n (Vector ref c per) (Vector ref c goal) ticks clamp))
               (at! per c p)
               (def bend (- (- (pc p sk) (Vector ref c base)) (Vector ref c bent)))
               (if (= bend 0)
                 (when (Vector ref c slid) (put! k1 i "/s0") (at! slid c #f))
                 (do (put! k1 i (Str8 append "/s" (Str8 str bend)))
                     (at! bent c (+ bend (Vector ref c bent)))
                     (at! slid c #t)))
               (def wave (rows-op n rows-vibrato))
               (def shake (if (null? wave) () (%rw-vibrato (first wave) (rest wave) p sk ticks pc)))
               (def shake-text (if (null? shake) "" (%rw-vibrato-text (first shake) (first (rest shake)))))
               (unless (str=? shake-text (Vector ref c shaken))
                 (put! k1 i (if (null? shake) (%rw-vibrato-text 0 (Vector ref c cycle)) shake-text))
                 (unless (null? shake) (at! cycle c (first (rest shake))))
                 (at! shaken c shake-text))
               (def was-vol (Vector ref c vol))
               (def now-vol (%rw-volume n was-vol ticks struck))
               (at! vol c now-vol)
               (def was-heard (Vector ref c heard))
               (def want (int/ (+ (* now-vol 10000) 32) 64))
               (def fade (if (if (= now-vol was-vol) #t (= was-heard 0)) 100 (int/ (+ (* 100 want) (int/ was-heard 2)) was-heard)))
               (if (= fade 100)
                 (when (Vector ref c faded) (put! k1 i "/f100") (at! faded c #f))
                 (do (put! k1 i (Str8 append "/f" (Str8 str fade)))
                     (at! heard c (int/ (* was-heard fade) 100))
                     (at! faded c #t)))
               ((fn (_ r) (unless (null? r) (put! k1 i (Str8 append "/r" (Str8 str r))))) (rows-op n rows-retrigger))
               ((fn (_ x)
                  (unless (null? x)
                    (put! k1 i (Str8 append "/c" (Str8 str x)))
                    (when (< x ticks)
                      (at! cut c #t)
                      (rset! k1 1 #t)
                      (rset! k1 0 (+ now (+ x (List ref 6 (rget k1 5))))))))
                (rows-op n rows-cut)))
             ((fn (_ a) (unless (if (null? a) #t (< k1 0)) (rset! k1 5 (pair a (rest (rget k1 5))))))
              (rows-op n rows-nna)))
           (List range 0 channels))
         ((fn (_ t) (unless (str=? t "") (Vector set! 0 (pair (pair i t) (Vector ref 0 times)) times))) (%rw-time notes))
         ((fn (_ held) (Vector set! 0 (+ (Vector ref 0 clock) (* ticks (+ 1 held))) clock))
          (List fold (fn (_ m n) ((fn (_ h) (if (null? h) m (if (< m h) h m))) (rows-op n rows-hold))) 0 notes))
         (self (+ i 1) (rest rs))))
     0 rows)
    (def keys (List reverse (Vector ref 0 made)))
    (when (null? keys) (%rw-fail "the module plays no notes"))
    (List for-each (fn (_ t) (put! (first keys) (first t) (rest t))) (Vector ref 0 times))
    (List map (fn (_ k) (list k (Vector ref k (Vector ref 0 cols)))) keys)))

(provide tracker/rows
  rows-speed rows-tempo rows-hold rows-arp rows-slide rows-slide-once rows-toward rows-vibrato
  rows-fade rows-fade-all rows-fade-once rows-retrigger rows-cut rows-delay
  rows-voice rows-past rows-nna
  rows-cell rows-op rows-two rows-tick-rate rows-wave-name rows-played rows-starts rows-columns)
