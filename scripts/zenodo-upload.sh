#!/bin/bash
# Deposit the Supplement 253 comment and its supporting results on Zenodo.
#
#   scripts/zenodo-upload.sh                  # sandbox draft (default, safe)
#   scripts/zenodo-upload.sh --production     # real Zenodo, still a DRAFT
#   scripts/zenodo-upload.sh --production --publish
#
#   scripts/zenodo-upload.sh --with-evidence
#       Also deposit the per-arm measurement files and the reproduction
#       report, so the DOI does not depend on GitHub staying reachable.
#       Without it only the documents are deposited.
#
#   scripts/zenodo-upload.sh --production --new-version 1234567
#       Deposit a new version of an existing record, replacing its files
#       with the current payload. Use this for the second release, the one
#       whose PDF carries the concept DOI.
#
# Zenodo mints two DOIs: a VERSION DOI for each release, and a CONCEPT DOI
# that always resolves to the newest version. Cite the concept DOI in the
# documents -- it is stable, so a later version can carry it without the
# circularity of a file citing its own version DOI.
#
# Publishing is IRREVERSIBLE: it mints a DOI and the files can never be
# changed or withdrawn, only superseded by a new version. So --publish is
# opt-in, and never the default on either host. Without it you get a draft
# you can inspect in the browser and publish (or discard) yourself.
#
# Token: create one at <host>/account/settings/applications/tokens/new with
# the `deposit:write` and `deposit:actions` scopes, then
#
#   export ZENODO_TOKEN=...            # or ZENODO_SANDBOX_TOKEN for sandbox
#
# Sandbox tokens do NOT work on production and vice versa.

set -euo pipefail

HOST="https://sandbox.zenodo.org"
TOKEN_VAR="ZENODO_SANDBOX_TOKEN"
PUBLISH=0
WHICH="sandbox"
NEWVER=""
EVIDENCE=0

while [ $# -gt 0 ]; do
    case "$1" in
        --production) HOST="https://zenodo.org"; TOKEN_VAR="ZENODO_TOKEN"; WHICH="PRODUCTION" ;;
        --publish)    PUBLISH=1 ;;
        --new-version) shift; NEWVER="${1:?--new-version needs a record id}" ;;
        --with-evidence) EVIDENCE=1 ;;
        -h|--help)    sed -n '2,25p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *)            echo "unknown argument: $1" >&2; exit 2 ;;
    esac
    shift
done

here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$here"

META=".zenodo.json"
[ -f "$META" ] || { echo "missing $META (run from the study dataset)" >&2; exit 1; }

TOKEN="${!TOKEN_VAR:-}"
if [ -z "$TOKEN" ]; then
    echo "\$$TOKEN_VAR is not set." >&2
    echo "Create a token at $HOST/account/settings/applications/tokens/new" >&2
    echo "with scopes deposit:write and deposit:actions, then export it." >&2
    exit 1
fi

# The payload. The PDF is the artefact that was sent to WG-32; the Markdown
# is its source; the JSONs are the per-arm measurements behind every number
# in it, archived here so the DOI does not depend on GitHub staying up.
FILES=( "docs/dicom-sup253-comments.pdf" )
if [ "$EVIDENCE" -eq 1 ]; then
    FILES+=( "docs/dicom-sup253-comments.md"
             "docs/dicom-sup253-cover-email.txt"
             "derivatives/reports-2026-09-23/full-matrix.md" )
fi

