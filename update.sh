#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
stations_file="$script_dir/stations.json"
timeout=7

for command_name in curl jq xargs; do
	if ! command -v "$command_name" >/dev/null 2>&1; then
	    printf 'Error: %s is required to run this script.\n' "$command_name" >&2
	    exit 1
	fi
done

if ! [[ "$timeout" =~ ^[1-9][0-9]*$ ]]; then
	printf 'Error: timeout must be a positive integer.\n' >&2
	exit 1
fi

if [[ ! -r "$stations_file" ]]; then
	printf 'Error: stations.json does not exist!\n' >&2
	exit 1
fi

update_jobs=$(jq 'length + 5' stations.json)
printf 'Regenerating playlists, please wait...\n'
if ! jq -e 'type == "array" and all(.[]; (.name | type == "string" and length > 0) and (.url | type == "string" and length > 0 and test("^https?://")) and (.type == "fm" or .type == "independent") and ([.name, .url] | all(.[]; test("[\\t\\r\\n]") | not)) and (.website | type == "string" and length > 0 and test("^https?://") and (test("[\\t\\r\\n|<>]") | not)))' "$stations_file" > /dev/null; then
	printf 'Error: stations file (stations.json) must be a JSON array with non-empty name/url strings and type "fm" or "independent".\n' >&2
	exit 1
fi

tmp_dir="$(mktemp -d "$script_dir/.update.XXXXXX")"
trap 'rm -rf -- "$tmp_dir"' EXIT

jq -r '.[] | [.name, .url, .type, .website, (.ignore // false)] | join("\t")' "$stations_file" > "$tmp_dir/stations.tsv"
jq --join-output 'to_entries[] | select(.value.ignore != true) | .key, "\u0000", .value.name, "\u0000", .value.url, "\u0000", .value.type, "\u0000"' "$stations_file" > "$tmp_dir/stations.nul"

if [[ -s "$tmp_dir/stations.nul" ]]; then
    xargs -0 -n 4 -P "$update_jobs" bash -c '
    tmp_dir=$1
    timeout=$2
    index=$3
    url=$5
    if result=$(curl -L -s -o /dev/null -A "AIMP/4.40" -H "Icy-MetaData: 1" --connect-timeout 5 --max-time "$timeout" --write-out "%{http_code} %{size_download} %{content_type}" -- "$url" 2>/dev/null); then
	    curl_status=0
    else
	    curl_status=$?
    fi
    read -r http_code bytes_received content_type <<< "$result"
    if [[ "$http_code" =~ ^2[0-9][0-9]$ ]] && [[ "$bytes_received" =~ ^[0-9]+$ ]] && (( bytes_received > 0 )) && (( curl_status == 0 )) || (( curl_status == 28 )) && [[ ! "$content_type" =~ ^text/html ]]; then
	    printf "yes\n" > "$tmp_dir/status.$index"
    elif [[ "$http_code" == "000" ]]; then
	    printf "no\tcurl\t%s\n" "$curl_status" > "$tmp_dir/status.$index"
    else
	    printf "no\thttp\t%s\n" "$http_code" > "$tmp_dir/status.$index"
    fi' _ "$tmp_dir" "$timeout" < "$tmp_dir/stations.nul"
fi

printf '#EXTM3U\n' > "$tmp_dir/stations_fm.m3u"
printf '#EXTM3U\n' > "$tmp_dir/stations_independent.m3u"
printf '#EXTM3U\n' > "$tmp_dir/stations_all.m3u"
printf '#PLAYLIST:internet-radio-ru (All)\n' >> "$tmp_dir/stations_all.m3u"
printf '#PLAYLIST:internet-radio-ru (FM)\n' >> "$tmp_dir/stations_fm.m3u"
printf '#PLAYLIST:internet-radio-ru (Independent)\n' >> "$tmp_dir/stations_independent.m3u"

count_all=0
count_fm=0
count_independent=0
count_broken=0
: > "$tmp_dir/station_rows.md"
cat > "$tmp_dir/stations_broken.md" << EOF
<!-- Автогенерируемый файл: при автоматическом обновлении все посторонние изменения будут удалены! -->
<!-- Для изменения структуры файла редактируйте update.sh, если нужно по тем или иным причинам принудительно вернуть в плейлист проблемную радиостанцию - используйте "ignore": true в stations.json -->
# Неработающие радиостанции

