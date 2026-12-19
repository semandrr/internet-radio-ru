# internet-radio-ru (IRR) [![Update radio playlists](https://github.com/semandrr/internet-radio-ru/actions/workflows/update.yml/badge.svg)](https://github.com/semandrr/internet-radio-ru/actions/workflows/update.yml)

Lists of internet radio-stations as M3U playlists that broadcast in Russian cities and that don't have known FM-frequencies.

Checks for dead links are automatically performed every 3 hours.

## How to use?

Simply add one of those links below into a media-player of your choicethat supports streams for M3U playlists (in modern days it's actually every media-player, but it's recommended to use [AIMP](https://aimp.ru) or [VLC](https://videolan.org)).

It's recommended to use [`streams_all.m3u`](https://raw.githubusercontent.com/semandrr/internet-radio-ru/refs/heads/main/streams_all.m3u), but if needed - you can use other M3U files:

- [`streams_fm.m3u`](https://raw.githubusercontent.com/semandrr/internet-radio-ru/refs/heads/main/streams_fm.m3u) - only radio-stations that have at least 3 FM-frequencies in different cities.

- [`streams_independent.m3u`](https://raw.githubusercontent.com/semandrr/internet-radio-ru/refs/heads/main/streams_independent.m3u) - only radio-stations that are either only available via the Internet or have less than 3 known FM-frequencies in different cities (usually these are radio-stations that broadcast only in a single town or just independent from various enthusiasists, but still popular enough to deserve being added into a playlist).

## Do you want to add your favourite radio-station/fix dead link?

Simply send a [pull request](https://github.com/semandrr/internet-radio-ru/pulls) with needed edits in [`stations.json`](https://github.com/semandrr/internet-radio-ru/blob/main/stations.json) file. M3U-files should **never** be edited directly - [`update.sh`](https://github.com/semandrr/internet-radio-ru/blob/main/update.sh) Bash-script is responsible for that and it launches automatically every 3 hours by [GitHub Actions](https://github.com/semandrr/internet-radio-ru/blob/main/.github/workflows/update.yml).

If you've never used Git and GitHub interface, you can also create an [issue](https://github.com/semandrr/internet-radio-ru/issues) with radio-station name, description and its stream link.

Before requesting the addition of a new radio-station, please check this (failure to comply with **at least one** term will result in your request being denied):

1. The stream link is stable and doesn't stop working every minute - you can easily check that by listening to it for some time (recommended - 1-5 minutes).

2. The existence of known FM-frequencies (usually can be found on an official radio-station website). If at least 3 and more frequencies exist in different cities - the radio-station will have `fm` type, otherwise - `independent`. In accordance with a type, a stream link will be automatically added in one of M3U-playlists - either [`streams_fm.m3u`](https://raw.githubusercontent.com/semandrr/internet-radio-ru/refs/heads/main/streams_fm.m3u) or [`streams_independent.m3u`](https://raw.githubusercontent.com/semandrr/internet-radio-ru/refs/heads/main/streams_independent.m3u).

3. In case of `independent` type - please check that the radio-station is popular enough (this also applies, if you are an owner of the radio-station that is being submitted): radio-stations that are "here today, gone tomorrow" without any persistent listener count will **not** be added.

4. Quality of the stream and its type: only links with maximum possible quality are accepted in this repository (usually its 128kbps MP3, rarely 256kbps MP3 or HLS-streams like `playlist.m3u8` files). Links on YouTube/Twitch/insert any other simillar website streams are **not accepted** (in case if that's not obvious from the repository content).

## Disclaimer

This repository doesn't contain any audio-files - it contains links to internet radio-stations streams that were intentionally made public by radio-stations owners or other copyright holders. Linking **does not** infringe on any copyright because the copy of the stream or its recording are **not being created** (in other words - its literally the same if someone places a sign that shows the path to your cafe and therefore increases your visitor count), but if you think otherwise - you have the right to create a [pull request](https://github.com/semandrr/internet-radio-ru/pulls) or an [issue](https://github.com/semandrr/internet-radio-ru/issues), request stream deletion and upload documents that indicate that you are indeed a radio-station owner or other copyright holder. Also, don't forget to send DMCA to hosting-providers that host these streams - simply removing them for that playlist **will not stop** the infringing streams (please don't forget about the [Streisand effect](https://en.wikipedia.org/wiki/Streisand_effect).

## License

[![CC0](https://mirrors.creativecommons.org/presskit/buttons/88x31/svg/cc-zero.svg)](LICENSE)

All playlists (except stream links - they are owned by their copyright holders) and scripts are granted into the public domain. You have the right to do everything you want with the repository contents and also include these playlists or scripts into proprietary software.
