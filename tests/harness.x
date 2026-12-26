; # x-tracker -- a music tracker on x-lang
;
; ## tests/harness.x -- what the spec harness adds to the dialect
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; The bundle kit's generator writes tests/lib/harness.gen.x: the dialect
; bundle.xon declares, the bundle's lib/ on the import path, then this file.
(import tracker/base)
(import x/sys/gc)
; (Bundle root "tracker"): where the specs read the songs and docs from.
(import x/sys/bundle)

; Each line of TEXT written as a line of its own, so a spec's expected
; output can be the whole of it.
(def spec-lines
  (fn (_ text) (List for-each (fn (_ l) (display l) (display "\n")) (Str8 split "\n" text))))

; The editor's helpers: ROWS of SCREEN as text, right-trimmed and joined
; by newlines; ST drawn on SCREEN, the heap collected first, as the
; terminal's loop does; KEYS pressed in ST, a string's characters each a
; key, a symbol a key of its own.
(import x/tui/screen)
(import x/tui/style)
(import x/sys/file)
(import x/codec/xon)

(def spec-rows
  (fn (_ screen rows)
    (Str8 join "\n" (List map (fn (_ i) (Str8 trim-right (Screen row-text screen i))) rows))))

(def spec-draw!
  (fn (_ st screen)
    (Heap collect)
    (edit-draw! st screen)))

(def spec-keys!
  (fn (_ st keys)
    (List for-each
      (fn (_ k) (if (str? k) (List for-each (fn (_ i) (edit-key! st (Str8 sub i 1 k))) (List range 0 (Str8 length k)))
                  (edit-key! st k)))
      keys)))

; The song ST edits, as text.
(def spec-song (fn (_ st) (song-text (edit-song st))))

; A stand-in for Sdl's audio messages: a stream's bytes put on it and
; counted, played only as a spec says (spec-play!).
(import x/type/vector)
(import x/type/class)
(def spec-streams (Vector make 4 0))
(def spec-opened (Vector make 1 0))
(def-class SpecAudio ()
  (static
    (method audio-open (self rate chans)
      ((fn (_ n) (Vector set! 0 (+ n 1) spec-opened) n) (Vector ref 0 spec-opened)))
    (method audio-put! (self s buf n) (Vector set! s (+ (Vector ref s spec-streams) n) spec-streams) n)
    (method audio-queued (self s)
      (Vector ref s spec-streams))
    (method audio-clear! (self s) (Vector set! s 0 spec-streams) s)
    (method audio-close (self s) ())))
; The stand-in, its streams empty.
(def spec-front
  (fn (_)
    (Vector set! 0 0 spec-opened)
    (List for-each (fn (_ i) (Vector set! i 0 spec-streams)) (List range 0 4))
    SpecAudio))
(def spec-tune
  (song-parse "(song \"s\" (bpm 240) (rows 4)\n  (instrument a (wave sine) (env (0 0) (5 60) (100 0)) (release 20))\n  (pattern p (a \"C4 . E4 .\"))\n  (pattern q (a \"G4 . . .\"))\n  (order p q))"))

; N bytes of every stream of the stand-in played: the time a speaker
; takes over them passed.
(def spec-play!
  (fn (_ n)
    (List for-each (fn (_ i) (Vector set! i (if (< (Vector ref i spec-streams) n) 0 (- (Vector ref i spec-streams) n)) spec-streams))
      (List range 0 4))))

; A Standard MIDI File's bytes, (BUF 0 LEN): FORMAT, DIVISION ticks a
; beat, and TRACKS, each a list of events (DELTA BYTE ...), an end of
; track put after the last.
(import x/codec/bytes)
(import x/core/doors int/ int% char->int)
(def spec-vlq
  (fn (_ n) ((fn (self n acc) (if (= n 0) acc (self (int/ n 128) (pair (+ 128 (int% n 128)) acc)))) (int/ n 128) (list (int% n 128)))))
(def spec-u32 (fn (_ n) (list (int% (int/ n 16777216) 256) (int% (int/ n 65536) 256) (int% (int/ n 256) 256) (int% n 256))))
(def spec-midi
  (fn (_ format division tracks)
    (def chunk
      (fn (_ tr)
        (def body (List flat-map (fn (_ e) (List append (spec-vlq (first e)) (rest e))) (List append tr (list (list 0 255 47 0)))))
        (List append (list 77 84 114 107) (spec-u32 (List length body)) body)))
    (Bytes of-list
      (List append (list 77 84 104 100 0 0 0 6 0 format 0 (List length tracks) (int/ division 256) (int% division 256))
        (List flat-map chunk tracks)))))

