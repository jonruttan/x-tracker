# Importing
@weight 2

tracker/midi, tracker/sid and tracker/import: a Standard MIDI File or a
C64 SID tune read into a song.  The files are made by the specs:
spec-midi takes a track as a list of (DELTA BYTE ...) events, spec-sid
a tune's 6502 code.

## MIDI

### a track's notes are cells: the note, its velocity as its gain, a let-go where it ends

```tracker
(def one (spec-midi 0 96 (list (list (list 0 255 81 3 7 161 32) (list 0 192 0)
                                     (list 0 144 60 127) (list 96 128 60 0) (list 0 144 64 64) (list 96 128 64 0)
                                     (list 0 144 67 100) (list 96 144 67 0)))))
(spec-lines (song-text (midi-song one "one" 4)))
```
---
```output
(song "one" (bpm 120) (rows 4) (ticks 6)
  (limit 90 120)
  (instrument piano (wave triangle) (cut 80) (env (0 0) (3 80) (300 50) (3000 0)) (release 300) (gain 31))
  (pattern p1
    (piano "C4    .     .     .     E4:50 .     .     .     G4:79 .     .     .     -"))
  (order p1))
```

### channels and programs are instruments, a chord takes a channel a note, and channel 10 is drums

```tracker
(def band (spec-midi 1 96 (list (list (list 0 255 81 3 7 161 32) (list 0 255 88 4 3 2 24 8))
                                (list (list 0 193 33) (list 0 177 7 127) (list 0 177 10 0)
                                      (list 0 145 48 100) (list 0 145 52 100) (list 0 145 55 100)
                                      (list 192 129 48 0) (list 0 129 52 0) (list 0 129 55 0))
                                (list (list 0 153 36 127) (list 0 153 42 90) (list 48 153 42 90) (list 48 153 38 110) (list 0 153 42 90)
                                      (list 48 153 42 90) (list 48 153 36 127)))))
(spec-lines (song-text (midi-song band "band" 4)))
```
---
```output
(song "band" (bpm 120) (rows 4) (ticks 6)
  (limit 90 120)
  (instrument bass (wave triangle) (cut 45) (env (0 0) (5 90) (400 60)) (release 100) (gain 50) (pan -100))
  (instrument kick (wave sine) (note "C2") (env (0 0) (2 95) (140 0)) (bend (0 700) (45 0)) (release 30) (gain 55))
  (instrument snare (env (0 0) (1 60) (30 25) (160 0)) (release 40) (voice (wave noise) (hz 1) (cut 55)) (voice (wave sine) (note "G3") (gain 50)) (gain 35))
  (instrument hat (wave noise) (hz 1) (cut 85) (env (0 0) (1 30) (35 0)) (release 15) (gain 19))
  (pattern p1
    (bass  "G3:79 .     .     .     .     .     .     .     -")
    (bass  "E3:79 .     .     .     .     .     .     .     -")
    (bass  "C3:79 .     .     .     .     .     .     .     -")
    (kick  "C4    .     .     .     .     .     .     .     C4")
    (snare ".     .     .     .     C4:87 .     .     .     .")
    (hat   "C4:71 .     C4:71 .     C4:71 .     C4:71 .     ."))
  (order p1))
```

### a change of tempo keeps its timing: the rows are of real time

```tracker
(def faster (spec-midi 0 96 (list (list (list 0 255 81 3 7 161 32)
                                        (list 0 144 60 100) (list 96 128 60 0)
                                        (list 0 255 81 3 3 208 144)
                                        (list 0 144 62 100) (list 48 128 62 0) (list 0 144 64 100) (list 48 128 64 0)))))
(write (song-patterns (midi-song faster "f" 4)))
```
---
    (("p1" ("piano" "C4:79" "." "." "." "D4:79" "E4:79" "-")))

### a note let go under the sustain pedal sounds until the pedal is up

```tracker
(def pedal (spec-midi 0 96 (list (list (list 0 176 64 127) (list 0 144 60 100) (list 24 128 60 0) (list 72 176 64 0)))))
(write (song-patterns (midi-song pedal "p" 4)))
```
---
    (("p1" ("piano" "C4:79" "." "." "." "-")))

### patterns are four bars, written once; a note held over a pattern's end is struck again

```tracker
(def bars (spec-midi 0 96 (list (list (list 0 255 88 4 1 2 24 8)
                                      (list 0 144 60 100) (list 480 128 60 0) (list 288 144 60 100) (list 480 128 60 0)))))
(def s (midi-song bars "b" 4))
(write (list (song-order s) (List map (fn (_ p) (pair (first p) (List map (fn (_ ch) (Str8 join " " (rest ch))) (rest p)))) (song-patterns s))))
```
---
    (("p1" "p2" "p1" "p3") (("p1" "C4:79 . . . . . . . . . . . . . . .") ("p2" "C4:79 . . . - . . . . . . . . . . .") ("p3" "C4:79 . . . -")))

### what is no MIDI file, of format 2, or of no notes is refused

```tracker
(def fails (fn (_ region) (guard (e (e msg)) (midi-song region "x" 4) "read")))
(write (list (fails (Bytes of-list (list 1 2 3)))
             (fails (spec-midi 2 96 (list (list (list 0 144 60 100)))))
             (fails (spec-midi 0 96 (list (list (list 0 192 5)))))
             (guard (e (e msg)) (import-song (Bytes of-list (list 80 75 3 4 0 0)) "x" 4 0 1 ()))))
```
---
    ("x-tracker: not a MIDI file" "x-tracker: a MIDI file of format 2 is not imported; 0 and 1 are" "x-tracker: the MIDI file has no notes" "x-tracker: not a file import reads: a MIDI file (.mid), a SID file (.sid) or a module (.mod, .s3m, .xm, .it)")

## SID

The tune is a program (spec-sid): its start sets the volume, a pulse
width of 50 and an envelope; each frame's call puts the next of 24
frames of a table on voice 1: C4 and E4 four frames on and two off, G4
B4 D5 a frame each, then C5 held.

### the 6502 adds and subtracts in decimal, shifts, tests bits, and runs the unofficial operations tunes use

```tracker
(def ran (sid-run (list 0xF8 0x18 0xA9 0x19 0x69 0x28 0xD8 0x85 0x10
                        0x38 0xA9 0x50 0xE9 0x70 0x85 0x11
                        0xA9 0x81 0x0A 0x2A 0x85 0x12
                        0xA9 0xC0 0x85 0x13 0x24 0x13 0x08 0x68 0x85 0x14
                        0xA7 0x12 0x60)
                  0x1000 0x1000))
(write (list (List take 3 ran) (List map (fn (_ a) (Vector ref a (List ref 3 ran))) (List range 16 21))))
```
---
    ((5 5 0) (71 224 5 192 240))

### a tune is run, a frame a tick and a row as many frames as its notes are apart

