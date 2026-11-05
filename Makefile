# Rendering the DICOM Supplement 253 public comment.
#
#   make docs/dicom-sup253-comments.pdf   # the report, as submitted
#   make comment                          # the PDF plus the cover email
#   make check                            # link/table sanity, no rendering
#
# NOTE: the committed PDF is an annex symlink to a read-only object, so a
# bare `make` of it fails with EACCES. Render it through datalad, which
# unlocks the declared output and records provenance:
#
#   datalad run -m 'Re-render' \
#     --input docs/dicom-sup253-comments.md --input docs/report.css \
#     --input Makefile --output docs/dicom-sup253-comments.pdf \
#     'make docs/dicom-sup253-comments.pdf'
#
# or `datalad unlock docs/dicom-sup253-comments.pdf` first for a scratch
# build you do not intend to keep.
#
# Toolchain: markdown_py (tables) -> HTML -> WeasyPrint -> PDF. Both are
# pip-installable, so this needs no LaTeX and no pandoc:
#
#   uv tool install markdown weasyprint
#
# pandoc would also work, but it pulls a much larger dependency set for a
# single-document job and its default template ignores docs/report.css.

MD        := docs/dicom-sup253-comments.md
CSS       := docs/report.css
EMAIL     := docs/dicom-sup253-cover-email.txt
PDF       := $(MD:.md=.pdf)
HTML      := $(MD:.md=.html)

MARKDOWN  ?= markdown_py
WEASYPRINT ?= weasyprint

# `tables` renders the pipe tables; `attr_list` lets the stylesheet target
# headings; `toc` assigns the heading ids that report.css keys off
# (h3[id^="comment-"] starts each comment on a new page); `sane_lists` keeps
# the numbered ask list from being merged into surrounding paragraphs.
# markdown_py takes one -x per extension, not a comma-separated list.
MDEXT := -x tables -x attr_list -x toc -x sane_lists -x footnotes -x md_in_html

.PHONY: comment check clean
.DELETE_ON_ERROR:

comment: $(PDF) $(EMAIL)
	@printf 'Report : %s\nEmail  : %s\n' "$(PDF)" "$(EMAIL)"

$(HTML): $(MD)
	@command -v $(MARKDOWN) >/dev/null || { \
	    echo "$(MARKDOWN) not found: uv tool install markdown" >&2; exit 1; }
	@printf '%s\n' \
	    '<!DOCTYPE html><html lang="en"><head><meta charset="utf-8">' \
	    '<title>Public comment on DICOM Supplement 253</title>' \
	    '</head><body>' > $@
	$(MARKDOWN) $(MDEXT) $< >> $@
	@printf '%s\n' '</body></html>' >> $@

# WeasyPrint 70 embeds no creation timestamp, so this output is byte-stable
# for a given input and renderer version -- verified by rendering twice and
# comparing checksums, and by varying SOURCE_DATE_EPOCH, which changes
# nothing. That is what makes the `datalad run` record for the PDF checkable:
# re-running the recorded command reproduces the same file, not merely an
# equivalent one. A renderer upgrade may break this; re-check if it matters.
$(PDF): $(HTML) $(CSS)
	@command -v $(WEASYPRINT) >/dev/null || { \
	    echo "$(WEASYPRINT) not found: uv tool install weasyprint" >&2; exit 1; }
	$(WEASYPRINT) --stylesheet $(CSS) $(HTML) $@
	@printf '  %s: %s bytes\n' "$@" "$$(stat -Lc%s $@)"

# Cheap checks worth running before sending: every table column padded (the
# project's plain-text-readability rule), and no unresolved placeholder.
check:
	@python3 scripts/check_comment.py $(MD)

clean:
	rm -f $(HTML) $(PDF)
