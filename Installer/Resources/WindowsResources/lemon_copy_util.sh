#!/system/bin/sh
# Moves every file from <source_directory> to <destination_directory>.
# Files are copied and size-checked first; sources are only removed once
# everything has been copied. Prints LEMON_OK on success, LEMON_FAIL otherwise.

if [ "$#" -ne 2 ]; then
    echo "Usage: $0 <source_directory> <destination_directory>"
    echo "LEMON_FAIL"
    exit 1
fi

SOURCE_DIR="${1%/}"
DEST_DIR="${2%/}"

if [ ! -d "$SOURCE_DIR" ]; then
    echo "Source directory '$SOURCE_DIR' does not exist, nothing to move"
    echo "LEMON_OK"
    exit 0
fi

mkdir -p "$DEST_DIR" || { echo "Could not create '$DEST_DIR'"; echo "LEMON_FAIL"; exit 1; }

NEEDED_KB=$(du -sk "$SOURCE_DIR" | awk '{print $1}')
FREE_KB=$(df -k "$DEST_DIR" | tail -n 1 | awk '{print $4}')
if [ -n "$NEEDED_KB" ] && [ -n "$FREE_KB" ] && [ "$FREE_KB" -lt $((NEEDED_KB + 102400)) ]; then
    echo "Not enough free space: need ${NEEDED_KB}KB (+100MB headroom), have ${FREE_KB}KB"
    echo "LEMON_FAIL"
    exit 1
fi

LIST="/data/local/tmp/lemon_copy_list.$$"
find "$SOURCE_DIR" -type f > "$LIST"

FAILED=0
while IFS= read -r filepath; do
    dest_path="$DEST_DIR/${filepath#$SOURCE_DIR/}"
    mkdir -p "$(dirname "$dest_path")"
    if ! cp "$filepath" "$dest_path"; then
        echo "Error: failed to copy $filepath"
        FAILED=1
        break
    fi
    src_size=$(stat -c %s "$filepath")
    dst_size=$(stat -c %s "$dest_path")
    if [ "$src_size" != "$dst_size" ]; then
        echo "Error: size mismatch for $filepath ($src_size != $dst_size)"
        FAILED=1
        break
    fi
    chmod 644 "$dest_path"
done < "$LIST"

if [ "$FAILED" -ne 0 ]; then
    # leave the source untouched, drop the partial copy
    while IFS= read -r filepath; do
        rm -f "$DEST_DIR/${filepath#$SOURCE_DIR/}"
    done < "$LIST"
    rm -f "$LIST"
    find "$DEST_DIR" -type d -empty -delete 2>/dev/null
    echo "LEMON_FAIL"
    exit 1
fi

while IFS= read -r filepath; do
    rm -f "$filepath"
done < "$LIST"
rm -f "$LIST"
find "$SOURCE_DIR" -type d -empty -delete 2>/dev/null

echo "LEMON_OK"
exit 0
