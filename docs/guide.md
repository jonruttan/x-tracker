# Using x-tracker

This guide is for writing music in x-tracker.  It starts with an empty
file and walks through a short track, key by key: drums, a bass, a
tune, a second pattern, the order, a layer that comes in with the
tension, effects over the mix, and saving it.  After that it goes
through each kind of work the editor does.

[writing.md](writing.md) is the companion to this guide: what each
part of a song does to the sound, every effect in detail, and how to
make music with them.  `data/demo.xon` has two finished songs to open
and take apart, `data/hungarian-dance-5.xon` a longer one, and
`data/undertow.xon` one in drum and bass.

## Starting

    x -l tracker -- harbour.xon

opens `harbour.xon` in the editor.  A file that does not exist yet
starts with one song, `untitled`, and is made when it is first written.
A file that does exist opens on its first song; `-s NAME` opens another.

    x -l tracker -- -s lighthouse data/demo.xon     open one song of a file
    x -l tracker -- -n harbour.xon                  edit without sound
    x -l tracker -- play harbour.xon                hear it once, no editor
    x -l tracker -- --loop play harbour.xon         hear it until q
    x -l tracker -- render harbour.xon -o harbour.wav   write it to a WAV file
    x -l tracker -- list data/demo.xon              each song, its length, its order

A file whose instruments name waves kept in another file is opened with
that file too, `-w sounds.xon`.  Without SDL3 the editor runs silent
and says so.

ctrl-c leaves at once.  `:q` leaves too, but refuses once while there
are changes not written: `:w` writes them, `:q!` leaves without.

## The screen

A new file looks like this:

```
 x-tracker  harbour.xon [+]   "untitled"   bpm 120  rows 4  ticks 6   octave 4  step 1
 order: [a]
 F1 Help  F2 Pattern  F3 Samples  F4 Instruments  F5 Info  F11 Order  F12 Song
     1 lead 01
  0 ... .. ... .......
  1 ... .. ... .......
  2 ... .. ... .......
  3 ... .. ... .......
  4 ... .. ... .......
  5 ... .. ... .......
  6 ... .. ... .......
  7 ... .. ... .......
  8 ... .. ... .......
  9 ... .. ... .......
 10 ... .. ... .......
 11 ... .. ... .......
 12 ... .. ... .......
 13 ... .. ... .......
 14 ... .. ... .......
 15 ... .. ... .......
```

The top line is the file, `[+]` when it has changes not yet written,
the song's name, its tempo (`bpm`, `rows` a beat, `ticks` a row), and
the octave and the step the keys type with; on a narrow screen it
leaves out `rows` and `ticks` first, then the octave and the step,
then the tempo and the name.  Below it is the order: the patterns in
the order they play, the one being edited in brackets, and while the
song plays, the one heard marked `>`.  An order wider than the screen
shows the part around the one heard while the song plays, else the
one edited, `...` for the rest.
Under the order are the pages, by their keys; the one shown is drawn
bold, and a click on one shows it.

Then the pattern: a row a line, numbered from 0, and a channel a
column, headed by its number, the instrument that plays it and the
instrument's number.  A cell is four columns, as Impulse Tracker draws
them: the note (`C-4`, `C#4`; `===` a let-go, `^^^` a cut, `...` a
hold), the instrument's number, the volume (the note's gain in
percent) and the first effect, `+` after it when there are more.  The
rows on the beat are drawn in a colour of their own.  The cursor is
the column drawn reversed.  The last line shows the keys to start
with, a line being typed, or a message.  A line being typed has its
prompt in bold and a cursor, drawn reversed, that left and right, Home
and End move (Ctrl and left or right, or Alt-b and Alt-f, a word);
text goes in at the cursor, Backspace and Delete take the character
before it and under it, ctrl-u, ctrl-k and ctrl-w all before it, all
after it and the word before, and ctrl-y puts back what they took.  A
line longer than the screen shows the part about the cursor, `...` for
what is before it.  Up and Down walk the lines of the same kind typed
before, the line being typed kept at the bottom: commands, cells,
effects and instruments each have their own.  ctrl-r searches them
back as the search is typed, ctrl-r again the match before, ctrl-s
forward; Enter takes the match and ctrl-g leaves the search.  The
lines are kept in `~/.local/state/x/tracker-history` (under
`$XDG_STATE_HOME` when it is set), the last 500 of each kind read as
the editor starts.  A command or an instrument is coloured as x-lang
text is, a cell's volume and effects as the pattern draws them.  `?` shows every key and command;
any key closes it.  A list too wide for the screen, such as
`:patterns` in a song of many, pages the way `?` does.

