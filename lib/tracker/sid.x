; # x-tracker -- a music tracker on x-lang
;
; ## tracker/sid.x -- a C64 SID tune played and read into a song
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A PSID or RSID file is a Commodore 64 program: 6502 code with an
; address to start a tune at and one to call each frame.  It is not
; read, it is run: a 6502 here runs the start, then the frame's call
; once a frame, and after each the SID's registers are taken down: each
; voice's frequency, waveform, pulse width, envelope and gate, and the
; filter.  A tune with no frame's call (an RSID's, a PSID's with play 0)
; has its interrupt's handler called instead, through $0314 or $FFFE.
; Nothing else of the machine is there: no VIC, no CIA but its timer's
; latch, no ROM but the end of the KERNAL's interrupt, so a tune that
; waits on the screen or reads the ROM may play wrong or not at all.
;
; The frames are then rows.  A row is as many frames as the notes'
; starts have in common, or where a driver runs a frame late now and
; then, the time between a voice's notes over how many of the shortest
; it spans, a note a frame early on its row.  A tick is a frame, so a
; cell's effects run at the frame's pace: a note started off the row's
; first frame is delayed (/d).  A note is held through its release and
; faded (/f) to the level the SID's envelope leaves, a fade from each row
; its fall's pace changes in, and cut (/c) where it ends: its level spent, a quick
; release written, or the voice's next note.  Inside a row, a pitch
; wobbling less than a semitone about its centre is a vibrato (/v),
; stepping by semitones an arpeggio (/a), and moving by smaller steps or
; from row to row a slide (/s).  A pulse's width moves in its cells (/w),
; and so does a filtered voice's cut-off (/o), each from where the note
; starts it to where each row ends it; a note rung or synced by the
; voice before it is coupled to that voice's pitch (/x, /y).  Each voice
; and sound is an instrument: its waveform (noise, pulse, saw or
; triangle, the first of them the voice has on), its attack, decay and
; sustain as an envelope, the filter's resonance and modes when the
; voice goes through it, and its notes' mean pulse width and cut-off.  The song is cut into patterns of 64 rows (tracker/score).

(module tracker/sid)

(import x/type/vector)
(import x/sys/gc)
(import x/core/doors int+ int- int* int/ int% int& int| int<< int>> int< int= obj-ref obj-set! ptr-ref ptr-set! str->ptr str-make str-byte-ref char->int)
(import tracker/song song-note-name)
(import tracker/score score-song)

(def %sd-fail (fn (_ what) (Err raise (lit value) (Str8 append "x-tracker: " what) ())))

; --- the machine -------------------------------------------------------------
;
; The CPU is a vector: 0 A, 1 X, 2 Y, 3 S, 4 PC, 5 C, 6 a value Z is set
; by (Z when it is 0), 7 one N is (its bit 7), 8 V, 9 D, 10 I, 11 the
; voices whose gate was written off this frame (a bit each), 12 the CIA
; timer's latch, 13 the raster line read, 14 the noise read at $D41B.
; Memory is a buffer of 65536 bytes, M its address, held by whoever made
; it: a vector of them is walked by every collect, and a process that
; collects thousands of times with one live grows to a gigabyte.

(def %r (fn (_ c k) (obj-ref c (int+ k 1))))
(def %w! (fn (_ c k v) (obj-set! c (int+ k 1) v) v))
(def %peek (fn (_ m a) (int& (ptr-ref m a 1) 255)))
(def %poke! (fn (_ m a v) (ptr-set! m a v 1)))
(def %mem-set (prim-ref (lit mem) (lit set)))
; A buffer of 65536 zeros: str-make's bytes are spaces.
(def %memory (fn (_) ((fn (_ b) (%mem-set (str->ptr b) 0 65536) b) (str-make 65536))))
(def %xor (fn (_ a b) (int- (int| a b) (int& a b))))