```tracker
(def tune-code
  (List append
    (list 0xA9 0x0F 0x8D 0x18 0xD4 0xA9 0x00 0x85 0xFB 0xA9 0x00 0x8D 0x02 0xD4 0xA9 0x08 0x8D 0x03 0xD4
          0xA9 0x09 0x8D 0x05 0xD4 0xA9 0xA5 0x8D 0x06 0xD4 0x60 0 0)
    (list 0xA6 0xFB 0xE0 0x18 0xB0 0x15 0xBD 0x40 0x10 0x8D 0x00 0xD4 0xBD 0x58 0x10 0x8D 0x01 0xD4
          0xBD 0x70 0x10 0x8D 0x04 0xD4 0xE6 0xFB 0x60 0x60 0 0 0 0)
    (List repeat 6 0x67) (List repeat 6 0xED) (list 0x13 0xDA 0x11 0x13 0xDA 0x11) (List repeat 6 0xCE)
    (List repeat 6 0x11) (List repeat 6 0x15) (list 0x1A 0x20 0x27 0x1A 0x20 0x27) (List repeat 6 0x22)
    (list 0x41 0x41 0x41 0x41 0x40 0x40 0x41 0x41 0x41 0x41 0x40 0x40) (List repeat 12 0x41)))
(spec-lines (song-text (sid-song (spec-sid "PSID" 0x1000 0x1000 0x1020 tune-code) "chip" 0 1 ())))
```
---
```output
(song "chip" (bpm 125) (rows 4) (ticks 6)
  (limit 90 120)
  (instrument pulse1 (wave pulse) (width (0 50)) (env (0 0) (2 100) (86 66)) (release 6) (gain 35))
  (pattern p1
    (pulse1 "C4/f29 E4/f29 G4/a4,7 ./a/s500 ./s0 .  .  .  ."))
  (order p1))
```


### a pulse's width and a filter's cut-off move in the cells, the filter's resonance and modes are the instrument's, and a sync couples the note to the voice before it

One note on voice 1, a pulse through the low-pass at full resonance,
synced to voice 3 an E4 against its C4, its width and its cut-off
climbing a little every frame.

```tracker
(def table (fn (_ f) (List map f (List range 0 24))))
(def sid-set (fn (_ v reg) (list 0xA9 v 0x8D reg 0xD4)))
(def init-code
  (List append (list 0xA9 0x00 0x85 0xFB)
    (sid-set 0x09 0x05) (sid-set 0xA5 0x06) (sid-set 0x00 0x02) (sid-set 0xED 0x0E) (sid-set 0x15 0x0F)
    (sid-set 0xF1 0x17) (sid-set 0x1F 0x18) (sid-set 0x67 0x00) (sid-set 0x11 0x01) (list 0x60)))
(def moving-code
  (List append init-code (List repeat (- 64 (List length init-code)) 0)
    (list 0xA6 0xFB 0xE0 24 0xB0 0x15 0xBD 0x60 0x10 0x8D 0x03 0xD4 0xBD 0x78 0x10 0x8D 0x16 0xD4
          0xBD 0x90 0x10 0x8D 0x04 0xD4 0xE6 0xFB 0x60 0x60 0 0 0 0)
    (table (fn (_ k) (int/ k 2)))
    (table (fn (_ k) (* k 8)))
    (table (fn (_ k) 0x43))))
(spec-lines (song-text (sid-song (spec-sid "PSID" 0x1000 0x1000 0x1040 moving-code) "moving" 0 1 ())))
```
---
```output
(song "moving" (bpm 125) (rows 4) (ticks 6)
  (limit 90 120)
  (instrument pulse1 (wave pulse) (width (0 1)) (env (0 0) (2 100) (86 66)) (release 6) (res 75) (pass low) (cutoff (0 30)) (gain 35))
  (pattern p1
    (pulse1 "C4/w18/o2275/y400 ./w37/o4520 ./w56/o6766 ./w68/o8637 .  .  .  .  ."))
  (order p1))
```


### a note's tail is held and faded to the level its release leaves, cut where the driver ends it, its arpeggio heard

Three notes, a frame's gate each, 13 and 14 frames apart as a driver
that runs a frame late now and then plays them: the first two have their
release ended by a quick one written six frames on, the third rings out
over an arpeggio.

```tracker
(def table (fn (_ f) (List map f (List range 0 40))))
(def tail-note (fn (_ k) (match ((< k 13) 0x1167) ((< k 27) 0x15ED) ((= 0 (int% (- k 27) 2)) 0x1A13) (#t 0x22CE))))
(def tail-code
  (List append
    (list 0xA9 0x0F 0x8D 0x18 0xD4 0xA9 0x00 0x85 0xFB 0xA9 0x00 0x8D 0x02 0xD4 0xA9 0x08 0x8D 0x03 0xD4
          0xA9 0x09 0x8D 0x05 0xD4 0xA9 0xA5 0x8D 0x06 0xD4 0x60 0 0)
    (list 0xA6 0xFB 0xE0 40 0xB0 0x1B 0xBD 0x48 0x10 0x8D 0x00 0xD4 0xBD 0x70 0x10 0x8D 0x01 0xD4
          0xBD 0x98 0x10 0x8D 0x04 0xD4 0xBD 0xC0 0x10 0x8D 0x06 0xD4 0xE6 0xFB 0x60 0x60 0 0 0 0 0 0)
    (table (fn (_ k) (int% (tail-note k) 256)))
    (table (fn (_ k) (int/ (tail-note k) 256)))
    (table (fn (_ k) (if (List includes? k (list 0 13 27)) 0x21 0x20)))
    (table (fn (_ k) (if (if (< 5 k) (< k 13) #f) 0 (if (if (< 19 k) (< k 27) #f) 0 0xA5))))))
(spec-lines (song-text (sid-song (spec-sid "PSID" 0x1000 0x1000 0x1020 tail-code) "tail" 0 1 ())))
```
---
```output
(song "tail" (bpm 74) (rows 3) (ticks 14)
  (limit 90 120)
  (instrument saw1 (wave saw) (env (0 0) (2 100) (86 66)) (release 6) (gain 35))
  (pattern p1
    (saw1 "C4/f0/c7 E4/f0/c8 G4/f0/c10/a5 ."))
  (order p1))
```


### a wobble of less than a semitone is a vibrato, a glide a slide, and the song plays

One note held: a vibrato, a glide down four semitones, the vibrato
again, then a second note.