The new song has one instrument, `lead`, a sine, and one pattern, `a`,
of sixteen rows, with the lead's channel in it.  At 4 rows a beat,
sixteen rows are a bar of four beats.

## A first track

### Name and tempo

`:` starts a command, as in vi; Enter runs it, Escape drops it.

    :rename harbour
    :bpm 100

### Drums

An instrument is made with `:instrument`, its name, and its sound as
`(PROP ...)` forms, the same as a song file writes them
([writing.md](writing.md) has every prop).  A kick drum is a sine that
drops in pitch, and a hat is a burst of noise:

    :instrument kick (wave sine) (note "C2") (env (0 0) (2 95) (140 0)) (bend (0 700) (45 0)) (release 30) (gain 60)
    :instrument hat (wave noise) (hz 1) (cut 85) (env (0 0) (1 30) (35 0)) (release 15) (gain 18) (pan 30)

`:channel kick` adds a channel to the pattern played by the kick, at
the right, and puts the cursor in it.

Notes are typed on the keyboard as on a piano: `z` is C, and the row
from `z` to `,` with the row above it from `s` to `j` are the white and
black keys of an octave.  The drums have a pitch of their own, so any
key plays them; `z` will do.

After each note the cursor moves down by the step, shown on the top
line, and goes round to the top past the bottom.  With the step at 4,
four `z`s put a kick on every beat:

    :channel kick
    :step 4
    zzzz

The hats go on every other row, eight of them at a step of 2:

    :channel hat
    :step 2
    zzzzzzzz

```
 x-tracker  harbour.xon [+]   "harbour"   bpm 100  rows 4  ticks 6   octave 4  step 2
 order: [a]
 F1 Help  F2 Pattern  F3 Samples  F4 Instruments  F5 Info  F11 Order  F12 Song
     1 lead 01          2 kick 02          3 hat 03
  0 ... .. ... ....... C-4 02 ... ....... C-4 03 ... .......
  1 ... .. ... ....... ... .. ... ....... ... .. ... .......
  2 ... .. ... ....... ... .. ... ....... C-4 03 ... .......
  3 ... .. ... ....... ... .. ... ....... ... .. ... .......
  4 ... .. ... ....... C-4 02 ... ....... C-4 03 ... .......
  5 ... .. ... ....... ... .. ... ....... ... .. ... .......
  6 ... .. ... ....... ... .. ... ....... C-4 03 ... .......
  7 ... .. ... ....... ... .. ... ....... ... .. ... .......
  8 ... .. ... ....... C-4 02 ... ....... C-4 03 ... .......
  9 ... .. ... ....... ... .. ... ....... ... .. ... .......
 10 ... .. ... ....... ... .. ... ....... C-4 03 ... .......
 11 ... .. ... ....... ... .. ... ....... ... .. ... .......
 12 ... .. ... ....... C-4 02 ... ....... C-4 03 ... .......
 13 ... .. ... ....... ... .. ... ....... ... .. ... .......
 14 ... .. ... ....... ... .. ... ....... C-4 03 ... .......
 15 ... .. ... ....... ... .. ... ....... ... .. ... .......
```

Every note is heard as it is typed.  Typing over a note puts the new
one in its place.

### A bass

A wave other than `sine` and `noise` is made of harmonics with
`:wave`, kept in the file, and named by the instruments that play it.
`soft` is a sine with a little body:

    :wave soft 8 3 1

`:instrument` with only a name puts the instrument's form on the
command line to edit: the one it has, or for a new one, a form to start
from.

    :instrument bass

shows on the last line:

    instrument: (instrument bass (wave sine) (env (0 0) (5 70) (250 35)) (release 150) (gain 50))

Edit it with the arrows and backspace, and Enter makes it.  Here it is
typed whole instead (Escape first to drop the line):

    :instrument bass (wave soft) (cut 30) (env (0 0) (6 80) (600 50)) (release 120) (gain 50)

The bass plays A for half the bar and F for the other half, an octave
down.  `:octave` sets the octave the lower row of keys plays in, and
the upper row plays the one above it; `<` and `>` move it down and up.
On the keys, A is `n` and F is `v`:

    :channel bass
    :octave 2
    :step 8
    nv

### A tune

Up and down move the cursor a row, Home and End go to the top and the
bottom of the pattern, and PgUp and PgDn go sixteen rows.  Left and
right walk the four columns of a cell, its note, instrument, volume and
effect, and on into the next channel; Alt-left and Alt-right go a whole
channel, and Tab and Shift-Tab go to the next channel's note and the
one before's, round the end.  Back to the lead's channel, three to the
left, and the top:

    Alt-left Alt-left Alt-left Home

