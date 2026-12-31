; # x-tracker -- a music tracker on x-lang
;
; ## tracker/help.x -- the help, one source for the editor and the command line
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; Everything the help says is in the tables here: the keys, the commands,
; a cell's effects, a song's items, an instrument's props, the settings
; and the command line's words.  A topic is lines made from them; ? in
; the editor pages through the topics, :help WORD shows a topic or every
; entry named WORD, and `x -l tracker -- help [WORD]` prints the same.
;
; An entry is (NAME USAGE LINE ...): what it is looked up by, how it is
; written, and what it does.

(module tracker/help)

; --- the tables ----------------------------------------------------------------

; The keys, (ACTIONS KEYS TEXT), grouped under headings (a string): ACTIONS
; the names :set key binds them by (tracker/config), nil for a key that
; cannot be bound.
(def %hp-keys
  (list "Pages"
        (list (list (lit page-help)) "F1 Alt-1" "this help")
        (list (list (lit page-pattern)) "F2 Alt-2" "the pattern editor")
        (list (list (lit page-samples)) "F3 Alt-3" "the samples: their settings, and their sound drawn and edited")
        (list (list (lit page-instruments)) "F4 Alt-4" "the instruments, and an instrument's props and envelope edited")
        (list () "Tab on F4" "its props: up down pick, left right change, Space a layer, Enter type it, Insert add, Delete drop")
        (list (list (lit page-info)) "F5 Alt-5" "what plays, the song played")
        (list (list (lit page-order)) "F11 Alt-6" "the order list: L on a first place and L on a last loops them; L again stops")
        (list (list (lit page-song)) "F12 Alt-7" "the song's settings, its names and its effects: Enter edits one, Delete drops it")
        (list () ":page NAME" "the page named, or the one its name starts with: :page o the order")
        (list () "F9 ctrl-l" "the folder's folders and song files: Enter opens one, as :open, or goes into a folder; Escape closes")
        (list () "F10" "write the song under a name in a folder: Enter writes, Tab goes to the list of the folder and back, Escape closes")
        (list () "ctrl-s" "write the file, as :w")
        (list () "ctrl-w" "write it under a name typed: :w and the file's name, to change")
        (list () "ctrl-n" "a new file of one empty song, as :new")
        (list () "Shift-F10" "render the song to a WAV file: :render FILE typed, the file's name with .wav")
        (list () "Escape" "on a page, back to the pattern")
        "Notes"
        (list () "z s x d c v g b h n j m ," "a note, C to C, in the octave; heard as it is typed")
        (list () "q 2 w 3 e r 5 t 6 y 7 u i" "a note, the octave above")
        (list (list (lit hold)) ". or Delete" "hold: what sounds carries on")
        (list (list (lit let-go)) "- or `" "let go: what sounds fades over its release")
        (list () "1" "cut: what sounds stops there, /c0")
        (list (list (lit octave-down) (lit octave-up)) "< >" "the octave notes are typed in, down, up")
        (list (list (lit step-down) (lit step-up)) "{ }" "the step: rows the cursor moves after a note")
        (list () "4 8" "hear the cell, the whole row, and move down")
        "Moving"
        (list (list (lit up) (lit down)) "up down" "a row up, down")
        (list (list (lit left) (lit right)) "left right" "the cell's note, instrument, volume and effect columns, then the next channel's")
        (list () "Alt-left Alt-right" "a channel left, right")
        (list (list (lit next-channel)) "Tab Shift-Tab" "the next channel's note, the one before's")
        (list (list (lit page-up) (lit page-down)) "PgUp PgDn" "sixteen rows up, down")
        (list (list (lit top) (lit bottom)) "Home End  Ctrl-PgUp Ctrl-PgDn" "the first row, the last")
        (list (list (lit previous) (lit next)) "[ ]" "the pattern before, after in the order")
        "Editing"
        (list () "digits" "in the instrument column, the channel's instrument by its number (F4 lists them);"
              "  in the volume column, the note's gain in percent; . there clears it")
        (list () "a letter" "in the effect column, an effect typed after it (:help effects)")
        (list (list (lit edit-cell)) "Enter" "edit the cell's text: NOTE[:GAIN][/EFFECT...]")
        (list (list (lit edit-instrument)) "E" "edit the channel's instrument, its form on one line")
        (list () "Insert Shift-Delete" "insert a row in the channel, delete one")
        (list (list (lit insert-row) (lit delete-row)) "I D  Alt-Insert Alt-Delete" "insert a row, delete one, in every channel")
        (list (list (lit channel-left) (lit channel-right)) "( )" "move the channel left, right")
        (list (list (lit order)) "O" "edit the order in place (:help order)")
        (list (list (lit undo) (lit redo)) "U R  ctrl-z ctrl-y" "undo, redo: every edit on every page, one history")
        "Blocks"
        (list () "Alt-B Alt-E" "mark where the block begins, where it ends")
        (list () "Shift-arrows" "mark a block from the cursor as it moves")
        (list () "Alt-L Alt-D" "mark the channel's column, then the pattern's; mark rows a beat at a time")
        (list () "Alt-U" "unmark the block")
        (list (list (lit mark)) "V" "mark a block from the cursor; move to its other corner")
        (list (list (lit copy) (lit cut) (lit paste)) "Y X P" "copy, cut, paste the block, or the cell")
        (list () "Alt-C Alt-Z" "copy the block, cut it")
        (list () "Alt-P Alt-O Alt-M" "paste, the rows pushed down; paste over; paste into the holds only")
        (list () "Alt-Y" "swap: paste over, and the cells pasted over copied in place of the clipboard")
        (list () "Alt-Q Alt-A" "the block a semitone up, down; with Shift an octave")
        (list () "Alt-K" "the gains slid from the block's first row to its last")
        (list () "Alt-X" "the first effect's numbers slid from the block's first row to its last")
        (list () "Alt-W" "the block's gains cleared")
        (list () "Alt-V Alt-J" "the block's gains set, :gain PCT; taken up or down, :amplify PCT")
        (list () "Alt-S" "the channel played by another instrument, :channel-instrument")
        (list () "Alt-F Alt-G" "the block stretched to twice its rows, squeezed to half")
        (list () "Delete" "with a block marked, clear it")
        "Playing"
        (list (list (lit play)) "Space" "play the song from the pattern edited, or stop")
        (list (list (lit play-pattern)) "p" "play the pattern edited over and over, or stop")
        (list () "F5 F6 Shift-F6 F7 F8" "play the song and show what plays; the pattern; the song from the pattern; from the mark or the cursor's row; stop")
        (list () "Ctrl-F6" "play the pattern edited from the cursor's row")
        (list () "Ctrl-F7" "mark the cursor's row for F7 to play from; at the mark, take it away")
        (list () "Ctrl-F5 Shift-F8" "play the song, staying on the page; pause, and play on from where it stopped")
        (list (list (lit play-here)) "G" "play the song from the cursor's row")
        (list (list (lit loop)) "L" "loop rows: L on the first, L on the last; L again stops")
        (list (list (lit mute-channel) (lit solo-channel)) "M S  Alt-F9 Alt-F10" "mute the channel, solo it; again to undo")
        (list () "Alt-F1 to Alt-F8" "mute channel 0 to 7, on any page; again to undo")
        (list (list (lit mute-instrument) (lit solo-instrument)) "H A" "mute the channel's instrument, solo it")
        (list (list (lit tension-down) (lit tension-up)) "; '" "the tension down, up: the tension layer and tempo")
        (list (list (lit pace-down) (lit pace-up)) "_ +" "the pace down, up: the whole song slower, faster")
        (list (list (lit volume-down) (lit volume-up)) "9 0" "the volume down, up")
        (list (list (lit follow)) "F" "follow the playing: the pattern and row heard shown")
        "Info (F5)"
        (list () "up down" "pick a channel")
        (list () "M S" "mute the channel, solo it")
        (list () "Enter G" "edit the pattern heard, at the row heard")
        (list () "+ -" "play the place after, before, in the order")
        "Samples (F3)"
        (list () "up down" "pick a sample; Enter loads another sound for it, Insert a new one, from a list of sound files")
        (list () "Tab Shift-Tab" "the next setting, the one before; past the last, the list again")
        (list () "left right  Alt-left Alt-right" "the setting down, up; a step at a time, with Alt a big step")
        (list () "Space" "on a pan or a sustain loop, turn it on or off; on a loop, on, then ping-pong, then off; else hear the sample")
        (list () "z s x ... q 2 w ..." "hear the sample at the note, in the octave")
        (list () "Alt-G Alt-I Alt-H" "the sound reversed, upside down, centred about 0")
        (list () "Alt-Shift-D" "stereo to mono: a sample is one channel already, a file's channels read as their mean")
        (list () "Alt-M" "the sound amplified, :sound amplify PCT, the loudest it can be offered")
        (list () "Alt-B Alt-L" "the sound before the loop cut away, after it")
        (list () "Alt-E Alt-F" "the sound resized to N frames, read between its frames; read at the nearest")
        (list () "Alt-Shift-E Alt-Shift-F" "the sound resampled to N frames, its pitch kept")
        (list () "+ -  Alt-+ Alt--" "the C-5 speed a semitone up, down; an octave")
        (list () "Alt-V" "the loop crossfaded, :sound crossfade N: its end faded into the frames before its start")
        (list () "Alt-O" "write the sound edited to its WAV file, or to a WAV file beside its AIFF, FLAC, Vorbis or MP3 file, NAME.wav, which the sample then names")
        (list () "Alt-D" "drop the sample, its file kept; refused while an instrument plays it")
        (list () "Alt-P" "copy the sample, its sound written to NAME-2.wav beside its file")
        (list () "Alt-Up Alt-Down" "move the sample up, down the list")
        (list () "Alt-R" "the song's instruments that play it given another, :replace-sample NAME")
        (list () "Alt-S" "trade places in the list with another, :swap-sample NAME; the song is heard as before")
        (list () "Alt-X" "trade sounds with another, :exchange-sample NAME: what played one plays the other's")
        (list () "Alt-F9 Alt-F10" "mute the instruments that play the sample, solo them; again to undo")
        (list () "ctrl-z ctrl-y" "undo, redo an edit of the sound, in the one history")
        "A MIDI keyboard (midi on)"
        (list () "a note" "heard; on the pattern put at the cursor, the velocity its gain, its effects kept; moves by the step")
        (list () "a chord" "its notes heard together, put in the rows one after another")
        (list () "a note let go" "with (midi-off on), a let-go - at the cursor once no key is held")
        "The mouse (mouse on)"
        (list () "click a page" "on the row of pages under the order, show it; F1 the help")
        (list () "click a place" "on the order, edit its pattern")
        (list () "click a cell" "move the cursor to the cell's column; a channel's heading, to the channel; Shift, mark to it")
        (list () "drag" "on the pattern, mark a block; on F4, an envelope's point; on F3's sound, the loop's nearer end")
        (list () "right-click" "on F3's sound, put the loop's end there")
        (list () "click a line" "in a list, pick it; the line picked, as Enter")
        (list () "wheel" "scroll the pattern three rows, a list a line, a setting of F3 up or down, the help")
        "The editor"
        (list (list (lit command)) ":" "type a command (:help commands)")
        (list () "left right Home End" "in a line typed, move the cursor; with Ctrl or Alt b, f, a word; text goes in at it"
              "  Backspace Delete, ctrl-u ctrl-k ctrl-w: the character before, at it, all before, after, the word before; ctrl-y puts it back")
        (list () "up down  ctrl-r ctrl-s" "in a line typed, the lines of its kind typed before; search them back, forward as you type"
              "  kept in ~/.local/state/x/tracker-history, each kind its own: commands, cells, effects, instruments")
        (list (list (lit help)) "?" "this help: n, p the next and previous topic")
        (list (list (lit quit)) "ctrl-c  ctrl-q" "quit, as :q")))