```tracker
(def table (fn (_ f) (List map f (List range 0 40))))
(def pitches (list 4455 4491 4530 4491 4455 4419 4381 4419 4455 4491 4530 4491 4455 4377 4299 4224 4149 4076 4004 3934
                   3865 3796 3730 3664 3599 3536 3536 3565 3596 3565 3536 3507 3477 3507 3536 3565 3596 3565 3536 3507))
(def vib-code
  (List append
    (list 0xA9 0x0F 0x8D 0x18 0xD4 0xA9 0x00 0x85 0xFB 0xA9 0x00 0x8D 0x02 0xD4 0xA9 0x08 0x8D 0x03 0xD4
          0xA9 0x09 0x8D 0x05 0xD4 0xA9 0xA5 0x8D 0x06 0xD4 0x60 0 0)
    (list 0xA6 0xFB 0xE0 40 0xB0 0x15 0xBD 0x40 0x10 0x8D 0x00 0xD4 0xBD 0x68 0x10 0x8D 0x01 0xD4
          0xBD 0x90 0x10 0x8D 0x04 0xD4 0xE6 0xFB 0x60 0x60 0 0 0 0)
    (List map (fn (_ p) (int% p 256)) pitches)
    (List map (fn (_ p) (int/ p 256)) pitches)
    (table (fn (_ k) (if (= k 38) 0x40 0x41)))))
(def vib-song (sid-song (spec-sid "PSID" 0x1000 0x1000 0x1020 vib-code) "vib" 0 1 ()))
(def path (rest (File temp "/tmp/x-tracker-spec-")))
(def frames (player-render! (player-open () ()) vib-song path))
(File unlink path)
(spec-lines (song-text vib-song))
(write (< 0 frames))
```
---
```output
(song "vib" (bpm 115) (rows 2) (ticks 13)
  (limit 90 120)
  (instrument pulse1 (wave pulse) (width (0 50)) (env (0 0) (2 100) (86 66)) (release 6) (gain 35))
  (pattern p1
    (pulse1 "C4/v29,6 ./v0,6/s-401 ./f51/v29,6/s0 G#3"))
  (order p1))
#t
```


### a note gated before its frequency is set takes its pitch from the next frame, and a drum's frame of noise is no pitch of a tone

```tracker
(def table (fn (_ f) (List map f (List range 0 24))))
(def freq (fn (_ k) (match ((= k 0) 0) ((< k 12) 0x1167) ((= k 12) 0xFFFF) (#t 0x15ED))))
(def drum-code
  (List append
    (list 0xA9 0x0F 0x8D 0x18 0xD4 0xA9 0x00 0x85 0xFB 0xA9 0x00 0x8D 0x02 0xD4 0xA9 0x08 0x8D 0x03 0xD4
          0xA9 0x09 0x8D 0x05 0xD4 0xA9 0xA5 0x8D 0x06 0xD4 0x60 0 0)
    (list 0xA6 0xFB 0xE0 0x18 0xB0 0x15 0xBD 0x40 0x10 0x8D 0x00 0xD4 0xBD 0x58 0x10 0x8D 0x01 0xD4
          0xBD 0x70 0x10 0x8D 0x04 0xD4 0xE6 0xFB 0x60 0x60 0 0)
    (table (fn (_ k) (int% (freq k) 256)))
    (table (fn (_ k) (int/ (freq k) 256)))
    (table (fn (_ k) (match ((= k 11) 0x40) ((= k 12) 0x81) (#t 0x41))))))
(write (song-patterns (sid-song (spec-sid "PSID" 0x1000 0x1000 0x1020 drum-code) "drum" 0 1 ())))
```
---
    (("p1" ("pulse1" "C4/f51" "E4" "./c2" "." ".")))

### a tune with no frame's call has its interrupt's handler called, ended through the KERNAL's

```tracker
(def irq-code
  (List append
    (list 0xA9 0x20 0x8D 0x14 0x03 0xA9 0x10 0x8D 0x15 0x03 0xA9 0x0F 0x8D 0x18 0xD4 0x60) (List repeat 16 0)
    (list 0xA5 0xFB 0xD0 0x16 0xA9 0x67 0x8D 0x00 0xD4 0xA9 0x11 0x8D 0x01 0xD4 0xA9 0x09 0x8D 0x05 0xD4
          0xA9 0x11 0x8D 0x04 0xD4 0xE6 0xFB 0x4C 0x31 0xEA)))
(write (song-patterns (sid-song (spec-sid "RSID" 0x1000 0x1000 0 irq-code) "irq" 0 1 ())))
(write (song-instrument-text (sid-song (spec-sid "RSID" 0x1000 0x1000 0 irq-code) "irq" 0 1 ()) "triangle1"))
```
---
    (("p1" ("triangle1" "C4" "." "." "." "." "." "." "." ".")))"(instrument triangle1 (wave triangle) (env (0 0) (2 100) (162 36) (240 21) (351 10) (446 5) (573 2) (752 0)) (release 6) (gain 35))"

### a voice of noise is detuned 11 octaves, so it steps 16 times a cycle of its note as the SID's does

```tracker
(def noise-code
  (List append
    (list 0xA9 0x0F 0x8D 0x18 0xD4 0x60) (List repeat 26 0)
    (list 0xA5 0xFB 0xD0 0x16 0xA9 0x67 0x8D 0x00 0xD4 0xA9 0x11 0x8D 0x01 0xD4 0xA9 0x09 0x8D 0x05 0xD4
          0xA9 0x81 0x8D 0x04 0xD4 0xE6 0xFB 0x60)))
(write (song-instrument-text (sid-song (spec-sid "PSID" 0x1000 0x1000 0x1020 noise-code) "noise" 0 1 ()) "noise1"))
```
---
    "(instrument noise1 (wave noise) (detune -13200) (env (0 0) (2 100) (162 36) (240 21) (351 10) (446 5) (573 2) (752 0)) (release 6) (gain 35))"

### what is no SID file, a tune it does not have, or one of no notes is refused

```tracker
(def fails (fn (_ region tune) (guard (e (e msg)) (sid-song region "x" tune 1 ()) "read")))
(write (list (fails (Bytes of-list (list 80 83 73 68 0 2)) 0)
             (fails (spec-sid "PSID" 0x1000 0x1000 0x1000 (list 0x60)) 2)
             (fails (spec-sid "PSID" 0x1000 0x1000 0x1000 (list 0x60)) 0)))
```
---
    ("x-tracker: not a SID file" "x-tracker: the SID file's tunes are 1 to 1" "x-tracker: the SID tune plays no notes")

### a tune's length is HVSC's, by its MD5, from a Songlengths.md5 above the file or in $HVSC_BASE

```tracker
(import x/codec/md5)
(def top "/tmp/x-tracker-spec-hvsc")
(List for-each (fn (_ d) (unless (File exists? d) (File mkdir d)))
  (list top (Str8 append top "/DOCUMENTS") (Str8 append top "/MUSICIANS")))
(def sid (spec-write-bytes! (Str8 append top "/MUSICIANS/tune.sid") (spec-sid "PSID" 0x1000 0x1000 0x1000 (list 0x60))))
(def alone (spec-write-bytes! "/tmp/x-tracker-spec-alone.sid" (import-bytes sid)))
(def db (Str8 append top "/DOCUMENTS/Songlengths.md5"))
(def region (import-bytes sid))
(File write-all db (Str8 append "[Database]\r\n; /OTHER.sid\r\n0123456789abcdef0123456789abcdef=9:59\r\n; /MUSICIANS/tune.sid\r\n"
                     (Md5 hex-n (first region) (List ref 2 region)) "=0:05.500 1:02\r\n"))
(Sys setenv "HVSC_BASE" "")
(def above (list (import-sid-seconds sid region 0) (import-sid-seconds sid region 2) (import-sid-seconds sid region 3)))
(def lone (import-sid-seconds alone region 0))
(Sys setenv "HVSC_BASE" top)
(write (list above lone (import-sid-seconds alone region 0)))
(List for-each (fn (_ p) (File unlink p)) (list db sid alone))
(List for-each (fn (_ d) (File rmdir d)) (list (Str8 append top "/DOCUMENTS") (Str8 append top "/MUSICIANS") top))
```
---
    ((6 62 ()) () 6)

