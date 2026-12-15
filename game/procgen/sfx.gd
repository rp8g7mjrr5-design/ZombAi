class_name Sfx
## Procedural sound effects, synthesised into 16-bit PCM at startup.

const RATE := 22050


## A soft two-note chime, used when chat arrives.
static func chime() -> AudioStreamWAV:
	return _tones([[880.0, 0.08], [1320.0, 0.14]], 0.25)


## A rising three-note arpeggio, played when you arrive in the world.
static func arrive() -> AudioStreamWAV:
	return _tones([[523.25, 0.12], [659.25, 0.12], [783.99, 0.3]], 0.3)


## Dawn counts a night you lived through (DawnTally): a soft, low rising pair, quieter and
## slower than the arrival, so morning is felt more than heard (art bible section 10).
static func dawn() -> AudioStreamWAV:
	return _tones([[392.0, 0.22], [587.33, 0.6]], 0.2)


## Your land grows (the claim grows as you build it up): a low, soft rising three-note call,
## slower than the arrival and quieter, a small reward rather than a fanfare (art bible
## section 10).
static func land_grows() -> AudioStreamWAV:
	return _tones([[293.66, 0.16], [392.0, 0.16], [493.88, 0.5]], 0.18)


## A refusal ("that line wasn't sent", "this ash is spent"): a soft, low falling pair, quiet
## and short (about 0.3 s), so a "no" is heard without sounding like an error box.
const NOPE_NOTES := [[0.0, 293.66], [0.11, 233.08]] ## D4 then B-flat 3