; The commands, each an entry, grouped under headings.
(def %hp-commands
  (list "The file"
        (list "w" ":w [FILE]" "write the file, or to FILE, its samples named from there; a .bak of it is kept first (:set backup)")
        (list "q" ":q" "quit; refused once while there are changes not written")
        (list "q!" ":q!" "quit, the changes lost")
        (list "wq" ":wq [FILE]  :x [FILE]" "write, then quit")
        (list "x" ":x [FILE]" "write, then quit, as :wq")
        (list "open" ":open FILE" "edit FILE in place of this file; refused once while there are changes not written")
        (list "new" ":new" "a new file of one empty song, with no name; refused once while there are changes not written")
        "Songs"
        (list "song" ":song [NAME]" "edit the song NAME, made if new; alone, pick one from a list")
        (list "rename" ":rename NAME" "rename the song")
        (list "copy-song" ":copy-song NAME" "copy the song as NAME, and edit the copy")
        (list "drop-song" ":drop-song" "drop the song from the file; U brings it back")
        (list "bpm" ":bpm N" "beats a minute, 1-999")
        (list "rows" ":rows N" "rows a beat, 1-999: every Nth row is drawn as a beat")
        (list "ticks" ":ticks N" "ticks a row, 1-999: the clock a cell's effects run on")
        (list "tension-bpm" ":tension-bpm N" "beats a minute added at full tension, 0-999")
        (list "order" ":order NAME ..." "the patterns in the order they play; O edits it in place")
        "Patterns and channels"
        (list "pattern" ":pattern NAME" "edit the pattern NAME, made if new with the channels of this one")
        (list "patterns" ":patterns" "list the patterns: rows, channels, times played")
        (list "copy-pattern" ":copy-pattern NEW" "copy the pattern as NEW, and edit the copy")
        (list "rename-pattern" ":rename-pattern NEW" "rename the pattern, in the order too")
        (list "drop-pattern" ":drop-pattern [NAME]" "drop the pattern, or NAME, from the song and the order")
        (list "len" ":len N" "the pattern's rows, 1-256: cut, or held to the end")
        (list "channel" ":channel INSTRUMENT" "add a channel played by INSTRUMENT")
        (list "drop" ":drop" "drop the cursor's channel; a pattern keeps one")
        (list "channel-instrument" ":channel-instrument NAME" "the cursor's channel played by instrument NAME")
        (list "transpose" ":transpose N" "the block marked, or the cell, N semitones up or down")
        (list "gain" ":gain PCT" "the block marked, or the cell, at PCT percent, 0-400")
        (list "amplify" ":amplify PCT" "the gains of the block marked, or the cell, taken to PCT percent of themselves")
        "Instruments, effects and waves"
        (list "instrument" ":instrument NAME [PROP ...]" "make or change an instrument; NAME alone opens its form to edit"
              "  (:help instruments lists the props)")
        (list "instruments" ":instruments" "list the instruments and the patterns each plays in")
        (list "copy-instrument" ":copy-instrument NAME NEW" "copy instrument NAME as NEW")
        (list "rename-instrument" ":rename-instrument NAME NEW" "rename an instrument, in every channel too")
        (list "drop-instrument" ":drop-instrument NAME" "drop an instrument no channel plays")
        (list "effects" ":effects" "list the effects over the whole mix, in the order they run")
        (list "effect" ":effect (NAME N ...)" "add an effect over the mix (:help song lists them)"
              "  :effect K edits the Kth, :effect K (NAME N ...) replaces it, :effect drop K drops it")
        (list "let" ":let NAME EXPR" "make or change a name a number can be: :let gap (* 3 tick)"
              "  :let lists them, :let NAME edits one, :let drop NAME drops it (:help names)")
        (list "waves" ":waves  :waves keep" "list the waves the songs name and where each comes from;"
              "  keep copies the ones borrowed from -w files into this file")
        (list "wave" ":wave NAME [AMP ...]" "show a wave, or make or change it: the strengths of its harmonics")
        (list "sample" ":sample NAME FILE [ROOT] [START END]" "keep the sound file FILE (WAV, AIFF, FLAC, Ogg Vorbis or MP3) as the wave NAME: heard at ROOT, looped from START to END"
              "  (sample frames); FILE named from the directory of the file edited")
        (list "sound" ":sound OP [N] [FROM TO]" "edit the sound of the sample picked on F3: reverse invert centre normalise amplify PCT silence"
              "  fade-in fade-out cut crop cut-before cut-after resize N stretch N resample N crossfade N; save, undo;"
              "  :sound set KEY N sets a setting. FROM TO are frames: else the loop for silence, fades and cuts, else all")
        (list "replace-sample" ":replace-sample NAME" "the song's instruments that play the sample picked on F3 play the sample NAME")
        (list "swap-sample" ":swap-sample NAME" "the sample picked on F3 and the sample NAME trade places in the list; the song is heard as before")
        (list "exchange-sample" ":exchange-sample NAME" "the sample picked on F3 and the sample NAME trade sounds: each name stays, and plays the other's")
        "Playing"
        (list "tension" ":tension N" "the tension heard, 0-100: the tension layer in, the calm out, the tempo up")
        (list "pace" ":pace N" "the pace, 10-400 percent: the whole song slower or faster")
        (list "volume" ":volume N" "the volume, 0-100")
        (list "mute" ":mute [INSTRUMENT]" "mute an instrument; alone, say what is muted and soloed")
        (list "solo" ":solo [INSTRUMENT]" "hear only an instrument; alone, say what is muted and soloed")
        (list "unmute" ":unmute" "hear every channel and instrument again")
        (list "page" ":page NAME" "the page named, or the first whose name starts with NAME: help pattern samples instruments info order song")
        (list "loop" ":loop [FROM TO]" "loop rows FROM to TO of the pattern; alone, the whole pattern")
        (list "loop" ":loop order [FROM TO]" "loop places FROM to TO of the order, as F11 counts them; alone, stop")
        (list "render" ":render FILE" "the song played once, to a WAV file")
        "The editor"
        (list "octave" ":octave N" "the octave notes are typed in, 0-8")
        (list "step" ":step N" "rows the cursor moves after a note, 0-64")
        (list "set" ":set [NAME VALUE ...]" "change a setting for this session; alone, list them (:help settings)")
        (list "help" ":help [WORD]" "the help on a topic, or on every command, effect, prop or setting named WORD")))