The keys, with the octave at 4:

    z s x d c v g b h n j m ,    C4 C#4 D4 D#4 E4 F4 F#4 G4 G#4 A4 A#4 B4 C5
    q 2 w 3 e r 5 t 6 y 7 u i    C5 C#5 D5 D#5 E5 F5 F#5 G5 G#5 A5 A#5 B5 C6

`.` (or Delete) types a hold, the note before carrying on, and `-` lets
the note go.  The tune falls E D C, holds, then C and A, a note every
two rows:

    :octave 4
    :step 2
    ewq.qn

Enter edits the cell under the cursor as text, `NOTE[:GAIN][/EFFECT...]`.
Two rows up is the A; Enter, then `/v20,6` after it, and Enter again,
gives it a vibrato of 20 cents every 6 ticks.  A gain is typed the same
way: `A4:60` is the A at 60 percent.  The effects are listed at the
bottom of `?`, and [writing.md](writing.md) has each with an example.

    up up Enter /v20,6 Enter

```
 x-tracker  harbour.xon [+]   "harbour"   bpm 100  rows 4  ticks 6   octave 4  step 2
 order: [a]
 F1 Help  F2 Pattern  F3 Samples  F4 Instruments  F5 Info  F11 Order  F12 Song
     1 lead 01          2 kick 02          3 hat 03           4 bass 04
  0 E-5 01 ... ....... C-4 02 ... ....... C-4 03 ... ....... A-2 04 ... .......
  1 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
  2 D-5 01 ... ....... ... .. ... ....... C-4 03 ... ....... ... .. ... .......
  3 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
  4 C-5 01 ... ....... C-4 02 ... ....... C-4 03 ... ....... ... .. ... .......
  5 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
  6 ... .. ... ....... ... .. ... ....... C-4 03 ... ....... ... .. ... .......
  7 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
  8 C-5 01 ... ....... C-4 02 ... ....... C-4 03 ... ....... F-2 04 ... .......
  9 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
 10 A-4 01 ... v20,6   ... .. ... ....... C-4 03 ... ....... ... .. ... .......
 11 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
 12 ... .. ... ....... C-4 02 ... ....... C-4 03 ... ....... ... .. ... .......
 13 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
 14 ... .. ... ....... ... .. ... ....... C-4 03 ... ....... ... .. ... .......
 15 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
```

### Listening

Space plays the song from the pattern being edited, round and round,
and stops it.  `p` plays only the pattern being edited, over and over,
and stops it.  `G` plays from the cursor's row.  `F` follows the
playing: the pattern heard is shown, and the cursor moves down its
rows; `F` again stops following, to edit elsewhere while it plays.  A
change is heard from the next pattern.  "Hearing it" below has the
rest: looping rows, muting and soloing, tension, pace and volume.

### A second pattern

`:copy-pattern b` copies the pattern to a new one, `b`, and edits it;
`:pattern b` would make an empty one.  In `b` the bass plays C and G,
and the tune goes up and comes back down to B:

    :copy-pattern b
    Alt-right Alt-right Alt-right Home
    :octave 2
    :step 8
    zb
    Alt-left Alt-left Alt-left Home
    :octave 4
    :step 2
    etewq.m.

The last B glides from the C before it, with a portamento over 3
ticks: four rows up from the top, round the bottom, is the B.

    up up up up Enter /p3 Enter

### The order

    :order a b a b
    :pattern b

`:order` sets the patterns the song plays in turn, a pattern as often
as it is named.  `[` and `]` go to the pattern before and after in the
order, and `:pattern NAME` to any pattern by name; `:pattern b` puts
the editor back on `b` at its place in the new order.  `O` edits the
order in place (below).

### A layer for the tension

A song can play differently as tension rises, which a game sets from
what is happening.  An instrument with `(layer tension)` is heard more
as it rises, and one with `(layer calm)` less.  A bell in `b`, at E and
G in octave 5, comes in only with the tension:

    :wave glass 5 0 0 2 0 0 0 1
    :instrument bell (layer tension) (wave glass) (env (0 0) (3 40) (1200 0)) (release 600) (gain 22) (pan -30)
    :channel bell
    Home
    :octave 5
    :step 8
    cb