## MOD

The module (spec-mod) has two samples: 1 of 4 words at volume 64, its
repeat one word, and 2 of 8 words at volume 32 and finetune 1, its
repeat words 2 to 6.  Place 0 plays pattern 0: C-2 (period 428) of
sample 1 with F03 on channel 1; C-3 (214) of sample 2 with C30 (48) on
channel 2; C#2 (404) of sample 2 with the arpeggio 037 on channel 1;
D10 on channel 3 in row 4.  Place 1 plays pattern 1 from row 10: C-2 of
sample 1 with EE2 on channel 4, then B00, back to place 0's row 0.

### a module's periods are notes, its volumes gains, its effects the cells', each sample an instrument a channel and a WAV file

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-mod"))
(unless (File exists? dir) (File mkdir dir))
(def mod (spec-mod (list (list 4 0 64 0 1) (list 8 1 32 2 4)) (list 0 1)
  (list (list (list 0 0 428 1 15 3) (list 1 1 214 2 12 48) (list 2 0 404 2 0 55) (list 4 2 0 0 13 16))
        (list (list 10 3 428 1 14 226) (list 11 0 0 0 11 0)))
  (list 0 0 64 127 192 128 0 0 0 0 16 32 48 64 80 96 112 96 80 64 48 32 16 0)))
(def made (mod-song mod "t" dir))
(def s (first made))
(write (list (song-patterns s) (song-instrument-text s "s02-1") (song-prop s "ticks" 0) (List ref 1 made)
             ((fn (_ d) (list (first d) (List ref 1 d))) (player-wav (Str8 append dir "/t-02.wav")))))
```
---
    ((("p1" ("s01-1" "C4/k3" "." "./c0" "." ".") ("s02-2" "." "C5:75" "." "." ".") ("s02-1" "." "." "C#4:50/a3,7" "./a0" ".")) ("p2" ("s01-1" "./h2" ".") ("s02-2" "C5:75" ".") ("s02-1" "C#4:50" ".") ("s01-4" "C4" "."))) "(instrument s02-1 (wave t-02) (detune 13) (release 0) (gain 25))" 6 (("t-01" (('sample "t-01.wav"))) ("t-02" (('sample "t-02.wav" 4 12)))) (8287 16))

### a module's slides are the cents and gains its periods and volumes reach a row, its vibrato and its ticks' effects the cells', a note held into a place struck at its pitch and volume then

Speed 6 throughout, so a row slides 5 ticks; C-2 (428) is 1200 cents
above C-1 and each period's cents are between the table's.  Channel 1:
102 to 418, 42 cents; 304 on to C#2 (404), 58 more; E23 to 407, 12
back; EC2.  Channel 2: C20, then A20 to 42, A04 to 22, EB5 to 17, C40
to 64, each a fade of the gain over the gain the note has then.
Channel 3: ED3, E93, then 448 and 400: 8 x 255 / 128 is 15 periods,
413 and 443 are 1263 and 1140 cents, 62 either way, and 64 places at 4
a tick over 5 of a row's 6 ticks is a cycle every 19.  Channel 4: 1FF
from A#3 (120) stops at B-3 (113), 100 cents, struck again as B at
place 1.

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-mod"))
(unless (File exists? dir) (File mkdir dir))
(def mod (spec-mod (list (list 4 0 64 0 1)) (list 0 1)
  (list (list (list 0 0 428 1 1 2) (list 2 0 404 0 3 4) (list 3 0 0 0 14 35) (list 4 0 0 0 14 194) (list 5 0 0 0 3 0)
              (list 0 1 428 1 12 32) (list 1 1 0 0 10 32) (list 2 1 0 0 10 4) (list 3 1 0 0 14 181) (list 4 1 0 0 12 64)
              (list 0 2 428 1 14 211) (list 1 2 0 0 14 147) (list 2 2 0 0 4 72) (list 3 2 0 0 4 0)
              (list 0 3 120 1 1 255) (list 6 3 0 0 13 0))
        (list (list 1 3 0 0 13 0)))
  (list 0 0 64 127 192 128 0 0)))
(write (song-patterns (first (mod-song mod "fx" dir))))
```
---
    (("p1" ("s01-1" "C4/s42" "./s0" "./s58" "./s-12" "./s0/c2" "." ".") ("s01-2" "C4:50" "./f131" "./f52" "./f78" "./f377" "./f100" ".") ("s01-3" "C4/d3" "./r3" "./v-62,19" "." "./v0,19" "." ".") ("s01-4" "A#5/s100" "./s0" "." "." "." "." ".")) ("p2" ("s01-2" "C4" ".") ("s01-3" "C4" ".") ("s01-4" "B5" ".")))

### import writes a module's samples beside the song file and their waves into it; what is no module of four channels is refused

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-mod"))
(unless (File exists? dir) (File mkdir dir))
(def path (spec-write-bytes! (Str8 append dir "/a tune.mod")
            (spec-mod (list (list 4 0 64 0 1)) (list 0) (list (list (list 0 0 428 1 0 0))) (list 0 0 64 127 192 128 0 0))))
(def out (Str8 append dir "/mod.xon"))
(when (File exists? out) (File unlink out))
(import-file! path out () 4 0 () ())
(write (list (List map (fn (_ w) (List ref 1 w)) (file-waves (file-read out)))
             (File exists? (Str8 append dir "/a-tune-01.wav"))
             (guard (e (e msg)) (mod-song (spec-sid "PSID" 0x1000 0x1000 0x1000 (list 0x60)) "x" dir))
             (guard (e (e msg)) (import-song (import-bytes path) "x" 4 0 1 ()))))