; A cell's effects, after a /: an entry each, named by its letter.
(def %hp-effects
  (list (list "a" "/aX,Y,..." "arpeggio: the note, then X, then Y ... semitones up, a tick each")
        (list "v" "/vD,P" "vibrato: D cents either way, a cycle every P ticks")
        (list "s" "/sC" "slide: C cents (below 0 down) by the next slide or the note's end, then held")
        (list "p" "/pN" "portamento: from the channel's last note to this one over N ticks")
        (list "t" "/tD,P" "tremolo: D percent down and back every P ticks")
        (list "f" "/fP" "fade: to P percent by the next fade or the note's end")
        (list "l" "/lP" "low-pass: to P percent of the instrument's cut by the next l or the note's end")
        (list "w" "/wP" "width: a pulse's to P percent of its cycle by the next w or the note's end")
        (list "o" "/oH" "cut-off: the resonant filter's to H hertz by the next o or the note's end")
        (list "x" "/xC" "ring: the note rung by a modulator C cents from its pitch")
        (list "y" "/yC" "sync: the note hard-synced to a modulator C cents from its pitch")
        (list "c" "/cN" "cut: let go N ticks into the row")
        (list "d" "/dN" "delay: start N ticks into the row, on the note's own cell")
        (list "r" "/rN" "retrigger: start again every N ticks")
        (list "e" "/eMS,P,N" "echo: the note again MS ms later at P percent (50), N times (1), each at P percent of the one before")
        (list "m" "/mNUM,DEN" "tick rate: NUM/DEN ticks a second (DEN 1) from this row on, in every channel")
        (list "k" "/kN" "ticks a row: N from this row on, in every channel")
        (list "h" "/hN" "hold: this row lasts N rows more (1), its notes held, not struck again")))

