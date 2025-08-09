#!/bin/bash
# Root directory containing all subfolders with archives
ROOT_DIR="$1"
if [[ -z "$ROOT_DIR" ]]; then
  echo "Usage: $0 /path/to/root/folder"
  exit 1
fi

# Temporary extraction folder
TMP_DIR=$(mktemp -d)

# Function to recompress an archive
recompress() {
  local archive_path="$1"
  local archive_dir
  local archive_name
  local base_name
  local new_zip_path
  
  archive_dir=$(dirname "$archive_path")
  archive_name=$(basename "$archive_path")
  base_name="${archive_name%.*}"
  new_zip_path="$archive_dir/$base_name.zip"
  
  echo "Processing $archive_path..."
  
  # Clear temp dir
  rm -rf "$TMP_DIR"/*
  
  # Extract archive contents into TMP_DIR
  case "${archive_path##*.}" in
    7z)
      if ! 7z x -y -o"$TMP_DIR" "$archive_path" >/dev/null 2>&1; then
        echo "Error: Failed to extract $archive_path"
        return 1
      fi
      ;;
    rar)
      if ! unrar x -o+ "$archive_path" "$TMP_DIR/" >/dev/null 2>&1; then
        echo "Error: Failed to extract $archive_path"
        return 1
      fi
      ;;
    zip)
      if ! unzip -q -o "$archive_path" -d "$TMP_DIR" >/dev/null 2>&1; then
        echo "Error: Failed to extract $archive_path"
        return 1
      fi
      ;;
    *)
      echo "Unsupported file type: $archive_path"
      return 1
      ;;
  esac
  
  # Check if extraction produced any files
  if [[ ! -d "$TMP_DIR" ]] || [[ -z "$(find "$TMP_DIR" -mindepth 1 -maxdepth 1 2>/dev/null)" ]]; then
    echo "Error: No files extracted from $archive_path"
    return 1
  fi
  
  # Convert to absolute path to avoid issues with relative paths and special characters
  local abs_path="$(realpath "$archive_dir")/$base_name.7z"
  
  # Create new 7z archive with maximum compression
  if (cd "$TMP_DIR" && 7z a -t7z -mx=9 -m0=lzma2 -mmt=on -md=64m -mfb=273 -ms=on "$abs_path" . >/dev/null 2>&1); then
    # Only remove original archive if 7z creation was successful
    rm "$archive_path"
    echo "Successfully recompressed: $archive_name -> $base_name.7z"
  else
    echo "Error: Failed to create 7z file $abs_path"
    return 1
  fi
}

export -f recompress
export TMP_DIR

# Find archives and recompress them
# Use -print0 and read to handle filenames with special characters properly
find "$ROOT_DIR" -type f \( -iname "*.7z" -o -iname "*.rar" -o -iname "*.zip" \) -print0 | \
while IFS= read -r -d '' archive; do
  recompress "$archive"
done

# Cleanup
rm -rf "$TMP_DIR"
echo "Recompression complete!"