; REGION's bytes written to the file PATH.
(def spec-write-bytes!
  (fn (_ path region)
    (def fd (File open path (list (lit wronly) (lit creat) (lit trunc)) 420))
    (File write fd (first region) (List ref 2 region))
    (File close fd)
    path))

; A PSID file's bytes, (BUF 0 LEN): MAGIC "PSID" or "RSID", its code
; CODE (a list of bytes) loaded at LOAD, started at INIT and called each
; frame at PLAY (0 for its interrupt's handler).
(def spec-sid
  (fn (_ magic load init play code)
    (def u16 (fn (_ n) (list (int/ n 256) (int% n 256))))
    (Bytes of-list
      (List append (List map (fn (_ k) (char->int (Str8 ref k magic))) (List range 0 4))
        (list 0 2 0 124) (u16 load) (u16 init) (u16 play) (list 0 1 0 1 0 0 0 0)
        (List repeat 96 0) (list 0 0 0 0 0 0)
        code))))

; A four-channel module's bytes, (BUF 0 LEN): SAMPLES the first headers,
; (WORDS FINETUNE VOLUME REPEAT REPEAT-WORDS) each, the rest empty;
; PLACES the patterns played; PATTERNS each its notes, (ROW CHANNEL
; PERIOD SAMPLE EFFECT PARAMETER) each, the rest empty; DATA the samples'
; bytes.
(def spec-mod
  (fn (_ samples places patterns data)
    (def u16 (fn (_ n) (list (int/ n 256) (int% n 256))))
    (def header
      (fn (_ s)
        (List append (List repeat 22 0) (u16 (first s))
          (list (if (< (List ref 1 s) 0) (+ 16 (List ref 1 s)) (List ref 1 s)) (List ref 2 s)) (u16 (List ref 3 s)) (u16 (List ref 4 s)))))
    (def note
      (fn (_ n)
        (def s (List ref 3 n))
        (list (+ (* 16 (int/ s 16)) (int/ (List ref 2 n) 256)) (int% (List ref 2 n) 256) (+ (* 16 (int% s 16)) (List ref 4 n)) (List ref 5 n))))
    (def pattern
      (fn (_ notes)
        (List flat-map
          (fn (_ i) ((fn (_ n) (if (null? n) (list 0 0 0 0) (note n))) (List find (fn (_ n) (= (+ (* 4 (first n)) (List ref 1 n)) i)) notes)))
          (List range 0 256))))
    (Bytes of-list
      (List append (List repeat 20 0)
        (List flat-map header (List append samples (List map (fn (_ k) (list 0 0 0 0 1)) (List range (List length samples) 31))))
        (list (List length places) 127) places (List repeat (- 128 (List length places)) 0) (list 77 46 75 46)
        (List flat-map pattern patterns) data))))

; A Scream Tracker 3 module's bytes, (BUF 0 LEN), of four sample
; channels, its ticks a row SPEED and its header's flags FLAGS: SAMPLES
; (BYTES C2SPD VOLUME LOOP-START LOOP-END FLAGS) each, BYTES its
; unsigned frames; ORDERS the order list's bytes; PATTERNS each its
; notes, (ROW CHANNEL NOTE INSTRUMENT VOLUME COMMAND INFO) each, 255
; for no NOTE or VOLUME and 0 for no COMMAND, packed as the file packs
; them.
; A FastTracker 2 module's bytes, (BUF 0 LEN), of CHANNELS channels, its
; ticks a row SPEED and its BPM, LINEAR its frequency table: ORDERS the
; order list; PATTERNS (ROWS NOTES) each, NOTES (ROW CHANNEL NOTE
; INSTRUMENT VOLUME EFFECT PARAMETER) each, packed as the file packs
; them, a 0 not written; INSTRUMENTS (SAMPLES KEYS ENV FADEOUT) each,
; KEYS the sample of each of 96 notes (all the first for nil), ENV
; (POINTS SUSTAIN LOOP-END TYPE) or nil, SAMPLES (DELTAS VOLUME FINETUNE
; TYPE PAN RELATIVE LOOP-START LOOP-LENGTH) each, DELTAS its data's bytes.
(def spec-xm
  (fn (_ channels speed bpm linear orders patterns instruments)
    (import x/core/doors char->int str-byte-ref)
    (def u16 (fn (_ n) (list (int% n 256) (int/ n 256))))
    (def u32 (fn (_ n) (List append (u16 (int% n 65536)) (u16 (int/ n 65536)))))
    (def s8 (fn (_ n) (if (< n 0) (+ n 256) n)))
    (def text (fn (_ s n) (List append (List map (fn (_ k) (char->int (str-byte-ref s k))) (List range 0 (Str8 length s))) (List repeat (- n (Str8 length s)) 0))))
    (def pattern
      (fn (_ p)
        (def rows (first p))
        (def notes (List ref 1 p))
        (def data
          (List flat-map
            (fn (_ i)
              ((fn (_ n)
                 (if (null? n) (list 128)
                   ((fn (_ vals)
                      (List append
                        (list (+ 128 (List fold (fn (_ m k) (if (< 0 (List ref k vals)) (+ m (List ref k (list 1 2 4 8 16))) m)) 0 (List range 0 5))))
                        (List filter (fn (_ v) (< 0 v)) vals)))
                    (List drop 2 n))))
               (List find (fn (_ n) (= (+ (* channels (first n)) (List ref 1 n)) i)) notes)))
            (List range 0 (* rows channels))))
        (List append (u32 9) (list 0) (u16 rows) (u16 (List length data)) data)))
    (def sample-head
      (fn (_ s)
        (List append (u32 (List length (first s))) (u32 (List ref 6 s)) (u32 (List ref 7 s))
          (list (List ref 1 s) (s8 (List ref 2 s)) (List ref 3 s) (List ref 4 s) (s8 (List ref 5 s)) 0) (List repeat 22 0))))
    (def instrument
      (fn (_ ins)
        (def smps (first ins))
        (def keys (List ref 1 ins))
        (def env (List ref 2 ins))
        (def pts (if (null? env) () (first env)))
        (if (null? smps) (List append (u32 29) (List repeat 23 0) (u16 0))
          (List append (u32 243) (List repeat 23 0) (u16 (List length smps)) (u32 40)
            (if (null? keys) (List repeat 96 0) keys)
            (List flat-map (fn (_ p) (List append (u16 (first p)) (u16 (List ref 1 p)))) pts) (List repeat (* 4 (- 12 (List length pts))) 0)
            (List repeat 48 0)
            (list (List length pts) 0
                  (if (null? env) 0 (List ref 1 env)) 0 (if (null? env) 0 (List ref 2 env)) 0 0 0
                  (if (null? env) 0 (List ref 3 env)) 0 0 0 0 0)
            (u16 (List ref 3 ins)) (u16 0)
            (List flat-map sample-head smps)
            (List flat-map first smps)))))
    (Bytes of-list
      (List append (text "Extended Module: " 17) (text "t" 20) (list 26) (text "spec" 20) (u16 0x0104) (u32 276)
        (u16 (List length orders)) (u16 0) (u16 channels) (u16 (List length patterns)) (u16 (List length instruments))
        (u16 (if linear 1 0)) (u16 speed) (u16 bpm)
        orders (List repeat (- 256 (List length orders)) 0)
        (List flat-map pattern patterns)
        (List flat-map instrument instruments)))))

(def spec-s3m
  (fn (_ samples orders patterns speed flags)
    (def u16 (fn (_ n) (list (int% n 256) (int/ n 256))))
    (def u32 (fn (_ n) (List append (u16 (int% n 65536)) (u16 (int/ n 65536)))))
    (def pad (fn (_ bs) (List append bs (List repeat (int% (- 16 (int% (List length bs) 16)) 16) 0))))
    (def packed
      (fn (_ notes)
        (def body
          (List flat-map
            (fn (_ r)
              (List append
                (List flat-map
                  (fn (_ n)
                    (def noted (if (< (List ref 2 n) 255) #t (< 0 (List ref 3 n))))
                    (def voiced (< (List ref 4 n) 255))
                    (def told (< 0 (List ref 5 n)))
                    (List append (list (+ (List ref 1 n) (+ (if noted 32 0) (+ (if voiced 64 0) (if told 128 0)))))
                      (if noted (list (List ref 2 n) (List ref 3 n)) ())
                      (if voiced (list (List ref 4 n)) ())
                      (if told (list (List ref 5 n) (List ref 6 n)) ())))
                  (List filter (fn (_ n) (= (first n) r)) notes))
                (list 0)))
            (List range 0 64)))
        (pad (List append (u16 (+ 2 (List length body))) body))))
    ; Each of BLOCKS' offsets, the first at START.
    (def offsets
      (fn (_ start blocks)
        (rest (List fold (fn (_ acc b) (pair (+ (first acc) (List length b)) (List append (rest acc) (list (first acc)))))
                (pair start ()) blocks))))
    (def packs (List map packed patterns))
    (def datas (List map (fn (_ s) (pad (first s))) samples))
    (def count (List length samples))
    (def head (+ 96 (+ (List length orders) (* 2 (+ count (List length patterns))))))
    (def base (* 16 (int/ (+ head 15) 16)))
    (def packs-at (offsets (+ base (* 80 count)) packs))
    (def datas-at (offsets (+ base (+ (* 80 count) (List fold (fn (_ n b) (+ n (List length b))) 0 packs))) datas))
    (def instrument
      (fn (_ s at)
        (def wide (= 4 (int% (int/ (List ref 5 s) 4) 2)))
        (List append (list 1) (List repeat 12 0) (list (int/ (int/ at 16) 65536)) (u16 (int% (int/ at 16) 65536))
          (u32 (int/ (List length (first s)) (if wide 2 1))) (u32 (List ref 3 s)) (u32 (List ref 4 s))
          (list (List ref 2 s) 0 0 (List ref 5 s)) (u32 (List ref 1 s)) (List repeat 40 0) (list 83 67 82 83))))
    (Bytes of-list
      (List append (List repeat 28 0) (list 26 16 0 0)
        (u16 (List length orders)) (u16 count) (u16 (List length patterns)) (u16 flags) (u16 0x1320) (u16 2)
        (list 83 67 82 77 64 speed 125 48 0 0) (List repeat 10 0)
        (list 0 1 2 3) (List repeat 28 255)
        orders
        (List flat-map (fn (_ k) (u16 (int/ (+ base (* 80 k)) 16))) (List range 0 count))
        (List flat-map (fn (_ at) (u16 (int/ at 16))) packs-at)
        (List repeat (- base head) 0)
        (List flat-map (fn (_ k) (instrument (List ref k samples) (List ref k datas-at))) (List range 0 count))
        (List flat-map (fn (_ b) b) packs)
        (List flat-map (fn (_ b) b) datas)))))

; An Impulse Tracker module's bytes, (BUF 0 LEN), its header's FLAGS and
; CMWT, its ticks a row SPEED and its TEMPO: ORDERS the order list;
; PATTERNS (ROWS NOTES) each, NOTES (ROW CHANNEL NOTE INSTRUMENT VOLUME
; COMMAND VALUE) each, -1 for no NOTE or VOLUME and 0 for no INSTRUMENT
; or COMMAND, each written with its mask; INSTRUMENTS (NNA DCT DCA
; FADEOUT KEYS ENV) each, KEYS the (NOTE SAMPLE) of each of 120 notes
; (each note of sample 1 for nil), ENV (POINTS FLAGS LOOP-START LOOP-END
; SUSTAIN-START SUSTAIN-END) or nil, POINTS ((TICK VALUE) ...); SAMPLES
; (BYTES FRAMES VOLUME C5SPEED FLAGS CVT LOOP-START LOOP-END) each,
; BYTES its data as the file has it, its loop its sustain loop too.
(def spec-it
  (fn (_ flags cmwt speed tempo orders patterns instruments samples)
    (import x/core/doors char->int str-byte-ref)
    (def u16 (fn (_ n) (list (int% n 256) (int/ n 256))))
    (def u32 (fn (_ n) (List append (u16 (int% n 65536)) (u16 (int/ n 65536)))))
    (def tag (fn (_ s) (List map (fn (_ k) (char->int (str-byte-ref s k))) (List range 0 4))))
    (def offsets
      (fn (_ start blocks)
        (rest (List fold (fn (_ acc b) (pair (+ (first acc) (List length b)) (List append (rest acc) (list (first acc)))))
                (pair start ()) blocks))))
    (def cell
      (fn (_ n)
        (def note (List ref 2 n))
        (def ins (List ref 3 n))
        (def vol (List ref 4 n))
        (def cmd (List ref 5 n))
        (List append
          (list (+ 129 (List ref 1 n)) (+ (if (< -1 note) 1 0) (+ (if (< 0 ins) 2 0) (+ (if (< -1 vol) 4 0) (if (< 0 cmd) 8 0)))))
          (if (< -1 note) (list note) ()) (if (< 0 ins) (list ins) ()) (if (< -1 vol) (list vol) ())
          (if (< 0 cmd) (list cmd (List ref 6 n)) ()))))
    (def pattern
      (fn (_ p)
        (def data
          (List flat-map
            (fn (_ r) (List append (List flat-map cell (List filter (fn (_ n) (= (first n) r)) (List ref 1 p))) (list 0)))
            (List range 0 (first p))))
        (List append (u16 (List length data)) (u16 (first p)) (list 0 0 0 0) data)))
    (def envelope
      (fn (_ env)
        (if (null? env) (List repeat 82 0)
          (List append (list (List ref 1 env) (List length (first env)) (List ref 2 env) (List ref 3 env) (List ref 4 env) (List ref 5 env))
            (List flat-map (fn (_ p) (pair (List ref 1 p) (u16 (first p)))) (first env))
            (List repeat (* 3 (- 25 (List length (first env)))) 0) (list 0)))))
    (def instrument
      (fn (_ ins)
        (def keys (List ref 4 ins))
        (List append (tag "IMPI") (List repeat 12 0) (list 0 (first ins) (List ref 1 ins) (List ref 2 ins)) (u16 (List ref 3 ins))
          (list 0 60 128 128 0 0) (u16 0) (list 0 0) (List repeat 26 0) (list 0 0 0 0) (u16 0)
          (if (null? keys) (List flat-map (fn (_ j) (list j 1)) (List range 0 120)) (List flat-map (fn (_ k) k) keys))
          (envelope (List ref 5 ins)) (List repeat 164 0) (List repeat 4 0))))
    (def pats (List map pattern patterns))
    (def ni (List length instruments))
    (def ns (List length samples))
    (def base (+ 192 (+ (List length orders) (* 4 (+ ni (+ ns (List length patterns)))))))
    (def pats-at (offsets (+ base (+ (* 554 ni) (* 80 ns))) pats))
    (def datas-at (offsets (+ base (+ (* 554 ni) (+ (* 80 ns) (List fold (fn (_ n b) (+ n (List length b))) 0 pats)))) (List map first samples)))
    (def head
      (fn (_ s at)
        (List append (tag "IMPS") (List repeat 12 0) (list 0 64 (List ref 4 s) (List ref 2 s)) (List repeat 26 0) (list (List ref 5 s) 0)
          (u32 (List ref 1 s)) (u32 (List ref 6 s)) (u32 (List ref 7 s)) (u32 (List ref 3 s)) (u32 (List ref 6 s)) (u32 (List ref 7 s))
          (u32 at) (list 0 0 0 0))))
    (Bytes of-list
      (List append (tag "IMPM") (List repeat 26 0) (u16 0)
        (u16 (List length orders)) (u16 ni) (u16 ns) (u16 (List length patterns)) (u16 0x0214) (u16 cmwt) (u16 flags) (u16 0)
        (list 128 48 speed tempo 128 0) (u16 0) (u32 0) (u32 0)
        (List repeat 64 32) (List repeat 64 64)
        orders
        (List flat-map u32 (List map (fn (_ k) (+ base (* 554 k))) (List range 0 ni)))
        (List flat-map u32 (List map (fn (_ k) (+ base (+ (* 554 ni) (* 80 k)))) (List range 0 ns)))
        (List flat-map u32 pats-at)
        (List flat-map instrument instruments)
        (List flat-map (fn (_ k) (head (List ref k samples) (List ref k datas-at))) (List range 0 ns))
        (List flat-map (fn (_ b) b) pats)
        (List flat-map first samples)))))