; A song's items: its props and the effects over its mix.
(def %hp-song
  (list (list "bpm" "(bpm N)" "beats a minute (90)")
        (list "rows" "(rows N)" "rows a beat (4)")
        (list "ticks" "(ticks N)" "ticks a row, the clock a cell's effects run on (6)")
        (list "tension-bpm" "(tension-bpm N)" "beats a minute added at full tension (0)")
        (list "let" "(let NAME EXPR)" "a name a number can be: an integer, a name before it, or a sum (:help names)")
        (list "tick-rate" "(tick-rate NUM DEN)" "NUM/DEN ticks a second, in place of bpm: a row is its ticks")
        (list "echo" "(echo MS FB WET)" "the mix delayed MS, FB percent fed back, WET percent added")
        (list "reverb" "(reverb SIZE DECAY WET)" "a room SIZE percent of a middling one, DECAY percent fed back")
        (list "phase" "(phase LEAST-MS MOST-MS PERIOD-MS FB WET)" "a short delay swept: a phaser at a ms or two, a flanger at more")
        (list "chorus" "(chorus VOICES MS DEPTH-MS PERIOD-MS WET)" "1-4 copies of the mix, each delayed and swept")
        (list "drive" "(drive GAIN WET)" "the mix taken up GAIN percent and rounded off: saturation")
        (list "crush" "(crush BITS HZ)" "BITS of each sample's 16 kept, held HZ times a second")
        (list "sweep" "(sweep LOW-HZ HIGH-HZ PERIOD-MS RES)" "a resonant low-pass swept up and back: an auto-wah")
        (list "limit" "(limit CEILING RELEASE-MS)" "the mix held under CEILING percent of full scale")
        (list "convolve" "(convolve WAVE WET [MS])" "the mix through the first MS (2000) of the sample WAVE as a room's impulse, WET percent added")
        (list "instrument" "(instrument NAME PROP ...)" "an instrument (:help instruments)")
        (list "pattern" "(pattern NAME (INSTRUMENT \"CELLS\") ...)" "a pattern: a channel each, a cell a row")
        (list "order" "(order NAME ...)" "the patterns in the order they play")))