```
 x-tracker  harbour.xon [+]   "harbour"   bpm 100  rows 4  ticks 6   octave 5  step 8
 order: a [b] a b
 F1 Help  F2 Pattern  F3 Samples  F4 Instruments  F5 Info  F11 Order  F12 Song
     1 lead 01          2 kick 02          3 hat 03           4 bass 04          5 bell 05
  0 E-5 01 ... ....... C-4 02 ... ....... C-4 03 ... ....... C-2 04 ... ....... E-5 05 ... .......
  1 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
  2 G-5 01 ... ....... ... .. ... ....... C-4 03 ... ....... ... .. ... ....... ... .. ... .......
  3 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
  4 E-5 01 ... ....... C-4 02 ... ....... C-4 03 ... ....... ... .. ... ....... ... .. ... .......
  5 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
  6 D-5 01 ... ....... ... .. ... ....... C-4 03 ... ....... ... .. ... ....... ... .. ... .......
  7 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
  8 C-5 01 ... ....... C-4 02 ... ....... C-4 03 ... ....... G-2 04 ... ....... G-5 05 ... .......
  9 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
 10 ... .. ... ....... ... .. ... ....... C-4 03 ... ....... ... .. ... ....... ... .. ... .......
 11 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
 12 B-4 01 ... p3      C-4 02 ... ....... C-4 03 ... ....... ... .. ... ....... ... .. ... .......
 13 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
 14 ... .. ... ....... ... .. ... ....... C-4 03 ... ....... ... .. ... ....... ... .. ... .......
 15 ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... ....... ... .. ... .......
```

To hear the bell, set the tension and play the song:

    :tension 60
    Space

The top line says what is playing, and the tension when it is not 0:

```
 x-tracker  harbour.xon [+]   "harbour"   bpm 100  rows 4  ticks 6   octave 5  step 8   > song  tension 60
```

The tension, 0 to 100, is how the song is heard, not part of the file:
`;` and `'` take it down and up by 10 while it plays.  `:tension-bpm N`
sets how much the tempo rises at full tension.

### Effects over the mix

An effect over the whole mix is added with `:effect` and its form; they
run in the order they are added:

    :effect (reverb 90 70 22)
    :effect (echo 300 30 15)

`:effects` lists them, numbered from 1; `:effect 2` puts the second on
the command line to edit, and `:effect drop 2` drops it.

### Saving

    :w

writes the file; `:w FILE` writes it to another, and in another folder
its samples' files are named from there.  The first `:w` of a
session copies the file as it was to `harbour.xon.bak`.  `:wq` writes
and leaves.  This is the whole file, the waves first:

```xon
(wave soft 8 3 1)
(wave glass 5 0 0 2 0 0 0 1)

(song "harbour" (bpm 100) (rows 4) (ticks 6)
  (reverb 90 70 22)
  (echo 300 30 15)
  (instrument lead (wave sine) (env (0 0) (5 70) (250 35)) (release 150) (gain 50))
  (instrument kick (wave sine) (note "C2") (env (0 0) (2 95) (140 0)) (bend (0 700) (45 0)) (release 30) (gain 60))
  (instrument hat (wave noise) (hz 1) (cut 85) (env (0 0) (1 30) (35 0)) (release 15) (gain 18) (pan 30))
  (instrument bass (wave soft) (cut 30) (env (0 0) (6 80) (600 50)) (release 120) (gain 50))
  (instrument bell (layer tension) (wave glass) (env (0 0) (3 40) (1200 0)) (release 600) (gain 22) (pan -30))
  (pattern a
    (lead "E5 .  D5 .  C5 .  .  .  C5 .  A4/v20,6 .  .  .  .  .")
    (kick "C4 .  .  .  C4 .  .  .  C4 .  .  .  C4 .  .  .")
    (hat  "C4 .  C4 .  C4 .  C4 .  C4 .  C4 .  C4 .  C4 .")
    (bass "A2 .  .  .  .  .  .  .  F2 .  .  .  .  .  .  ."))
  (pattern b
    (lead "E5 .  G5 .  E5 .  D5 .  C5 .  .  .  B4/p3 .  .  .")
    (kick "C4 .  .  .  C4 .  .  .  C4 .  .  .  C4 .  .  .")
    (hat  "C4 .  C4 .  C4 .  C4 .  C4 .  C4 .  C4 .  C4 .")
    (bass "C2 .  .  .  .  .  .  .  G2 .  .  .  .  .  .  .")
    (bell "E5 .  .  .  .  .  .  .  G5 .  .  .  .  .  .  ."))
  (order a b a b))
```

The editor writes a song it changed this way, its patterns a row a
line with the cells lined up; what it did not change, other songs and
comments, it writes back as it was.  The file can be edited by hand as
well, and opened again.

## Working in the editor

### The pages

