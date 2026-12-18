#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
stations_file="${1:-$script_dir/stations.json}"
timeout="${STREAM_TIMEOUT:-5}"

for command_name in curl jq awk; do
    if ! command -v "$command_name" >/dev/null 2>&1; then
        printf 'Error: %s is required to run this script.\n' "$command_name" >&2
        exit 1
    fi
done

if ! [[ "$timeout" =~ ^[1-9][0-9]*$ ]]; then
    printf 'Error: STREAM_TIMEOUT must be a positive integer.\n' >&2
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

printf '#EXTM3U\n' > "$tmp_dir/streams_fm.m3u"
printf '#EXTM3U\n' > "$tmp_dir/streams_independent.m3u"
printf '#EXTM3U\n' > "$tmp_dir/streams_all.m3u"

while IFS=$'\t' read -r name url station_type; do [[ -n "$name" ]] || continue

    if result="$(curl --location --silent --output /dev/null --connect-timeout "$timeout" --max-time "$timeout" --range 0-0 --write-out '%{http_code} %{size_download}' -- "$url" 2>/dev/null)"; then
        curl_status=0
    else
        curl_status=$?
    fi

    read -r http_code bytes_received <<< "$result"
    if [[ "$http_code" =~ ^2[0-9][0-9]$ ]] && [[ "$bytes_received" =~ ^[0-9]+([.][0-9]+)?$ ]] && awk -v bytes="$bytes_received" 'BEGIN { exit !(bytes > 0) }' && { (( curl_status == 0 )) || (( curl_status == 28 )); }; then
	printf '#EXTINF:0,%s\n%s\n' "$name" "$url" >> "$tmp_dir/streams_all.m3u"
        if [[ "$station_type" == "fm" ]]; then
            printf '#EXTINF:0,%s\n%s\n' "$name" "$url" >> "$tmp_dir/streams_fm.m3u"
        else
            printf '#EXTINF:0,%s\n%s\n' "$name" "$url" >> "$tmp_dir/streams_independent.m3u"
        fi
        printf 'Available: %s\n' "$name"
    else
	if [[ "$http_code" -eq 000 ]]; then
		printf 'Unavailable (curl error: '$curl_status'): %s\n' "$name"
	else
		printf 'Unavailable (http error: '$http_code'): %s\n' "$name"
	fi
    fi
done < "$tmp_dir/stations.tsv"

mv -- "$tmp_dir/streams_fm.m3u" "$script_dir/streams_fm.m3u"
mv -- "$tmp_dir/streams_independent.m3u" "$script_dir/streams_independent.m3u"
mv -- "$tmp_dir/streams_all.m3u" "$script_dir/streams_all.m3u"