STAGE=""
if [ "$EVIDENCE" -eq 1 ]; then
    # The results are taken from the exact commit the report's Evidence section
    # links to, NOT from the submodule's working tree. The submodule is pinned to
    # the commit that produced the compression sweep, which predates the 600 s
    # waveform and sorting runs -- so its rung0-data holds 3 files where the
    # cited commit holds 9, missing precisely the ones carrying the central
    # finding. Depositing the submodule's copy would archive evidence that does
    # not match the citations.
    RESULTS_COMMIT="28aefdaa60304dbfb8953f7f7353cfc8e65031b3"
    RESULTS_PATH=".specify/specs/rung0-data"
    TOOL="code/compression-comparisons-tools"

    missing=0
    for f in "${FILES[@]}"; do
        if [ ! -r "$f" ] || [ ! -s "$f" ]; then
            echo "missing or empty: $f" >&2
            echo "  (annexed? try: datalad get $f)" >&2
            missing=1
        fi
    done
    [ "$missing" -eq 0 ] || exit 1

    # Find a clone of the tool repo that has the cited commit: the submodule
    # first, then a sibling checkout.
    TOOLREPO=""
    for cand in "$TOOL" "../../" "../compression-comparisons"; do
        if [ -d "$cand/.git" ] || [ -f "$cand/.git" ]; then
            if git -C "$cand" cat-file -e "$RESULTS_COMMIT^{commit}" 2>/dev/null; then
                TOOLREPO="$cand"; break
            fi
        fi
    done
    if [ -z "$TOOLREPO" ]; then
        echo "Cannot find a clone of dandi/compression-comparisons containing" >&2
        echo "commit $RESULTS_COMMIT, which the report's Evidence section cites." >&2
        echo "Fetch it, e.g.:" >&2
        echo "  git -C $TOOL fetch origin && git -C $TOOL cat-file -e $RESULTS_COMMIT" >&2
        exit 1
    fi

    STAGE="$(mktemp -d)"
    trap 'rm -rf "$STAGE"' EXIT
    git -C "$TOOLREPO" archive "$RESULTS_COMMIT" "$RESULTS_PATH" \
        | tar -x -C "$STAGE" --strip-components=3
    nres=$(find "$STAGE" -type f | wc -l)
    if [ "$nres" -lt 9 ]; then
        echo "expected 9 result files at $RESULTS_COMMIT, extracted $nres" >&2
        exit 1
    fi
    echo "results: $nres files from $TOOLREPO at ${RESULTS_COMMIT:0:8}"
fi

python3 -c "import json,sys; json.load(open('$META'))" \
    || { echo "$META is not valid JSON" >&2; exit 1; }

api() {  # api METHOD URL [curl args...]
    local method="$1" url="$2"; shift 2
    curl -sS -f --retry 3 --retry-delay 2 \
         -X "$method" "$url" \
         -H "Authorization: Bearer $TOKEN" "$@"
}

echo "host:    $HOST  [$WHICH]"
echo "publish: $([ "$PUBLISH" -eq 1 ] && echo 'YES -- mints a permanent DOI' || echo 'no (draft only)')"
echo

if [ "$WHICH" = "PRODUCTION" ] && [ "$PUBLISH" -eq 1 ]; then
    echo "About to publish PERMANENTLY to production Zenodo."
    echo "This mints a DOI that cannot be deleted. Type 'publish' to continue:"
    read -r confirm
    [ "$confirm" = "publish" ] || { echo "aborted."; exit 1; }
fi