The function keys go to the editor's pages, as in Impulse Tracker and
Schism Tracker; Escape on a page goes back to the pattern.  A desktop
or a terminal may take an F-key for itself, as macOS takes F11, so
each page is also Alt and its place in the row of pages: Alt-1 the
help, Alt-2 the pattern, Alt-3 the samples, Alt-4 the instruments,
Alt-5 the info page, Alt-6 the order and Alt-7 the song; a screen 122
columns wide shows them beside the F-keys in the row.
`:page NAME` goes to a page by its name or the start of it, `:page o`
the order, and the settings file binds other keys to them,
`(key page-order "o")`.

- F1 the help, F2 the pattern.
- F3 the samples: the sound files the file keeps as waves (WAV, AIFF,
  FLAC, Ogg Vorbis or MP3), the settings of the one picked beside them,
  and its sound drawn beneath, its loop between `[` and `]`.
  `:sample NAME FILE [ROOT] [START END]`
  reads one, from the directory of the file edited, as the wave NAME;
  an instrument plays it with `(wave NAME)`.  ROOT is the note it
  sounds at as recorded, START and END the frames it loops between.
  Space or the note keys hear the one picked.  See "Editing a sample".
- F4 the instruments, numbered as the pattern shows them, with the
  props of the one picked and its envelope drawn.  Enter edits it all,
  Space or the note keys hear it.  Tab gives the keys to its props: up
  and down pick one, left and right change it (Alt ten at a time): a
  number within its range, a wave through the mixer's own and the
  file's, a pass through low, band and high.  Space turns a layer
  between calm and tension; Enter types the prop's value, as
  `gain: 80`; Delete drops the prop; Insert picks one the instrument
  lacks from a list, Enter adding it after the prop picked and Escape
  going back.  On its envelope, left and right pick a point, Enter
  picks it up for the arrows to move (Alt ten at a time) and puts it
  down, Insert adds a point after it, Delete drops it.  Each change is
  one undo step; Tab gives the keys back to the list.
- F11 the order list: up and down pick a place, left and right change
  its pattern, Insert copies it, Delete drops it, Enter edits its
  pattern, L loops places (below).
- F12 the song's settings, its names and its effects: up and down pick
  one, left and right change a setting, Enter types it, Delete drops a
  name or an effect.
- F5 plays the song and shows what plays, as Schism Tracker's info
  page does: the place in the order, the pattern and row heard, the
  voices sounding, and each channel's instrument, the last note it
  struck, its gain and the rows since, the spectrum heard where there
  is room, a bar a band from the lowest at the left, 96 dB from the
  quietest a 16-bit sound holds to the loudest, and the rows about the
  one heard beneath.  Up and down pick a channel, M and S mute and solo
  it, Enter or G edits the pattern heard at the row heard, and + and -
  play the place after or before.  Ctrl-F5 plays the song and stays on
  the page.  F6 plays the pattern, Shift-F6 the song from the pattern,
  F7 from the playback mark, or with none from the cursor's row; F8
  stops, and Shift-F8 pauses and plays on from where it stopped.
  Ctrl-F6 plays the pattern from the cursor's row.  Ctrl-F7 marks the
  cursor's row for F7, and at the mark takes it away.
- F9 or ctrl-l lists the folder of the file edited, as Schism Tracker's
  load page does: the folder above first, then its folders, then its
  `.xon` song files, each by name, names starting with a dot left out.
  Up, down, PgUp, PgDn, Home and End move the cursor, which starts on
  the file edited.  Enter on a folder lists it, and on a file opens it,
  as `:open FILE` does; Escape closes the list.  A click opens the entry
  under it, and the wheel moves the cursor.
- F10 lists the same folder to save the song in, with the name to write
  it under on the line beneath, the file's own to begin with.  Enter
  writes it there, with `.xon` after a name of no ending; a file already
  there, other than the one edited, is written over when Enter is
  pressed again.  Tab goes to the list and back to the name, and up and
  down go to the list too: Enter there goes into a folder, or takes a
  file's name.  A folder's name typed lists that folder.  Escape closes
  the page.
- ctrl-s writes, as `:w`; Shift-F10 types `:render FILE`, the file's name
  with `.wav`; ctrl-q quits, as `:q`.  ctrl-w types `:w` and the file's
  name, to write it under another; ctrl-n starts a new file of one empty
  song, as `:new`, and asks twice when the song has changes not written.
- Alt-F1 to Alt-F8 mute channels 0 to 7 from any page, and again hear
  them.

### The mouse

The mouse works as in Schism Tracker, where the terminal reports it.
A click picks what is under it:

- on the pattern, the cell's column, and on a channel's heading, the
  channel; Shift and a click marks a block from the cursor to there;
