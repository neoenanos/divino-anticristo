# Extras shared by every project: booklet with crop marks, outside cover, audio.
# This file is the same in all of them. What changes per project is set in its Makefile, above the include.
# Nothing here touches the text, the layout or the other outputs.

EXTRAS_TMP = $(BUILD)/tmp/print
EXTRAS_PDF = $(BUILD)/pdf/$(OUTPUT_FILENAME)

# Page size, read from templates/geometry.tex
EXTRAS_W := $(shell sed -nE 's/.*paperwidth=([0-9.]+cm).*/\1/p' templates/geometry.tex)
EXTRAS_H := $(shell sed -nE 's/.*paperheight=([0-9.]+cm).*/\1/p' templates/geometry.tex)

.PHONY: booklet-crops cover audio-text audio

####################################################################################################
# Booklet with crop marks (only if the Makefile does not have its own)
####################################################################################################

ifndef BOOKLET_CROPS_OUTPUT

BOOKLET_SIGNATURE ?= 28
BOOKLET_MARGIN = 30bp
# Extra white inside the cut, so the margins look right once trimmed
BOOKLET_EXTRA_TOP = 20bp
BOOKLET_EXTRA_BOTTOM = 30bp
# Only for printers that need it, e.g. --short-edge
BOOKLET_FLAGS ?=

# Two blank pages before and after the book
booklet-crops: pdf
	@mkdir -p $(EXTRAS_TMP)
	@cp $(EXTRAS_PDF).pdf $(EXTRAS_TMP)/in.pdf
	pdfjam --quiet \
		--papersize '{$(EXTRAS_W),\dimexpr$(EXTRAS_H)+$(BOOKLET_EXTRA_TOP)+$(BOOKLET_EXTRA_BOTTOM)\relax}' \
		--offset '0 \dimexpr($(BOOKLET_EXTRA_BOTTOM)-$(BOOKLET_EXTRA_TOP))/2\relax' \
		--preamble '\usepackage[cam,center,noinfo,width=\dimexpr$(EXTRAS_W)+2\dimexpr$(BOOKLET_MARGIN)\relax\relax,height=\dimexpr$(EXTRAS_H)+$(BOOKLET_EXTRA_TOP)+$(BOOKLET_EXTRA_BOTTOM)+2\dimexpr$(BOOKLET_MARGIN)\relax\relax]{crop}\newcommand*\cmark[2]{\begin{picture}(0,0)\put(#1,0){\line(1,0){25}}\put(0,#2){\line(0,1){25}}\end{picture}}\newcommand*\ulc{\cmark{-30}{5}}\newcommand*\urc{\cmark{5}{5}}\newcommand*\llc{\cmark{-30}{-30}}\newcommand*\lrc{\cmark{5}{-30}}\cropdef\ulc\urc\llc\lrc{plain}\crop[plain]' \
		--outfile $(EXTRAS_TMP)/marks.pdf \
		$(EXTRAS_TMP)/in.pdf '{},{},-,{},{}'
	pdfbook2 --signature $(BOOKLET_SIGNATURE) --paper=letterpaper --no-crop $(BOOKLET_FLAGS) $(EXTRAS_TMP)/marks.pdf
	@mv $(EXTRAS_TMP)/marks-book.pdf $(EXTRAS_PDF)-book-crops.pdf

endif

####################################################################################################
# Outside cover: back + spine + front, for booklet-crops cut at all its marks (glued or sewn)
####################################################################################################

ifndef COVER_PAGE_W

# The front is the title page of the PDF, at the size of the booklet. To use a picture instead: COVER_PICTURE = images/x.jpg
COVER_PICTURE ?=
COVER_BACKGROUND ?= FFFFFF
COVER_TEXT ?= 000000
# Words on the spine, from metadata.yml. := because make 4.4 runs every exported $(shell) inside every other one, and hangs
ifndef COVER_TITLE
COVER_TITLE := $(shell sed -nE 's/^title: *"?([^"]*)"? *$$/\1/p' $(METADATA) | head -1)
endif
ifndef COVER_AUTHOR
COVER_AUTHOR := $(shell sed -nE 's/^author: *"?([^"]*)"? *$$/\1/p' $(METADATA) | head -1)
endif
ifndef COVER_FONT
COVER_FONT := $(shell sed -nE 's/^mainfont: *"?([^"]*)"? *$$/\1/p' $(METADATA) | head -1)
endif
# Empty: 0.105mm a leaf (80g paper) + 0.3mm of cover + 0.5mm of glue. Measure the pressed block: make cover SPINE=15mm
SPINE ?=
# Oficio, landscape
COVER_SHEET_W = 330mm
COVER_SHEET_H = 216mm

# The booklet is shrunk to fit half a letter sheet: 396 x 612bp
cover: pdf booklet-crops
	@mkdir -p $(EXTRAS_TMP)
	@cp $(EXTRAS_PDF).pdf $(EXTRAS_TMP)/in.pdf
	@leaves=$$(pdfinfo $(EXTRAS_PDF)-book-crops.pdf | sed -nE 's/^Pages: *//p'); \
	awk -v w=$(EXTRAS_W) -v h=$(EXTRAS_H) -v leaves=$$leaves -v spine='$(SPINE)' 'BEGIN { \
		k = 72 / 2.54; w = w * k; h = h * k + 50; \
		s = 396 / (w + 60); if (612 / (h + 60) < s) s = 612 / (h + 60); \
		if (spine == "") spine = sprintf("%.1fmm", leaves * 0.105 + 0.8); \
		printf "\\def\\PageW{%.2fbp}\\def\\PageH{%.2fbp}\\def\\Shift{%.2fbp}\\def\\Scale{%.5f}\\def\\Spine{%s}\n", w * s, h * s, 5 * s, s, spine }' > $(EXTRAS_TMP)/size.tex
	@printf '%s\n' '\def\SheetW{$(COVER_SHEET_W)}\def\SheetH{$(COVER_SHEET_H)}\def\Picture{$(COVER_PICTURE)}\def\Background{$(COVER_BACKGROUND)}\def\TextColor{$(COVER_TEXT)}\def\BookTitle{$(COVER_TITLE)}\def\BookAuthor{$(COVER_AUTHOR)}\def\BookFont{$(COVER_FONT)}\def\TitlePage{$(EXTRAS_TMP)/in.pdf}' >> $(EXTRAS_TMP)/size.tex
	for run in 1 2; do lualatex -interaction=batchmode -halt-on-error -output-directory=$(EXTRAS_TMP) -jobname=cover '\input{$(EXTRAS_TMP)/size.tex}\input{templates/cover.tex}' || exit 1; done
	@cp $(EXTRAS_TMP)/cover.pdf $(EXTRAS_PDF)-cover.pdf

endif

####################################################################################################
# Audio (ElevenLabs)
####################################################################################################

ifneq ($(wildcard elevenlabs/audio.js),)

# Free: only writes the text that would be read, to elevenlabs/text
audio-text: $(if $(SPLIT_SRC),split)
	$(subst $(QUIET),,$(CONTENT)) | node elevenlabs/audio.js split

# Spends ElevenLabs credits. Never runs with a plain make
audio: audio-text
	node elevenlabs/audio.js speak

endif