if [ -n "$NEWVER" ]; then
    echo "==> creating a new version of record $NEWVER"
    nv=$(api POST "$HOST/api/deposit/depositions/$NEWVER/actions/newversion")
    draft=$(printf '%s' "$nv" | python3 -c 'import json,sys; print(json.load(sys.stdin)["links"]["latest_draft"])')
    dep=$(api GET "$draft")
    dep_id=$(printf '%s' "$dep" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
    bucket=$(printf '%s' "$dep" | python3 -c 'import json,sys; print(json.load(sys.stdin)["links"]["bucket"])')
    echo "    draft $dep_id"

    # A new-version draft inherits the previous version's files. Leaving them
    # would mix two releases' artefacts in one record, so clear them before
    # uploading the current payload.
    ids=$(printf '%s' "$dep" | python3 -c 'import json,sys; [print(f["id"]) for f in json.load(sys.stdin).get("files",[])]')
    for fid in $ids; do
        api DELETE "$HOST/api/deposit/depositions/$dep_id/files/$fid" > /dev/null
    done
    n=$(printf '%s\n' $ids | grep -c . || true)
    echo "    cleared $n inherited file(s)"
else
    echo "==> creating draft deposition"
    dep=$(api POST "$HOST/api/deposit/depositions" \
              -H "Content-Type: application/json" -d '{}')
    dep_id=$(printf '%s' "$dep" | python3 -c 'import json,sys; print(json.load(sys.stdin)["id"])')
    bucket=$(printf '%s' "$dep" | python3 -c 'import json,sys; print(json.load(sys.stdin)["links"]["bucket"])')
    echo "    deposition $dep_id"
fi

echo "==> setting metadata from $META"
python3 - "$META" > /tmp/zenodo-meta.$$.json <<'PY'
import json, sys
meta = json.load(open(sys.argv[1]))
json.dump({"metadata": meta}, sys.stdout)
PY
err="/tmp/zenodo-err.$$.json"
if api PUT "$HOST/api/deposit/depositions/$dep_id" \
       -H "Content-Type: application/json" \
       --data-binary @/tmp/zenodo-meta.$$.json > /dev/null 2>"$err"; then
    echo "    ok"
else
    # Zenodo indexes NIH awards per budget year and rejects a grant id it
    # does not know, which fails the whole metadata update. The funding
    # statement is also in the description, so rather than lose the
    # deposition, retry without the structured grant and say so loudly.
    echo "    metadata rejected. Zenodo said:" >&2
    # curl -f hides the response body, and the body is the only place the
    # field-level validation errors appear. Ask again without -f to show them.
    curl -sS -X PUT "$HOST/api/deposit/depositions/$dep_id" \
         -H "Authorization: Bearer $TOKEN" \
         -H "Content-Type: application/json" \
         --data-binary @/tmp/zenodo-meta.$$.json \
      | python3 "$here/scripts/zenodo-explain-error.py" >&2 || true
    echo "    retrying without the structured grant" >&2
    python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); d["metadata"].pop("grants",None); json.dump(d,open(sys.argv[2],"w"))' \
        /tmp/zenodo-meta.$$.json /tmp/zenodo-meta-nogrant.$$.json
    api PUT "$HOST/api/deposit/depositions/$dep_id" \
        -H "Content-Type: application/json" \
        --data-binary @/tmp/zenodo-meta-nogrant.$$.json > /dev/null
    rm -f /tmp/zenodo-meta-nogrant.$$.json
    echo "    ok WITHOUT the grant -- add the award in the web UI before publishing" >&2
    echo "    (the funding statement is still in the description)" >&2
fi
rm -f /tmp/zenodo-meta.$$.json

upload() {  # upload LOCAL_PATH REMOTE_NAME
    printf '    %-44s ' "$2"
    api PUT "$bucket/$2" --upload-file "$1" > /dev/null
    printf 'ok (%s bytes)\n' "$(stat -Lc%s "$1")"
}

echo "==> uploading files"
for f in "${FILES[@]}"; do upload "$f" "$(basename "$f")"; done
if [ -n "$STAGE" ]; then
    for f in "$STAGE"/*; do upload "$f" "results-$(basename "$f")"; done
fi

html="$HOST/deposit/$dep_id"
if [ "$PUBLISH" -eq 1 ]; then
    echo "==> publishing"
    out=$(api POST "$HOST/api/deposit/depositions/$dep_id/actions/publish")
    doi=$(printf '%s' "$out" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("doi",""))')
    cdoi=$(printf '%s' "$out" | python3 -c 'import json,sys; d=json.load(sys.stdin); print(d.get("conceptdoi") or d.get("metadata",{}).get("conceptdoi",""))')
    echo
    echo "PUBLISHED"
    echo "  version DOI: https://doi.org/$doi"
    if [ -n "$cdoi" ]; then
        echo "  concept DOI: https://doi.org/$cdoi   <-- cite THIS in the documents"
    else
        echo "  concept DOI: not returned; find it on the record page as"
        echo "               \"Cite all versions\""
    fi
    echo "  record:      $HOST/record/$dep_id"
else
    echo
    echo "DRAFT created, not published."
    echo "  review:  $html"
    echo "  publish: rerun with --publish, or use the Publish button there."
fi