static func nope() -> AudioStreamWAV:
	var data := PackedByteArray()
	var length := 0.34
	for i in int(RATE * length):
		var t := float(i) / RATE
		var v := 0.0
		for n in NOPE_NOTES:
			var d: float = t - float(n[0])
			if d >= 0.0:
				var f: float = n[1]
				v += (sin(TAU * f * d) * 0.85 + sin(TAU * f * 2.0 * d) * 0.12) * minf(1.0, d * 120.0) * exp(-d * 16.0)
		var s16 := int(clampf(v * 0.22, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A crafted item: two soft wooden knocks on the bench, then a bright rising pair.
static func craft() -> AudioStreamWAV:
	var data := PackedByteArray()
	var knocks := [[0.0, 180.0], [0.11, 150.0]]
	var length := 0.62
	for i in int(RATE * length):
		var t := float(i) / RATE
		var v := 0.0
		for k in knocks:
			var dt: float = t - float(k[0])
			if dt >= 0.0:
				v += sin(TAU * float(k[1]) * dt) * exp(-dt * 38.0) * 0.9
		for n in [[0.24, 659.25], [0.34, 987.77]]:
			var dn: float = t - float(n[0])
			if dn >= 0.0:
				v += (sin(TAU * float(n[1]) * dn) * 0.8 + sin(TAU * float(n[1]) * 2.0 * dn) * 0.2) * minf(1.0, dn * 80.0) * exp(-dn * 7.0) * 0.5
		var s16 := int(clampf(v * 0.32, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## One gather paying out, by node kind: the hit itself (a wooden chop for ash and pine, a
## bright stone clink for an outcrop, a soft slosh for a sap seep), then a little pickup chime
## as the haul lands in your pack. Under half a second, so a held E never stacks them up.
static func haul(kind: String) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var data := PackedByteArray()
	var length := 0.46
	var lp := 0.0 # one-pole low-pass state for the noise
	var lp2 := 0.0
	for i in int(RATE * length):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		var v := 0.0
		match kind:
			"stone":
				# A hard tick of noise and two inharmonic ringing partials.
				lp += (noise - lp) * 0.6
				v = lp * exp(-t * 90.0) * 0.6
				v += (sin(TAU * 1870.0 * t) * 0.5 + sin(TAU * 2960.0 * t) * 0.35) * exp(-t * 26.0) * 0.55
			"scrub":
				# A dry rustle and a snap: bright noise in quick bursts as the stems tear.
				lp += (noise - lp) * 0.55
				lp2 += (lp - lp2) * 0.3
				var env := sin(PI * clampf(t / 0.18, 0.0, 1.0)) * (0.6 + 0.4 * absf(sin(TAU * 23.0 * t)))
				v = (lp - lp2) * env * 2.4 + noise * exp(-maxf(t - 0.12, 0.0) * 200.0) * float(t > 0.12) * 0.35
			_:
				# Wood: a low thunk with a burst of mid noise for the bite of the blade.
				lp += (noise - lp) * 0.3
				v = sin(TAU * 150.0 * t) * exp(-t * 32.0) * 0.8 + lp * exp(-t * 60.0) * 0.7
		var dn := t - 0.16
		if dn >= 0.0:
			for f in [1318.5, 1975.5]:
				var start: float = 0.0 if f < 1500.0 else 0.06
				var d: float = dn - start
				if d >= 0.0:
					v += (sin(TAU * f * d) * 0.8 + sin(TAU * f * 2.0 * d) * 0.15) * minf(1.0, d * 120.0) * exp(-d * 14.0) * 0.32
		var s16 := int(clampf(v * 0.4, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A grazer bolting: a short breathy snort through the nose (two quick bursts of dark, filtered
## noise with a low rasp under them), then two soft hoof thuds as it pushes off. About 0.5 s.
const SNORT_LENGTH := 0.5


static func snort() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var data := PackedByteArray()
	var lp := 0.0
	var lp2 := 0.0
	for i in int(RATE * SNORT_LENGTH):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.22
		lp2 += (lp - lp2) * 0.35
		var v := 0.0
		for b in [[0.0, 0.09], [0.1, 0.16]]: # two bursts, the second longer
			var d: float = t - float(b[0])
			if d >= 0.0 and d < float(b[1]):
				var env := sin(PI * d / float(b[1]))
				v += lp2 * env * 2.6 + sin(TAU * 95.0 * d) * env * 0.25 * signf(sin(TAU * 31.0 * d))
		for h in [0.3, 0.38]: # hooves on turf
			var dh: float = t - h
			if dh >= 0.0:
				v += sin(TAU * 70.0 * dh) * exp(-dh * 45.0) * 0.7
		var s16 := int(clampf(v * 0.4, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A grazer that has turned alert on you: one soft, low huff out through the nose (dark
## filtered noise that swells fast and trails off, with a faint chest note under it). Quieter
## and shorter than the bolt's snort, so it says "it's seen you, freeze" without a fright.
const HUFF_LENGTH := 0.32


static func huff() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4243
	var data := PackedByteArray()
	var lp := 0.0
	var lp2 := 0.0
	for i in int(RATE * HUFF_LENGTH):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.16
		lp2 += (lp - lp2) * 0.3
		var env := minf(t / 0.03, 1.0) * exp(-maxf(t - 0.03, 0.0) * 11.0)
		var v := lp2 * env * 2.4 + sin(TAU * 80.0 * t) * env * 0.12
		var s16 := int(clampf(v * 0.35, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A footstep on meadow turf: a soft low thud of the heel, then a short brush of dark,
## filtered noise as the grass gives under the foot. Quiet and about 0.15 s, so a steady walk
## (about three steps a second) is a gentle patter under everything else. Each variant has
## its own noise and a slightly different heel pitch, so steps never sound copy-pasted.
const FOOTSTEP_VARIANTS := 4
const FOOTSTEP_LENGTH := 0.15


static func footstep(variant: int) -> AudioStreamWAV:
	var v_i := posmod(variant, FOOTSTEP_VARIANTS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7700 + v_i
	var heel := 82.0 + 9.0 * v_i # Hz
	var brush_at := 0.018 + 0.006 * (v_i % 2)
	var data := PackedByteArray()
	var lp := 0.0
	var lp2 := 0.0
	var n := int(RATE * FOOTSTEP_LENGTH)
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.18
		lp2 += (lp - lp2) * 0.3
		var v := sin(TAU * heel * t) * minf(1.0, t * 400.0) * exp(-t * 55.0) * 0.8
		var d := t - brush_at
		if d >= 0.0:
			v += lp2 * sin(PI * clampf(d / 0.09, 0.0, 1.0)) * 2.4
		var fade := clampf((FOOTSTEP_LENGTH - t) / 0.02, 0.0, 1.0) # no click at the end
		var s16 := int(clampf(v * fade * 0.3, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A brute's footfall (client backlog, the brute's footfalls): a heavy body's weight landing on
## one leg. A deep, soft sub thump (about 45 Hz, falling a little as the ground takes it) under
## a short dull crunch of low noise, about a third of a second. Felt more than heard, so a brute
## coming up behind you is a slow thud, thud you hear before you turn round. Each variant has
## its own noise and a slightly different weight, so a lumber never sounds like a loop.
const BRUTE_STEP_VARIANTS := 3
const BRUTE_STEP_LENGTH := 0.34


static func brute_step(variant: int) -> AudioStreamWAV:
	var v_i := posmod(variant, BRUTE_STEP_VARIANTS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + v_i
	var base := 44.0 + 4.0 * v_i # Hz
	var data := PackedByteArray()
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	var n := int(RATE * BRUTE_STEP_LENGTH)
	for i in n:
		var t := float(i) / RATE
		ph += TAU * base * (1.0 - 0.25 * minf(t / 0.2, 1.0)) / RATE # the pitch sags as the turf gives
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.08
		lp2 += (lp - lp2) * 0.12
		var v := sin(ph) * minf(1.0, t * 300.0) * exp(-t * 13.0)
		v += lp2 * 5.0 * minf(1.0, t * 500.0) * exp(-t * 30.0) # the crunch under the heel
		var fade := clampf((BRUTE_STEP_LENGTH - t) / 0.04, 0.0, 1.0) # no click at the end
		var s16 := int(clampf(v * fade * 0.55, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A step through marsh water (Wade): a soft low plop as the foot goes in, then a wet slosh of
## low-passed noise with a little burble as it drags out. Longer and duller than the turf
## step, so a wade is heard as well as felt. Same variants, peak about the turf step's.
const WADE_STEP_LENGTH := 0.26


static func wade_step(variant: int) -> AudioStreamWAV:
	var v_i := posmod(variant, FOOTSTEP_VARIANTS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7900 + v_i
	var plop := 120.0 + 14.0 * v_i # Hz, falling as the foot sinks
	var data := PackedByteArray()
	var lp := 0.0
	var lp2 := 0.0
	var phase := 0.0
	var n := int(RATE * WADE_STEP_LENGTH)
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.12
		lp2 += (lp - lp2) * 0.22
		phase += TAU * plop * (1.0 - 0.45 * minf(t / 0.06, 1.0)) / RATE
		var v := sin(phase) * minf(1.0, t * 300.0) * exp(-t * 40.0) * 0.7
		var burble := 0.6 + 0.4 * sin(TAU * (17.0 + 3.0 * v_i) * t)
		var d := t - 0.03
		if d >= 0.0:
			v += lp2 * sin(PI * clampf(d / 0.2, 0.0, 1.0)) * 3.0 * burble
		var fade := clampf((WADE_STEP_LENGTH - t) / 0.03, 0.0, 1.0) # no click at the end
		var s16 := int(clampf(v * fade * 0.3, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A dodge landing (Dodge, the end of the dash): both feet catch the turf wide apart, the lead
## heel a beat before the trailing one, and the soles skid a short way through the grass, a
## gritty brush of low-passed noise that rises fast and drags out. Heavier and longer than a
## footstep, so the landing is heard as well as the whoosh of the dash (client backlog,
## follow-up from #291). `wet` is the same landing in marsh water (Wade): a deep plop and a
## spray of slosh instead of the skid. Peak about 0.3 full scale, like the steps.
const SCUFF_LENGTH := 0.24
const WET_SCUFF_LENGTH := 0.32
const SCUFF_FEET := [0.0, 0.045] ## s: lead foot, then the trailing one


static func dodge_scuff(wet: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8100 + (1 if wet else 0)
	var length := WET_SCUFF_LENGTH if wet else SCUFF_LENGTH
	var data := PackedByteArray()
	var lp := 0.0
	var lp2 := 0.0
	var grit := 0.0
	var n := int(RATE * length)
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * (0.12 if wet else 0.3)
		lp2 += (lp - lp2) * (0.2 if wet else 0.45)
		var v := 0.0
		for k in SCUFF_FEET.size():
			var d: float = t - float(SCUFF_FEET[k])
			if d >= 0.0:
				var pitch := (105.0 if wet else 78.0) - 10.0 * k
				var fall := 1.0 - (0.4 if wet else 0.2) * minf(d / 0.05, 1.0) # the foot sinks in
				v += sin(TAU * pitch * fall * d) * minf(1.0, d * 400.0) * exp(-d * (38.0 if wet else 48.0)) * (0.75 - 0.2 * k)
		var s := t - 0.012
		if s >= 0.0:
			var span := length - 0.03
			var env := minf(1.0, s / 0.025) * exp(-s * (9.0 if wet else 13.0)) * clampf((span - s) / 0.06, 0.0, 1.0)
			if wet:
				env *= 0.65 + 0.35 * sin(TAU * 19.0 * t) # a burble in the spray
			elif rng.randf() < 0.012:
				grit = rng.randf_range(0.5, 1.0) * signf(noise) # a fleck of grit under the sole
			v += (lp2 * (3.2 if wet else 2.6) + grit * 0.35) * env
		grit *= 0.82
		var fade := clampf((length - t) / 0.02, 0.0, 1.0) # no click at the end
		var s16 := int(clampf(v * fade * 0.3, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A close call (Dodge.CLOSE_CALL): a Zombai's hands slap shut on the air where you just were.
## A short low rush of air past you, then two dull, fleshy claps a hair apart (both hands, one
## a little late), deep and dry so it reads as "missed you", never as a hit on you.
const CLOSE_CALL_LENGTH := 0.32
static func close_call() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8300
	var data := PackedByteArray()
	var lp := 0.0
	var lp2 := 0.0
	var n := int(RATE * CLOSE_CALL_LENGTH)
	var claps := [0.07, 0.095]
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.18
		lp2 += (lp - lp2) * 0.3
		# the rush of air: swells in and dies before the claps finish
		var rush := sin(PI * clampf(t / 0.11, 0.0, 1.0)) * (1.0 if t < 0.11 else 0.0)
		var v := lp2 * 2.2 * rush * 0.6
		for k in claps.size():
			var d: float = t - float(claps[k])
			if d >= 0.0:
				var body := sin(TAU * (132.0 - 18.0 * k) * d) * exp(-d * 34.0)
				var slap := noise * exp(-d * 160.0) * 0.55
				v += (body * 0.8 + slap) * minf(1.0, d * 900.0) * (1.0 - 0.25 * k)
		var fade := clampf((CLOSE_CALL_LENGTH - t) / 0.03, 0.0, 1.0)
		var s16 := int(clampf(v * fade * 0.32, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A left-click that hit nothing (the sky, a spent node, a tree out of reach): a dry, quiet
## tick, a 40 ms brush of bright noise over a fast-dying 640 Hz blip. It is much shorter and
## softer than nope() (a refusal from the server), so a missed swing reads as "nothing
## there", not "no". Peak about 0.18 full scale, under -12 dB on top of that in client.gd.
const MISS_LENGTH := 0.06


static func miss() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6400
	var data := PackedByteArray()
	var hp_prev := 0.0
	var hp := 0.0
	var n := int(RATE * MISS_LENGTH)
	for i in n:
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		hp = 0.6 * (hp + noise - hp_prev) # one-pole high-pass: an airy tick, not a thud
		hp_prev = noise
		var v := hp * minf(1.0, t * 900.0) * exp(-t * 110.0) * 0.9
		v += sin(TAU * 640.0 * t) * minf(1.0, t * 600.0) * exp(-t * 70.0) * 0.5
		var fade := clampf((MISS_LENGTH - t) / 0.01, 0.0, 1.0) # no click at the end
		var s16 := int(clampf(v * fade * 0.2, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## Taking a hit (VitalsBar, on an s2c_vitals that lost health): a soft, low, muffled thump
## (about 0.2 s), a body blow rather than a crash, so it reads under footsteps and hauls
## without startling. A pitch that falls from about 110 Hz to 60 Hz plus a short burst of
## low-passed noise for the impact. Peak about 0.3 full scale, -8 dB on top in client.gd.
const HURT_LENGTH := 0.2


static func hurt() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7100
	var data := PackedByteArray()
	var lp := 0.0
	var phase := 0.0
	var n := int(RATE * HURT_LENGTH)
	for i in n:
		var t := float(i) / RATE
		var f := 60.0 + 50.0 * exp(-t * 25.0)
		phase += TAU * f / RATE
		var body := sin(phase) * minf(1.0, t * 500.0) * exp(-t * 18.0)
		lp += 0.12 * (rng.randf_range(-1.0, 1.0) - lp) # one-pole low-pass: a dull thud
		var hit := lp * 2.2 * exp(-t * 60.0)
		var fade := clampf((HURT_LENGTH - t) / 0.02, 0.0, 1.0) # no click at the end
		var s16 := int(clampf((body * 0.8 + hit) * fade * 0.32, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A swing cutting the air (s2c_swing, played when the blow lands): band-passed noise that
## swells and falls, its centre sweeping down as the arm comes through. The heavy swing is
## longer, lower and a little louder, so you hear which one came. Peak about 0.3 full scale.
const WHOOSH_LIGHT := 0.16
const WHOOSH_HEAVY := 0.26


static func whoosh(heavy: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8800 if heavy else 8700
	var length := WHOOSH_HEAVY if heavy else WHOOSH_LIGHT
	var top := 1700.0 if heavy else 2600.0
	var bottom := 450.0 if heavy else 800.0
	var gain := 0.32 if heavy else 0.26
	var data := PackedByteArray()
	var low := 0.0
	var band := 0.0
	var n := int(RATE * length)
	for i in n:
		var t := float(i) / RATE
		var u := t / length
		var f := lerpf(top, bottom, u)
		var a := clampf(TAU * f / RATE, 0.0, 1.0)
		var noise := rng.randf_range(-1.0, 1.0)
		low += a * (noise - low) # low-pass at the sweeping centre...
		band += 0.35 * (low - band) # ...minus a slower one: a soft band of air, not hiss
		var env := sin(PI * pow(u, 0.7)) # swells in, falls away
		var s16 := int(clampf((low - band) * 2.6 * env * gain, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A bow loosing (Weapons.RANGED): the string's low twang as it snaps forward, a plucked note
## that dies fast under the dull thump of the limbs, and a breath of air as the arrow goes,
## about 0.3 s. Lower and shorter-lived than any chime, so it reads as wood and fibre, not music.
## A full draw (heavy) is a little lower and louder. Peak about 0.4 full scale.
const TWANG_LENGTH := 0.3


static func twang(heavy: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9300 if heavy else 9310
	var f := 98.0 if heavy else 116.0
	var gain := 0.4 if heavy else 0.32
	# Karplus-Strong: a short burst of noise round a delay line, averaged as it goes, is a
	# plucked string; a heavy damping makes it fibre, not steel.
	var period := int(RATE / f)
	var line := PackedFloat32Array()
	line.resize(period)
	for i in period:
		line[i] = rng.randf_range(-1.0, 1.0)
	var data := PackedByteArray()
	var lp := 0.0
	var n := int(RATE * TWANG_LENGTH)
	for i in n:
		var t := float(i) / RATE
		var j := i % period
		var nxt := (j + 1) % period
		var pluck := line[j]
		line[j] = 0.5 * (line[j] + line[nxt]) * 0.985
		var thump := sin(TAU * 70.0 * t) * exp(-t * 45.0)
		lp += 0.2 * (rng.randf_range(-1.0, 1.0) - lp)
		var whisk := lp * exp(-pow((t - 0.05) / 0.03, 2.0)) * 0.8
		var env := minf(1.0, t * 1500.0) * exp(-t * 14.0)
		var fade := clampf((TWANG_LENGTH - t) / 0.02, 0.0, 1.0)
		var s16 := int(clampf((pluck * env * 0.9 + thump * 0.6 + whisk) * fade * gain, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## Your swing connecting (s2c_swing_hits with someone in it): a short dull smack, a low
## knock under a tight burst of noise, about 0.12 s. Duller than nope() and shorter than
## hurt(), so landing a blow and taking one never sound alike. Peak about 0.35 full scale.
const THWACK_LENGTH := 0.12


static func thwack() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100
	var data := PackedByteArray()
	var lp := 0.0
	var phase := 0.0
	var n := int(RATE * THWACK_LENGTH)
	for i in n:
		var t := float(i) / RATE
		phase += TAU * (140.0 + 80.0 * exp(-t * 40.0)) / RATE
		var knock := sin(phase) * minf(1.0, t * 800.0) * exp(-t * 35.0)
		lp += 0.3 * (rng.randf_range(-1.0, 1.0) - lp)
		var smack := lp * 1.8 * exp(-t * 90.0)
		var fade := clampf((THWACK_LENGTH - t) / 0.015, 0.0, 1.0) # no click at the end
		var s16 := int(clampf((knock * 0.7 + smack) * fade * 0.35, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## An arrow driving into timber (ArrowFlight, a shot a wall stopped): a short, hard wooden
## "tock" at the point, then the shaft's buzz as it quivers, a low hum that dies in a quarter of
## a second. About 0.3 s, peak about 0.3 full scale: a solid stop, quieter than a blow landing.
const THUNK_LENGTH := 0.3


static func thunk() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9150
	var data := PackedByteArray()
	var lp := 0.0
	var phase := 0.0
	var buzz := 0.0
	for i in int(RATE * THUNK_LENGTH):
		var t := float(i) / RATE
		phase += TAU * (420.0 + 200.0 * exp(-t * 90.0)) / RATE
		var tock := sin(phase) * minf(1.0, t * 3000.0) * exp(-t * 70.0)
		lp += 0.45 * (rng.randf_range(-1.0, 1.0) - lp)
		var splinter := lp * exp(-t * 160.0)
		buzz += TAU * 95.0 / RATE
		var quiver := sin(buzz) * (0.5 + 0.5 * sin(TAU * 18.0 * t)) * minf(1.0, t * 200.0) * exp(-t * 14.0) * 0.35
		var fade := clampf((THUNK_LENGTH - t) / 0.02, 0.0, 1.0) # no click at the end
		var s16 := int(clampf((tock * 0.6 + splinter * 0.8 + quiver) * fade * 0.35, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A blow landing on a raised guard (protocol v18): a dull, low knock on braced forearms with
## a short scuff of cloth, about 0.16 s. Lower and rounder than thwack() and without hurt()'s
## sting, so taking a grab on the guard sounds like holding, not like being hit. Peak about
## 0.35 full scale.
const GUARD_KNOCK_LENGTH := 0.16


static func guard_knock() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9180
	var data := PackedByteArray()
	var lp := 0.0
	var phase := 0.0
	var n := int(RATE * GUARD_KNOCK_LENGTH)
	for i in n:
		var t := float(i) / RATE
		phase += TAU * (85.0 + 55.0 * exp(-t * 30.0)) / RATE
		var knock := sin(phase) * minf(1.0, t * 600.0) * exp(-t * 22.0)
		lp += 0.12 * (rng.randf_range(-1.0, 1.0) - lp)
		var scuff := lp * 1.6 * exp(-t * 45.0)
		var fade := clampf((GUARD_KNOCK_LENGTH - t) / 0.02, 0.0, 1.0) # no click at the end
		var s16 := int(clampf((knock * 0.85 + scuff) * fade * 0.3, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A parry (Combat 2): the guard meets the grab in the last instant and throws it off. A hard,
## dry crack: a sharp snap of bright noise with a short high wooden ring over a quick low
## thump, about 0.22 s. Sharper and brighter than guard_knock() (holding) and thwack()
## (hitting): it should sound like the moment the fight turned. Peak about 0.42 full scale.
const PARRY_CRACK_LENGTH := 0.22


static func parry_crack() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7731
	var data := PackedByteArray()
	var hp_prev := 0.0
	var hp := 0.0
	var ring := 0.0
	var thump := 0.0
	var n := int(RATE * PARRY_CRACK_LENGTH)
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		hp = 0.7 * (hp + white - hp_prev) # a one-pole high pass: the snap is bright
		hp_prev = white
		var snap := hp * exp(-t * 90.0)
		ring += TAU * (1180.0 - 260.0 * minf(1.0, t * 20.0)) / RATE
		var wood := (sin(ring) + 0.4 * sin(ring * 2.71)) * exp(-t * 32.0)
		thump += TAU * (120.0 + 80.0 * exp(-t * 40.0)) / RATE
		var low := sin(thump) * exp(-t * 26.0)
		var attack := minf(1.0, t * 2500.0)
		var fade := clampf((PARRY_CRACK_LENGTH - t) / 0.02, 0.0, 1.0)
		var v := (snap * 0.9 + wood * 0.35 + low * 0.55) * attack * fade * 0.32
		var s16 := int(clampf(v, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A tool or weapon has cracked (Combat 4, Wear.CRACKED_AT left): a dry, quiet splintering
## creak, a few tiny ticks of breaking fibre over a low groan of strained wood, about 0.3 s.
## Quiet (peak about 0.22 full scale) and lower than parry_crack(): a warning you notice after
## the blow, never one that sounds like a hit. Played once, when it gets there.
const CRACK_LENGTH := 0.3
const CRACK_TICKS := [0.0, 0.035, 0.08, 0.14, 0.2]


static func crack() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5120
	var data := PackedByteArray()
	var hp_prev := 0.0
	var hp := 0.0
	var groan := 0.0
	var n := int(RATE * CRACK_LENGTH)
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		hp = 0.6 * (hp + white - hp_prev)
		hp_prev = white
		var ticks := 0.0
		for k in CRACK_TICKS.size():
			var dt := t - float(CRACK_TICKS[k])
			if dt >= 0.0:
				ticks += exp(-dt * 260.0) * (1.0 - 0.13 * k)
		groan += TAU * (180.0 + 40.0 * sin(t * 23.0)) / RATE
		var body := (sin(groan) + 0.3 * sin(groan * 2.4)) * minf(1.0, t * 30.0) * exp(-t * 9.0)
		var fade := clampf((CRACK_LENGTH - t) / 0.03, 0.0, 1.0)
		var v := (hp * ticks * 0.8 + body * 0.25) * fade * 0.3
		var s16 := int(clampf(v, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A tool or weapon broke (Combat 4: its last landed use): a hard snap of splitting wood or a
## chipped stone head, then the pieces knocking to the ground, about 0.55 s. Louder than
## crack() and duller than parry_crack(): something of yours is gone. Peak about 0.4 full scale.
const SNAP_LENGTH := 0.55
const SNAP_BOUNCES := [0.24, 0.34, 0.41]


static func snap() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6071
	var data := PackedByteArray()
	var hp_prev := 0.0
	var hp := 0.0
	var lp := 0.0
	var ring := 0.0
	var n := int(RATE * SNAP_LENGTH)
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		hp = 0.75 * (hp + white - hp_prev)
		hp_prev = white
		lp += 0.25 * (white - lp)
		var split := hp * exp(-t * 55.0)
		ring += TAU * (640.0 - 220.0 * minf(1.0, t * 12.0)) / RATE
		var wood := sin(ring) * exp(-t * 28.0)
		var knocks := 0.0
		for k in SNAP_BOUNCES.size():
			var dt := t - float(SNAP_BOUNCES[k])
			if dt >= 0.0:
				knocks += exp(-dt * 140.0) * (0.7 - 0.18 * k)
		var attack := minf(1.0, t * 3000.0)
		var fade := clampf((SNAP_LENGTH - t) / 0.03, 0.0, 1.0)
		var v := (split * 0.85 + wood * 0.4 + lp * knocks * 1.6) * attack * fade * 0.34
		var s16 := int(clampf(v, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A campfire catching (the place key, CampfireProps): a soft low "whumph" as the kindling
## takes, a breath of rushing air and a few dry crackles, about 0.6 s. Warmer and longer than
## craft(), quieter than a blow: a small, good moment. Peak about 0.3 full scale.
const KINDLE_LENGTH := 0.6
const KINDLE_POPS := [0.12, 0.21, 0.33, 0.41, 0.52]


static func kindle() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4410
	var data := PackedByteArray()
	var lp := 0.0
	var lp2 := 0.0
	var phase := 0.0
	var n := int(RATE * KINDLE_LENGTH)
	for i in n:
		var t := float(i) / RATE
		phase += TAU * (70.0 + 40.0 * exp(-t * 12.0)) / RATE
		var whumph := sin(phase) * minf(1.0, t * 60.0) * exp(-t * 9.0)
		var white := rng.randf_range(-1.0, 1.0)
		lp += 0.08 * (white - lp)
		lp2 += 0.5 * (white - lp2)
		var rush := lp * 2.2 * minf(1.0, t * 12.0) * exp(-t * 5.0)
		var crackle := 0.0
		for p in KINDLE_POPS:
			var dt: float = t - float(p)
			if dt >= 0.0 and dt < 0.02:
				crackle += lp2 * exp(-dt * 260.0) * 1.4
		var fade := clampf((KINDLE_LENGTH - t) / 0.04, 0.0, 1.0)
		var s16 := int(clampf((whumph * 0.8 + rush + crackle) * fade * 0.3, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## Eating (the eat key, Needs): three soft, damp bites of low filtered noise with a little
## body under each, about 0.55 s. Quiet and close: a small comfort, not a fanfare.
## Peak about 0.25 full scale.
const EAT_LENGTH := 0.55
const EAT_BITES := [0.0, 0.17, 0.36]


static func eat() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5120
	var data := PackedByteArray()
	var lp := 0.0
	var n := int(RATE * EAT_LENGTH)
	for i in n:
		var t := float(i) / RATE
		lp += 0.12 * (rng.randf_range(-1.0, 1.0) - lp)
		var v := 0.0
		for b in EAT_BITES:
			var dt: float = t - float(b)
			if dt >= 0.0 and dt < 0.14:
				var env := minf(1.0, dt * 300.0) * exp(-dt * 28.0)
				v += (lp * 2.4 + sin(TAU * 110.0 * dt) * 0.35) * env
		var fade := clampf((EAT_LENGTH - t) / 0.03, 0.0, 1.0)
		var s16 := int(clampf(v * fade * 0.25, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## Meat going onto the fire (cooking at a campfire, Needs.COOKS): a bright hiss that swells and
## settles with a few fat pops, about 0.9 s. Peak about 0.22 full scale.
const SIZZLE_LENGTH := 0.9
const SIZZLE_POPS := [0.18, 0.31, 0.47, 0.62, 0.74]


static func sizzle() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7731
	var data := PackedByteArray()
	var hp := 0.0
	var prev := 0.0
	var n := int(RATE * SIZZLE_LENGTH)
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		hp = 0.7 * (hp + white - prev) # a simple high-pass: the hiss
		prev = white
		var hiss := hp * minf(1.0, t * 8.0) * (0.6 + 0.4 * exp(-t * 3.0))
		var pop := 0.0
		for p in SIZZLE_POPS:
			var dt: float = t - float(p)
			if dt >= 0.0 and dt < 0.015:
				pop += white * exp(-dt * 300.0) * 1.2
		var fade := clampf((SIZZLE_LENGTH - t) / 0.12, 0.0, 1.0)
		var s16 := int(clampf((hiss * 0.8 + pop) * fade * 0.22, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A drink (lake, river or waterskin): two soft low swallows, a falling sine with a little
## breathy noise. Quiet and short.
const DRINK_LENGTH := 0.7


static func drink() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2209
	var data := PackedByteArray()
	var n := int(RATE * DRINK_LENGTH)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for start in [0.05, 0.36]:
			var dt: float = t - float(start)
			if dt >= 0.0 and dt < 0.22:
				var f := 260.0 - dt * 500.0
				phase += TAU * f / RATE
				v += sin(phase) * minf(1.0, dt * 40.0) * exp(-dt * 12.0) * 0.8
				v += rng.randf_range(-1.0, 1.0) * 0.08 * exp(-dt * 20.0)
		var s16 := int(clampf(v * 0.35, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## Rummaging through a crate or a sack (Loot's search): soft, low scuffs and a wooden knock,
## spread over about the search's length. Quiet and dry, never a "loot" fanfare.
const RUMMAGE_LENGTH := 1.6
const RUMMAGE_SCUFFS := [0.05, 0.32, 0.55, 0.9, 1.12, 1.38]


static func rummage() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4417
	var data := PackedByteArray()
	var lp := 0.0
	var n := int(RATE * RUMMAGE_LENGTH)
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.08 # low-passed noise: cloth and straw, not hiss
		var v := 0.0
		for k in RUMMAGE_SCUFFS.size():
			var dt: float = t - float(RUMMAGE_SCUFFS[k])
			if dt >= 0.0 and dt < 0.16:
				v += lp * 4.0 * minf(1.0, dt * 60.0) * exp(-dt * 18.0)
				if k == 3 and dt < 0.05: # one knock on wood
					v += sin(TAU * 190.0 * dt) * exp(-dt * 70.0) * 0.6
		var s16 := int(clampf(v * 0.3, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A hand bar key (1 to 4) took something in hand or put it away (HandBarView.draw_pitch sets
## the pitch): a short slide of leather, a haft drawn from a strap, ending in a soft wooden
## tock as it settles in the palm. About 0.18 s, quiet (peak about 0.3 full scale), faded at
## the end so nothing clicks. Never a metallic "shing": nobody carries a sword.
const DRAW_LENGTH := 0.18
const DRAW_TOCK := 0.12 ## s: the haft meets the hand


static func draw() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5203
	var data := PackedByteArray()
	var lp := 0.0
	var lp2 := 0.0
	for i in int(RATE * DRAW_LENGTH):
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * 0.22 # leather: soft, low-passed scrape
		lp2 += (lp - lp2) * 0.5
		var slide := 0.0
		if t < DRAW_TOCK:
			var u := t / DRAW_TOCK
			slide = lp2 * 2.2 * minf(1.0, t * 80.0) * (0.5 + 0.5 * u) * (1.0 - u * 0.4)
		var v := slide
		var dt := t - DRAW_TOCK
		if dt >= 0.0:
			v += sin(TAU * 210.0 * dt) * exp(-dt * 55.0) * 0.7 # wood into the palm
			v += lp * exp(-dt * 90.0) * 0.8
		var fade := clampf((DRAW_LENGTH - t) / 0.012, 0.0, 1.0)
		var s16 := int(clampf(v * fade * 0.3, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


static func _tones(notes: Array, volume: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	for n in notes:
		var freq: float = n[0]
		var length: float = n[1]
		var samples := int(RATE * length)
		for i in samples:
			var t := float(i) / RATE
			var env := minf(1.0, t * 80.0) * exp(-t * 6.0 / length)
			var v := sin(TAU * freq * t) * 0.8 + sin(TAU * freq * 2.0 * t) * 0.2
			var s := int(clampf(v * env * volume, -1.0, 1.0) * 32767.0)
			data.append(s & 0xFF)
			data.append((s >> 8) & 0xFF)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A Zombai's groan: a low, wet throat moan that sags in pitch, breathy noise riding a rough
## voiced buzz (about 70 Hz falling to 55), swelling in and dying away. Each variant has its
## own pitch and length, so a pack never moans in unison. Quiet on purpose: you hear the
## nearest one before you see it, never a wall of noise (art bible: restrained).
const GROAN_VARIANTS := 3
const GROAN_LENGTH := 1.3


static func groan(variant: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7100 + variant
	var f0 := 72.0 - 6.0 * float(variant)
	var length := GROAN_LENGTH - 0.15 * float(variant)
	var data := PackedByteArray()
	var lp := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in int(RATE * length):
		var t := float(i) / RATE
		var k := t / length
		var env := sin(PI * pow(k, 0.7)) * (0.85 + 0.15 * sin(TAU * 5.0 * t))
		var f := f0 * (1.0 - 0.25 * k) * (1.0 + 0.03 * sin(TAU * 3.1 * t))
		ph += f / RATE
		var buzz := fposmod(ph, 1.0) * 2.0 - 1.0 # a sawtooth: the rasp of a dry throat
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.12
		lp2 += (buzz * 0.6 + lp * 1.8 - lp2) * 0.18
		var v := lp2 * env
		var s16 := int(clampf(v * 0.55, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## The arms-up rasp before a grab: a short, rising hiss of breath through the teeth with a
## catch of voice under it. It is the grab's sound cue (the telegraph you hear), so it starts
## with the windup and is done well before the grab closes.
const RASP_LENGTH := 0.45


static func rasp() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7200
	var data := PackedByteArray()
	var lp := 0.0
	var hp_prev := 0.0
	var ph := 0.0
	for i in int(RATE * RASP_LENGTH):
		var t := float(i) / RATE
		var k := t / RASP_LENGTH
		var env := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.7, 1.0, k))
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.45
		var hiss := lp - hp_prev # a little brighter than the groan: breath, not voice
		hp_prev = lp
		ph += (90.0 + 60.0 * k) / RATE
		var voice := (fposmod(ph, 1.0) * 2.0 - 1.0) * 0.25
		var v := (hiss * 1.6 + voice) * env
		var s16 := int(clampf(v * 0.5, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A sprinter's cry (client's "the sprinter on screen"): a thin, strained keen through a dry
## throat, higher than a walker's groan (about 190 Hz bending up to 260 and cracking back),
## with ragged, quick breath under it: three short pulls of air, then the cry. It is the sound
## you hear before you see it, so ZombaiFigures plays it out to SprinterBody.SWIPE_HEAR (70 m,
## the walker's groan carries 45); still restrained, a voice in the dark, never a monster's roar
## (art bible section 11). Each variant its own pitch, so a pair never cries in unison.
const KEEN_VARIANTS := 2
const KEEN_LENGTH := 1.0


static func keen(variant: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7400 + variant
	var f0 := 190.0 + 22.0 * float(variant)
	var data := PackedByteArray()
	var lp := 0.0
	var hp_prev := 0.0
	var lp2 := 0.0
	var ph := 0.0
	for i in int(RATE * KEEN_LENGTH):
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp += (noise - lp) * 0.4
		var breath := lp - hp_prev
		hp_prev = lp
		var v := 0.0
		if t < 0.36:
			# Three quick, ragged pulls of breath.
			var u := fposmod(t, 0.12) / 0.12
			v = breath * 1.3 * sin(PI * u) * (0.7 + 0.3 * float(int(t / 0.12) % 2))
		else:
			var k := (t - 0.36) / (KEEN_LENGTH - 0.36)
			var env := smoothstep(0.0, 0.08, k) * (1.0 - smoothstep(0.55, 1.0, k))
			var bend := 1.0 + 0.36 * smoothstep(0.0, 0.45, k) - 0.3 * smoothstep(0.6, 1.0, k) # up, then cracking back
			var f := f0 * bend * (1.0 + 0.025 * sin(TAU * 7.0 * t) + 0.01 * rng.randf_range(-1.0, 1.0))
			ph += f / RATE
			var buzz := fposmod(ph, 1.0) * 2.0 - 1.0
			lp2 += (buzz * 0.7 + breath * 0.9 - lp2) * 0.3 # the throat takes the edge off
			v = lp2 * env
		var s16 := int(clampf(v * 0.5, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A night's wave coming (Gloam.night_round, NightRoundsCue): the dead rising somewhere out
## in the dark, far off. Several groaning throats (the groan's sagging sawtooth, each its own
## pitch and start) under a low wind of breath, all heavily muffled by distance, swelling over
## a couple of seconds and dying away. No horn, no sting (art bible section 11: restrained,
## and nothing magic): it should make you look up from the fire, not jump.
const RISING_LENGTH := 3.6
const RISING_VOICES := 5


static func rising() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7300
	var voices: Array = []
	for v in RISING_VOICES:
		voices.append({"f0": rng.randf_range(52.0, 78.0), "start": rng.randf_range(0.0, 1.1),
			"len": rng.randf_range(1.6, 2.4), "ph": 0.0, "wob": rng.randf_range(2.0, 4.0)})
	var data := PackedByteArray()
	var lp := 0.0
	var lp2 := 0.0
	var wind := 0.0
	for i in int(RATE * RISING_LENGTH):
		var t := float(i) / RATE
		var sum := 0.0
		for v in voices:
			var k: float = (t - float(v.start)) / float(v.len)
			if k <= 0.0 or k >= 1.0:
				continue
			var f: float = float(v.f0) * (1.0 - 0.22 * k) * (1.0 + 0.04 * sin(TAU * float(v.wob) * t))
			v.ph = float(v.ph) + f / RATE
			sum += (fposmod(float(v.ph), 1.0) * 2.0 - 1.0) * sin(PI * pow(k, 0.6))
		wind += (rng.randf_range(-1.0, 1.0) - wind) * 0.02
		var swell := sin(PI * clampf(t / RISING_LENGTH, 0.0, 1.0))
		# Distance: two gentle low-passes take the rasp off and leave the throat.
		lp += (sum * 0.35 + wind * 2.5 * swell - lp) * 0.08
		lp2 += (lp - lp2) * 0.10
		var s16 := int(clampf(lp2 * 0.6, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A derelict windmill's sails creaking round (MillSails): the dry stick-slip of an old wooden
## windshaft turning in its bearing. A train of tiny friction catches, their rate sagging and
## catching up again (about 30 to 55 a second), each one ringing a hollow wooden body (a damped
## resonance near 380 Hz, a little lower each variant) over a low timber groan. About 1.1 s,
## swelling in and dying away. Quiet and dull on purpose: weather in the distance, heard when
## you are near the mill, never a door-in-a-horror-film squeal (art bible section 11).
const CREAK_VARIANTS := 2
const CREAK_LENGTH := 1.1


static func mill_creak(variant: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7700 + variant
	var length := CREAK_LENGTH - 0.12 * float(variant)
	var body_hz := 380.0 - 45.0 * float(variant)
	var w := TAU * body_hz / RATE
	var rr := 0.993 # the resonance's decay per sample: a hollow knock, not a bell
	var c1 := 2.0 * rr * cos(w)
	var c2 := -rr * rr
	var y1 := 0.0
	var y2 := 0.0
	var catch_ph := 0.0
	var groan_ph := 0.0
	var lp := 0.0
	var data := PackedByteArray()
	for i in int(RATE * length):
		var t := float(i) / RATE
		var k := t / length
		var env := smoothstep(0.0, 0.18, k) * (1.0 - smoothstep(0.62, 1.0, k))
		# Stick-slip: the catches come faster as the shaft frees itself, then drag again.
		var rate := 30.0 + 25.0 * sin(PI * k) + 6.0 * sin(TAU * 2.3 * t + float(variant))
		catch_ph += rate / RATE
		var x := 0.0
		if catch_ph >= 1.0:
			catch_ph -= 1.0
			x = rng.randf_range(0.5, 1.0)
		var y := c1 * y1 + c2 * y2 + x * 0.08
		y2 = y1
		y1 = y
		groan_ph += (88.0 - 10.0 * float(variant) + 6.0 * sin(TAU * 0.9 * t)) / RATE
		var groan_v := (fposmod(groan_ph, 1.0) * 2.0 - 1.0) * 0.18
		lp += (y + groan_v - lp) * 0.35 # dull it: old wood, a little way off
		var s16 := int(clampf(lp * env * 0.5, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


static func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	return wav


## A row stepped in the appearance window (LookWindow.ticked): a dry wooden click, like a peg
## dropping into the next notch (about 45 ms). A short knock of band-limited noise over a
## quick 1.1 kHz body that falls away at once, quiet (peak about 0.25 full scale, -10 dB on
## top in client.gd) so a run of steps never tires the ear.
const TICK_LENGTH := 0.045


static func tick() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7100
	var data := PackedByteArray()
	var lp := 0.0
	for i in int(RATE * TICK_LENGTH):
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.35 # soft low-pass: wood, not a digital beep
		var v := lp * minf(1.0, t * 2000.0) * exp(-t * 160.0)
		v += sin(TAU * 1100.0 * t) * minf(1.0, t * 1500.0) * exp(-t * 120.0) * 0.6
		var fade := clampf((TICK_LENGTH - t) / 0.008, 0.0, 1.0) # no click at the end
		var s16 := int(clampf(v * fade * 0.25, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A window opening or closing (UiMotion): a soft leather flap, not a chime (the chime is
## for chat). About 110 ms of low-passed noise: opening brightens as the flap lifts, closing
## darkens and lands on a small dull thump, so open and shut are told apart by ear. Quiet
## (peak about 0.22 full scale) because it plays on every I, M, O and Esc.
const FLAP_LENGTH := 0.11


static func flap(opening: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8811 if opening else 8812
	var data := PackedByteArray()
	var lp := 0.0
	var lp2 := 0.0
	for i in int(RATE * FLAP_LENGTH):
		var t := float(i) / RATE
		var u := t / FLAP_LENGTH
		var bright := lerpf(0.10, 0.32, u) if opening else lerpf(0.30, 0.08, u)
		lp += (rng.randf_range(-1.0, 1.0) - lp) * bright
		lp2 += (lp - lp2) * 0.6
		var env := minf(1.0, t * 120.0) * (sin(PI * u) if opening else (1.0 - u) * (1.0 - u))
		var v := lp2 * 2.4 * env
		if not opening and t > FLAP_LENGTH * 0.55:
			var dt := t - FLAP_LENGTH * 0.55
			v += sin(TAU * 150.0 * dt) * exp(-dt * 70.0) * 0.55 # the flap lands
		var fade := clampf((FLAP_LENGTH - t) / 0.01, 0.0, 1.0)
		var s16 := int(clampf(v * fade * 0.22, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A menu button pressed (UiMotion): a short, dry knock of wood on leather (about 60 ms),
## lower and rounder than the appearance window's tick, so a press is felt, not beeped.
const PRESS_LENGTH := 0.06


static func press() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7200
	var data := PackedByteArray()
	var lp := 0.0
	for i in int(RATE * PRESS_LENGTH):
		var t := float(i) / RATE
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.25
		var v := lp * minf(1.0, t * 2500.0) * exp(-t * 110.0) * 1.2
		v += sin(TAU * 420.0 * t) * minf(1.0, t * 1800.0) * exp(-t * 75.0) * 0.7
		var fade := clampf((PRESS_LENGTH - t) / 0.01, 0.0, 1.0)
		var s16 := int(clampf(v * fade * 0.24, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## The tick's pitch for a step: forward (▶) a touch higher, back (◀) a touch lower, a roll
## in the middle, so you hear which way you went without looking.
static func tick_pitch(delta: int) -> float:
	return 1.0 + 0.08 * signi(delta)


## Your blow landing, per weapon and per target (gameplay backlog, follow-up from #301): the
## same short smack as thwack() in spirit, but you hear what you hit with and what you hit.
## - Bare hands: a soft, short slap of knuckles, the quietest.
## - Club: a low, round wooden knock; the stone maul is lower and heavier with a dry clack of
##   stone on top, the loudest.
## - Spear: a thinner, quicker punch with a sharp tear of air at the front; the stone head
##   adds a bright tick as it bites.
## - On a walker the body under it is dead and wet: the knock sits lower and the noise is
##   duller and lasts a little longer. On a grazer it is hide over a live body: a touch
##   higher, drier, with a deep thump of the animal under it.
## All between about 0.10 and 0.17 s, peak at most about 0.45 full scale, faded at the end so
## nothing clicks. `weapon` is a Weapons id (anything else sounds like bare hands); `target`
## is HIT_WALKER or HIT_GRAZER.
const HIT_WALKER := "walker"
const HIT_GRAZER := "grazer"
const HIT_SHAPES := {
	# length s, knock Hz, knock drop Hz, knock decay, noise low-pass, noise gain, gain, stone clack Hz, tear
	"fists": [0.10, 150.0, 60.0, 45.0, 0.16, 1.2, 0.26, 0.0, 0.0],
	"wooden_club": [0.14, 115.0, 70.0, 30.0, 0.26, 1.6, 0.36, 0.0, 0.0],
	"stone_maul": [0.17, 92.0, 60.0, 24.0, 0.30, 1.7, 0.42, 1750.0, 0.0],
	"wooden_spear": [0.11, 185.0, 90.0, 50.0, 0.34, 1.3, 0.32, 0.0, 1.0],
	"stone_spear": [0.12, 175.0, 90.0, 48.0, 0.38, 1.3, 0.34, 2400.0, 1.0],
	"short_bow": [0.09, 230.0, 120.0, 60.0, 0.42, 1.1, 0.3, 0.0, 1.0], # an arrow going in: a quick, high thunk
}


static func hit(weapon: String, target: String) -> AudioStreamWAV:
	var w := weapon if HIT_SHAPES.has(weapon) else "fists"
	var s: Array = HIT_SHAPES[w]
	var walker := target != HIT_GRAZER
	var rng := RandomNumberGenerator.new()
	rng.seed = 9300 + HIT_SHAPES.keys().find(w) * 10 + (0 if walker else 1)
	var length: float = s[0] + (0.02 if walker else 0.0)
	var pitch := 0.85 if walker else 1.1
	var lp_k: float = s[4] * (0.7 if walker else 1.0) # a dead, wet body is duller
	var smack_decay := 70.0 if walker else 95.0
	var data := PackedByteArray()
	var lp := 0.0
	var hp := 0.0
	var hp_prev := 0.0
	var phase := 0.0
	var body_phase := 0.0
	var samples := PackedFloat32Array()
	var peak := 0.0
	for i in int(RATE * length):
		var t := float(i) / RATE
		phase += TAU * (float(s[1]) + float(s[2]) * exp(-t * 40.0)) * pitch / RATE
		var v := sin(phase) * minf(1.0, t * 800.0) * exp(-t * float(s[3])) * 0.7
		var noise := rng.randf_range(-1.0, 1.0)
		lp += lp_k * (noise - lp)
		v += lp * float(s[5]) * exp(-t * smack_decay)
		if float(s[7]) > 0.0: # stone on top: a dry clack
			v += sin(TAU * float(s[7]) * t) * minf(1.0, t * 3000.0) * exp(-t * 140.0) * 0.35
		if float(s[8]) > 0.0: # a spear's point: a sharp tear of air at the front
			hp = 0.55 * (hp + noise - hp_prev)
			v += hp * float(s[8]) * minf(1.0, t * 2500.0) * exp(-t * 160.0) * 0.5
		if not walker: # the live animal under the hide
			body_phase += TAU * 70.0 / RATE
			v += sin(body_phase) * minf(1.0, t * 600.0) * exp(-t * 30.0) * 0.35
		hp_prev = noise
		var fade := clampf((length - t) / 0.015, 0.0, 1.0) # no click at the end
		samples.append(v * fade)
		peak = maxf(peak, absf(v * fade))
	# Each shape peaks at its own gain, whatever the noise did: bare hands quietest, the maul loudest.
	var scale: float = float(s[6]) / peak if peak > 0.0 else 0.0
	for v in samples:
		var s16 := int(clampf(v * scale, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A walker's blow on a built piece (Building 5): a dead fist on a timber wall, a hollow
## boom of boards under the blow with the planks rattling in their pegs after it, about
## 0.32 s. Lower and longer than thwack() (that is your weapon landing) and duller than
## crack(): you hear it through the wall before you see it. Peak about 0.38 full scale.
const BOARD_THUD_LENGTH := 0.32
const BOARD_RATTLES := [0.07, 0.12, 0.18]


static func board_thud() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7330
	var data := PackedByteArray()
	var lp := 0.0
	var phase := 0.0
	var n := int(RATE * BOARD_THUD_LENGTH)
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		lp += 0.18 * (white - lp)
		phase += TAU * (78.0 + 40.0 * exp(-t * 30.0)) / RATE
		var boom := (sin(phase) + 0.45 * sin(phase * 2.7) + 0.2 * sin(phase * 4.1)) * exp(-t * 16.0)
		var knock := lp * exp(-t * 70.0) * 1.4
		var rattle := 0.0
		for k in BOARD_RATTLES.size():
			var dt := t - float(BOARD_RATTLES[k])
			if dt >= 0.0:
				rattle += lp * exp(-dt * 140.0) * (0.5 - 0.12 * k)
		var fade := clampf((BOARD_THUD_LENGTH - t) / 0.03, 0.0, 1.0) * minf(1.0, t * 400.0)
		var v := (boom * 0.6 + knock + rattle) * fade * 0.3
		var s16 := int(clampf(v, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A door or gate swinging (BuiltPieces, when one opens or shuts in a new list): a short dry
## creak of the hinge, stick-slip catches ringing a small wooden body (like mill_creak, higher
## and quicker), and on `opening` false the latch's clack as it lands home. `heavy` (a palisade
## gate's long boards on a bigger hinge) creaks lower. About 0.4 s, quiet
## (peak about 0.3 full scale), faded at both ends so nothing clicks.
const DOOR_LENGTH := 0.42
const DOOR_LATCH_AT := 0.3 ## when the shut door's latch clacks home
const DOOR_HEAVY_PITCH := 0.62 ## `heavy` (a palisade gate): the bigger hinge creaks lower


static func door_swing(opening: bool, heavy: bool = false) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = (7410 if opening else 7420) + (5 if heavy else 0)
	var length := DOOR_LENGTH if not opening else DOOR_LATCH_AT + 0.05
	var w := TAU * (560.0 if opening else 500.0) * (DOOR_HEAVY_PITCH if heavy else 1.0) / RATE
	var rr := 0.99
	var c1 := 2.0 * rr * cos(w)
	var c2 := -rr * rr
	var y1 := 0.0
	var y2 := 0.0
	var catch_ph := 0.0
	var lp := 0.0
	var nlp := 0.0
	var data := PackedByteArray()
	for i in int(RATE * length):
		var t := float(i) / RATE
		var k := minf(t / DOOR_LATCH_AT, 1.0)
		var env := smoothstep(0.0, 0.12, k) * (1.0 - smoothstep(0.7, 1.0, k))
		# The catches speed up as the door gets going (or slow as it closes).
		var rate := (40.0 + 50.0 * k) if opening else (90.0 - 45.0 * k)
		catch_ph += rate / RATE
		var x := 0.0
		if catch_ph >= 1.0:
			catch_ph -= 1.0
			x = rng.randf_range(0.5, 1.0)
		var y := c1 * y1 + c2 * y2 + x * 0.1
		y2 = y1
		y1 = y
		lp += (y - lp) * 0.4
		var v := lp * env * 0.55
		if not opening:
			var dt := t - DOOR_LATCH_AT
			if dt >= 0.0:
				nlp += 0.3 * (rng.randf_range(-1.0, 1.0) - nlp)
				v += (nlp * 1.6 + sin(TAU * 190.0 * dt) * 0.5) * exp(-dt * 60.0) * 0.3
		var fade := clampf((length - t) / 0.02, 0.0, 1.0) * minf(1.0, t * 400.0)
		var s16 := int(clampf(v * fade, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## An alarm drum beating (BuiltPieces, when one starts sounding): three hollow knocks on a
## hung log, a low wooden body ringing at about 120 Hz with its overtone, the beater's crack on
## top, each a little softer, carried far. About 1.2 s, peak about 0.5 full scale, faded at
## both ends.
const DRUM_LENGTH := 1.2
const DRUM_BEATS := [0.0, 0.32, 0.64]


static func alarm_drum() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7510
	var data := PackedByteArray()
	var nlp := 0.0
	for i in int(RATE * DRUM_LENGTH):
		var t := float(i) / RATE
		var v := 0.0
		nlp += 0.25 * (rng.randf_range(-1.0, 1.0) - nlp)
		for k in DRUM_BEATS.size():
			var dt := t - float(DRUM_BEATS[k])
			if dt < 0.0:
				continue
			var loud := 1.0 - 0.18 * float(k)
			var body := sin(TAU * 118.0 * dt) * exp(-dt * 9.0) + 0.45 * sin(TAU * 263.0 * dt) * exp(-dt * 16.0)
			var crack := nlp * exp(-dt * 90.0) * 1.2
			v += (body * 0.7 + crack) * loud
		var fade := clampf((DRUM_LENGTH - t) / 0.05, 0.0, 1.0) * minf(1.0, t * 400.0)
		var s16 := int(clampf(v * fade * 0.42, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)


## A tied bundle meeting the ground (GroundDropsView, a stack dropped from a pack): a soft
## cloth flump, low-passed noise over a short low thump with a faint crunch of what's inside,
## no ring and no rattle (it is hessian, not boards). `lift` is the other way round, the bundle
## taken up off the ground: a shorter, lighter rustle with no thump. About 0.22 s (0.16 s
## lifted), quiet (peak about 0.3 full scale), faded at both ends so nothing clicks.
const BUNDLE_LENGTH := 0.22
const BUNDLE_LIFT_LENGTH := 0.16


static func bundle(lift: bool) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5821 if lift else 5820
	var data := PackedByteArray()
	var lp := 0.0
	var phase := 0.0
	var length := BUNDLE_LIFT_LENGTH if lift else BUNDLE_LENGTH
	var n := int(RATE * length)
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		lp += (white - lp) * (0.16 if lift else 0.07) # cloth: darker on the landing
		var v := 0.0
		if lift:
			# Two quick scuffs of hessian as the hand closes and the bundle comes up.
			for at in [0.0, 0.06]:
				var dt: float = t - at
				if dt >= 0.0:
					v += lp * 3.0 * minf(1.0, dt * 90.0) * exp(-dt * 30.0)
		else:
			phase += TAU * (62.0 + 30.0 * exp(-t * 40.0)) / RATE
			v += sin(phase) * exp(-t * 24.0) * 0.9 # the weight landing
			v += lp * 3.2 * minf(1.0, t * 300.0) * exp(-t * 22.0) # the cloth
			var dt2 := t - 0.035
			if dt2 >= 0.0: # what's inside settling a beat later
				v += rng.randf_range(-1.0, 1.0) * exp(-dt2 * 120.0) * 0.12
		var fade := clampf((length - t) / 0.03, 0.0, 1.0) * minf(1.0, t * 400.0)
		var s16 := int(clampf(v * fade * 0.26, -1.0, 1.0) * 32767.0)
		data.append(s16 & 0xFF)
		data.append((s16 >> 8) & 0xFF)
	return _wav(data)