- on a list (F3, F4, F5, F11, F12), its line; a click on the line
  already picked does what Enter does there;
- on the order, the place, its pattern to edit;
- on the row of pages, the page; F1 the help.

A drag marks a block on the pattern, moves an envelope's point on F4,
and moves the loop's nearer end on F3's sound; the right button puts
the loop's end where it is.  A drag is one step of undo.  The wheel
scrolls the pattern three rows, a list a line, a setting on F3 up or
down, and the help.  While the editor has the mouse the terminal
cannot select text with it; `:set mouse off` gives it back.

### A MIDI keyboard

With `(midi on)`, the first MIDI input there, or `(midi "DEVICE")`,
the one named, is read as the editor starts.  A note played is heard
on every page, the instrument or the sample picked sounding it, and
the notes of a chord are heard together.  On the pattern, with no
line typed, it is put in the cursor's cell as a typed note is: in the
octave set, the cell's effects kept, the cursor moved on by the step.
The velocity is the gain in the volume column, `:79` for 100, none
for 127; a chord goes into the rows one after another.  With
`(midi-off on)`, a note let go puts a let-go `-` at the cursor once
no key is held.  A note is heard for four rows, however long it is
held.

### Editing a sample

F3's settings are Impulse Tracker's, kept in the sample's form after
its file:

    (wave kick (sample "kick.wav" 100 1900 (volume 48) (pan 20) (speed 22050)))

- `(volume 0-64)` and `(global 0-64)`: the sample's default and global
  volume, 64 as recorded.  An instrument that plays it is heard at its
  gain times both.
- `(pan 0-64)`: where it is heard, 32 the middle; with none, where the
  instrument puts it.
- `(speed HZ)`: the frames a second that sound C-5, Impulse Tracker's
  name for x-tracker's C4.
- START END after the file: the loop.
- `(loop pingpong)`: the loop played forwards then backwards, over and
  over; without it, forwards only.
- `(sustain START END)` and `(vibrato SPEED DEPTH RATE WAVE)` are kept
  and shown, and not heard: the mixer has no sustain loop and no
  vibrato of a sample's own.

Tab walks the settings and left and right change the one picked, with
Alt a big step; Space turns a pan or a sustain loop on or off, and a
loop on, then there and back (ping-pong), then off;
Enter types the setting as `:sound set KEY N`.

The sound is edited on Schism Tracker's keys:

    Alt-G  reverse          Alt-I  upside down     Alt-H  centred about 0
    Alt-M  amplify, the loudest it can be offered
    Alt-B  cut before the loop                    Alt-L  cut after it
    Alt-E  resize, read between frames            Alt-F  resize, the nearest
    Alt-Shift-E  Alt-Shift-F  resample: resized, its pitch kept
    Alt-Shift-D  stereo to mono: a sample is one channel already
    + -    the C-5 speed a semitone              Alt-+ Alt--  an octave
    Alt-V  the loop crossfaded: its end faded into the frames before it
    Alt-O  write it to its WAV file               ctrl-z  undo an edit

The list is edited on Schism Tracker's keys too.  Enter lists the
folder of the sample's file, as F9 lists songs: the folder above, its
folders, then its sound files (WAV, AIFF, FLAC, Ogg Vorbis, MP3), the
cursor on the sample's file.  Enter on a file loads it in the sample's
place, as `:sample NAME FILE` does, the file named from the song's
folder; its settings are kept.  Insert, or Enter with no sample, lists
the song's folder for a new sample, named for its file: spaces become
`-`, and `-2` or more goes after a name that is taken.


    Alt-D  drop the sample; its WAV file is kept, and an instrument
           that plays it keeps it from being dropped
    Alt-P  copy it: its sound written to NAME-2.wav beside its file
    Alt-Up Alt-Down  move it up, down the list
    Alt-R  `:replace-sample NAME`: the song's instruments that play it
           play NAME instead
    Alt-S  `:swap-sample NAME`: it and NAME trade places in the list;
           the song is heard as before
    Alt-X  `:exchange-sample NAME`: it and NAME trade sounds, each name
           where it was, and what played one plays the other's
    Alt-F9 Alt-F10  mute, solo the instruments that play it

`:sound OP [N] [FROM TO]` does those and the edits with no key:
`silence`, `fade-in`, `fade-out`, `cut` and `crop` over the frames
FROM to TO, else the loop, else all of the sound; `normalise`.  An
edited sound is heard at once, marked `*` in the list, and kept until
Alt-O writes it; `:q` says so first.  The WAV reader takes the mean of
a file's channels, so a sample is one channel already.

