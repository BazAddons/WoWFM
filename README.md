# WoW FM

[![Forever 1.60.1](https://img.shields.io/badge/Forever-1.60.1-c69b3a)](https://www.curseforge.com/wow/addons/wow-fm) [![Latest Release](https://img.shields.io/github/release-date/BazAddons/WoWFM?label=Latest%20Release&color=2ea44f)](https://github.com/BazAddons/WoWFM/releases/latest) [![website bazaddons.com](https://img.shields.io/badge/website-bazaddons.com-e8590c)](https://bazaddons.com)

WoW FM starts with Booty Bay Beats, Blackrock Radio and The Lion’s Rest. Five more stations are available separately. Click the Studio bar to open the drawer and use the dial or presets to tune in.

Type `/wowfm` to open the receiver. Pick a station, use Mix to shuffle across presets, or explore the guide for stories and talk shows. Close the panel to keep listening. Use the power button to stop and restore game music.

## Shared stations

Presets follow a common schedule by default. WoW FM uses server time and the station number to shuffle complete rotations with scheduled DJ introductions and breaks. Everyone with the same library hears the same sequence. Tuning starts the current recording immediately from the beginning, so listeners can hear different parts of the broadcast. No streaming, extra audio or waiting for the next song.

The compact radio lights up **LIVE** in red during shared playback. Click the dim light to turn shared playback on and join the displayed station. Skipping moves ahead in the sequence. Select the preset again to rejoin the scheduled program. Mix, stories, replays and individual requests are personal. Turn off **Follow shared station schedule** in Playback for local shuffle, DJ and break preferences.

## Installation

Extract WoWFM-Starter.zip into Interface/AddOns with the game closed. Keep WoWFM and the three station folders side by side. Add other station ZIPs the same way. The receiver discovers enabled stations at login. Audio plays locally from each station folder. See [Building a station](STATIONS.md) to create your own.

## Fonts

Choose heading and text fonts independently in Receiver settings. Registered SharedMedia fonts appear automatically. The receiver includes DorisPP.

## Audio

Original WoW FM code is licensed under MIT. Original programming produced with Suno for songs and ElevenLabs for spoken performances. Audio and artwork are separate assets.

## Keeping production and the receiver in sync

This repository owns only the receiver and its tests. Station production inputs and independent release versions live in the private BazAddons/WoWFM-Stations repository. Never copy the production workspace receiver here. Keep the receiver version unchanged unless explicitly authorized.

Receiver CI uses frozen registration fixtures from the public v019 source with silent stand-ins. For integration tests, build real station ZIPs in a separate folder and set WOWFM_PACKS to that folder before running check_candidate.py. See [STATIONS.md](STATIONS.md).

Configure the three stock projects as described in [STATIONS.md](STATIONS.md) before tagging. Push the tested receiver to master and wait for the Package and Release preview to pass. The preview packages the addon, checks the destination and runs a clean install test. It does not upload the package.

To publish, configure the Actions secret `CF_API_KEY` for this repository and push a matching version tag such as `v007` on the verified commit. The tag must match WoWFM.toc. BigWigs uses the project ID 1872261 for [WoW FM](https://www.curseforge.com/wow/addons/wow-fm) and reads CHANGELOG.md for the release notes. The built-in GitHub token handles the GitHub release. Version v001 was submitted manually and is blocked from repeat publication.