```
---
    (('a-tune-01) #t "x-tracker: not a module of four channels (M.K., M!K!, FLT4 or 4CHN)" "x-tracker: a module's samples are written beside a song file: import FILE -o OUT.xon")

## S3M

The module (spec-s3m) has four sample channels, its speed 6.  Sample 1
is 4 frames at 8363 Hz and volume 64; sample 2 is 8 at 16726 Hz and
volume 32, its loop frames 2 to 6.  The orders are pattern 0, a marker
(254), pattern 1 and the end (255).  Pattern 0: C-4 (40h) of sample 1
with A03 on channel 1; C-5 of sample 2 at volume 48 on channel 2; C#4
of sample 2 with the arpeggio J37 on channel 1; C16 on channel 3 in row
4.  Pattern 1, from row 16: C-4 of sample 1 with SE2 on channel 4, then
B00, back to the first order's row 0.

### a Scream Tracker module's notes and volumes are the cells', each sample an instrument a channel and a WAV file at its C2Spd, a marker in its orders skipped

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-s3m"))
(unless (File exists? dir) (File mkdir dir))
(def s3m (spec-s3m (list (list (list 128 255 0 128) 8363 64 0 0 0) (list (list 128 144 160 176 192 176 160 144) 16726 32 2 6 1))
  (list 0 254 1 255)
  (list (list (list 0 0 64 1 255 1 3) (list 1 1 80 2 48 0 0) (list 2 0 65 2 255 10 55) (list 4 2 255 0 255 3 22))
        (list (list 16 3 64 1 255 19 226) (list 17 0 255 0 255 2 0)))
  6 0))
(def made (s3m-song s3m "t" dir))
(def s (first made))
(write (list (song-patterns s) (song-instrument-text s "s02-1") (song-prop s "ticks" 0) (List ref 1 made)
             ((fn (_ d) (list (first d) (List ref 1 d))) (player-wav (Str8 append dir "/t-02.wav")))))
```
---
    ((("p1" ("s01-1" "C4/k3" "." "./c0" "." ".") ("s02-2" "." "C5:75" "." "." ".") ("s02-1" "." "." "C#4:50/a3,7" "./a0" ".")) ("p2" ("s01-1" "./h2" ".") ("s02-2" "C5:75" ".") ("s02-1" "C#4:50" ".") ("s01-4" "C4" "."))) "(instrument s02-1 (wave t-02) (release 0) (gain 33))" 6 (("t-01" (('sample "t-01.wav"))) ("t-02" (('sample "t-02.wav" 2 6)))) (16726 8))

### a Scream Tracker module's slides are the cents and gains its periods and volumes reach a row, each effect's 00 the one before

Speed 6, so a row slides 5 ticks; on a sample at 8363 Hz C-4 is period
1712, 4800 cents above C-0, B-3 1812 and C#4 1616.  Channel 1: E02 is 8
a tick to 1752, 40 cents down; FF3 12 up to 1740; EE4 4 down to 1744
and E00 the same to 1748; G10 toward D-4 (1524) at 64 a tick reaches
it, 236 cents.  Channel 2: volume 32, then D20 to 42, D04 to 22, DF5 to
17, a volume of 64, and D00, DF5 again, to 59, each a fade of the gain
over the gain the note has then.  Channel 3: SD3, Q03, then H48 and
H00: 4 x (8 x 255 / 128) is 60 periods, 1652 and 1772 are 4863 and 4740
cents, 62 either way, a cycle every 19 ticks as a MOD's; U48 is 15
periods, 16 cents; K02 is H's again with a slide to 54.  Channel 4: a
key off; a note of no instrument at its channel's volume, 16; an
instrument of no note at its own, 64; SC2.  A C00 ends each pattern.

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-s3m"))
(unless (File exists? dir) (File mkdir dir))
(def s3m (spec-s3m (list (list (list 128 255 0 128) 8363 64 0 0 0)) (list 0 1 255)
  (list (list (list 0 0 64 1 255 5 2) (list 2 0 255 0 255 6 243) (list 3 0 255 0 255 5 228) (list 4 0 255 0 255 5 0) (list 5 0 66 0 255 7 16)
              (list 0 1 64 1 32 0 0) (list 1 1 255 0 255 4 32) (list 2 1 255 0 255 4 4) (list 3 1 255 0 255 4 245) (list 4 1 255 0 64 0 0)
              (list 6 1 255 0 255 4 0)
              (list 0 2 64 1 255 19 211) (list 1 2 255 0 255 17 3) (list 2 2 255 0 255 8 72) (list 3 2 255 0 255 8 0)
              (list 5 2 255 0 255 21 72) (list 6 2 255 0 255 11 2)
              (list 0 3 64 1 16 0 0) (list 1 3 254 0 255 0 0) (list 3 3 68 0 255 0 0) (list 4 3 255 1 255 0 0) (list 5 3 255 0 255 19 194)
              (list 6 3 255 0 255 3 0))
        (list (list 1 3 255 0 255 3 0)))
  6 0))
(write (song-patterns (first (s3m-song s3m "fx" dir))))
```
---
    (("p1" ("s01-1" "C4/s-40" "./s0" "./s12" "./s-4" "./s-4" "./s236" "./s0") ("s01-2" "C4:50" "./f131" "./f52" "./f78" "./f377" "./f100" "./f92") ("s01-3" "C4/d3" "./r3" "./v-62,19" "." "./v0,19" "./v-16,19" "./v-62,19/f84") ("s01-4" "C4:25" "./c0" "." "E4:25" "./f400" "./f100/c2" ".")) ("p2" ("s01-1" "D4" ".") ("s01-2" "C4:92" ".") ("s01-3" "C4:84" ".")))

### under the 3.00 volume slides flag a slide runs on a row's first tick too, and a note delayed to the speed is never struck

D20 from 32 is 12 over the row's 6 ticks, to 44, the fade ended at the
next row; SD6 at speed 6 never plays its note.

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-s3m"))
(unless (File exists? dir) (File mkdir dir))
(def s3m (spec-s3m (list (list (list 128 255 0 128) 8363 64 0 0 0)) (list 0 255)
  (list (list (list 0 0 64 1 32 0 0) (list 1 0 255 0 255 4 32) (list 1 1 64 1 255 19 214) (list 2 2 255 0 255 3 0)))
  6 64))
(write (song-patterns (first (s3m-song s3m "fast" dir))))
```
---
    (("p1" ("s01-1" "C4:50" "./f138" "./f100")))

### import writes a Scream Tracker module's samples beside the song file and their waves into it; what is none is refused

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-s3m"))
(unless (File exists? dir) (File mkdir dir))
(def path (spec-write-bytes! (Str8 append dir "/a tune.s3m")
            (spec-s3m (list (list (list 128 255 0 128) 8363 64 0 0 0)) (list 0 255) (list (list (list 0 0 64 1 255 0 0))) 6 0)))
(def out (Str8 append dir "/s3m.xon"))
(when (File exists? out) (File unlink out))
(import-file! path out () 4 0 () ())
(write (list (List map (fn (_ w) (List ref 1 w)) (file-waves (file-read out)))
             (File exists? (Str8 append dir "/a-tune-01.wav"))
             (guard (e (e msg)) (s3m-song (spec-sid "PSID" 0x1000 0x1000 0x1000 (list 0x60)) "x" dir))
             (guard (e (e msg)) (import-song (import-bytes path) "x" 4 0 1 ()))))
