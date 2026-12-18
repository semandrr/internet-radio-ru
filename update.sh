#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
stations_file="${1:-$script_dir/stations.json}"
timeout="${STREAM_TIMEOUT:-5}"
jobs="${STREAM_JOBS:-16}"

for command_name in curl jq awk xargs; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
        printf 'Error: %s is required to run this script.\n' "$command_name" >&2
        exit 1
    fi
done

if ! [[ "$timeout" =~ ^[1-9][0-9]*$ ]]; then
    printf 'Error: STREAM_TIMEOUT must be a positive integer.\n' >&2
    exit 1
fi

if ! [[ "$jobs" =~ ^[1-9][0-9]*$ ]]; then
    printf 'Error: STREAM_JOBS must be a positive integer.\n' >&2
    exit 1
fi

if [[ ! -r "$stations_file" ]]; then
    printf 'Error: cannot read stations file: %s\n' "$stations_file" >&2
    exit 1
fi

if ! jq -e 'type == "array" and all(.[]; (.name | type == "string" and length > 0) and (.url | type == "string" and length > 0) and (.type == "fm" or .type == "independent") and ([.name, .url] | all(.[]; test("[\\t\\r\\n]") | not)))' "$stations_file" > /dev/null; then
    printf 'Error: stations file must be a JSON array with non-empty name/url strings and type "fm" or "independent".\n' >&2
    exit 1
fi

tmp_dir="$(mktemp -d "$script_dir/.update-streams.XXXXXX")"
trap 'rm -rf -- "$tmp_dir"' EXIT

jq -r '.[] | [.name, .url, .type] | join("\t")' "$stations_file" > "$tmp_dir/stations.tsv"
jq --join-output 'to_entries[] | .key, "\u0000", .value.name, "\u0000", .value.url, "\u0000", .value.type, "\u0000"' "$stations_file" > "$tmp_dir/stations.nul"

if [[ -s "$tmp_dir/stations.nul" ]]; then
    xargs -0 -n 4 -P "$jobs" bash -c '
    tmp_dir=$1
    index=$3
    url=$5
    if result=$(curl --location --silent --output /dev/null --connect-timeout "$2" --max-time "$2" --range 0-0 --write-out "%{http_code} %{size_download}" -- "$url" 2>/dev/null); then
	    curl_status=0
    else
	    curl_status=$?
    fi
    read -r http_code bytes_received <<< "$result"
    if [[ "$http_code" =~ ^2[0-9][0-9]$ ]] && [[ "$bytes_received" =~ ^[0-9]+([.][0-9]+)?$ ]] && awk -v bytes="$bytes_received" "BEGIN { exit !(bytes > 0) }" && { (( curl_status == 0 )) || (( curl_status == 28 )); }; then
	    printf "yes\n" > "$tmp_dir/status.$index"
    elif [[ "$http_code" == "000" ]]; then
	    printf "no\tcurl\t%s\n" "$curl_status" > "$tmp_dir/status.$index"
    else
	    printf "no\thttp\t%s\n" "$http_code" > "$tmp_dir/status.$index"
    fi' _ "$tmp_dir" "$timeout" < "$tmp_dir/stations.nul"
fi

printf '#EXTM3U\n' > "$tmp_dir/streams_fm.m3u"
printf '#EXTM3U\n' > "$tmp_dir/streams_independent.m3u"
printf '#EXTM3U\n' > "$tmp_dir/streams_all.m3u"

index=0
while IFS=$'\t' read -r name url station_type; do [[ -n "$name" ]] || continue

    if [[ ! -r "$tmp_dir/status.$index" ]]; then
	    printf 'Error: missing result for station: %s\n' "$name" >&2
	    exit 1
    fi
    read -r available error_type error_code < "$tmp_dir/status.$index"
    if [[ "$available" == yes ]]; then
	printf '#EXTINF:0,%s\n%s\n' "$name" "$url" >> "$tmp_dir/streams_all.m3u"
        if [[ "$station_type" == "fm" ]]; then
            printf '#EXTINF:0,%s\n%s\n' "$name" "$url" >> "$tmp_dir/streams_fm.m3u"
        else
            printf '#EXTINF:0,%s\n%s\n' "$name" "$url" >> "$tmp_dir/streams_independent.m3u"
        fi
        printf 'Available: %s\n' "$name"
    else
	printf 'Unavailable (%s error: %s): %s\n' "$error_type" "$error_code" "$name"
    fi
    index=$((index + 1))
done < "$tmp_dir/stations.tsv"

mv -- "$tmp_dir/streams_fm.m3u" "$script_dir/streams_fm.m3u"
mv -- "$tmp_dir/streams_independent.m3u" "$script_dir/streams_independent.m3u"
mv -- "$tmp_dir/streams_all.m3u" "$script_dir/streams_all.m3u"