; An instrument's props, and a voice's: what x/audio/mixer plays.
(def %hp-props
  (list (list "wave" "(wave NAME)" "the wave a voice reads: one of the mixer's own (:help waves), or one a (wave ...) form makes")
        (list "env" "(env (MS PCT) ...)" "the level over time, straight between points; ends at the last")
        (list "release" "(release MS)" "how long a note fades once let go (200)")
        (list "gain" "(gain PCT)" "the voice's level")
        (list "pan" "(pan -100..100)" "left to right")
        (list "cut" "(cut PCT)" "a low-pass, as a percentage of the pitch's range")
        (list "filter" "(filter (MS PCT) ...)" "the low-pass moving over time")
        (list "width" "(width (MS PCT) ...)" "the wave less itself PCT of a cycle on: a saw's pulse, swept as it moves")
        (list "cutoff" "(cutoff (MS HZ) ...)" "a resonant filter after the low-pass, its cut-off in hertz over time")
        (list "res" "(res PCT)" "the resonant filter's resonance, 0-100 (0)")
        (list "pass" "(pass MODE ...)" "what the resonant filter lets through: low, band, high (low)")
        (list "ring" "(ring CENTS)" "rung by a modulator CENTS from the pitch: on a triangle, a ring modulator")
        (list "sync" "(sync CENTS)" "hard-synced to a modulator CENTS from the pitch")
        (list "detune" "(detune CENTS)" "the voice moved off its pitch")
        (list "note" "(note \"C4\")  (hz N)" "a pitch of its own: a cell's note only starts it, as a drum")
        (list "hz" "(hz N)" "a pitch of its own, in hertz")
        (list "slide" "(slide PITCH)" "the pitch slid to PITCH over the envelope")
        (list "bend" "(bend (MS CENTS) ...)" "the pitch moved over time")
        (list "at" "(at MS)" "the voice starts MS after the note")
        (list "layer" "(layer calm|tension)" "heard as the tension falls, or as it rises")
        (list "voice" "(voice PROP ...)" "a voice of its own over the instrument's other props; any number")))