### Typing notes

- The step, `{` and `}` or `:step N`, is how far the cursor moves after
  a note, 0 to 64.  A step of 0 stays on the cell, to try notes; the
  step of a beat types a line of drums.
- `<` and `>`, or `:octave N`, set the octave, 0 to 8.
- A note typed over a cell keeps the cell's gain and effects: `g` over
  `C4:50/v20,4` makes `F#4:50/v20,4`.
- `.` or Delete types a hold, `-` or `` ` `` a let-go, `1` a cut.
- `4` hears the cell and `8` the whole row, and moves down.
- In the instrument column two digits give the channel another
  instrument, by its number on F4: x-tracker plays a channel with one
  instrument, every row.
- In the volume column two digits are the note's gain in percent; `.`
  clears it.
- In the effect column a letter starts an effect, typed after it as
  after a `/` (`:help effects`).
- Enter edits the cell as text; a cell that is not a note, a hold or a
  let-go is refused, and says why.

### Rows and patterns

- Insert pushes the channel's rows down from the cursor, Shift-Delete
  pulls them up.  `I` and `D`, or Alt-Insert and Alt-Delete, insert and
  delete a row in every channel.  `:len N` makes the pattern N rows
  long, 1 to 256.
- `:pattern NAME` edits a pattern, made empty with the same channels if
  it is new.  `:patterns` lists them.
- `:copy-pattern NEW`, `:rename-pattern NEW` and `:drop-pattern [NAME]`
  copy, rename and drop the pattern edited, or the one named.

### Blocks

The block keys are Impulse Tracker's.  Alt-B marks where a block
begins and Alt-E where it ends; Shift and the arrows mark one as the
cursor moves.  Alt-L marks the channel's column, then the whole
pattern's; Alt-D marks a beat's rows, twice as many each time again.
Alt-U unmarks.

- Alt-C copies the block, Alt-Z cuts it.
- Alt-P pastes it at the cursor with the rows below pushed down, Alt-O
  pastes over, and Alt-M pastes only into the holds.  Alt-Y swaps:
  it pastes over, and the cells pasted over are copied in place of
  what was.
- Alt-Q and Alt-A move the notes a semitone up and down, with Shift an
  octave.
- Alt-K slides the gains from the block's first row to its last, and
  Alt-X the first effect's numbers.
- Alt-W clears the gains, Alt-V sets them (`:gain PCT`), Alt-J takes them
  up or down (`:amplify PCT`).
- Alt-F stretches the block to twice its rows and Alt-G squeezes it to
  half.
- Alt-S has another instrument play the channel.

`V` marks a block from the cursor as well; move to its other corner.
`Y` copies it, `X` cuts it and `P` pastes it at the cursor; with
nothing marked they take the one cell.  Delete clears the block.

`:transpose N` moves the notes of the block, or the cell, N semitones,
`:transpose 12` an octave up and `:transpose -12` down.  `:gain PCT` sets
their gain.

### Channels

`:channel INSTRUMENT` adds a channel at the right; `:drop` drops the
cursor's.  `(` and `)` move the cursor's channel left and right.
`:channel-instrument NAME` has another instrument play the cursor's
channel.  An instrument can play more than one channel: two channels of
a pad are a two-note chord.

### Instruments

- `E` edits the cursor's channel's instrument on the command line.
- `:instrument NAME` alone edits an instrument's form, or starts a new
  one; `:instrument NAME PROP ...` makes or changes it whole.
- `:instruments` lists them, and the patterns each plays in.
- `:copy-instrument NAME NEW`, `:rename-instrument NAME NEW` (every
  channel it plays follows), `:drop-instrument NAME` (only one no
  channel plays).

### The order

`O` edits the order in place: left and right pick a place, up and down
change its pattern, `i` copies it, `N` puts a new pattern copied from
it after it, named `NAME-2`, `d` drops it, `[` and `]` move it, Enter
edits its pattern, and Escape is done.  `:order NAME ...` sets
it whole.

### Songs

A file can hold any number of songs.  `:song` lists them to pick one
with up, down and Enter; `:song NAME` edits one, or makes it new.
`:rename NAME` renames the song, `:copy-song NAME` copies it, and
`:drop-song` drops it.  `:bpm`, `:rows`, `:ticks` and `:tension-bpm`
set its timing.

### Names

A number in an instrument, a song effect or a cell's effect can be a
name, worked out as the song plays: `bpm`, `rows`, `ticks`, and `row`,
`beat` and `tick`, each one's length in ms.  `:let NAME EXPR` gives the
song a name of its own, written in the file as `(let NAME EXPR)`:

    :let gap (* 2 row)
    :effect (echo gap 30 16)

The echo then repeats two rows on at any tempo.  `:let` lists the
song's names, `:let NAME` puts one on the command line to edit, and
`:let drop NAME` drops it; F12 lists them too.  `:help names` has the
sums a name can be.

### Waves

`:wave NAME AMP ...` makes or changes a wave, kept in the file where it
is made: a form beside the songs, or the instruments that make it;
`:wave NAME` shows one.  `:waves` lists the waves the songs name and
where each comes from.  A file opened with `-w SONGS.xon` borrows the
waves of that file: `:waves keep` copies them into this one, so it
needs no other.

### Hearing it

What is heard is the player's, not the song's: none of it changes the
file.

- Space plays the song from the pattern edited and stops it; `p` plays
  the pattern edited over and over and stops it; `G` plays from the
  cursor's row, the song, or the pattern alone when it is not in the
  order.
- `L` loops rows.  `L` on the first row marks it; `L` on the last plays
  the rows between over and over.  Escape forgets a first row marked.
  `:loop FROM TO` does the same by number, and `:loop` alone loops the
  whole pattern.  With the cursor at the top of `b`:

      L

  says `Loop from row 0: L on its last row plays it, Escape forgets.`,
  and seven rows down,

      L

  says `Looping rows 0 to 7: p plays the whole pattern.`  The top line
  shows the rows looping:

```
 x-tracker  harbour.xon [+]   "harbour"   bpm 100  rows 4  ticks 6   octave 5  step 8   > rows 0-7  tension 60