(def %io-rd
  (fn (_ c m a)
    (match ((int= a 0xD012) (%w! c 13 (int& (int+ (%r c 13) 1) 255)))
           ((int= a 0xD41B) (int& (int>> (%w! c 14 (int& (int+ (int* (%r c 14) 1103515245) 12345) 0x7FFFFFFF)) 16) 255))
           ((int= a 0xDC0D) 0)
           (#t (%peek m a)))))

(def %rd (fn (_ c m a) (if (int= (int>> a 12) 13) (%io-rd c m a) (%peek m a))))

(def %io-wr!
  (fn (_ c a v)
    (match ((if (int= a 0xD404) #t (if (int= a 0xD40B) #t (int= a 0xD412)))
             (when (int= (int& v 1) 0) (%w! c 11 (int| (%r c 11) (int<< 1 (int/ (int- a 0xD404) 7))))))
           ((int= a 0xDC04) (%w! c 12 (int| (int& (%r c 12) 0xFF00) v)))
           ((int= a 0xDC05) (%w! c 12 (int| (int& (%r c 12) 255) (int<< v 8))))
           (#t ()))))

(def %wr! (fn (_ c m a v) (when (int= (int>> a 12) 13) (%io-wr! c a v)) (%poke! m a v)))

(def %nz! (fn (_ c v) (%w! c 6 v) (%w! c 7 v) v))

; The status byte, B its break bit.
(def %p
  (fn (_ c b)
    (int| (int| (int| (int& (%r c 7) 128) (int<< (%r c 8) 6)) (int| 32 (int<< b 4)))
          (int| (int| (int<< (%r c 9) 3) (int<< (%r c 10) 2)) (int| (if (int= (%r c 6) 0) 2 0) (%r c 5))))))

(def %p!
  (fn (_ c p)
    (%w! c 7 (int& p 128)) (%w! c 8 (int& (int>> p 6) 1)) (%w! c 9 (int& (int>> p 3) 1))
    (%w! c 10 (int& (int>> p 2) 1)) (%w! c 6 (if (int= (int& p 2) 0) 1 0)) (%w! c 5 (int& p 1))))

(def %push! (fn (_ c m v) (%poke! m (int+ 256 (%r c 3)) v) (%w! c 3 (int& (int- (%r c 3) 1) 255))))
(def %pull (fn (_ c m) (%peek m (int+ 256 (%w! c 3 (int& (int+ (%r c 3) 1) 255))))))

(def %fetch (fn (_ c m) ((fn (_ pc) (%w! c 4 (int& (int+ pc 1) 0xFFFF)) (%peek m pc)) (%r c 4))))
(def %fetch16 (fn (_ c m) ((fn (_ lo) (int| lo (int<< (%fetch c m) 8))) (%fetch c m))))
(def %word (fn (_ m a b) (int| (%peek m a) (int<< (%peek m b) 8))))

; --- addressing: each answers the address the operand is at ------------------

(def %imm (fn (_ c m) ((fn (_ pc) (%w! c 4 (int& (int+ pc 1) 0xFFFF)) pc) (%r c 4))))
(def %zp (fn (_ c m) (%fetch c m)))
(def %zpx (fn (_ c m) (int& (int+ (%fetch c m) (%r c 1)) 255)))
(def %zpy (fn (_ c m) (int& (int+ (%fetch c m) (%r c 2)) 255)))
(def %abs (fn (_ c m) (%fetch16 c m)))
(def %abx (fn (_ c m) (int& (int+ (%fetch16 c m) (%r c 1)) 0xFFFF)))
(def %aby (fn (_ c m) (int& (int+ (%fetch16 c m) (%r c 2)) 0xFFFF)))
(def %inx (fn (_ c m) ((fn (_ z) (%word m z (int& (int+ z 1) 255))) (int& (int+ (%fetch c m) (%r c 1)) 255))))
(def %iny (fn (_ c m) ((fn (_ z) (int& (int+ (%word m z (int& (int+ z 1) 255)) (%r c 2)) 0xFFFF)) (%fetch c m))))
(def %ind (fn (_ c m) ((fn (_ a) (%word m a (int| (int& a 0xFF00) (int& (int+ a 1) 255)))) (%fetch16 c m))))

; --- the operations ------------------------------------------------------------

(def %adc!
  (fn (_ c v)
    (def a (%r c 0))
    (def s (int+ (int+ a v) (%r c 5)))
    (%w! c 8 (if (int= (int& (int& (%xor a s) (%xor v s)) 128) 0) 0 1))
    (if (int= (%r c 9) 0)
      (do (%w! c 5 (if (int< 255 s) 1 0)) (%w! c 0 (%nz! c (int& s 255))))
      (do (def lo0 (int+ (int+ (int& a 15) (int& v 15)) (%r c 5)))
          (def lo (if (int< 9 lo0) (int+ lo0 6) lo0))
          (def hi0 (int+ (int+ (int>> a 4) (int>> v 4)) (if (int< 15 lo) 1 0)))
          (def hi (if (int< 9 hi0) (int+ hi0 6) hi0))
          (%nz! c (int& s 255))
          (%w! c 5 (if (int< 15 hi) 1 0))
          (%w! c 0 (int& (int| (int<< hi 4) (int& lo 15)) 255))))))

(def %sbc!
  (fn (_ c v)
    (def a (%r c 0))
    (def borrow (int- 1 (%r c 5)))
    (if (int= (%r c 9) 0) (%adc! c (%xor v 255))
      (do (def lo0 (int- (int- (int& a 15) (int& v 15)) borrow))
          (def hi0 (int- (int- (int>> a 4) (int>> v 4)) (if (int< lo0 0) 1 0)))
          (def s (int- (int- a v) borrow))
          (%w! c 8 (if (int= (int& (int& (%xor a v) (%xor a s)) 128) 0) 0 1))
          (%w! c 5 (if (int< s 0) 0 1))
          (%nz! c (int& s 255))
          (%w! c 0 (int& (int| (int<< (if (int< hi0 0) (int+ hi0 10) hi0) 4) (int& (if (int< lo0 0) (int+ lo0 10) lo0) 15)) 255))))))

(def %cmp! (fn (_ c r v) ((fn (_ d) (%w! c 5 (if (int< d 0) 0 1)) (%nz! c (int& d 255))) (int- r v))))

(def %asl (fn (_ c v) (%w! c 5 (int>> v 7)) (%nz! c (int& (int<< v 1) 255))))
(def %lsr (fn (_ c v) (%w! c 5 (int& v 1)) (%nz! c (int>> v 1))))
(def %rol (fn (_ c v) ((fn (_ r) (%w! c 5 (int>> v 7)) (%nz! c r)) (int& (int| (int<< v 1) (%r c 5)) 255))))
(def %ror (fn (_ c v) ((fn (_ r) (%w! c 5 (int& v 1)) (%nz! c r)) (int| (int>> v 1) (int<< (%r c 5) 7)))))

; A read-modify-write of the byte at EA by F, answering the byte written.
(def %rmw! (fn (_ c m ea f) ((fn (_ v) (%wr! c m ea v) v) (f c (%rd c m ea)))))

(def %branch!
  (fn (_ c m t)
    ((fn (_ o) (when t (%w! c 4 (int& (int+ (%r c 4) (if (int< o 128) o (int- o 256))) 0xFFFF)))) (%fetch c m))))

; --- the table -----------------------------------------------------------------

(def %ops (Vector make 256 (fn (_ c m) (%w! c 4 0))))
(def %op! (fn (_ code f) (Vector set! code f %ops)))
; An operation F on the address MODE answers, at each of CODES.
(def %ops! (fn (_ codes mode f) (List for-each (fn (_ k) (%op! k (fn (_ c m) (f c m (mode c m))))) codes)))

; The eight modes of a group's column, codes BASE + 1, 5, 9, D, 11, 15, 19, 1D.
(def %group (fn (_ base) (List map (fn (_ o) (int+ base o)) (list 1 5 9 13 17 21 25 29))))
(def %group-modes (list %inx %zp %imm %abs %iny %zpx %aby %abx))
(def %group! (fn (_ base f) (List for-each (fn (_ k) (%ops! (list (List ref k (%group base))) (List ref k %group-modes) f)) (List range 0 8))))
; The seven of the unofficial read-modify-write group: + 3, 7, F, 13, 17, 1B, 1F.
(def %rmw-group! (fn (_ base f) (List for-each (fn (_ k) (%ops! (list (int+ base (List ref k (list 3 7 15 19 23 27 31)))) (List ref k (list %inx %zp %abs %iny %zpx %aby %abx)) f)) (List range 0 7))))

(%group! 0 (fn (_ c m ea) (%w! c 0 (%nz! c (int| (%r c 0) (%rd c m ea))))))
(%group! 32 (fn (_ c m ea) (%w! c 0 (%nz! c (int& (%r c 0) (%rd c m ea))))))
(%group! 64 (fn (_ c m ea) (%w! c 0 (%nz! c (%xor (%r c 0) (%rd c m ea))))))
(%group! 96 (fn (_ c m ea) (%adc! c (%rd c m ea))))
(%group! 128 (fn (_ c m ea) (%wr! c m ea (%r c 0))))
(%op! 137 (fn (_ c m) (%imm c m)))
(%group! 160 (fn (_ c m ea) (%w! c 0 (%nz! c (%rd c m ea)))))
(%group! 192 (fn (_ c m ea) (%cmp! c (%r c 0) (%rd c m ea))))
(%group! 224 (fn (_ c m ea) (%sbc! c (%rd c m ea))))
(%ops! (list 235) %imm (fn (_ c m ea) (%sbc! c (%rd c m ea))))

(%ops! (list 162) %imm (fn (_ c m ea) (%w! c 1 (%nz! c (%rd c m ea)))))
(%ops! (list 166) %zp (fn (_ c m ea) (%w! c 1 (%nz! c (%rd c m ea)))))
(%ops! (list 174) %abs (fn (_ c m ea) (%w! c 1 (%nz! c (%rd c m ea)))))
(%ops! (list 182) %zpy (fn (_ c m ea) (%w! c 1 (%nz! c (%rd c m ea)))))
(%ops! (list 190) %aby (fn (_ c m ea) (%w! c 1 (%nz! c (%rd c m ea)))))
(%ops! (list 160) %imm (fn (_ c m ea) (%w! c 2 (%nz! c (%rd c m ea)))))
(%ops! (list 164) %zp (fn (_ c m ea) (%w! c 2 (%nz! c (%rd c m ea)))))
(%ops! (list 180) %zpx (fn (_ c m ea) (%w! c 2 (%nz! c (%rd c m ea)))))
(%ops! (list 172) %abs (fn (_ c m ea) (%w! c 2 (%nz! c (%rd c m ea)))))
(%ops! (list 188) %abx (fn (_ c m ea) (%w! c 2 (%nz! c (%rd c m ea)))))
(%ops! (list 134) %zp (fn (_ c m ea) (%wr! c m ea (%r c 1))))
(%ops! (list 150) %zpy (fn (_ c m ea) (%wr! c m ea (%r c 1))))
(%ops! (list 142) %abs (fn (_ c m ea) (%wr! c m ea (%r c 1))))
(%ops! (list 132) %zp (fn (_ c m ea) (%wr! c m ea (%r c 2))))
(%ops! (list 148) %zpx (fn (_ c m ea) (%wr! c m ea (%r c 2))))
(%ops! (list 140) %abs (fn (_ c m ea) (%wr! c m ea (%r c 2))))
(%ops! (list 224) %imm (fn (_ c m ea) (%cmp! c (%r c 1) (%rd c m ea))))
(%ops! (list 228) %zp (fn (_ c m ea) (%cmp! c (%r c 1) (%rd c m ea))))
(%ops! (list 236) %abs (fn (_ c m ea) (%cmp! c (%r c 1) (%rd c m ea))))
(%ops! (list 192) %imm (fn (_ c m ea) (%cmp! c (%r c 2) (%rd c m ea))))
(%ops! (list 196) %zp (fn (_ c m ea) (%cmp! c (%r c 2) (%rd c m ea))))
(%ops! (list 204) %abs (fn (_ c m ea) (%cmp! c (%r c 2) (%rd c m ea))))
(def %bit! (fn (_ c m ea) ((fn (_ v) (%w! c 6 (int& (%r c 0) v)) (%w! c 7 v) (%w! c 8 (int& (int>> v 6) 1))) (%rd c m ea))))
(%ops! (list 36) %zp %bit!)
(%ops! (list 44) %abs %bit!)

; The shifts and steps of memory, and of A.
(def %shift! (fn (_ codes f) (%ops! (list (List ref 0 codes)) %zp (fn (_ c m ea) (%rmw! c m ea f)))
                             (%ops! (list (List ref 1 codes)) %zpx (fn (_ c m ea) (%rmw! c m ea f)))
                             (%ops! (list (List ref 2 codes)) %abs (fn (_ c m ea) (%rmw! c m ea f)))
                             (%ops! (list (List ref 3 codes)) %abx (fn (_ c m ea) (%rmw! c m ea f)))))
(%shift! (list 6 22 14 30) %asl)
(%shift! (list 70 86 78 94) %lsr)
(%shift! (list 38 54 46 62) %rol)
(%shift! (list 102 118 110 126) %ror)
(%shift! (list 230 246 238 254) (fn (_ c v) (%nz! c (int& (int+ v 1) 255))))
(%shift! (list 198 214 206 222) (fn (_ c v) (%nz! c (int& (int- v 1) 255))))
(%op! 10 (fn (_ c m) (%w! c 0 (%asl c (%r c 0)))))
(%op! 74 (fn (_ c m) (%w! c 0 (%lsr c (%r c 0)))))
(%op! 42 (fn (_ c m) (%w! c 0 (%rol c (%r c 0)))))
(%op! 106 (fn (_ c m) (%w! c 0 (%ror c (%r c 0)))))

; The registers and flags.
(%op! 232 (fn (_ c m) (%w! c 1 (%nz! c (int& (int+ (%r c 1) 1) 255)))))
(%op! 200 (fn (_ c m) (%w! c 2 (%nz! c (int& (int+ (%r c 2) 1) 255)))))
(%op! 202 (fn (_ c m) (%w! c 1 (%nz! c (int& (int- (%r c 1) 1) 255)))))
(%op! 136 (fn (_ c m) (%w! c 2 (%nz! c (int& (int- (%r c 2) 1) 255)))))
(%op! 170 (fn (_ c m) (%w! c 1 (%nz! c (%r c 0)))))
(%op! 168 (fn (_ c m) (%w! c 2 (%nz! c (%r c 0)))))
(%op! 138 (fn (_ c m) (%w! c 0 (%nz! c (%r c 1)))))
(%op! 152 (fn (_ c m) (%w! c 0 (%nz! c (%r c 2)))))
(%op! 186 (fn (_ c m) (%w! c 1 (%nz! c (%r c 3)))))
(%op! 154 (fn (_ c m) (%w! c 3 (%r c 1))))
(%op! 24 (fn (_ c m) (%w! c 5 0)))
(%op! 56 (fn (_ c m) (%w! c 5 1)))
(%op! 88 (fn (_ c m) (%w! c 10 0)))
(%op! 120 (fn (_ c m) (%w! c 10 1)))
(%op! 216 (fn (_ c m) (%w! c 9 0)))
(%op! 248 (fn (_ c m) (%w! c 9 1)))
(%op! 184 (fn (_ c m) (%w! c 8 0)))
(%op! 234 (fn (_ c m) 0))
(%op! 72 (fn (_ c m) (%push! c m (%r c 0))))
(%op! 104 (fn (_ c m) (%w! c 0 (%nz! c (%pull c m)))))
(%op! 8 (fn (_ c m) (%push! c m (%p c 1))))
(%op! 40 (fn (_ c m) (%p! c (%pull c m))))

; Branches, jumps and returns.
(%op! 16 (fn (_ c m) (%branch! c m (int= (int& (%r c 7) 128) 0))))
(%op! 48 (fn (_ c m) (%branch! c m (not (int= (int& (%r c 7) 128) 0)))))
(%op! 80 (fn (_ c m) (%branch! c m (int= (%r c 8) 0))))
(%op! 112 (fn (_ c m) (%branch! c m (int= (%r c 8) 1))))
(%op! 144 (fn (_ c m) (%branch! c m (int= (%r c 5) 0))))
(%op! 176 (fn (_ c m) (%branch! c m (int= (%r c 5) 1))))
(%op! 208 (fn (_ c m) (%branch! c m (not (int= (%r c 6) 0)))))
(%op! 240 (fn (_ c m) (%branch! c m (int= (%r c 6) 0))))
(%op! 76 (fn (_ c m) (%w! c 4 (%abs c m))))
(%op! 108 (fn (_ c m) (%w! c 4 (%ind c m))))
(%op! 32 (fn (_ c m) ((fn (_ to) (def back (int& (int- (%r c 4) 1) 0xFFFF)) (%push! c m (int>> back 8)) (%push! c m (int& back 255)) (%w! c 4 to)) (%abs c m))))
(%op! 96 (fn (_ c m) ((fn (_ lo) (%w! c 4 (int& (int+ (int| lo (int<< (%pull c m) 8)) 1) 0xFFFF))) (%pull c m))))
(%op! 64 (fn (_ c m) (%p! c (%pull c m)) ((fn (_ lo) (%w! c 4 (int| lo (int<< (%pull c m) 8)))) (%pull c m))))

; The unofficial operations tunes use.
(%rmw-group! 0 (fn (_ c m ea) (%w! c 0 (%nz! c (int| (%r c 0) (%rmw! c m ea %asl))))))
(%rmw-group! 32 (fn (_ c m ea) (%w! c 0 (%nz! c (int& (%r c 0) (%rmw! c m ea %rol))))))
(%rmw-group! 64 (fn (_ c m ea) (%w! c 0 (%nz! c (%xor (%r c 0) (%rmw! c m ea %lsr))))))
(%rmw-group! 96 (fn (_ c m ea) (%adc! c (%rmw! c m ea %ror))))
(%rmw-group! 192 (fn (_ c m ea) (%cmp! c (%r c 0) (%rmw! c m ea (fn (_ c v) (int& (int- v 1) 255))))))
(%rmw-group! 224 (fn (_ c m ea) (%sbc! c (%rmw! c m ea (fn (_ c v) (int& (int+ v 1) 255))))))
(List for-each (fn (_ k) (%ops! (list (List ref k (list 163 167 175 179 183 191))) (List ref k (list %inx %zp %abs %iny %zpy %aby))
                           (fn (_ c m ea) (%w! c 1 (%w! c 0 (%nz! c (%rd c m ea)))))))
  (List range 0 6))
(List for-each (fn (_ k) (%ops! (list (List ref k (list 131 135 143 151))) (List ref k (list %inx %zp %abs %zpy))
                           (fn (_ c m ea) (%wr! c m ea (int& (%r c 0) (%r c 1))))))
  (List range 0 4))
(List for-each (fn (_ k) (%op! k (fn (_ c m) 0))) (list 26 58 90 122 218 250))
(%ops! (list 128 130 194 226) %imm (fn (_ c m ea) 0))
(%ops! (list 4 68 100) %zp (fn (_ c m ea) 0))
(%ops! (list 20 52 84 116 212 244) %zpx (fn (_ c m ea) 0))
(%ops! (list 12) %abs (fn (_ c m ea) 0))
(%ops! (list 28 60 92 124 220 252) %abx (fn (_ c m ea) 0))

; Instructions run from PC until it is 0, a return to no caller, or
; LIMIT of them: answers how many.  An instruction leaves a few hundred
; objects behind, and x collects only when asked, so the heap is
; collected every 10000 of them.
(def %run!
  (fn (_ c m limit)
    ((fn (self n)
       (if (if (int= (%r c 4) 0) #t (not (int< n limit))) n
         (do (when (if (int= 0 (int% n 10000)) (int< 0 n) #f) (Heap collect))
             ((obj-ref %ops (int+ (%fetch c m) 1)) c m)
             (self (int+ n 1)))))
     0)))

; The routine at ADDR called with A, as JSR calls, returning to 0.
(def %call!
  (fn (_ c m addr a limit)
    (%w! c 0 a) (%push! c m 255) (%push! c m 255) (%w! c 4 addr)
    (%run! c m limit)))

; The interrupt's handler at ADDR, its registers pushed as the KERNAL's
; entry pushes them when KERNAL is true.
(def %irq!
  (fn (_ c m addr kernal limit)
    (%push! c m 0) (%push! c m 0) (%push! c m (%p c 0))
    (when kernal (do (%push! c m (%r c 0)) (%push! c m (%r c 1)) (%push! c m (%r c 2))))
    (%w! c 10 1) (%w! c 4 addr)
    (%run! c m limit)))

; --- the tune ------------------------------------------------------------------

(def %sd-byte (fn (_ buf i) (char->int (str-byte-ref buf i))))
(def %sd-u16 (fn (_ buf i) (+ (* 256 (%sd-byte buf i)) (%sd-byte buf (+ i 1)))))

; A frame: the SID's 25 registers from $D400 after it, and the voices
; whose gate was written off during it, put at FR.
(def %frame-size 26)
(def %snapshot!
  (fn (_ c m fr)
    ((fn (self k) (when (int< k 25) (do (ptr-set! fr k (%peek m (int+ 0xD400 k)) 1) (self (int+ k 1))))) 0)
    (ptr-set! fr 25 (%r c 11) 1)))

; The frames of the tune in REGION, TUNE of its tunes (0 for the one it
; starts with), SECONDS long: (FRAME-US BUFFER N), BUFFER the N frames'
; bytes.  SAY, when not nil, is given a line of how far it has played
; every ten seconds of the tune.
(def %sd-play
  (fn (_ region tune seconds say)
    (def buf (first region))
    (def at (List ref 1 region))
    (def len (List ref 2 region))
    (def magic (List map (fn (_ k) (%sd-byte buf (+ at k))) (List range 0 4)))
    (def rsid (= (first magic) 82))
    (unless (if (< 0x76 len) (if (List includes? (first magic) (list 80 82)) (equal? (rest magic) (list 83 73 68)) #f) #f)
      (%sd-fail "not a SID file"))
    (def offset (%sd-u16 buf (+ at 6)))
    (def load0 (%sd-u16 buf (+ at 8)))
    (def load (if (= load0 0) (+ (%sd-byte buf (+ at offset)) (* 256 (%sd-byte buf (+ (+ at offset) 1)))) load0))
    (def from (+ at (+ offset (if (= load0 0) 2 0))))
    (def init0 (%sd-u16 buf (+ at 10)))
    (def init (if (= init0 0) load init0))
    (def play (%sd-u16 buf (+ at 12)))
    (def songs (%sd-at-least 1 (%sd-u16 buf (+ at 14))))
    (def start (%sd-at-least 1 (%sd-u16 buf (+ at 16))))
    (def which (if (< 0 tune) tune start))
    (when (< songs which) (%sd-fail (Str8 append "the SID file's tunes are 1 to " (Str8 str songs))))
    (def speed (+ (* 65536 (%sd-u16 buf (+ at 18))) (%sd-u16 buf (+ at 20))))
    (def cia (if rsid #f (not (= 0 (int& (int>> speed (- (if (< 32 which) 32 which) 1)) 1)))))
    (def ntsc (if (< 0x7B offset) (= (int& (int>> (%sd-u16 buf (+ at 0x76)) 2) 3) 2) #f))
    (def mem (%memory))
    (def m (str->ptr mem))
    (List for-each (fn (_ k) (when (< (+ load k) 65536) (%poke! m (+ load k) (%sd-byte buf (+ from k)))))
      (List range 0 (- (+ at len) from)))
    (List for-each (fn (_ base) (when (= 0 (%peek m base)) (List for-each (fn (_ k) (%poke! m (+ base k) (List ref k (list 104 168 104 170 104 64)))) (List range 0 6))))
      (list 0xEA31 0xEA81))
    (%poke! m 1 0x37)
    (def c (Vector make 15 0))
    (%w! c 3 255) (%w! c 6 1) (%w! c 14 1)
    (%call! c m init (- which 1) 2000000)
    (def kernal (not (= 0 (int& (%peek m 1) 2))))
    (def handler (if kernal (%word m 0x314 0x315) (%word m 0xFFFE 0xFFFF)))
    (def timer (%r c 12))
    (def frame-us (match ((if (if cia #t (if rsid (= play 0) #f)) (< 0 timer) #f) (int/ (* timer 1000000) 985248))
                         (cia 16667)
                         (ntsc 16667)
                         (#t 20000)))
    (def n (int/ (* seconds 1000000) frame-us))
    (def every (int/ 10000000 frame-us))
    (def out (str-make (int* (%sd-at-least 1 n) %frame-size)))
    (def at0 (str->ptr out))
    ((fn (self f)
       (when (int< f n)
         (do (when (int= 0 (int% f 4)) (Heap collect))
             (when (if (null? say) #f (if (int< 0 f) (int= 0 (int% f every)) #f))
               (say (Str8 append "played " (%sd-clock (int/ (int* f frame-us) 1000000)) " of " (%sd-clock seconds))))
             (%w! c 11 0)
             (if (= play 0) (%irq! c m handler kernal 200000) (%call! c m play 0 200000))
             (%snapshot! c m (%fr at0 f))
             (self (int+ f 1)))))
     0)
    (list frame-us out n)))

; SECONDS as M:SS.
(def %sd-clock (fn (_ s) (Str8 append (Str8 str (int/ s 60)) ":" (if (int< (int% s 60) 10) "0" "") (Str8 str (int% s 60)))))

(def %sd-at-least (fn (_ n x) (if (< x n) n x)))
(def %sd-at-most (fn (_ n x) (if (< n x) n x)))

; --- pitches -------------------------------------------------------------------

; The SID's frequency register for each semitone C0 to B7 (on PAL's clock).
(def %pitches
  (Vector from-list
    (List map (fn (_ s) (int/ (* (int<< (List ref (int% s 12) (list 16352 17324 18354 19445 20602 21827 23125 24500 25957 27500 29135 30868)) (int/ s 12)) 16777216) 985248000))
      (List range 0 96))))

; A frequency register's pitch, in cents above C0; nil for 0.
(def %cents
  (fn (_ f)
    (if (int< f 1) ()
      ; S, the highest semitone not above F (C0 below it), by halves of LO to HI.
      ((fn (_ s)
         ((fn (_ lo hi) (int+ (int* s 100) (if (if (int< f lo) #t (int= hi lo)) 0 (int/ (int* 100 (int- f lo)) (int- hi lo)))))
          (Vector ref s %pitches) (Vector ref (if (int= s 95) 95 (int+ s 1)) %pitches)))
       ((fn (self lo hi)
          (if (int= lo hi) lo
            ((fn (_ mid) (if (int< f (Vector ref mid %pitches)) (self lo (int- mid 1)) (self mid hi)))
             (int/ (int+ (int+ lo hi) 1) 2))))
        0 95)))))

; --- frames to rows --------------------------------------------------------------

; FRAMES is the address of the frames' bytes, %frame-size a frame; FR
; the address of one, and register K of it.
(def %fr (fn (_ frames f) (int+ frames (int* f %frame-size))))
(def %fb (fn (_ fr k) (int& (ptr-ref fr k 1) 255)))

(def %v-gate (fn (_ fr v) (int& (%fb fr (int+ (int* v 7) 4)) 1)))
(def %v-ctrl (fn (_ fr v) (%fb fr (int+ (int* v 7) 4))))
(def %v-freq (fn (_ fr v) (int| (%fb fr (int* v 7)) (int<< (%fb fr (int+ (int* v 7) 1)) 8))))
(def %v-wave
  (fn (_ ctrl)
    (match ((int< 0 (int& ctrl 128)) "noise") ((int< 0 (int& ctrl 64)) "pulse") ((int< 0 (int& ctrl 32)) "saw")
           ((int< 0 (int& ctrl 16)) "triangle") (#t ()))))

; Whether voice V starts a note in frame F of FRAMES, its gate on and
; either off the frame before or written off in between.
(def %rise?
  (fn (_ frames f v)
    (def fr (%fr frames f))
    (if (int= (%v-gate fr v) 0) #f
      (if (null? (%v-wave (%v-ctrl fr v))) #f
        (if (int< 0 (int& (%v-ctrl fr v) 8)) #f
          (if (int= f 0) #t
            (if (int= (%v-gate (%fr frames (int- f 1)) v) 0) #t
              (not (int= 0 (int& (%fb fr 25) (int<< 1 v)))))))))))

(def %gcd (fn (self a b) (if (int= b 0) a (self b (int% a b)))))

; The frames of the N FRAMES voice V starts a note in, in order.  A test
; leaves a few hundred objects behind, so the heap is collected every
; 1024 frames: a ten-minute tune is 32250 of them a voice.
(def %sd-rises
  (fn (_ frames n v)
    ((fn (self f acc)
       (if (int< f n)
         (do (when (int= 0 (int% f 1024)) (Heap collect))
             (self (int+ f 1) (if (%rise? frames f v) (pair f acc) acc)))
         (List reverse acc)))
     0 ())))

; The time between each of RS, frames in order, and the next.
(def %sd-gaps
  (fn (_ rs)
    ((fn (self xs acc)
       (if (null? (rest xs)) (List reverse acc)
         (self (rest xs) (pair (int- (first (rest xs)) (first xs)) acc))))
     rs ())))

; The envelope's times, as the Commodore 64 Programmer's Reference Guide
; gives them: attack, a climb from 0 to the peak, and decay or release, a
; fall from the peak to 0, in ms.
(def %attack-ms (list 2 8 16 24 38 56 68 80 100 250 500 800 1000 3000 5000 8000))
(def %decay-ms (list 6 24 48 72 114 168 204 240 300 750 1500 2400 3000 9000 15000 24000))

; The envelope is a counter, 0 to 255, stepped at its rate's pace: up by
; one a step in the attack, down by one in the decay and the release, a
; fall's steps each taking longer as the counter gets lower.  Its pace is
; divided by 1 above 93, then by 2, 4, 8, 16 and 30 from 93, 54, 26, 14
; and 6 down, a straight-line exponential (reSID's envelope.cc, its
; period measured on the chip by sampling ENV3).  Each is (LOW .
; DIVIDER): the counter's values above LOW and up to the one before's.
(def %sd-fall (list (pair 93 1) (pair 54 2) (pair 26 4) (pair 14 8) (pair 6 16) (pair 0 30)))

; Counters here are in thousandths of a step, 0 to %sd-top.
(def %sd-top 255000)

; The divided steps a fall takes from counter C down to D, in thousandths.
(def %sd-cost
  (fn (_ c d)
    (first (List fold (fn (_ acc seg)
                        (def hi (if (int< c (rest acc)) c (rest acc)))
                        (def lo (if (int< (int* 1000 (first seg)) d) d (int* 1000 (first seg))))
                        (pair (int+ (first acc) (if (int< lo hi) (int* (int- hi lo) (rest seg)) 0)) (int* 1000 (first seg))))
             (pair 0 %sd-top) %sd-fall))))

; The divided steps of a whole fall, 255 to 0: what a decay or release
; time is the length of.
(def %sd-fall-steps (int/ (%sd-cost %sd-top 0) 1000))

; Counter C after a fall of BUDGET thousandths of a divided step, not
; below FLOOR.
(def %sd-sink
  (fn (_ c budget floor)
    (first (List fold (fn (_ acc seg)
                        (def at (first acc))
                        (def left (rest acc))
                        (def to (if (int< (int* 1000 (first seg)) floor) floor (int* 1000 (first seg))))
                        (if (if (int< to at) (int< 0 left) #f)
                          ((fn (_ cost) (if (int< left cost) (pair (int- at (int/ left (rest seg))) 0) (pair to (int- left cost))))
                           (int* (int- at to) (rest seg)))
                          acc))
             (pair c budget) %sd-fall))))

; Voice V's attack, decay and release in frame FR, ms each, and its
; sustain as a counter.
(def %v-adsr
  (fn (_ fr v)
    (def ad (%fb fr (int+ (int* v 7) 5)))
    (def sr (%fb fr (int+ (int* v 7) 6)))
    (list (List ref (int>> ad 4) %attack-ms) (List ref (int& ad 15) %decay-ms) (List ref (int& sr 15) %decay-ms)
          (int* (int* 17 (int>> sr 4)) 1000))))

; Voice V's counter C, ATTACKING or not, after frame FR of US: with the
; gate on a climb at the attack's pace, its peak the start of the decay to
; the sustain; off, the release.  Answers (C . ATTACKING).
(def %sd-step
  (fn (_ fr v c attacking us)
    (def adsr (%v-adsr fr v))
    (def sink (fn (_ c us ms floor) (%sd-sink c (int/ (int* %sd-fall-steps us) ms) floor)))
    (if (int= 0 (%v-gate fr v)) (pair (sink c us (List ref 2 adsr) 0) #f)
      (if attacking
        ((fn (_ need) (if (int< us need) (pair (int+ c (int/ (int* 255 us) (first adsr))) #t)
                        (pair (sink %sd-top (int- us need) (List ref 1 adsr) (List ref 3 adsr)) #f)))
         (int* (int/ (int- %sd-top c) 255) (first adsr)))
        (pair (sink c us (List ref 1 adsr) (List ref 3 adsr)) #f)))))

; The envelope voice V's notes start with in frame FR, its points (MS
; PCT): its attack's climb to the peak, then its decay to the sustain
; through the points its fall's pace changes at, straight between, as the
; counter falls.
(def %sd-env
  (fn (_ fr v)
    (def adsr (%v-adsr fr v))
    (def a (first adsr))
    (def s (List ref 3 adsr))
    (def at (fn (_ c) (int+ a (int/ (int* (int/ (%sd-cost %sd-top c) 1000) (List ref 1 adsr)) %sd-fall-steps))))
    (def pct (fn (_ c) (int/ (int* c 100) %sd-top)))
    (List append (list (list 0 0) (list a 100))
      (List map (fn (_ seg) (list (at (int* 1000 (first seg))) (pct (int* 1000 (first seg)))))
        (List filter (fn (_ seg) (if (int< s (int* 1000 (first seg))) (int< (first seg) 255) #f)) %sd-fall))
      (if (int= s %sd-top) () (list (list (at s) (pct s)))))))

; The level of envelope PTS, (MS PCT) each, at T ms, in thousandths of a
; percent, straight between points and held after the last.
(def %sd-env-at
  (fn (self pts t)
    (match ((null? (rest pts)) (int* 1000 (List ref 1 (first pts))))
           ((int< t (first (first (rest pts))))
             ((fn (_ a b)
                (def span (int- (first b) (first a)))
                (if (int< span 1) (int* 1000 (List ref 1 b))
                  (int+ (int* 1000 (List ref 1 a)) (int* (int- (List ref 1 b) (List ref 1 a)) (int/ (int* 1000 (int- t (first a))) span)))))
              (first pts) (first (rest pts))))
           (#t (self (rest pts) t)))))

; Whether voice V is heard in frame FR: a wave, and no test bit.
(def %v-heard? (fn (_ fr v) (if (null? (%v-wave (%v-ctrl fr v))) #f (int= 0 (int& (%v-ctrl fr v) 8)))))

; The tail of the note voice V starts in frame RISE and lets go in frame
; FALL of the N FRAMES, at US a frame: (STOP KNOTS LEVELS).  The counter
; is followed frame by frame from the note's start, each frame at its own
; attack, decay, sustain and release, as a driver ends a note early by
; writing a quick release.  STOP is the frame the tail ends in: where its
; level is spent, at the voice's next note, or where it has no wave;
; KNOTS the frames from FALL its fall changes pace at, a divider or a
; release of its own; LEVELS the counter at the start of each frame from
; RISE to STOP.
(def %sd-tail
  (fn (_ frames n rise fall v us)
    (def seg (fn (_ c) (List index-of #t (List map (fn (_ s) (int< (int* 1000 (first s)) c)) %sd-fall))))
    (def rel (fn (_ k) (int& (%fb (%fr frames k) (int+ (int* v 7) 6)) 15)))
    ((fn (self k c attacking levels knots)
       (def on (if (int< k n) (if (int< k fall) #t (if (%v-heard? (%fr frames k) v) (if (int= k fall) #t (not (%rise? frames k v))) #f)) #f))
       (if (if on (if (int< k fall) #t (int< 0 c)) #f)
         ((fn (_ next)
            (self (int+ k 1) (first next) (rest next) (pair c levels)
                  (if (int= k fall) (list k)
                    (if (if (int< fall k) (if (equal? (seg c) (seg (first levels))) (int= (rel k) (rel (int- k 1))) #f) #t) knots (pair k knots)))))
          (%sd-step (%fr frames k) v c attacking us))
         (list k (List reverse knots) (Vector from-list (List reverse (pair c levels))))))
     rise 0 #t () ())))

; How PS, the pitches of a row's frames in cents, move: (CENTRE SPREAD
; CROSSINGS STEPPED PERIOD), CENTRE midway between the highest and the
; lowest, SPREAD between them, CROSSINGS the frames they pass the centre
; in, STEPPED whether a frame is a semitone or more from the one before,
; and PERIOD the frames of a swing there and back, from its crossings.
(def %sd-swing
  (fn (_ ps)
    (def hi (List fold (fn (_ a p) (if (int< a p) p a)) (first ps) ps))
    (def lo (List fold (fn (_ a p) (if (int< p a) p a)) (first ps) ps))
    (def centre (int/ (int+ hi lo) 2))
    ; (K SIDE AT ...): the frame, the side of the centre last seen, each crossing's frame.
    (def crossed
      (List fold (fn (_ acc p)
                   (def was (List ref 1 acc))
                   (def side (match ((int< p centre) -1) ((int< centre p) 1) (#t was)))
                   (pair (int+ (first acc) 1) (pair side (if (if (int= 0 was) #t (int= side was)) (rest (rest acc)) (pair (first acc) (rest (rest acc)))))))
        (list 0 0) ps))
    (def at (rest (rest crossed)))
    (def stepped
      (first (List fold (fn (_ acc p) (pair (if (first acc) #t (not (int< (%sd-dist p (rest acc)) 100))) p))
               (pair #f (first ps)) ps)))
    (list centre (int- hi lo) (List length at) stepped
          (if (int< (List length at) 2) ()
            (%sd-at-least 2 (int/ (int* 2 (int- (first at) (List ref (int- (List length at) 1) at))) (int- (List length at) 1)))))))
(def %sd-dist (fn (_ a b) (if (int< a b) (int- b a) (int- a b))))

; Whether SWING (of %sd-swing, or nil) wobbles: less than a semitone
; either way of its centre, more than a little, and by no step of one.
(def %sd-wobbles?
  (fn (_ swing) (if (null? swing) #f (if (int< (List ref 1 swing) 200) (if (int< 10 (List ref 1 swing)) (not (List ref 3 swing)) #f) #f))))

; The shortest period OS repeats with, seen at least twice, or nil.
(def %sd-cycle
  (fn (_ os)
    (def len (List length os))
    (def v (Vector from-list os))
    (List find (fn (_ p) (List all? (fn (_ i) (int= (Vector ref i v) (Vector ref (int+ i p) v))) (List range 0 (int- len p))))
      (List range 1 (int+ 1 (int/ len 2))))))

; Voice V's pulse width in frame FR, a percentage.
(def %v-width
  (fn (_ fr v)
    (%sd-at-least 1 (int/ (int* (int| (%fb fr (int+ (int* v 7) 2)) (int<< (int& (%fb fr (int+ (int* v 7) 3)) 15) 8)) 100) 4096))))

; Whether voice V goes through the filter in frame FR, and the filter
; lets something through: a mode of low, band or high.
(def %v-filtered? (fn (_ fr v) (if (int< 0 (int& (%fb fr 23) (int<< 1 v))) (int< 0 (int& (%fb fr 24) 112)) #f)))

; The filter's cut-off in frame FR in hertz: its 11 bits, straight from
; 30 Hz to 12 kHz, as the 8580's.
(def %sd-hz (fn (_ fr) (int+ 30 (int/ (int* (int| (int& (%fb fr 21) 7) (int<< (%fb fr 22) 3)) 11970) 2047))))

; The SID's noise is a shift register stepped each time bit 19 of the
; voice's 24-bit phase rises (reSID's wave.h): 2^4 steps a cycle of its
; frequency, each held until the next.  The mixer's noise is 2^15 words
; a cycle, each held (Mixer wave): the noise detuned by the 11 octaves
; between them steps as the SID's does, a drum pitched by its note.
(def %sd-noise-bits (int- 24 20))
(def %mixer-noise-bits 15)
(def %sd-noise-detune (int* -1200 (int- %mixer-noise-bits %sd-noise-bits)))

; An instrument's props from voice V in frame FR, but for a pulse's
; width and a filter's cut-off, which are its notes' means and move in
; their cells.  Its envelope is the SID's (see %sd-env).  Its release is
; the SID's quickest: a note's tail is in its cells, faded to its end.  The filter's resonance, 0 to 15, is a
; Q from 0.707 to 1.707, as reSID has it: the mixer's RES 31 to 75.
(def %sd-props
  (fn (_ fr v)
    (def ctrl (%v-ctrl fr v))
    (def wave (%v-wave ctrl))
    (def mode (%fb fr 24))
    (def passes (List filter (fn (_ p) (int< 0 (int& mode (first p)))) (list (pair 16 "low") (pair 32 "band") (pair 64 "high"))))
    (Str8 append "(wave " wave ")" (if (str=? wave "noise") (Str8 append " (detune " (Str8 str %sd-noise-detune) ")") "")
      " (env " (Str8 join " " (List map (fn (_ p) (Str8 append "(" (Str8 str (first p)) " " (Str8 str (List ref 1 p)) ")")) (%sd-env fr v))) ")"
      " (release " (Str8 str (first %decay-ms)) ")"
      (if (%v-filtered? fr v)
        (Str8 append " (res " (Str8 str (int+ 31 (int/ (int* (int>> (%fb fr 23) 4) 44) 15))) ")"
                     " (pass " (Str8 join " " (List map rest passes)) ")")
        ""))))

; The rows of voice V: (CELLS INSTRUMENTS), row R from frame START + R *
; SPAN / UNITS, RISEN the frame each row's note starts in or nil,
; INSTRUMENTS the props of each note's in the order first heard, each
; cell's note named by its index among them as (INDEX . CELL).  A note
; is held through its tail and faded over it.  SAY, when not nil, is
; given a line of how far it has come every thirty seconds of the tune.
(def %voice-rows
  (fn (_ frames n start span units rows v us risen say)
    (def cells (Vector make rows "."))
    (def every (%sd-at-least 1 (int/ (int* 30000000 units) (int* span us))))
    (Heap collect)
    ; The props of each instrument, and the widths of its notes, latest first.
    (def props (Vector make 2 ()))
    (def inst-of
      (fn (_ p w)
        (def i ((fn (_ i) (if (null? i) (do (Vector set! 0 (List append (Vector ref 0 props) (list p)) props)
                                           (Vector set! 1 (List append (Vector ref 1 props) (list ())) props)
                                           (int- (List length (Vector ref 0 props)) 1))
                              i))
                (List index-of p (Vector ref 0 props))))
        (Vector set! 1 (List map (fn (_ k) ((fn (_ ws) (if (int= k i) (pair w ws) ws)) (List ref k (Vector ref 1 props))))
                         (List range 0 (List length (Vector ref 1 props))))
          props)
        i))
    (def pulse "(wave pulse)")
    ; WS each note's (WIDTH . HZ): a pulse's mean width, and a filtered
    ; voice's mean cut-off.
    (def mean (fn (_ ws f) (int/ (List fold (fn (_ a w) (int+ a (f w))) 0 ws) (List length ws))))
    (def text
      (fn (_ p ws)
        (def cut (if (null? (Str8 index-of " (res " p)) "" (Str8 append " (cutoff (0 " (Str8 str (mean ws rest)) "))")))
        (if (if (int< 11 (str-byte-len p)) (str=? (Str8 sub 0 12 p) pulse) #f)
          (Str8 append pulse " (width (0 " (Str8 str (mean ws first)) "))"
                       (Str8 sub 12 (int- (str-byte-len p) 12) p) cut)
          (Str8 append p cut))))
    ; Each frame's pitch, found once, two bytes a frame: 0 until it is, 1
    ; for none, else its cents and 2.  A buffer, as a vector of a slot a
    ; frame is filled a slot at a time, leaving a heap of garbage.
    (def memo (str-make (int* 2 (%sd-at-least 1 n))))
    (def mp (str->ptr memo))
    (%mem-set mp 0 (int* 2 (%sd-at-least 1 n)))
    (def pitch (fn (_ f) ((fn (_ p) (match ((int= p 0) ((fn (_ c) (ptr-set! mp (int* 2 f) (if (null? c) 1 (int+ c 2)) 2) c) (%cents (%v-freq (%fr frames f) v))))
                                           ((int= p 1) ())
                                           (#t (int- p 2))))
                          (int& (ptr-ref mp (int* 2 f) 2) 65535))))
    ; The moves of a row playing from frame FR0 to FR1 (nil past the tune's
    ; end), the note struck in it when STRUCK at BASE cents: a pulse's
    ; width and a filtered voice's cut-off from where they start, on a
    ; struck row, to where the next row finds them; and on a struck row,
    ; a ring (on a triangle, as the SID rings only that) and a sync by
    ; the voice before it, its frequency's cents from the note's.
    ; Answers (WIDTH HZ AFTER): on a struck row the width and cut-off the
    ; note starts at (nil where it has none), kept apart for its cell to
    ; name only where they are not its instrument's; AFTER the rest.
    (def moves
      (fn (_ fr0 fr1 struck base)
        (def ctrl (%v-ctrl fr0 v))
        (def pulsed (int< 0 (int& ctrl 64)))
        (def filtered (%v-filtered? fr0 v))
        (def width (fn (_ fr) (%v-width fr v)))
        (def to
          (fn (_ on letter at)
            (if (if on (if (null? fr1) #f (not (int= (at fr1) (at fr0)))) #f) (Str8 append "/" letter (Str8 str (at fr1))) "")))
        (def theirs (%cents (%v-freq fr0 (int% (int+ v 2) 3))))
        (def by (if (null? theirs) "" (Str8 str (int- theirs base))))
        (list (if (if struck pulsed #f) (width fr0) ())
              (if (if struck filtered #f) (%sd-hz fr0) ())
              (Str8 append
                (to pulsed "w" width)
                (to filtered "o" %sd-hz)
                (if (if struck (if (null? theirs) #f (if (int< 0 (int& ctrl 4)) (equal? (%v-wave ctrl) "triangle") #f)) #f) (Str8 append "/x" by) "")
                (if (if struck (if (null? theirs) #f (int< 0 (int& ctrl 2))) #f) (Str8 append "/y" by) "")))))
    ; Per row: whether a note sounds, the frame its tail ends in once let
    ; go, its base in cents, its pitch with its slides, the arpeggio
    ; playing, whether the last row slid, its vibrato's period or #f, the
    ; frame it started in, and whether it is noise.
    (def noise? (fn (_ k) (equal? (%v-wave (%v-ctrl (%fr frames k) v)) "noise")))
    ; The frames from A to B of the note started in NR, noise or not as
    ; NOISY: up to its next note, and to STP when it is known.
    (def note-frames
      (fn (_ a b stp nr noisy)
        (List filter (fn (_ k) (if (null? stp) #t (int< k stp)))
          ((fn (self k acc)
             (if (if (int< k b) (if (int< k n) (if (int< nr k) (not (%rise? frames k v)) #t) #f) #f)
               (self (int+ k 1) (if (if (int< k 0) #t (if (int< k nr) #t (not (equal? noisy (noise? k))))) acc (pair k acc)))
               (List reverse acc)))
           a ()))))
    ((fn (self r on stop0 base at arp slid vib0 nrise0 nnoise0 ntone0 knots0 prod0)
       (when (int< r rows)
         (do (when (int= 0 (int% r 8)) (Heap collect))
             (when (if (null? say) #f (if (int< 0 r) (int= 0 (int% r every)) #f))
               (say (Str8 append "voice " (Str8 str (int+ v 1)) " of 3: " (%sd-clock (int/ (int* (int/ (int* r span) units) us) 1000000)) " of " (%sd-clock (int/ (int* n us) 1000000)))))
             (def f (int+ start (int/ (int* r span) units)))
             (def f1 (int+ start (int/ (int* (int+ r 1) span) units)))
             (def f2 (int+ start (int/ (int* (int+ r 2) span) units)))
             (def fs (List filter (fn (_ k) (if (int< k n) (not (int< k 0)) #f)) (List range f f1)))
             ; A note's pitch and sound are its first frame's with a frequency and
             ; a tone: a driver may open the gate before it sets one, or strike a
             ; drum with a frame of noise.  A note of noise alone is noise, and one
             ; with no frequency by the end of the next row is not struck.
             (def rise0 (Vector ref r risen))
             (def seen (if (null? rise0) () (List filter (fn (_ k) (not (null? (pitch k)))) (List range rise0 (if (int< f2 n) f2 n)))))
             (def tone ((fn (_ t) (if (null? t) (if (null? seen) () (first seen)) t)) (List find (fn (_ k) (not (noise? k))) seen)))
             (def rise (if (null? tone) () rise0))
             (def struck (not (null? rise)))
             (def held (if struck #t on))
             (def from (List filter (fn (_ k) (if struck (not (int< k rise)) #t)) fs))
             (def fall (if (if held (if struck #t (null? stop0)) #f) (List find (fn (_ k) (int= 0 (%v-gate (%fr frames k) v))) from) ()))
             (def nrise (if struck rise nrise0))
             (def ntone (if struck tone ntone0))
             (def tail (if (null? fall) () (%sd-tail frames n nrise fall v us)))
             (def stop (if (null? fall) (if struck () stop0) (first tail)))
             (def end (if (null? stop) () (if (int< stop f1) stop ())))
             ; The tail's fades, (ROW . PCT) each: from each row its fall
             ; changes pace in, to the level the counter is at when the next
             ; such row starts, or at the tail's end, as a share of the level
             ; the note's envelope is at then.
             (def frame-of (fn (_ q) (int+ start (int/ (int* q span) units))))
             (def row-of (fn (_ k) ((fn (self q) (if (int< k (frame-of (int+ q 1))) q (self (int+ q 1)))) r)))
             (def knots
               (if (null? tail) (if struck () knots0)
                 (if (int< fall stop)
                   ((fn (_ rs)
                      (def env (%sd-env (%fr frames ntone) v))
                      (def share
                        (fn (_ e)
                          (def lm (int/ (int* (Vector ref (int- e nrise) (List ref 2 tail)) 100) 255))
                          (def em (%sd-env-at env (int/ (int* (int- e nrise) us) 1000)))
                          (if (int< em 1) 0 (%sd-at-most 100 (int/ (int* lm 100) em)))))
                      ((fn (self rs acc)
                         (if (null? rs) (List reverse acc)
                           (self (rest rs) (pair (pair (first rs) (share (if (null? (rest rs)) stop (frame-of (first (rest rs)))))) acc))))
                       rs ()))
                    (List fold (fn (_ acc k) ((fn (_ q) (if (if (null? acc) #f (int= q (List ref -1 acc))) acc (List append acc (list q)))) (row-of k)))
                      () (List ref 1 tail)))
                   ())))
             (def nnoise (if struck (noise? tone) nnoise0))
             ; A tone's pitch is not taken from its frames of noise, a drum's
             ; strike, whose frequency is no note.
             (def heard (List filter (fn (_ k) (if nnoise #t (not (noise? k)))) (if (null? end) from (List filter (fn (_ k) (int< k end)) from))))
             ; The row's motion: a wobble of less than a semitone either way is a
             ; vibrato, started where it first crosses its centre twice, found
             ; over the row and a row either side of the note's; small steps are
             ; a slide, and steps of a semitone or more an arpeggio.
             (def ps (List filter (fn (_ p) (not (null? p))) (List map pitch heard)))
             (def swing (if (null? ps) () (%sd-swing ps)))
             (def w (int- f1 f))
             (def around (fn (_ a b) ((fn (_ qs) (if (null? qs) () (%sd-swing qs)))
                                      (List filter (fn (_ p) (not (null? p))) (List map pitch (note-frames (int- a w) (int+ b w) stop nrise nnoise))))))
             ; The row's own motion where it wobbles across its centre twice; else,
             ; where it has no step of a semitone, that of the wider frames.
             (def motion (fn (_ sw a b) (match ((null? sw) ())
                                              ((if (%sd-wobbles? sw) (int< 1 (List ref 2 sw)) #f) sw)
                                              ((List ref 3 sw) sw)
                                              (#t (around a b)))))
             (def wide (if held (motion swing f f1) ()))
             (def was-vib (if struck #f vib0))
             (def wobbles (%sd-wobbles? wide))
             (def vib (if wobbles (if was-vib #t (int< 1 (List ref 2 wide))) #f))
             ; The vibrato's period, kept to end it with: a vibrato of no depth.
             (def vib-per (if vib (if was-vib was-vib (List ref 4 wide)) #f))
             (def vib-fx (match ((if vib (not was-vib) #f)
                                 (Str8 append "/v" (Str8 str (int/ (List ref 1 wide) 2)) ","
                                   (Str8 str (List ref 4 wide))))
                                ((if was-vib (not vib) #f) (Str8 append "/v0," (Str8 str was-vib)))
                                (#t "")))
             (def p-note (if struck (if vib (first wide) (pitch tone)) ()))
             ; A fade is a share of the fades before it in the note, the
             ; product the tracker takes of them, so each is the share that
             ; brings the product nearest its level; a row that holds after a
             ; fade says so, so the fade before it ends with its row.
             (def prod (if struck 100 prod0))
             (def here (if (null? knots) () (if (int= (first (first knots)) r) (rest (first knots)) ())))
             (def f-pct (if (if (null? here) #t (int< prod 1)) () (%sd-at-most 100 (int/ (int+ (int* here 100) (int/ prod 2)) prod))))
             (def prod1 (if (null? f-pct) prod (int/ (int* prod f-pct) 100)))
             (def fade (if (null? f-pct) "" (if (if (int= f-pct 100) (int= prod 100) #f) "" (Str8 append "/f" (Str8 str f-pct)))))
             (def knots1 (if (null? here) knots (rest knots)))
             (def cut (if (null? end) "" (if (if (not struck) (int= end f) #f) "" (Str8 append "/c" (Str8 str (int- end f))))))
             (def head
               (match (struck
                        (Str8 append (song-note-name (int/ (int+ p-note 50) 100)) (if (int< f rise) (Str8 append "/d" (Str8 str (int- rise f))) "") fade cut))
                      ((not held) ".")
                      ((if (null? end) #f (int= end f)) "-")
                      (#t (Str8 append "." fade cut))))
             (def now-on (if held (null? end) #f))
             (def now-base (if struck (int* 100 (int/ (int+ p-note 50) 100)) base))
             (def now-at (if struck now-base at))
             (def was-arp (if struck () arp))
             (def was-slid (if struck #f slid))
             (def playing (if held (not (null? heard)) #f))
             ; The pitches of the row's frames, in semitones from the note's base.
             (def steps (if playing (List map (fn (_ k) ((fn (_ p) (if (null? p) 0 (int/ (int+ (int- p now-base) 1250) 100))) (pitch k))) heard) ()))
             (def offsets (List map (fn (_ s) (int- s 12)) steps))
             ; An arpeggio repeats, or is a chord of the note and at most two more,
             ; as a tracker's is; steps that do neither are a slide.
             (def distinct (fn (_ os) (List filter (fn (_ o) (not (int= o 0))) (List fold (fn (_ acc o) (if (List includes? o acc) acc (List append acc (list o)))) () os))))
             (def cycle (%sd-cycle offsets))
             (def chord (if (null? cycle) (if (int< (List length (distinct offsets)) 3) (distinct offsets) ()) (distinct (List take cycle offsets))))
             (def arpeggio (if (if (if vib #f (if (null? swing) #f (List ref 3 swing))) (List any? (fn (_ o) (not (int= o (first offsets)))) offsets) #f)
                             chord
                             ()))
             (def next-ps (List filter (fn (_ p) (not (null? p))) (List map pitch (note-frames f1 f2 stop nrise nnoise))))
             (def next-swing (if (null? next-ps) () (motion (%sd-swing next-ps) f1 f2)))
             (def next-p (if (null? next-ps) () (if (%sd-wobbles? next-swing) (first next-swing) (first next-ps))))
             (def slide (if (if now-on (if (null? arpeggio) (if (null? next-p) #f (not (%rise? frames f1 v))) #f) #f)
                          ; Under a vibrato a move no wider than its swing is the swing.
                          ((fn (_ d) (if (int< (%sd-dist d 0) (if vib (%sd-at-least 10 (List ref 1 wide)) 10)) 0 d)) (int- next-p now-at))
                          0))
             (def mv (if playing (moves (%fr frames (if struck tone f)) (if (int< f1 n) (%fr frames f1) ()) struck now-base) (list () () "")))
             (def fx
               (Str8 append
                 vib-fx
                 (match ((not playing) "")
                        ((not (null? arpeggio)) (if (equal? arpeggio was-arp) "" (Str8 append "/a" (Str8 join "," (List map (fn (_ o) (Str8 str o)) arpeggio)))))
                        ((null? was-arp) "")
                        (#t "/a"))
                 (match ((not now-on) "") ((not (int= slide 0)) (Str8 append "/s" (Str8 str slide))) (was-slid "/s0") (#t ""))
                 (List ref 2 mv)))
             ; A struck cell is kept as (HEAD WIDTH HZ FX) until its
             ; instrument's means are known.
             (unless (if (str=? head ".") (str=? fx "") #f)
               (Vector set! r (if (not struck) (pair () (Str8 append head fx))
                                (pair (inst-of (%sd-props (%fr frames tone) v) (pair (%v-width (%fr frames tone) v) (%sd-hz (%fr frames tone))))
                                      (list head (first mv) (List ref 1 mv) fx)))
                 cells))
             (self (int+ r 1) now-on stop now-base (int+ now-at slide) (if now-on arpeggio ()) (not (int= slide 0)) (if now-on vib-per #f) nrise nnoise
                   ntone knots1 prod1))))
     0 #f () 0 0 () #f #f 0 #f 0 () 100)
    ; Each struck cell named: its start's width and cut-off where they are
    ; not its instrument's means.
    (def means (List map (fn (_ ws) (pair (mean ws first) (mean ws rest))) (Vector ref 1 props)))
    (def opening (fn (_ letter at m) (if (if (null? at) #t (int= at m)) "" (Str8 append "/" letter (Str8 str at)))))
    (List for-each
      (fn (_ r)
        ((fn (_ c)
           (when (if (pair? c) (pair? (rest c)) #f)
             ((fn (_ m) (Vector set! r (pair (first c) (Str8 append (List ref 1 c) (opening "w" (List ref 2 c) (first m)) (opening "o" (List ref 3 c) (rest m)) (List ref 4 c)))
                                     cells))
              (List ref (first c) means))))
         (Vector ref r cells)))
      (List range 0 rows))
    (list cells (List map (fn (_ k) (text (List ref k (Vector ref 0 props)) (List ref k (Vector ref 1 props))))
                      (List range 0 (List length (Vector ref 0 props)))))))

; The song a SID file makes: REGION (BUF START LEN) its bytes, NAME the
; song's name, TUNE which of its tunes (0 the one it starts with),
; SECONDS how long it is played, SAY nil or given lines of its progress.
; Raises a label 'value for bytes that are no PSID or RSID file, or a
; tune with no notes.
(def sid-song
  (fn (_ region name tune seconds say)
    (def played (%sd-play region tune seconds say))
    (def frame-us (first played))
    ; The buffer is held here, its address in FRAMES.
    (def store (List ref 1 played))
    (def frames (str->ptr store))
    (def n (List ref 2 played))
    (def rises-of (List map (fn (_ v) (%sd-rises frames n v)) (list 0 1 2)))
    (def rises (List flat-map (fn (_ rs) rs) rises-of))
    (when (null? rises) (%sd-fail "the SID tune plays no notes"))
    (def sorted (List sort < rises))
    (def f0 (first sorted))
    ; The row: SPAN frames to UNITS rows.  Where the notes start a whole
    ; number of frames apart it is what they have in common; where a
    ; driver's frames come a frame late now and then, it is the time
    ; between a voice's notes over how many of the shortest it spans.
    (def g (List fold (fn (_ acc f) (%gcd acc (- f f0))) 0 sorted))
    (Heap collect)
    (def gaps (List flat-map (fn (_ rs) (if (null? rs) () (%sd-gaps rs))) rises-of))
    (def least (if (null? gaps) 0 (List fold (fn (_ a d) (if (< d a) d a)) (first gaps) gaps)))
    (def fit (if (< 1 g) #f (< 1 least)))
    (def span0 (match ((= g 0) 6) ((not fit) g) (#t (List fold (fn (_ a d) (+ a d)) 0 gaps))))
    (def units0 (if fit (List fold (fn (_ acc d) (+ acc (int/ (+ d (int/ least 2)) least))) 0 gaps) 1))
    (def units (* units0 (int/ (+ span0 (- (* 16 units0) 1)) (* 16 units0))))
    (def span (if fit span0 (List find (fn (_ d) (= 0 (int% span0 d))) (List reverse (List range 1 (+ 1 (if (< span0 16) span0 16)))))))
    (def units1 (if fit units 1))
    (def per (%sd-at-least 1 (int/ (+ span (int/ units1 2)) units1)))
    ; A note a frame early is on its row.
    (def row-of (fn (_ f) (int/ (* (if fit (+ f 1) f) units1) span)))
    (def start ((fn (_ k) (- f0 (int/ (* k span) units1))) (row-of f0)))
    (def rows (int/ (+ (* (- n start) units1) (- span 1)) span))
    (def risen (List map (fn (_ rs)
                           (def at (Vector make rows ()))
                           (Heap collect)
                           (List for-each (fn (_ f) ((fn (_ r) (when (if (< r rows) (null? (Vector ref r at)) #f) (Vector set! r f at))) (row-of (- f start)))) rs)
                           at)
                 rises-of))
    (Heap collect)
    (def row-ms (int/ (+ (* span frame-us) (* 500 units1)) (* 1000 units1)))
    (def beat (List find (fn (_ k) ((fn (_ b) (if (< 0 b) (if (< b 1000) (= row-ms (int/ 60000 (* b k))) #f) #f)) (int/ 60000 (* k row-ms))))
                (list 4 3 6 8 2 5 1)))
    (def rpb (if (null? beat) 1 beat))
    (def bpm (%sd-at-least 1 (int/ 60000 (* rpb row-ms))))
    (def voices (List map (fn (_ v) (%voice-rows frames n start span units1 rows v frame-us (List ref v risen) say)) (list 0 1 2)))
    ; Each voice's instruments named for their wave and voice.
    (def named
      (List fold
        (fn (_ acc v)
          (List append acc
            (List map (fn (_ k)
                        (def p (List ref k (List ref 1 (List ref v voices))))
                        (def wave (Str8 sub 6 (- (Str8 index-of ")" p) 6) p))
                        (list v k (Str8 append wave (Str8 str (+ v 1)) (if (= k 0) "" (Str8 append "-" (Str8 str (+ k 1))))) p))
              (List range 0 (List length (List ref 1 (List ref v voices)))))))
        () (list 0 1 2)))
    (def inst-name (fn (_ v k) (List ref 2 (List find (fn (_ e) (if (= (first e) v) (= (List ref 1 e) k) #f)) named))))
    ; A channel an instrument of a voice: the voice's cells where that
    ; instrument plays, and where it does not, its let-go and holds.
    (def columns
      (List flat-map
        (fn (_ v)
          (def cells (first (List ref v voices)))
          (List map
            (fn (_ e)
              (def out (Vector make rows "."))
              (Heap collect)
              ((fn (self r mine)
                 (when (< r rows)
                   (when (= 0 (int% r 256)) (Heap collect))
                   ((fn (_ c)
                      (match ((str? c) (self (+ r 1) mine))
                             ((null? (first c)) (do (when mine (Vector set! r (rest c) out)) (self (+ r 1) mine)))
                             ((= (first c) (List ref 1 e)) (do (Vector set! r (rest c) out) (self (+ r 1) #t)))
                             (#t (do (when mine (Vector set! r "-" out)) (self (+ r 1) #f)))))
                    (Vector ref r cells))))
               0 #f)
              (list (List ref 2 e) #t out))
            (List filter (fn (_ e) (= (first e) v)) named)))
        (list 0 1 2)))
    (when (null? columns) (%sd-fail "the SID tune plays no notes"))
    (score-song name (Str8 append "(bpm " (Str8 str bpm) ") (rows " (Str8 str rpb) ") (ticks " (Str8 str per) ")\n  (limit 90 120)")
      (List map (fn (_ e) (Str8 append "(instrument " (List ref 2 e) " " (List ref 3 e) " (gain 35))")) named)
      columns (* 16 rpb))))

; CODE, a list of bytes, loaded at LOAD and called at ADDR, as a check of
; the 6502: answers (A X Y MEMORY), MEMORY a vector of its 65536 bytes.
(def sid-run
  (fn (_ code load addr)
    (def mem (%memory))
    (def m (str->ptr mem))
    (List for-each (fn (_ k) (%poke! m (+ load k) (List ref k code))) (List range 0 (List length code)))
    (def c (Vector make 15 0))
    (%w! c 3 255) (%w! c 6 1)
    (%call! c m addr 0 100000)
    (list (%r c 0) (%r c 1) (%r c 2) (Vector from-list (List map (fn (_ a) (%peek m a)) (List range 0 65536))))))


(provide tracker/sid sid-song sid-run)
