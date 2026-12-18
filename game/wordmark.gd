extends RefCounted

const INK := """<svg xmlns="http://www.w3.org/2000/svg" width="456" height="242" viewBox="0 0 456 242">
<g fill="#f2e7cd" fill-rule="evenodd" transform="translate(4 27)">
<path d="M0 0 H33 C58 0 67 11 67 25 Q67 50 31 51 L24 50 V82 L34 88 L34 90 H0 V88 L10 82 L9 8 L0 2 Z M24 5 L24 45 C48 49 52 34 52 24 Q52 2 24 5Z"/>
<path d="M57 90 V88 L64 83 L94 -1 L98 -1 L131 83 L138 88 V90 L105 90 V88 L114 83 L106 61 L78 61 L71 83 L80 88 V90 Z M80 56 L104 56 L92 22 Z"/>
<path d="M140 90 V88 L148 83 L151 7 L143 2 V0 H166 L192 67 L217 0 H239 V2 L231 7 L235 83 L243 88 V90 H211 V88 L220 83 L217 17 L188 92 H186 L157 17 L154 83 L164 88 V90Z"/>
<path d="M251 0 H283 V2 L274 7 L275 83 L283 88 V90 H251 V88 L260 83 L259 7 L251 2Z"/>
<path d="M294 0 H353 L354 19 H352 L343 5 H317 L318 41 H340 L346 31 H348 L347 56 H345 L340 46 H318 V85 H344 L357 68 H359 L355 90 H343 Q333 109 353 104 Q343 115 333 109 Q324 103 337 90 H294 V88 L303 82 L302 7 L294 2Z"/>
<path d="M441 6 L442 27 H440 Q433 3 414 3 Q384 3 384 43 C384 74 395 88 413 88 Q434 88 443 63 H445 L440 85 Q426 93 411 93 Q367 93 367 46 Q367 0 412 -2 Q427 -2 441 6 Z M405 -9 L422 -26 L433 -26 L409 -9 Z"/>
<g transform="translate(0 118)">
<path d="M47 -2 C104 -2 107 92 46 92 C-10 92 -14 -2 47 -2Z M46 3 C8 3 13 87 48 87 C86 87 78 3 46 3Z"/>
<path d="M184 5 L184 27 H182 Q174 3 154 3 Q121 3 121 44 Q121 88 155 88 Q164 88 171 83 V56 L160 51 V49 H194 V51 L186 56 V82 Q170 93 151 93 Q104 93 104 46 Q104 -1 154 -2 Q170 -2 184 5 Z"/>
<path d="M205 0 H225 L285 70 V7 L274 2 V0 H300 V2 L291 7 V93 H288 L220 13 V82 L232 88 V90 H205 V88 L214 82 V7 L205 2 Z"/>
<path d="M316 0 H349 V2 L340 7 V83 L349 88 V90 H316 V88 L325 83 V7 L316 2Z"/>
<path d="M361 90 V88 L369 83 L401 -2 H405 L440 83 L448 88 V90 H411 V88 L423 83 L414 60 H384 L376 83 L386 88 V90 Z M386 55 L412 55 L399 21 Z"/>
</g></g></svg>"""

static func make() -> ImageTexture:
	var image := Image.new()
	image.load_svg_from_string(INK, 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 45000
	for i in 9300:
		var x := rng.randi_range(0, image.get_width()-6)
		var y := rng.randi_range(0, image.get_height()-8)
		var width := 1 if i%7 else 2
		var length := rng.randi_range(2, 8) if i%11 == 0 else width
		image.fill_rect(Rect2i(x,y,width,length), Color.TRANSPARENT)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)