```

- `L` on F11 loops places of the order, to practise a section of several
  patterns: `L` on the first place marks it, `L` on the last plays the
  places between over and over from the first, and `L` again plays the
  whole order on from where it is heard.  Escape forgets a first place
  marked.  `:loop order FROM TO` does the same by number, places counted
  from 0 as F11 shows them, and `:loop order` alone stops it.  The
  places looped are drawn in the block's colour on the order line and
  on F11, the top line says `> loop 1-2` while they play and `loop 1-2`
  while they do not, and Space plays from the loop's first place.
- `M` mutes the cursor's channel and `S` solos it; again, it is heard as
  before.  The channels are counted from 0 at the left, so `M` on the
  bell's channel says `Channel 4 muted.`, and again,
  `Channel 4 heard again.`  `H` and `A` mute and solo the channel's instrument, in every
  channel it plays.  `:mute INSTRUMENT` and `:solo INSTRUMENT` do the
  same by name; `:mute` alone says what is muted and soloed, and
  `:unmute` hears everything again.  A muted channel's heading is drawn
  dim and a soloed one's green.  A mute or a solo is heard from the next
  row.
- `;` and `'` take the tension down and up by 10, `_` and `+` the pace
  by 10 percent, `9` and `0` the volume by 10 percent; `:tension N`,
  `:pace N` (10 to 400) and `:volume N` (0 to 100) set them.  They are
  heard at once, and the top line shows each that is not at its usual.
- `:render FILE` writes the song played once, ringing out, to a WAV
  file, as it is heard: with its mutes, tension, pace and volume.  From
  the command line, `render FILE -o OUT.wav` writes it as written, at
no tension and nothing muted.

### Undo

`U` or ctrl-z undoes and `R` or ctrl-y redoes, on every page, as far
back as the session goes (200 changes unless the settings say
otherwise), a dropped song included.  Every edit is one history: a
cell, the order, an instrument, a setting on F12, an envelope's point
dragged, a sample's setting or its sound cut, faded or resampled on
F3.  An undo goes back to the song and pattern the edit was made in,
and a sound undone is heard as it was, written or not.

### Settings

The octave, the step, following, the backup, undo, the mouse, MIDI, the
colours and the keys can be set in `~/.config/x/tracker.xon`, and for
a session with `:set NAME VALUE`; `:set` alone lists them.  The README
has the file's forms and every key's action name, to bind it to
another key.

## Where next

- [writing.md](writing.md): the song format, every effect, and writing
  drums, bass, pads, chords, tension and structure.
- `data/demo.xon`: `lantern`, short, and `lighthouse`, with every
  effect.  Open one, press Space, and change it.
- `data/hungarian-dance-5.xon`: Brahms's Hungarian Dance No. 5, three
  minutes long, its Allegro, Vivace and ritardandos written into the
  rows.  writing.md says how.
- `data/undertow.xon`: drum and bass at 174 bpm, eighteen patterns
  from the intro through two drops to the outro, none played twice.