; The settings, as the file (tracker/config) and :set take them.
(def %hp-settings
  (list (list "octave" "(octave N)" "the octave notes are typed in at the start, 0-8 (4)")
        (list "step" "(step N)" "rows the cursor moves after a note, 0-64 (1)")
        (list "follow" "(follow on|off)" "follow the playing (on)")
        (list "backup" "(backup on|off)" "keep FILE.bak of a file before its first :w (on)")
        (list "undo" "(undo N)" "how many changes are kept to undo (200)")
        (list "sound" "(sound on|off)" "open the audio as the editor starts (on)")
        (list "mouse" "(mouse on|off)" "take the mouse: clicks, drags and the wheel (on); off, the terminal selects text with it again")
        (list "midi" "(midi on|off|\"DEVICE\")" "take notes from a MIDI keyboard: the first there (on), the one named, or none;"
              "  read as the editor starts")
        (list "midi-off" "(midi-off on|off)" "a MIDI note let go puts a let-go - in the pattern (off)")
        (list "waves" "(waves FILE ...)" "files whose (wave ...) forms are read, as -w")
        (list "colour" "(colour NAME ATTRIBUTES FG BG)" "how NAME is drawn: title empty heading beat off instrument volume"
              "  effect cursor playing block; ATTRIBUTES a list of bold dim italic underline reverse"
              "  strike, FG and BG 0-255, a name (red, bright-blue ...) or ()")
        (list "key" "(key ACTION KEY ...)" "bind an action to other keys (:help keys names them);"
              "  (key ACTION) gives it back its own")))

; The command line's words.
(def %hp-words
  (list (list "edit" "x -l tracker -- [OPTIONS] [edit] [FILE]" "the editor; with no FILE, a new song to write with :w FILE"
              "  -s NAME the song to edit, -w SONGS.xon waves to read, -n no sound")
        (list "play" "x -l tracker -- [OPTIONS] play FILE" "play a song, the pattern heard written to standard error; q stops"
              "  -s NAME the song (the file's first), -l loop it, -w SONGS.xon waves to read")
        (list "list" "x -l tracker -- list FILE" "each song of FILE: how long it lasts, its patterns and its order")
        (list "render" "x -l tracker -- render FILE -o OUT.wav" "a song played once, to a WAV file"
              "  -s NAME the song (the file's first), -w SONGS.xon waves to read")
        (list "import" "x -l tracker -- import FILE -o OUT.xon" "a MIDI (.mid), SID (.sid), MOD (.mod), S3M (.s3m), XM (.xm) or IT (.it) file read into a song, added to OUT.xon"
              "  -s NAME the song's name (the file's); MIDI: -r N rows a beat (4);"
              "  SID: -u N the tune (its first), -t SECS how long it is played (HVSC's length, or 60);"
              "  MOD, S3M, XM, IT: its samples written beside OUT.xon, NAME-NN.wav")
        (list "help" "x -l tracker -- help [WORD]" "this help: the topics, a topic, or every entry named WORD")))