```
---
    (('a-tune-01) #t "x-tracker: not a Scream Tracker 3 module (SCRM)" "x-tracker: a module's samples are written beside a song file: import FILE -o OUT.xon")

### a module whose file's name starts with no letter has its format before its waves' names

"2 up" is "2-up" as a wave's name, which starts with a digit and is no
name; two samples, so the second wave is added to a file that has the
first.

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-s3m"))
(unless (File exists? dir) (File mkdir dir))
(def path (spec-write-bytes! (Str8 append dir "/2 up.s3m")
            (spec-s3m (list (list (list 128 255 0 128) 8363 64 0 0 0) (list (list 128 255 0 128) 8363 64 0 0 0)) (list 0 255)
              (list (list (list 0 0 64 1 255 0 0) (list 1 1 64 2 255 0 0))) 6 0)))
(def out (Str8 append dir "/digit.xon"))
(when (File exists? out) (File unlink out))
(import-file! path out () 4 0 () ())
(write (list (List map (fn (_ w) (List ref 1 w)) (file-waves (file-read out)))
             (File exists? (Str8 append dir "/s3m-2-up-02.wav"))))
```
---
    (('s3m-2-up-01 's3m-2-up-02) #t)

## XM

The modules (spec-xm) are of the linear table but the third, speed 6
and 125 BPM: 2 x 125 / 5 is 50 ticks a second, a frame 20 ms.  A note
of the linear table is 7680 - 64 x its semitones above C-0, C-4 4608,
its cents above C-0 100 x (7680 - PERIOD) / 64.

### an XM instrument is a tracker instrument for each of its samples, the note choosing the sample, each a WAV file at the rate its C-4 plays

Instrument 1 is one sample of 4 frames, volume 48, its deltas 64, 0,
192 and 64 the frames 64, 64, 0 and 64.  Instrument 2 has two: notes
from C-4 play the second, a frame at volume 32 and relative note 7,
8363 x 2 ^ (7 / 12) = 12530.3 Hz; below, the first, a frame at relative
note 12, 16726 Hz, its pan 0, -100 here.  Its envelope is (0 0) (4 64)
(10 32) (20 0), its sustain point the third: frames 0, 4 and 10 are 0,
80 and 200 ms, 64 and 32 100 and 50 percent; let go, the fadeout of
4096 takes 65536 / 4096 = 16 ticks, 320 ms, and the next point of 0 is
10 frames on, 200 ms, the sooner.  Two channels, so a gain of 50.

Channel 1: C-4 of instrument 1 at its volume, 48 (75 percent); C#4 of
no instrument at volume 32 from the volume column; then C20, a volume of
16 without a note, a fade of 50.  Channel 2: C-5 of instrument 2, its
second sample; C-3 of no instrument, its first, at the channel's volume,
cutting the second; a key off, let go.

```tracker
(import x/core/doors char->int str-byte-ref)
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-xm"))
(unless (File exists? dir) (File mkdir dir))
(def xm (spec-xm 2 6 125 #t (list 0)
  (list (list 4 (list (list 0 0 49 1 0 0 0) (list 0 1 61 2 0 0 0) (list 1 0 50 0 0x30 0 0) (list 1 1 37 0 0 0 0)
                      (list 2 1 97 0 0 0 0) (list 3 0 0 0 0 12 16))))
  (list (list (list (list (list 64 0 192 64) 48 0 0 128 0 0 0)) () () 0)
        (list (list (list (list 10) 64 0 0 0 12 0 0) (list (list 20) 32 0 0 128 7 0 0))
              (List append (List repeat 48 0) (List repeat 48 1))
              (list (list (list 0 0) (list 4 64) (list 10 32) (list 20 0)) 2 0 3) 4096))))
(def made (xm-song xm "t" dir))
(def s (first made))
(def wav (fn (_ f) (player-wav (Str8 append dir "/" f))))
(def highs (fn (_ d) (List map (fn (_ k) (char->int (str-byte-ref (List ref 2 d) (+ 1 (* 2 k))))) (List range 0 (List ref 1 d)))))
(write (list (song-patterns s) (song-instrument-text s "s03-2") (song-instrument-text s "s02-2") (song-prop s "ticks" 0)
             (List ref 1 made) (highs (wav "t-01.wav"))
             ((fn (_ d) (list (first d) (List ref 1 d))) (wav "t-03.wav"))
             ((fn (_ d) (list (first d) (List ref 1 d))) (wav "t-02.wav"))))
```
---
    ((("p1" ("s01-1" "C4:75" "C#4:50" "." "./f50") ("s03-2" "C5:50" "./c0" "." ".") ("s02-2" "." "C3:50" "./c0" "."))) "(instrument s03-2 (wave t-03) (env (0 0) (80 100) (200 50)) (release 200) (gain 50))" "(instrument s02-2 (wave t-02) (env (0 0) (80 100) (200 50)) (release 200) (gain 50) (pan -100))" 6 (("t-01" (('sample "t-01.wav"))) ("t-03" (('sample "t-03.wav"))) ("t-02" (('sample "t-02.wav")))) (64 64 0 64) (12530 1) (16726 1))

### an XM module's slides are the cents and gains its periods and volumes reach a row, a parameter of 0 the one before

A row slides 5 ticks; a unit is 4 of the table's.  Channel 1: 102 is 8
a tick to 4568, 4862 cents, 62 up; 200 is 2's 0, none; 100 is 1's 2
again, to 4528, 4925 cents, 63 more; E13 12 once to 4516, 4943, 18
more; X14 4 once to 4512, 4950, 7 more; 310 toward D-4 (4480) at 64 a
tick reaches it, 5000 cents, 50 more.  Channel 2: volume 32, then A20
to 42, A04 to 22, EA5 to 27, the volume column's 65h to 2 and A00, A04
again, to 0, each a fade of the gain over the gain the note has then;
a key off of an instrument of no envelope cuts it.

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-xm"))
(unless (File exists? dir) (File mkdir dir))
(def xm (spec-xm 2 6 125 #t (list 0)
  (list (list 7 (list (list 0 0 49 1 0 1 2) (list 1 0 0 0 0 2 0) (list 2 0 0 0 0 1 0) (list 3 0 0 0 0 14 0x13)
                      (list 4 0 0 0 0 33 0x14) (list 5 0 51 0 0 3 16)
                      (list 0 1 49 1 0x30 0 0) (list 1 1 0 0 0 10 0x20) (list 2 1 0 0 0 10 0x04) (list 3 1 0 0 0 14 0xA5)
                      (list 4 1 0 0 0x65 0 0) (list 5 1 0 0 0 10 0) (list 6 1 97 0 0 0 0))))
  (list (list (list (list (list 64 0 192 64) 64 0 0 128 0 0 0)) () () 0))))
(write (song-patterns (first (xm-song xm "fx" dir))))
```
---
    (("p1" ("s01-1" "C4/s62" "./s0" "./s63" "./s18" "./s7" "./s50" "./s0") ("s01-2" "C4:50" "./f131" "./f52" "./f124" "./f7" "./f0" "./f100/c0")))

### of the Amiga table a period is Scream Tracker 3's at 8363; a ping-pong loop is written out, and a 16-bit sample's frames are its words

C-4 is period 1712 and C-5 856, as in tracker/s3m.  Sample 1's deltas
0, 10, 10, 10, 10 are 0, 10, 20, 30, 40, its ping-pong loop frames 1 to
3: written out it is 0, 10, 20, 30 and then 20 back, looped from 1 to
5.  Sample 2 is 16-bit, its deltas 256 and 256 the words 256 and 512,
high bytes 1 and 2.  F03 is 3 ticks a row; F80h 128 BPM, 256/5 ticks a
second.

```tracker
(import x/core/doors char->int str-byte-ref)
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-xm"))
(unless (File exists? dir) (File mkdir dir))
(def xm (spec-xm 1 6 125 #f (list 0)
  (list (list 2 (list (list 0 0 49 1 0 15 3) (list 1 0 61 2 0 15 0x80))))
  (list (list (list (list (list 0 10 10 10 10) 64 0 2 128 0 1 3)) () () 0)
        (list (list (list (list 0 1 0 1) 64 0 16 128 0 0 0)) () () 0))))
(def made (xm-song xm "am" dir))
(def wav (fn (_ f) (player-wav (Str8 append dir "/" f))))
(def highs (fn (_ d) (List map (fn (_ k) (char->int (str-byte-ref (List ref 2 d) (+ 1 (* 2 k))))) (List range 0 (List ref 1 d)))))
(write (list (song-patterns (first made)) (List ref 1 made) (highs (wav "am-01.wav")) (highs (wav "am-02.wav")) (first (wav "am-02.wav"))))
```
---
    ((("p1" ("s01-1" "C4/k3" "./c0/m256,5") ("s02-1" "." "C5"))) (("am-01" (('sample "am-01.wav" 1 5))) ("am-02" (('sample "am-02.wav")))) (0 10 20 30 20) (1 2) 8363)

### import writes an XM module's samples beside the song file and their waves into it; what is none is refused

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-xm"))
(unless (File exists? dir) (File mkdir dir))
(def path (spec-write-bytes! (Str8 append dir "/a tune.xm")
            (spec-xm 1 6 125 #t (list 0) (list (list 1 (list (list 0 0 49 1 0 0 0))))
              (list (list (list (list (list 64) 64 0 0 128 0 0 0)) () () 0)))))
(def out (Str8 append dir "/xm.xon"))
(when (File exists? out) (File unlink out))
(import-file! path out () 4 0 () ())
(write (list (List map (fn (_ w) (List ref 1 w)) (file-waves (file-read out)))
             (File exists? (Str8 append dir "/a-tune-01.wav"))
             (guard (e (e msg)) (xm-song (spec-sid "PSID" 0x1000 0x1000 0x1000 (list 0x60)) "x" dir))
             (guard (e (e msg)) (import-song (import-bytes path) "x" 4 0 1 ()))))
```
---
    (('a-tune-01) #t "x-tracker: not a FastTracker 2 module (Extended Module)" "x-tracker: a module's samples are written beside a song file: import FILE -o OUT.xon")

## IT

The modules (spec-it) are of speed 6 and tempo 125: 2 x 125 / 5 is 50
ticks a second, a tick 20 ms.  C-5, note 60, plays a sample at its
C5Speed, the tracker's C4.  A note of linear slides is 7680 - 64 x its
note, its cents above the tracker's C0 100 x (7680 - PERIOD) / 64 -
1200.

### an IT note rings on by its instrument's new note action, a past note in a column of its own

Instrument 1 plays sample 1 below C-6 and sample 2 from it, its new
note action a note off, its envelope (0 0) (4 64) (10 32) (20 0), on
with a sustain loop at the third point: ticks 0, 4 and 10 are 0, 80
and 200 ms, 64 and 32 100 and 50 percent.  Let go, the fadeout of 64
takes 1024 / 64 = 16 ticks, and the next point of 0 is 10 ticks on,
200 ms, the sooner.  Instrument 2 plays sample 3, looped, of no
envelope or fadeout; it rings on (continue), and a note of its
instrument and note again is let go (DCT note, DCA note off).  Two
channels of full volumes, each a gain of 50.

Channel 1: C-5, D-5 and E-5 of instrument 1 at sample 1's volume, 48,
75 percent, each let go when the next is struck and ringing over its
release, 10 ticks: at row 1 the first rings to tick 16, so D-5 takes a
column more, and at row 2 both do, so E-5 takes a third; then a note
off.  Channel 2: C-5 of instrument 2 at sample 3's 32, 50 percent;
C-5 again, which duplicates it, let go of no release, so free and
struck in its column; D-5, which does not, so C-5 rings on and D-5
takes a column more; S70, the past note cut.

```tracker
(import x/core/doors char->int str-byte-ref)
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-it"))
(unless (File exists? dir) (File mkdir dir))
(def it (spec-it 12 0x214 6 125 (list 0)
  (list (list 4 (list (list 0 0 60 1 -1 0 0) (list 1 0 62 1 -1 0 0) (list 2 0 64 1 -1 0 0) (list 3 0 255 0 -1 0 0)
                      (list 0 1 60 2 -1 0 0) (list 1 1 60 2 -1 0 0) (list 2 1 62 2 -1 0 0) (list 3 1 -1 0 -1 19 0x70))))
  (list (list 2 0 0 64 (List map (fn (_ j) (list j (if (< j 72) 1 2))) (List range 0 120))
              (list (list (list 0 0) (list 4 64) (list 10 32) (list 20 0)) 5 0 0 2 2))
        (list 1 1 1 0 (List map (fn (_ j) (list j 3)) (List range 0 120)) ()))
  (list (list (list 64 64 0 64) 4 48 8363 1 1 0 0)
        (list (list 64) 1 32 16726 1 1 0 0)
        (list (list 64 0) 2 32 8363 17 1 0 2))))
(def made (it-song it "t" dir))
(def s (first made))
(def wav (fn (_ f) (player-wav (Str8 append dir "/" f))))
(def highs (fn (_ d) (List map (fn (_ k) (char->int (str-byte-ref (List ref 2 d) (+ 1 (* 2 k))))) (List range 0 (List ref 1 d)))))
(write (list (song-patterns s) (song-instrument-text s "i01s01-1") (song-instrument-text s "i02s03-2")
             (List ref 1 made) (highs (wav "t-01.wav"))))
```
---
    ((("p1" ("i01s01-1" "C4:75" "./c0" "." ".") ("i02s03-2" "C4:50" "C4:50" "." "./c0") ("i01s01-1-1" "." "D4:75" "./c0" ".") ("i01s01-1-2" "." "." "E4:75" "./c0") ("i02s03-2-1" "." "." "D4:50" "."))) "(instrument i01s01-1 (wave t-01) (env (0 0) (80 100) (200 50)) (release 200) (gain 50))" "(instrument i02s03-2 (wave t-03) (release 0) (gain 50))" (("t-01" (('sample "t-01.wav"))) ("t-03" (('sample "t-03.wav" 0 2)))) (64 64 0 64))

### an IT module of samples alone slides by its periods and fades by its volumes, a value of 0 the one before

A row slides 5 ticks; a unit is 4 of the period's.  Channel 1: C-5,
period 3840, and E02 8 a tick to 3880, 4737 cents, 63 down; F00 is
E's 2 again, back to 3840, 63 up; the volume column's 107, 4 x 2
of E's, 32 a tick to 4000, 4550 cents, 250 down; EF3 12 once to 4012,
4531 cents, 19 more.  Channel 2: volume 32 (5000 of the gain), D04 to
12, a fade of 1875 over 5000, 38; the volume column's 87 2 up a tick to
22, 181; its 66 1 up once to 23, 105; and T80h a tempo of 128, 256/5
ticks a second.

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-it"))
(unless (File exists? dir) (File mkdir dir))
(def it (spec-it 8 0x214 6 125 (list 0)
  (list (list 4 (list (list 0 0 60 1 -1 5 2) (list 1 0 -1 0 -1 6 0) (list 2 0 -1 0 107 0 0) (list 3 0 -1 0 -1 5 0xF3)
                      (list 0 1 60 1 32 0 0) (list 1 1 -1 0 -1 4 4) (list 2 1 -1 0 87 0 0) (list 3 1 -1 0 66 20 0x80))))
  ()
  (list (list (list 64 64 0 64) 4 64 8363 1 1 0 0))))
(write (song-patterns (first (it-song it "fx" dir))))
```
---
    (("p1" ("s01-1" "C4/s-63" "./s63" "./s-250" "./s-19/m256,5") ("s01-2" "C4:50" "./f38" "./f181" "./f105")))

### of Amiga slides a period is Scream Tracker 3's on the C5Speed; a compressed sample's frames are its changes, twice with delta, and a ping-pong loop is written out

C-5 is period 1712 and C-6 856, as in tracker/s3m.  Sample 1 is
compressed, a block of 6 bytes: of 9 bits 1; then 258, its top bit
set, a width of 3; of 3 bits -1, 1 and -1; then 4, a change, its next
3 bits 7, a width of 8 and one more, 9; and 5 of 9 bits: frames 1, 0,
1, 0 and 5.  Sample 2 is its bits with delta, each frame a change once
more: 1, 1, 2, 2, 7.  Sample 3 is unsigned, 128 to 168 by 10 the frames
0 to 40, its ping-pong loop frames 1 to 3: written out it is 0, 10, 20,
30 and then 20 back, looped from 1 to 5.  Sample 4 is 16-bit, words of
256 and 512, high bytes 1 and 2.  A03 is 3 ticks a row; SC0 a cut at 1;
SD0 a delay of 1; T80h a tempo of 128.

```tracker
(import x/core/doors char->int str-byte-ref)
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-it"))
(unless (File exists? dir) (File mkdir dir))
(def packed (list 6 0 0x01 0x04 0x3E 0xE7 0x0B 0x00))
(def it (spec-it 0 0x214 6 125 (list 0)
  (list (list 3 (list (list 0 0 60 1 -1 1 3) (list 1 0 -1 0 -1 19 0xC0) (list 2 0 72 3 -1 0 0)
                      (list 0 1 60 2 -1 19 0xD0) (list 1 1 -1 0 -1 20 0x80) (list 2 1 60 4 -1 0 0))))
  ()
  (list (list packed 5 64 8363 9 1 0 0)
        (list packed 5 64 8363 9 5 0 0)
        (list (list 128 138 148 158 168) 5 64 8363 81 0 1 4)
        (list (list 0 1 0 2) 2 64 8363 3 1 0 0))))
(def made (it-song it "am" dir))
(def wav (fn (_ f) (player-wav (Str8 append dir "/" f))))
(def highs (fn (_ d) (List map (fn (_ k) (char->int (str-byte-ref (List ref 2 d) (+ 1 (* 2 k))))) (List range 0 (List ref 1 d)))))
(write (list (song-patterns (first made)) (List ref 1 made)
             (highs (wav "am-01.wav")) (highs (wav "am-02.wav")) (highs (wav "am-03.wav")) (highs (wav "am-04.wav"))
             (first (wav "am-04.wav"))))
```
---
    ((("p1" ("s01-1" "C4/k3" "./c1/m256,5" "./c0") ("s02-2" "C4/d1" "." "./c0") ("s03-1" "." "." "C5") ("s04-2" "." "." "C4"))) (("am-01" (('sample "am-01.wav"))) ("am-02" (('sample "am-02.wav"))) ("am-03" (('sample "am-03.wav" 1 5))) ("am-04" (('sample "am-04.wav")))) (1 0 1 0 5) (1 1 2 2 7) (0 10 20 30 20) (1 2) 8363)

### import writes an IT module's samples beside the song file and their waves into it; what is none is refused

```tracker
(def dir (Str8 append ((fn (_ d) (if (null? d) "/tmp" d)) (Sys getenv "TMPDIR")) "/x-tracker-spec-it"))
(unless (File exists? dir) (File mkdir dir))
(def path (spec-write-bytes! (Str8 append dir "/a tune.it")
            (spec-it 8 0x214 6 125 (list 0) (list (list 1 (list (list 0 0 60 1 -1 0 0)))) ()
              (list (list (list 64) 1 64 8363 1 1 0 0)))))
(def out (Str8 append dir "/it.xon"))
(when (File exists? out) (File unlink out))
(import-file! path out () 4 0 () ())
(write (list (List map (fn (_ w) (List ref 1 w)) (file-waves (file-read out)))
             (File exists? (Str8 append dir "/a-tune-01.wav"))
             (guard (e (e msg)) (it-song (spec-sid "PSID" 0x1000 0x1000 0x1000 (list 0x60)) "x" dir))
             (guard (e (e msg)) (import-song (import-bytes path) "x" 4 0 1 ()))))
```
---
    (('a-tune-01) #t "x-tracker: not an Impulse Tracker module (IMPM)" "x-tracker: a module's samples are written beside a song file: import FILE -o OUT.xon")

## the command line

### import adds the song to the file, named for the MIDI file; a second of its name is refused

```tracker
(def dir "/tmp")
(def mid (spec-write-bytes! (Str8 append dir "/x-tracker-spec-tune.mid")
           (spec-midi 0 96 (list (list (list 0 144 60 100) (list 96 128 60 0) (list 0 144 67 100) (list 96 128 67 0))))))
(def out (Str8 append dir "/x-tracker-spec-import.xon"))
(when (File exists? out) (File unlink out))
(write (list (tracker-main (list "import" mid "-o" out))
             (tracker-main (list "import" mid "-o" out))
             (tracker-main (list "import" mid "-o" out "-s" "again" "-r" "8"))
             (tracker-main (list "import" mid))
             (tracker-main (list "import" mid "-o" out "-r" "0"))
             (List map song-name (file-songs (file-read out)))
             (import-name "/a/b/tune.v2.mid")))
(File unlink out)
(File unlink mid)
```
---
```output
Imported x-tracker-spec-tune to /tmp/x-tracker-spec-import.xon: 0:01  1 patterns  1 in the order
Imported again to /tmp/x-tracker-spec-import.xon: 0:01  1 patterns  1 in the order
(0 1 0 2 2 ("x-tracker-spec-tune" "again") "tune.v2")
```