Радиостанции, которые на момент обновления плейлистов перестали работать и требуют либо замены ссылки на поток (обычно новая ссылка присутствует на сайте радиостанции - либо в открытом виде, либо при просмотре исходного кода страницы), либо полного удаления из файла [stations.json](stations.json).

Если таковые отсутствуют (что является нормой), то данная таблица будет пустой.

| Радиостанция | Сайт | Ошибка |
|---|---|---|
EOF
index=0
while IFS=$'\t' read -r name url station_type website ignore; do [[ -n "$name" ]] || continue
	if [[ "$ignore" == true ]]; then
		available=yes
		printf 'Warning - check ignored, assuming operational: %s\n' "$name"
	else
		if [[ ! -r "$tmp_dir/status.$index" ]]; then
			printf 'Error: missing result for station: %s\n' "$name" >&2
			exit 1
		fi
		read -r available error_type error_code < "$tmp_dir/status.$index"
	fi
	if [[ "$available" == yes ]]; then
		printf '#EXTINF:-1,%s\n%s\n' "$name" "$url" >> "$tmp_dir/stations_all.m3u"
		count_all=$((count_all + 1))
		if [[ "$station_type" == "fm" ]]; then
			count_fm=$((count_fm + 1))
			printf '#EXTINF:-1,%s\n%s\n' "$name" "$url" >> "$tmp_dir/stations_fm.m3u"
		else
			count_independent=$((count_independent + 1))
			printf '#EXTINF:-1,%s\n%s\n' "$name" "$url" >> "$tmp_dir/stations_independent.m3u"
		fi
		if [[ "$ignore" == false ]]; then
			printf 'Available: %s\n' "$name"
		fi
		station_name=${name//\\/\\\\}
		station_name=${station_name//|/\\|}
		if [[ "$station_type" == "fm" ]]; then
			printf '| %s | %s | %s | %s | %s |\n' "$count_all" "$station_name" "FM" "$url" "$website" >> "$tmp_dir/station_rows.md"
		else
			printf '| %s | %s | %s | %s | %s |\n' "$count_all" "$station_name" "Независимая/местная" "$url" "$website" >> "$tmp_dir/station_rows.md"
		fi
	else
		count_broken=$((count_broken + 1))
		if [[ "$error_type" == "http" && "$error_code" == 200 ]]; then
			printf 'Unavailable (200 OK, but got a regular web-page): %s\n' "$name"
			printf '| %s | %s | %s |\n' "$name" "$website" "200 OK, but got a regular web-page" >> "$tmp_dir/stations_broken.md"
		else
			printf 'Unavailable (%s error: %s): %s\n' "$error_type" "$error_code" "$name"
			printf '| %s | %s | %s |\n' "$name" "$website" "$error_type error: $error_code" >> "$tmp_dir/stations_broken.md"
		fi
	fi
	index=$((index + 1))
done < "$tmp_dir/stations.tsv"

cat > "$tmp_dir/stations.md" << EOF
<!-- Автогенерируемый файл: при автоматическом обновлении все посторонние изменения будут удалены! -->
<!-- Для изменения структуры файла редактируйте update.sh -->
# Радиостанции

На момент последнего обновления доступно:

* Всего: **$count_all**

* FM: **$count_fm**

* Независимых: **$count_independent**

Найдено [неработающих](stations_broken.md): **$count_broken**

| № | Радиостанция | Тип | Ссылка на поток | Сайт |
|---|---|---|---|---|
EOF
cat "$tmp_dir/station_rows.md" >> "$tmp_dir/stations.md"
mv -- "$tmp_dir/stations_fm.m3u" "$script_dir/stations_fm.m3u"
mv -- "$tmp_dir/stations_independent.m3u" "$script_dir/stations_independent.m3u"
mv -- "$tmp_dir/stations_all.m3u" "$script_dir/stations_all.m3u"
mv -- "$tmp_dir/stations.md" "$script_dir/stations.md"
mv -- "$tmp_dir/stations_broken.md" "$script_dir/stations_broken.md"