; --- the topics ----------------------------------------------------------------

(def %hp-pad (fn (_ w s) (if (< (Str8 length s) w) (Str8 pad-right w #\space s) s)))

; ENTRIES as lines, headings as they are, each entry's usage padded to W
; and the lines after its first under it.
(def %hp-entry-lines
  (fn (_ entries w)
    (List flat-map
      (fn (_ e)
        (if (str? e) (list e)
          (pair (Str8 append "  " (%hp-pad w (List ref 1 e)) "  " (List ref 2 e)) (List map (fn (_ c) (Str8 append "  " (%hp-pad w "") "  " (Str8 trim-left c))) (List drop 3 e)))))
      entries)))

(def %hp-key-lines
  (fn (_)
    (List append
      (List flat-map (fn (_ e) (if (str? e) (list e) (list (Str8 append "  " (%hp-pad 26 (List ref 1 e)) "  " (List ref 2 e))))) %hp-keys)
      (list "" "  :set key ACTION KEY binds a key; :set lists the actions and their keys."))))

(def %hp-cell-lines
  (list "A cell is a row of a channel:"
        "  C4  F#3  Bb2       a note: starts it, the last one ending"
        "  C4:60              the note at 60 percent"
        "  .                  hold: what sounds carries on"
        "  -                  let go: what sounds fades over its release"
        "Any cell can carry effects, / then a letter and its numbers:"
        "  C4/v20,4           C4 with a vibrato"
        "  ./s-200            a slide down from this row, the note held"
        "A note's effects hold until the next of their letter, or the note's end."
        "Times are ticks, a row over the song's (ticks N).  :help effects lists them."))

(def %hp-order-lines
  (list "O edits the order in place, the place picked shown <so>:"
        "  left right        pick a place"
        "  up down           change its pattern"
        "  i                 put a copy of it after it"
        "  N                 put a new pattern copied from it after it, named NAME-2"
        "  d or Delete       drop it"
        "  [ ]               move it earlier, later"
        "  Enter             edit its pattern, and stop"
        "  Escape or O       stop"
        ":order NAME ... sets the whole order at once."))

; The names topic: what a number in a song can be instead.
(def %hp-name-lines
  (list "A number in an instrument, a song effect or a cell's effect can be a name, worked out as it plays:"
        "  bpm    beats a minute as played, its tension and the pace in it"
        "  rows   rows a beat          ticks  ticks a row"
        "  row    a row's ms           beat   a beat's ms        tick   a tick's ms"
        "A song names more with (let NAME EXPR), each from the names before it:"
        "  (song \"s\" (bpm 96) (let gap (* 2 row)) (echo gap 30 16) ...)  ; two rows on at any tempo"
        "EXPR is an integer, a name, or a sum of them: (+ A B ...) (- A B ...) (* A B ...) (/ A B) (min A B ...) (max A B ...)."
        "An instrument or a song effect takes a sum where a number goes; a cell's effect takes a name and no sum: C4/ehalf,30,1."
        "A word a prop takes, (wave sine) (pass low) (layer calm), is never a name.  m, k and h take numbers."
        ":let NAME EXPR makes or changes one, :let lists them, :let drop NAME drops one; F12 lists them to edit."))

(def %hp-wave-lines
  (list "A wave is made once, beside the songs or in the instrument that plays it:"
        "  (wave glass 5 0 0 2 0 0 0 1)                   ; beside the songs, for any instrument"
        "  (song \"s\" (instrument bell (wave glass)) ...)  ; an instrument names it"
        "  (song \"s\" (instrument bell (wave glass 5 0 0 2 0 0 0 1)) ...)  ; or makes it there"
        "Two that make one name differently are an error naming both."
        "In the editor :wave NAME AMP ... makes one or changes it, and :waves lists them."
        "Its numbers are the strengths of its harmonics, the fundamental first:"
        "  (wave hollow 6 0 2 0 1)     odd harmonics: hollow, like a clarinet"
        "  (wave reed 6 4 3 2 1 1)     every harmonic, falling: bright, like a saw"
        "  (wave glass 5 0 0 2 0 0 0 1)"
        "Or the points it is drawn through, (POSITION LEVEL), straight lines between:"
        "  (wave stair (0 100) (1 100) (1 0) (2 0) (2 -100) (3 -100))"
        "The mixer's own need no making: sine, square, triangle, saw, inverse-saw, pulse, noise, metal."
        "pulse is the saw at (width (0 50)); give it a width of its own, or sweep one."
        "-w SONGS.xon borrows the waves another song file makes; :waves keep copies the borrowed in."
        "A sample is not a made wave: a WAV, AIFF, FLAC, Ogg Vorbis or MP3 file, (wave NAME (sample FILE [ROOT] [START END] SETTING ...)),"
        "  its settings as Impulse Tracker keeps them: (volume 0-64) (global 0-64) (pan 0-64) (speed HZ, C-5)"
        "  (loop pingpong: there and back) (sustain START END) (vibrato SPEED DEPTH RATE sine|ramp|square|random).  F3 edits them."
        "  The sustain loop and the vibrato are kept, and not heard: the mixer has neither."))

; The topics, (NAME SUMMARY LINES-FN).
(def %hp-topics
  (list (list "keys" "every key, and the action :set key binds it by" (fn (_) (%hp-key-lines)))
        (list "commands" "every : command" (fn (_) (%hp-entry-lines %hp-commands 30)))
        (list "cells" "what a cell holds: a note, a gain, effects" (fn (_) %hp-cell-lines))
        (list "effects" "a cell's effects, after /" (fn (_) (%hp-entry-lines %hp-effects 12)))
        (list "song" "a song's props and the effects over its mix" (fn (_) (%hp-entry-lines %hp-song 44)))
        (list "instruments" "an instrument's props, and its voices'" (fn (_) (%hp-entry-lines %hp-props 24)))
        (list "waves" "the mixer's own waves, harmonics, and where waves are kept" (fn (_) %hp-wave-lines))
        (list "names" "the names a number can be, and (let NAME EXPR)" (fn (_) %hp-name-lines))
        (list "order" "the order, edited in place with O" (fn (_) %hp-order-lines))
        (list "settings" "the settings file and :set" (fn (_)
                                                        (List append
                                                          (list "The file is $X_TRACKER_CONFIG, else $XDG_CONFIG_HOME/x/tracker.xon,"
                                                                "else ~/.config/x/tracker.xon: a form a setting.  :set NAME VALUE ... is the same.")
                                                          (%hp-entry-lines %hp-settings 32))))
        (list "cli" "the command line's words and options" (fn (_) (%hp-entry-lines %hp-words 40)))))

(def help-topics (fn (_) (List map first %hp-topics)))

; The lines of topic NAME, its summary first, or nil.
(def help-topic
  (fn (_ name)
    ((fn (_ t) (if (null? t) () (pair (Str8 append (first t) ": " (List ref 1 t)) ((List ref 2 t)))))
     (List find (fn (_ t) (str=? (first t) name)) %hp-topics))))

; The index: each topic and what it is.
(def help-index
  (fn (_)
    (pair "Help: :help TOPIC, or :help WORD for every command, effect, prop or setting named WORD"
      (List map (fn (_ t) (Str8 append "  " (%hp-pad 12 (first t)) (List ref 1 t))) %hp-topics))))

(def %hp-tables
  (list (pair "command" %hp-commands) (pair "cell effect" %hp-effects) (pair "song item" %hp-song)
        (pair "instrument prop" %hp-props) (pair "setting" %hp-settings) (pair "word" %hp-words)))

; The entries of TABLES, (WHAT . ENTRIES) each, named NAME, as lines.
(def %hp-entries
  (fn (_ tables name)
    (List flat-map
      (fn (_ tb)
        (List flat-map
          (fn (_ e) (if (if (str? e) #f (str=? (first e) name))
                      (pair (Str8 append (first tb) "  " (List ref 1 e)) (pair (Str8 append "  " (List ref 2 e)) (List drop 3 e)))
                      ()))
          (rest tb)))
      tables)))

; The lines of help on WORD: the topic it names, or every entry named
; it, a command's with or without its colon, an effect's with or without
; its slash; nil when there is none.
(def help-on
  (fn (_ word)
    (def bare (if (if (< 1 (Str8 length word)) (List includes? (Str8 sub 0 1 word) (list ":" "/")) #f)
                (Str8 sub 1 (- (Str8 length word) 1) word) word))
    (def topic (help-topic bare))
    (if (null? topic) (%hp-entries %hp-tables bare) topic)))

; The lines of help on the command line's word WORD, or nil.
(def help-word (fn (_ word) (%hp-entries (list (pair "word" %hp-words)) word)))

; The actions the keys table names, for a check that it names them all.
(def help-key-actions
  (fn (_) (List flat-map (fn (_ e) (if (str? e) () (first e))) %hp-keys)))

; The commands the help has an entry for.
(def help-commands
  (fn (_) (List map first (List filter (fn (_ e) (not (str? e))) %hp-commands))))

(provide tracker/help help-topics help-topic help-index help-on help-word help-key-actions help-commands)
